import { Link } from "react-router";
import { ArrowUpRight, Gavel, ShieldCheck, UserPlus } from "lucide-react";
import { CartesianGrid, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { EmptyState, ErrorState, Figure, PageHeader, Panel } from "@/components/common";
import { Skeleton } from "@/components/ui/skeleton";
import { formatJod, formatNumber, formatPct, monthFromShort, timeAgo } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { useDashboard, usePendingContractors, usePendingIdentities } from "@/lib/queries";
import type { Dashboard } from "@/lib/types";
import { cn } from "@/lib/utils";

const PROJECT_STATES = [
  { key: "open", label: "Open for offers", color: "var(--color-brand)" },
  { key: "in_progress", label: "In progress", color: "var(--color-info)" },
  { key: "draft", label: "Draft", color: "#6b6b70" },
  { key: "completed", label: "Completed", color: "#a1a1a6" },
  { key: "cancelled", label: "Cancelled", color: "#3a3a3d" },
] as const;

function PriceTrend({ data }: { data: Dashboard["priceTrend"] }) {
  const { t, lang, dir } = useI18n();
  const rows = data.map((p) => ({ ...p, name: monthFromShort(p.name, lang) }));
  const ordered = dir === "rtl" ? [...rows].reverse() : rows;
  const hasData = rows.some((r) => r.steel !== null || r.cement !== null);
  const last = rows[rows.length - 1];
  return (
    <Panel
      title={t("Steel and cement prices")}
      description={t("Average across all variants, last 6 months")}
      actions={
        <div className="flex items-center gap-4 text-xs text-muted-foreground">
          <span className="flex items-center gap-1.5">
            <span className="h-0.5 w-3 rounded bg-brand" />
            {t("Steel, per ton")}
          </span>
          <span className="flex items-center gap-1.5">
            <span className="h-0.5 w-3 rounded bg-muted-foreground" />
            {t("Cement, per bag")}
          </span>
        </div>
      }
      bodyClassName="pt-4"
    >
      {!hasData ? (
        <EmptyState title={t("No price history yet")} description={t("The chart fills in as material prices change.")} />
      ) : (
        <>
          <div className="mb-4 flex gap-8">
            <div>
              <p className="text-xs text-muted-foreground">{t("Steel now")}</p>
              <p className="mt-1 font-mono text-lg tabular text-brand">{formatJod(last?.steel, lang)}</p>
            </div>
            <div>
              <p className="text-xs text-muted-foreground">{t("Cement now")}</p>
              <p className="mt-1 font-mono text-lg tabular">{formatJod(last?.cement, lang, 2)}</p>
            </div>
          </div>
          <div className="h-64" role="img" aria-label={t("Line chart of steel and cement prices over the last 6 months")}>
            <ResponsiveContainer width="100%" height="100%">
              <LineChart data={ordered} margin={{ top: 8, right: 8, left: 8, bottom: 0 }}>
                <CartesianGrid vertical={false} stroke="rgb(237 237 237 / 6%)" />
                <XAxis dataKey="name" tickLine={false} axisLine={false} tick={{ fill: "#85858b", fontSize: 11 }} dy={6} />
                <YAxis yAxisId="steel" orientation={dir === "rtl" ? "right" : "left"} tickLine={false} axisLine={false} width={48} tick={{ fill: "#85858b", fontSize: 11, fontFamily: "IBM Plex Mono" }} domain={["auto", "auto"]} />
                <YAxis yAxisId="cement" orientation={dir === "rtl" ? "left" : "right"} tickLine={false} axisLine={false} width={40} tick={{ fill: "#6b6b70", fontSize: 11, fontFamily: "IBM Plex Mono" }} domain={["auto", "auto"]} />
                <Tooltip
                  cursor={{ stroke: "rgb(237 237 237 / 12%)" }}
                  contentStyle={{ background: "#1d1d1f", border: "1px solid rgb(237 237 237 / 10%)", borderRadius: 10, fontSize: 12 }}
                  labelStyle={{ color: "#a1a1a6", marginBottom: 4 }}
                  formatter={(v, n) => [formatJod(Number(v), lang, 2), n === "steel" ? t("Steel") : t("Cement")]}
                />
                <Line yAxisId="steel" type="monotone" dataKey="steel" stroke="#63c795" strokeWidth={2} dot={false} activeDot={{ r: 4 }} connectNulls />
                <Line yAxisId="cement" type="monotone" dataKey="cement" stroke="#a1a1a6" strokeWidth={1.5} dot={false} activeDot={{ r: 3 }} connectNulls />
              </LineChart>
            </ResponsiveContainer>
          </div>
        </>
      )}
    </Panel>
  );
}

function Attention({ identities, licences, disputes }: { identities: number; licences: number; disputes: number }) {
  const { t } = useI18n();
  const items = [
    { to: "/approvals?tab=licences", icon: <ShieldCheck />, label: t("Contractor licences to review"), n: licences },
    { to: "/approvals?tab=identities", icon: <UserPlus />, label: t("ID documents to review"), n: identities },
    { to: "/disputes", icon: <Gavel />, label: t("Open disputes"), n: disputes },
  ];
  const total = identities + licences + disputes;
  return (
    <Panel title={t("Needs your attention")} bodyClassName="p-2">
      {total === 0 ? (
        <EmptyState title={t("All clear")} description={t("No approvals or disputes are waiting.")} icon={<ShieldCheck className="size-4.5 text-positive" />} />
      ) : (
        <ul>
          {items.map((it) => (
            <li key={it.to}>
              <Link to={it.to} className="group flex items-center gap-3 rounded-lg px-3 py-3 transition-colors hover:bg-accent">
                <span className={cn("grid size-8 place-items-center rounded-lg [&_svg]:size-4", it.n ? "bg-brand-soft text-brand" : "bg-raised text-faint")}>{it.icon}</span>
                <span className={cn("flex-1 text-sm", !it.n && "text-muted-foreground")}>{it.label}</span>
                <span className={cn("font-mono text-sm tabular", it.n ? "text-foreground" : "text-faint")}>{it.n}</span>
                <ArrowUpRight className="size-4 text-faint transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5 rtl:-scale-x-100 rtl:group-hover:-translate-x-0.5" />
              </Link>
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}

function ProjectsByStatus({ projects }: { projects: Dashboard["counts"]["projects"] }) {
  const { t } = useI18n();
  const total = PROJECT_STATES.reduce((s, p) => s + (projects[p.key] ?? 0), 0);
  return (
    <Panel title={t("Projects")} actions={<span className="font-mono text-sm tabular text-muted-foreground">{formatNumber(total)}</span>}>
      {total === 0 ? (
        <EmptyState title={t("No projects yet")} />
      ) : (
        <>
          <div className="flex h-2 overflow-hidden rounded-full bg-raised" role="img" aria-label={t("Projects by status")}>
            {PROJECT_STATES.map((p) => {
              const n = projects[p.key] ?? 0;
              return n ? <span key={p.key} style={{ width: `${(n / total) * 100}%`, background: p.color }} className="h-full border-e border-card last:border-0" /> : null;
            })}
          </div>
          <ul className="mt-4 space-y-2.5">
            {PROJECT_STATES.map((p) => (
              <li key={p.key} className="flex items-center gap-2.5 text-sm">
                <span className="size-2 rounded-sm" style={{ background: p.color }} />
                <span className="flex-1 text-muted-foreground">{t(p.label)}</span>
                <span className="font-mono tabular">{formatNumber(projects[p.key] ?? 0)}</span>
              </li>
            ))}
          </ul>
        </>
      )}
    </Panel>
  );
}

function Ticker({ items }: { items: Dashboard["ticker"] }) {
  const { t, lang } = useI18n();
  return (
    <Panel title={t("Biggest price moves")} description={t("Change over the last 30 days")} bodyClassName="p-0">
      {items.length === 0 ? (
        <EmptyState title={t("No price changes in 30 days")} />
      ) : (
        <table className="w-full text-sm">
          <tbody>
            {items.map((m) => (
              <tr key={m.name} className="border-b last:border-0">
                <td className="px-5 py-3">
                  <span>{m.name}</span>
                  <span className="ms-2 text-xs text-faint">/ {m.unit}</span>
                </td>
                <td className="px-2 py-3 text-end font-mono tabular text-muted-foreground">{formatJod(m.price, lang, 2)}</td>
                <td className={cn("px-5 py-3 text-end font-mono tabular", m.changePct > 0 ? "text-warning" : m.changePct < 0 ? "text-positive" : "text-faint")}>
                  <bdi dir="ltr">{formatPct(m.changePct)}</bdi>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </Panel>
  );
}

function Recent({ items }: { items: Dashboard["recent"] }) {
  const { t, lang } = useI18n();
  const dot = { activity: "bg-info", price: "bg-warning", user: "bg-brand" } as const;
  return (
    <Panel title={t("Recent activity")} bodyClassName="p-0">
      {items.length === 0 ? (
        <EmptyState title={t("Nothing yet")} />
      ) : (
        <ol>
          {items.map((r, i) => (
            <li key={i} className="flex gap-3 border-b px-5 py-3 last:border-0">
              <span className={cn("mt-2 size-1.5 shrink-0 rounded-full", dot[r.kind])} aria-hidden />
              <p className="min-w-0 flex-1 text-sm leading-relaxed">{r.text}</p>
              <time className="shrink-0 pt-0.5 text-xs text-faint" dateTime={r.at}>
                {timeAgo(r.at, lang)}
              </time>
            </li>
          ))}
        </ol>
      )}
    </Panel>
  );
}

function OverviewSkeleton() {
  return (
    <div className="space-y-4">
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {Array.from({ length: 4 }, (_, i) => (
          <Skeleton key={i} className="h-[104px] rounded-xl" />
        ))}
      </div>
      <div className="grid gap-4 xl:grid-cols-[2fr_1fr]">
        <Skeleton className="h-[380px] rounded-xl" />
        <Skeleton className="h-[380px] rounded-xl" />
      </div>
    </div>
  );
}

export function OverviewPage() {
  const { t, lang } = useI18n();
  const q = useDashboard();
  const ids = usePendingIdentities();
  const lic = usePendingContractors();

  return (
    <>
      <PageHeader title={t("Overview")} description={t("What is happening on Damanah right now")} />
      {q.isPending ? (
        <OverviewSkeleton />
      ) : q.isError ? (
        <Panel>
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        </Panel>
      ) : (
        <div className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <Figure label={t("Value under contract")} value={formatJod(q.data.counts.contractValue, lang)} sub={t("{n} active, {m} completed", { n: q.data.counts.activeContracts, m: q.data.counts.completedContracts })} />
            <Figure
              label={t("Recorded as paid")}
              value={formatJod(q.data.counts.paidValue, lang)}
              accent
              sub={q.data.counts.contractValue > 0 ? t("{p}% of contract value", { p: Math.round((q.data.counts.paidValue / q.data.counts.contractValue) * 100) }) : undefined}
            />
            <Figure label={t("Users")} value={formatNumber(q.data.counts.clients + q.data.counts.contractors)} sub={t("{c} clients, {k} contractors", { c: q.data.counts.clients, k: q.data.counts.contractors })} />
            <Figure label={t("Offers sent")} value={formatNumber(q.data.counts.offers)} sub={t("{n} materials priced", { n: q.data.counts.materials })} />
          </div>

          <div className="grid gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]">
            <PriceTrend data={q.data.priceTrend} />
            <div className="space-y-4">
              <Attention identities={ids.data?.length ?? 0} licences={lic.data?.length ?? q.data.counts.pendingContractors} disputes={q.data.counts.openDisputes} />
              <ProjectsByStatus projects={q.data.counts.projects} />
            </div>
          </div>

          <div className="grid gap-4 xl:grid-cols-2">
            <Ticker items={q.data.ticker} />
            <Recent items={q.data.recent} />
          </div>
        </div>
      )}
    </>
  );
}
