import { useMemo, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { Calculator, Loader2, RotateCcw, Save } from "lucide-react";
import { toast } from "sonner";
import { EmptyState, ErrorState, LoadingRows, PageHeader, Panel } from "@/components/common";
import { Confirm } from "@/components/ConfirmButton";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { api } from "@/lib/api";
import { formatDateTime, formatJod, formatNumber, formatPct } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys, useLabour, usePriceHistory } from "@/lib/queries";
import type { ReestimateResult, Trade } from "@/lib/types";
import { cn } from "@/lib/utils";

// Labels per trade key; the server sends English
const TRADE_LABEL: Record<string, string> = {
  structure: "Structure: formwork, steel fixing, pouring",
  blockwork: "Blockwork",
  plaster: "Plastering",
  tiling: "Floor tiling and skirting",
  painting: "Painting",
  stone: "Stone cladding",
  insulation: "Roof insulation",
  interlock: "Interlock paving",
};

function LabourRates({ trades }: { trades: Trade[] }) {
  const { t, lang } = useI18n();
  const qc = useQueryClient();
  const [edits, setEdits] = useState<Record<string, string>>({});
  const changed = trades.filter((tr) => edits[tr.key] !== undefined && edits[tr.key] !== "" && Number(edits[tr.key]) !== tr.rate);
  const invalid = Object.values(edits).some((v) => v !== "" && (Number.isNaN(Number(v)) || Number(v) < 0 || Number(v) > 10000));

  const save = useMutation({
    mutationFn: () => api<{ message: string; changed: number }>("/api/admin/pricing/labour", { method: "PUT", body: { rates: Object.fromEntries(changed.map((tr) => [tr.key, Number(edits[tr.key])])) } }),
    onSuccess: (r) => {
      toast.success(r.message);
      setEdits({});
      qc.invalidateQueries({ queryKey: keys.labour });
      qc.invalidateQueries({ queryKey: keys.history });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  return (
    <Panel
      title={t("Labour rates")}
      description={t("JOD per unit of work, used in every estimate")}
      bodyClassName="p-0"
      actions={
        <div className="flex gap-2">
          {Object.keys(edits).length > 0 && (
            <Button variant="ghost" size="sm" onClick={() => setEdits({})}>
              {t("Discard")}
            </Button>
          )}
          <Button size="sm" disabled={!changed.length || invalid || save.isPending} onClick={() => save.mutate()}>
            {save.isPending ? <Loader2 className="animate-spin" data-icon="inline-start" /> : <Save data-icon="inline-start" />}
            {changed.length ? t("Save {n} changes", { n: changed.length }) : t("Save")}
          </Button>
        </div>
      }
    >
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b text-xs text-muted-foreground">
            <th className="px-5 py-2.5 text-start font-normal">{t("Trade")}</th>
            <th className="px-3 py-2.5 text-end font-normal">{t("Default")}</th>
            <th className="w-40 px-5 py-2.5 text-end font-normal">{t("Rate")}</th>
          </tr>
        </thead>
        <tbody>
          {trades.map((tr) => {
            const value = edits[tr.key] ?? String(tr.rate);
            const dirty = edits[tr.key] !== undefined && Number(edits[tr.key]) !== tr.rate;
            return (
              <tr key={tr.key} className="border-b last:border-0">
                <td className="px-5 py-2">
                  <p>{t(TRADE_LABEL[tr.key] ?? tr.label)}</p>
                  <p className="text-xs text-faint">{t("per {unit}", { unit: tr.unit })}</p>
                </td>
                <td className="px-3 py-2 text-end font-mono text-xs tabular text-faint">
                  {formatNumber(tr.defaultRate, 2)}
                  {tr.rate !== tr.defaultRate && !dirty && (
                    <button className="ms-2 inline-flex align-middle text-muted-foreground hover:text-foreground" aria-label={t("Use the default rate")} onClick={() => setEdits((e) => ({ ...e, [tr.key]: String(tr.defaultRate) }))}>
                      <RotateCcw className="size-3.5" />
                    </button>
                  )}
                </td>
                <td className="px-5 py-2">
                  <Input
                    dir="ltr"
                    type="number"
                    min={0}
                    max={10000}
                    step="0.5"
                    value={value}
                    aria-label={t(TRADE_LABEL[tr.key] ?? tr.label)}
                    onChange={(e) => setEdits((x) => ({ ...x, [tr.key]: e.target.value }))}
                    className={cn("h-8 text-end font-mono", dirty && "border-brand/60 bg-brand-soft")}
                  />
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
      <p className="border-t px-5 py-3 text-xs text-faint">{t("Total labour for a project = quantity × rate. Current total for one unit of every trade: {v}", { v: formatJod(trades.reduce((s, x) => s + x.rate, 0), lang, 2) })}</p>
    </Panel>
  );
}

function Reestimate() {
  const { t, lang } = useI18n();
  const [result, setResult] = useState<ReestimateResult | null>(null);
  const run = useMutation({
    mutationFn: (dryRun: boolean) => api<ReestimateResult>("/api/admin/pricing/reestimate", { method: "POST", body: { dryRun } }),
    onSuccess: (r) => {
      setResult(r);
      if (!r.dryRun) toast.success(t("{n} project estimates updated and their owners notified", { n: r.changed }));
    },
    onError: (e: Error) => toast.error(e.message),
  });
  const moved = (result?.results ?? []).filter((r) => !r.error && Math.abs((r.after ?? 0) - (r.before ?? 0)) >= 0.01);

  return (
    <Panel title={t("Update project estimates")} description={t("Recalculate draft and open projects with today's prices")}>
      <div className="flex flex-wrap gap-2">
        <Button variant="outline" size="sm" disabled={run.isPending} onClick={() => run.mutate(true)}>
          {run.isPending && run.variables === true ? <Loader2 className="animate-spin" data-icon="inline-start" /> : <Calculator data-icon="inline-start" />}
          {t("Preview changes")}
        </Button>
        <Confirm title={t("Update estimates now?")} description={t("Owners of every project whose total changes get a notification. Projects with a signed contract are not touched.")} confirmLabel={t("Update estimates")} onConfirm={() => run.mutateAsync(false)}>
          <Button size="sm" disabled={run.isPending || !result?.dryRun || moved.length === 0}>
            {t("Apply")}
          </Button>
        </Confirm>
      </div>
      {result && (
        <div className="mt-5">
          <p className="text-sm text-muted-foreground">
            {result.dryRun ? t("Preview: {c} of {n} projects would change.", { c: result.changed, n: result.checked }) : t("Done: {c} of {n} projects changed.", { c: result.changed, n: result.checked })}
          </p>
          {moved.length > 0 && (
            <ul className="mt-3 divide-y rounded-lg border">
              {moved.slice(0, 30).map((r) => (
                <li key={r.projectId} className="flex items-center gap-3 px-4 py-2.5 text-sm">
                  <span className="min-w-0 flex-1 truncate">{r.title}</span>
                  <span className="hidden font-mono text-xs tabular text-faint sm:inline">
                    {formatNumber(r.before)} → {formatJod(r.after, lang)}
                  </span>
                  <bdi dir="ltr" className={cn("w-16 text-end font-mono text-xs tabular", (r.changePct ?? 0) > 0 ? "text-warning" : "text-positive")}>
                    {formatPct(r.changePct)}
                  </bdi>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
    </Panel>
  );
}

function History() {
  const { t, lang } = useI18n();
  const q = usePriceHistory();
  const [kind, setKind] = useState<"all" | "material" | "labour">("all");
  const rows = useMemo(() => (q.data ?? []).filter((h) => kind === "all" || h.kind === kind), [q.data, kind]);
  return (
    <Panel
      title={t("Price history")}
      description={t("Every price change, newest first")}
      bodyClassName="p-0"
      actions={
        <div className="flex rounded-lg bg-raised p-0.5 text-xs">
          {(["all", "material", "labour"] as const).map((k) => (
            <button key={k} onClick={() => setKind(k)} aria-pressed={kind === k} className={cn("rounded-md px-2.5 py-1 transition-colors", kind === k ? "bg-card text-foreground shadow-[inset_0_0_0_1px_var(--color-border)]" : "text-muted-foreground hover:text-foreground")}>
              {k === "all" ? t("All") : k === "material" ? t("Materials") : t("Labour")}
            </button>
          ))}
        </div>
      }
    >
      {q.isPending ? (
        <LoadingRows rows={6} className="p-4" />
      ) : q.isError ? (
        <ErrorState error={q.error} onRetry={() => q.refetch()} />
      ) : rows.length === 0 ? (
        <EmptyState title={t("No price changes yet")} />
      ) : (
        <div className="max-h-[640px] overflow-y-auto">
          <table className="w-full text-sm">
            <tbody>
              {rows.map((h) => {
                const pct = h.oldPrice && h.newPrice !== null ? ((h.newPrice - h.oldPrice) / h.oldPrice) * 100 : null;
                return (
                  <tr key={h._id} className="border-b last:border-0">
                    <td className="px-5 py-2.5">
                      <p className="truncate">
                        {h.kind === "labour" ? t(TRADE_LABEL[h.name] ?? h.name) : h.name}
                        {h.variantLabel && <span className="text-muted-foreground"> · {h.variantLabel}</span>}
                      </p>
                      <p className="text-xs text-faint">
                        {h.admin?.name ?? t("An admin")} · {formatDateTime(h.createdAt, lang)}
                      </p>
                    </td>
                    <td className="px-3 py-2.5 text-end font-mono text-xs tabular text-muted-foreground">
                      {h.oldPrice === null ? t("Added") : h.newPrice === null ? t("Removed") : `${formatNumber(h.oldPrice, 2)} → ${formatNumber(h.newPrice, 2)}`}
                    </td>
                    <td className={cn("w-20 px-5 py-2.5 text-end font-mono text-xs tabular", pct === null ? "text-faint" : pct > 0 ? "text-warning" : "text-positive")}>
                      <bdi dir="ltr">{pct === null ? "—" : formatPct(pct)}</bdi>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </Panel>
  );
}

export function PricingPage() {
  const { t } = useI18n();
  const q = useLabour();
  return (
    <>
      <PageHeader title={t("Labour and history")} description={t("Labour rates, the log of price changes, and re-estimating open projects")} />
      <div className="grid gap-4 xl:grid-cols-[minmax(0,1.1fr)_minmax(0,1fr)]">
        <div className="space-y-4">
          {q.isPending ? (
            <LoadingRows rows={8} />
          ) : q.isError ? (
            <Panel>
              <ErrorState error={q.error} onRetry={() => q.refetch()} />
            </Panel>
          ) : (
            <LabourRates trades={q.data} />
          )}
          <Reestimate />
        </div>
        <History />
      </div>
    </>
  );
}
