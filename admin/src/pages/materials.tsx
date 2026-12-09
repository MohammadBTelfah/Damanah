import { useMemo, useRef, useState, type FormEvent } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { Download, FileUp, Loader2, Pencil, Plus, Search, Trash2, X } from "lucide-react";
import { toast } from "sonner";
import { z } from "zod";
import { EmptyState, ErrorState, LoadingRows, PageHeader, Panel } from "@/components/common";
import { Confirm } from "@/components/ConfirmButton";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { api } from "@/lib/api";
import { formatDate, formatJod, formatNumber } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys, useMaterials } from "@/lib/queries";
import type { Material, Variant } from "@/lib/types";

// Keys come from the quantity engine (server/utils/boq.js CATEGORIES)
const CATEGORIES: Record<string, string> = {
  readymix: "Ready-mix concrete",
  cement: "Cement",
  steel: "Steel",
  slab_block: "Slab blocks",
  hollow_block: "Hollow blocks",
  porcelain: "Porcelain tiles",
  paint: "Paint",
  internal_door: "Internal doors",
  windows: "Windows",
  stone: "Stone",
  roof_insulation: "Roof insulation",
  interlock: "Interlock",
  water_tank: "Water tanks",
};
const AUTO = "__auto";

const variantSchema = z.object({
  key: z.string().trim().min(1).max(60),
  label: z.string().trim().min(1, "Variant name is required").max(120),
  pricePerUnit: z.coerce.number().min(0, "Price cannot be negative").max(1_000_000),
  quantityPerM2: z.coerce.number().min(0).max(100_000).default(0),
});
const materialSchema = z.object({
  name: z.string().trim().min(1, "Name is required").max(120),
  unit: z.string().trim().min(1, "Unit is required").max(30),
  category: z.string().trim().max(40).nullable(),
  variants: z.array(variantSchema).min(1, "Add at least one variant").max(30),
});
type MaterialInput = z.infer<typeof materialSchema>;

const slug = (s: string) => s.trim().toLowerCase().replace(/\s+/g, "_").slice(0, 60);

type Draft = { name: string; unit: string; category: string; variants: { key: string; label: string; pricePerUnit: string; quantityPerM2: string }[] };
const toDraft = (m?: Material | null): Draft => ({
  name: m?.name ?? "",
  unit: m?.unit ?? "",
  category: m?.category ?? AUTO,
  variants: m?.variants.length ? m.variants.map((v) => ({ key: v.key, label: v.label, pricePerUnit: String(v.pricePerUnit), quantityPerM2: String(v.quantityPerM2 ?? 0) })) : [{ key: "", label: "", pricePerUnit: "", quantityPerM2: "0" }],
});

function MaterialDialog({ open, material, onClose }: { open: boolean; material: Material | null; onClose: () => void }) {
  const { t } = useI18n();
  const qc = useQueryClient();
  const [draft, setDraft] = useState<Draft>(toDraft(material));
  const [error, setError] = useState<string | null>(null);
  const [seen, setSeen] = useState<string | null | undefined>(undefined);
  const id = open ? (material?._id ?? null) : undefined;
  if (id !== seen) {
    setSeen(id);
    setDraft(toDraft(material));
    setError(null);
  }

  const save = useMutation({
    mutationFn: (body: MaterialInput) => (material ? api(`/api/materials/${material._id}`, { method: "PUT", body }) : api("/api/materials", { method: "POST", body })),
    onSuccess: (_d, b) => {
      toast.success(material ? t("{name} saved", { name: b.name }) : t("{name} added", { name: b.name }));
      qc.invalidateQueries({ queryKey: keys.materials });
      qc.invalidateQueries({ queryKey: keys.history });
      qc.invalidateQueries({ queryKey: keys.dashboard });
      onClose();
    },
    onError: (e: Error) => setError(e.message),
  });

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const r = materialSchema.safeParse({
      name: draft.name,
      unit: draft.unit,
      category: draft.category === AUTO ? null : draft.category,
      variants: draft.variants.map((v) => ({ ...v, key: v.key || slug(v.label) })),
    });
    if (!r.success) return setError(t(r.error.issues[0].message));
    const keysSeen = new Set<string>();
    for (const v of r.data.variants) {
      if (keysSeen.has(v.key)) return setError(t("Two variants have the same name"));
      keysSeen.add(v.key);
    }
    save.mutate(r.data);
  };

  const setV = (i: number, k: keyof Draft["variants"][number], v: string) => setDraft((d) => ({ ...d, variants: d.variants.map((x, j) => (j === i ? { ...x, [k]: v } : x)) }));

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-2xl">
        <form onSubmit={submit} noValidate>
          <DialogHeader>
            <DialogTitle>{material ? t("Edit material") : t("Add material")}</DialogTitle>
            <DialogDescription>{t("Prices feed every new estimate. Changes are logged in price history.")}</DialogDescription>
          </DialogHeader>
          <div className="my-5 grid gap-4 sm:grid-cols-[2fr_1fr_1.4fr]">
            <div className="space-y-2">
              <Label htmlFor="m-name">{t("Name")}</Label>
              <Input id="m-name" value={draft.name} maxLength={120} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="m-unit">{t("Unit")}</Label>
              <Input id="m-unit" value={draft.unit} maxLength={30} placeholder="ton, bag, m²" onChange={(e) => setDraft({ ...draft, unit: e.target.value })} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="m-cat">{t("Used for")}</Label>
              <Select value={draft.category} onValueChange={(v) => setDraft({ ...draft, category: v })}>
                <SelectTrigger id="m-cat" className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value={AUTO}>{t("Detect from name")}</SelectItem>
                  {Object.entries(CATEGORIES).map(([k, v]) => (
                    <SelectItem key={k} value={k}>
                      {t(v)}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          </div>

          <div className="rounded-lg border">
            <div className="grid grid-cols-[1fr_7rem_7rem_2.25rem] gap-2 border-b px-3 py-2 text-xs text-muted-foreground">
              <span>{t("Variant")}</span>
              <span>{t("Price, JOD")}</span>
              <span>{t("Qty per m²")}</span>
              <span />
            </div>
            <div className="max-h-64 space-y-2 overflow-y-auto p-3">
              {draft.variants.map((v, i) => (
                <div key={i} className="grid grid-cols-[1fr_7rem_7rem_2.25rem] gap-2">
                  <Input aria-label={t("Variant")} value={v.label} maxLength={120} placeholder={t("e.g. Manaseer")} onChange={(e) => setV(i, "label", e.target.value)} />
                  <Input aria-label={t("Price, JOD")} dir="ltr" type="number" min={0} step="0.01" value={v.pricePerUnit} onChange={(e) => setV(i, "pricePerUnit", e.target.value)} className="font-mono" />
                  <Input aria-label={t("Qty per m²")} dir="ltr" type="number" min={0} step="0.01" value={v.quantityPerM2} onChange={(e) => setV(i, "quantityPerM2", e.target.value)} className="font-mono" />
                  <Button type="button" variant="ghost" size="icon" aria-label={t("Remove variant")} disabled={draft.variants.length === 1} onClick={() => setDraft((d) => ({ ...d, variants: d.variants.filter((_, j) => j !== i) }))}>
                    <X />
                  </Button>
                </div>
              ))}
            </div>
            <div className="border-t px-3 py-2">
              <Button type="button" variant="ghost" size="sm" disabled={draft.variants.length >= 30} onClick={() => setDraft((d) => ({ ...d, variants: [...d.variants, { key: "", label: "", pricePerUnit: "", quantityPerM2: "0" }] }))}>
                <Plus data-icon="inline-start" />
                {t("Add variant")}
              </Button>
            </div>
          </div>

          {error && (
            <p role="alert" className="mt-4 text-sm text-destructive">
              {error}
            </p>
          )}
          <DialogFooter className="mt-5">
            <Button type="button" variant="outline" onClick={onClose}>
              {t("Cancel")}
            </Button>
            <Button type="submit" disabled={save.isPending}>
              {save.isPending && <Loader2 className="animate-spin" data-icon="inline-start" />}
              {material ? t("Save changes") : t("Add material")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}

type ImportPlan = { add: MaterialInput[]; update: { id: string; body: MaterialInput }[]; skipped: number };

/** Same columns the old panel used: Name, Unit, Category, VariantKey, VariantLabel, Price, QtyPerM2 */
async function readSheet(file: File, existing: Material[]): Promise<ImportPlan> {
  const XLSX = await import("xlsx");
  const wb = XLSX.read(await file.arrayBuffer(), { type: "array" });
  const rows = XLSX.utils.sheet_to_json<Record<string, unknown>>(wb.Sheets[wb.SheetNames[0]]);
  const pick = (r: Record<string, unknown>, ...ks: string[]) => {
    for (const k of ks) if (r[k] !== undefined && r[k] !== null && String(r[k]).trim() !== "") return String(r[k]).trim();
    return "";
  };
  const groups = new Map<string, MaterialInput>();
  let skipped = 0;
  for (const r of rows.slice(0, 2000)) {
    const name = pick(r, "Name", "name");
    const unit = pick(r, "Unit", "unit");
    const price = pick(r, "Price", "price", "PricePerUnit");
    if (!name || !unit || price === "" || Number.isNaN(Number(price))) {
      skipped++;
      continue;
    }
    const k = name.toLowerCase();
    if (!groups.has(k)) {
      const cat = pick(r, "Category", "category");
      groups.set(k, { name, unit, category: cat in CATEGORIES ? cat : null, variants: [] });
    }
    const label = pick(r, "VariantLabel", "label") || "Standard";
    const v = variantSchema.safeParse({ key: pick(r, "VariantKey", "key") || slug(label), label, pricePerUnit: price, quantityPerM2: pick(r, "QtyPerM2", "quantityPerM2") || 0 });
    const g = groups.get(k)!;
    if (v.success && !g.variants.some((x) => x.key === v.data.key) && g.variants.length < 30) g.variants.push(v.data);
    else skipped++;
  }
  const byName = new Map(existing.map((m) => [m.name.trim().toLowerCase(), m]));
  const plan: ImportPlan = { add: [], update: [], skipped };
  for (const [k, m] of groups) {
    const r = materialSchema.safeParse(m);
    if (!r.success) {
      skipped++;
      continue;
    }
    const found = byName.get(k);
    if (found) plan.update.push({ id: found._id, body: { ...r.data, category: r.data.category ?? found.category ?? null } });
    else plan.add.push(r.data);
  }
  plan.skipped = skipped;
  return plan;
}

async function exportSheet(materials: Material[]) {
  const XLSX = await import("xlsx");
  const rows = materials.flatMap((m) =>
    (m.variants.length ? m.variants : [{ key: "", label: "", pricePerUnit: 0, quantityPerM2: 0 } as Variant]).map((v) => ({
      Name: m.name,
      Unit: m.unit,
      Category: m.category ?? "",
      VariantKey: v.key,
      VariantLabel: v.label,
      Price: v.pricePerUnit,
      QtyPerM2: v.quantityPerM2 ?? 0,
    })),
  );
  const ws = XLSX.utils.json_to_sheet(rows.length ? rows : [{ Name: "", Unit: "", Category: "", VariantKey: "", VariantLabel: "", Price: "", QtyPerM2: "" }]);
  const wb = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(wb, ws, "Materials");
  XLSX.writeFile(wb, `damanah-materials-${new Date().toISOString().slice(0, 10)}.xlsx`);
}

function ImportDialog({ plan, onClose }: { plan: ImportPlan | null; onClose: () => void }) {
  const { t } = useI18n();
  const qc = useQueryClient();
  const run = useMutation({
    mutationFn: async (p: ImportPlan) => {
      for (let i = 0; i < p.add.length; i += 200) await api("/api/materials/bulk", { method: "POST", body: p.add.slice(i, i + 200) });
      for (const u of p.update) await api(`/api/materials/${u.id}`, { method: "PUT", body: u.body });
    },
    onSuccess: (_d, p) => {
      toast.success(t("Import done: {a} added, {u} updated", { a: p.add.length, u: p.update.length }));
      qc.invalidateQueries({ queryKey: keys.materials });
      qc.invalidateQueries({ queryKey: keys.history });
      qc.invalidateQueries({ queryKey: keys.dashboard });
      onClose();
    },
    onError: (e: Error) => {
      toast.error(e.message);
      qc.invalidateQueries({ queryKey: keys.materials });
    },
  });
  return (
    <Dialog open={!!plan} onOpenChange={(o) => !o && !run.isPending && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{t("Import materials")}</DialogTitle>
          <DialogDescription>{t("Materials with the same name are replaced with the rows in the file.")}</DialogDescription>
        </DialogHeader>
        {plan && (
          <dl className="my-4 grid grid-cols-3 gap-3 text-center">
            {[
              [t("New"), plan.add.length],
              [t("Updated"), plan.update.length],
              [t("Skipped rows"), plan.skipped],
            ].map(([l, n]) => (
              <div key={String(l)} className="rounded-lg border px-3 py-3">
                <dd className="font-mono text-xl tabular">{n}</dd>
                <dt className="mt-1 text-xs text-muted-foreground">{l}</dt>
              </div>
            ))}
          </dl>
        )}
        <DialogFooter>
          <Button variant="outline" onClick={onClose} disabled={run.isPending}>
            {t("Cancel")}
          </Button>
          <Button disabled={run.isPending || !plan || plan.add.length + plan.update.length === 0} onClick={() => plan && run.mutate(plan)}>
            {run.isPending && <Loader2 className="animate-spin" data-icon="inline-start" />}
            {t("Import")}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

export function MaterialsPage() {
  const { t, lang } = useI18n();
  const qc = useQueryClient();
  const q = useMaterials();
  const [search, setSearch] = useState("");
  const [dialog, setDialog] = useState<{ open: boolean; material: Material | null }>({ open: false, material: null });
  const [plan, setPlan] = useState<ImportPlan | null>(null);
  const file = useRef<HTMLInputElement>(null);

  const remove = useMutation({
    mutationFn: (m: Material) => api(`/api/materials/${m._id}`, { method: "DELETE" }),
    onSuccess: (_d, m) => {
      toast.success(t("{name} deleted", { name: m.name }));
      qc.invalidateQueries({ queryKey: keys.materials });
      qc.invalidateQueries({ queryKey: keys.history });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const rows = useMemo(() => {
    const s = search.trim().toLowerCase();
    return (q.data ?? []).filter((m) => !s || m.name.toLowerCase().includes(s) || m.variants.some((v) => v.label.toLowerCase().includes(s)));
  }, [q.data, search]);

  const onFile = async (f?: File) => {
    if (!f) return;
    if (f.size > 5 * 1024 * 1024) return toast.error(t("The file is larger than 5 MB"));
    try {
      setPlan(await readSheet(f, q.data ?? []));
    } catch {
      toast.error(t("Could not read this file. Use an .xlsx or .csv file."));
    } finally {
      if (file.current) file.current.value = "";
    }
  };

  return (
    <>
      <PageHeader
        title={t("Materials")}
        description={t("{n} materials. These prices feed every estimate on Damanah.", { n: q.data?.length ?? 0 })}
        actions={
          <>
            <input ref={file} type="file" accept=".xlsx,.xls,.csv" className="hidden" onChange={(e) => onFile(e.target.files?.[0])} />
            <Button variant="outline" size="sm" onClick={() => file.current?.click()} disabled={!q.data}>
              <FileUp data-icon="inline-start" />
              {t("Import Excel")}
            </Button>
            <Button variant="outline" size="sm" onClick={() => exportSheet(q.data ?? [])} disabled={!q.data}>
              <Download data-icon="inline-start" />
              {t("Export")}
            </Button>
            <Button size="sm" onClick={() => setDialog({ open: true, material: null })}>
              <Plus data-icon="inline-start" />
              {t("Add material")}
            </Button>
          </>
        }
      />
      <div className="relative mb-4 max-w-sm">
        <Search className="pointer-events-none absolute inset-y-0 start-3 my-auto size-4 text-faint" />
        <Input value={search} onChange={(e) => setSearch(e.target.value)} placeholder={t("Material or variant")} aria-label={t("Search materials")} className="h-9 ps-9" />
      </div>

      {q.isPending ? (
        <LoadingRows rows={6} />
      ) : q.isError ? (
        <Panel>
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        </Panel>
      ) : rows.length === 0 ? (
        <Panel>
          <EmptyState title={search ? t("No materials match") : t("No materials yet")} description={search ? undefined : t("Add one, or import the Excel sheet you already have.")} />
        </Panel>
      ) : (
        <div className="grid gap-4 md:grid-cols-2 2xl:grid-cols-3">
          {rows.map((m) => {
            const prices = m.variants.map((v) => v.pricePerUnit);
            return (
              <section key={m._id} className="flex flex-col rounded-xl border bg-card">
                <header className="flex items-start gap-3 border-b px-5 py-3.5">
                  <div className="min-w-0 flex-1">
                    <h2 className="truncate text-sm font-medium">{m.name}</h2>
                    <p className="mt-0.5 text-xs text-muted-foreground">
                      {t("per {unit}", { unit: m.unit })}
                      {m.category && CATEGORIES[m.category] ? ` · ${t(CATEGORIES[m.category])}` : ""}
                    </p>
                  </div>
                  {prices.length > 0 && (
                    <p className="font-mono text-sm tabular text-brand">
                      {prices.length > 1 ? `${formatNumber(Math.min(...prices), 2)}–${formatJod(Math.max(...prices), lang, 2)}` : formatJod(prices[0], lang, 2)}
                    </p>
                  )}
                </header>
                <ul className="flex-1 px-5 py-2">
                  {m.variants.map((v) => (
                    <li key={v.key} className="flex items-center justify-between gap-3 py-1.5 text-sm">
                      <span className="truncate text-muted-foreground">{v.label}</span>
                      <span className="font-mono tabular">{formatNumber(v.pricePerUnit, 2)}</span>
                    </li>
                  ))}
                </ul>
                <footer className="flex items-center gap-1 border-t px-3 py-2">
                  <span className="flex-1 px-2 text-xs text-faint">{m.updatedAt ? t("Updated {date}", { date: formatDate(m.updatedAt, lang) }) : ""}</span>
                  <Button variant="ghost" size="icon" aria-label={t("Edit {name}", { name: m.name })} onClick={() => setDialog({ open: true, material: m })}>
                    <Pencil />
                  </Button>
                  <Confirm title={t("Delete {name}?", { name: m.name })} description={t("Estimates made from now on will not include it. Existing contracts keep their prices.")} confirmLabel={t("Delete")} destructive onConfirm={() => remove.mutateAsync(m)}>
                    <Button variant="ghost" size="icon" aria-label={t("Delete {name}", { name: m.name })}>
                      <Trash2 />
                    </Button>
                  </Confirm>
                </footer>
              </section>
            );
          })}
        </div>
      )}

      <MaterialDialog open={dialog.open} material={dialog.material} onClose={() => setDialog({ open: false, material: null })} />
      <ImportDialog plan={plan} onClose={() => setPlan(null)} />
    </>
  );
}
