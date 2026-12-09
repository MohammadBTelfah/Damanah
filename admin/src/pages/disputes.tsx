import { useState, type FormEvent } from "react";
import { Link, useNavigate, useParams } from "react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Gavel, Loader2, Send } from "lucide-react";
import { toast } from "sonner";
import { EmptyState, ErrorState, KeyValue, LoadingRows, Ltr, PageHeader, Panel, StatusPill } from "@/components/common";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Textarea } from "@/components/ui/textarea";
import { api } from "@/lib/api";
import { formatDate, formatDateTime, formatJod, timeAgo } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys, useDisputes } from "@/lib/queries";
import { DISPUTE_REASON, DISPUTE_STATUS, MILESTONE_STATUS } from "@/lib/status";
import type { Dispute } from "@/lib/types";
import { cn } from "@/lib/utils";

const FILTERS = ["open", "in_review", "resolved", "rejected", "all"] as const;
const clean = (s: string) => s.replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "").trim();

function DisputeList({ status, setStatus }: { status: string; setStatus: (s: string) => void }) {
  const { t, lang } = useI18n();
  const q = useDisputes(status);
  return (
    <>
      <PageHeader title={t("Disputes")} description={t("Disagreements between clients and contractors, and your decisions")} />
      <Tabs value={status} onValueChange={setStatus} className="mb-4">
        <TabsList>
          {FILTERS.map((f) => (
            <TabsTrigger key={f} value={f}>
              {f === "all" ? t("All") : t(DISPUTE_STATUS[f].label)}
            </TabsTrigger>
          ))}
        </TabsList>
      </Tabs>
      <Panel bodyClassName="p-0">
        {q.isPending ? (
          <LoadingRows rows={6} className="p-4" />
        ) : q.isError ? (
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        ) : q.data.length === 0 ? (
          <EmptyState icon={<Gavel className="size-4.5" />} title={t("No disputes here")} description={status === "open" ? t("Nobody has opened a dispute that needs you.") : undefined} />
        ) : (
          <ul>
            {q.data.map((d) => (
              <li key={d._id} className="border-b last:border-0">
                <Link to={`/disputes/${d._id}`} className="flex flex-wrap items-center gap-x-4 gap-y-1 px-5 py-3.5 transition-colors hover:bg-accent/50">
                  <div className="min-w-0 flex-1 basis-64">
                    <p className="truncate text-sm">{d.project?.title ?? t("Deleted project")}</p>
                    <p className="mt-0.5 truncate text-xs text-muted-foreground">
                      {t(DISPUTE_REASON[d.reason] ?? "Other")}
                      {d.milestoneTitle ? ` · ${d.milestoneTitle}` : ""} · {t("opened by the {role}", { role: d.openedByRole === "client" ? t("client") : t("contractor") })}
                    </p>
                  </div>
                  <span className="text-xs text-faint">{t("{n} replies", { n: d.comments.length })}</span>
                  <time className="w-24 text-end text-xs text-faint" dateTime={d.createdAt}>
                    {timeAgo(d.createdAt, lang)}
                  </time>
                  <StatusPill tone={DISPUTE_STATUS[d.status]?.tone}>{t(DISPUTE_STATUS[d.status]?.label ?? d.status)}</StatusPill>
                </Link>
              </li>
            ))}
          </ul>
        )}
      </Panel>
    </>
  );
}

function Thread({ d }: { d: Dispute }) {
  const { t, lang } = useI18n();
  const name = (role: string) => (role === "admin" ? t("Damanah team") : role === "client" ? (d.client?.name ?? t("Client")) : (d.contractor?.name ?? t("Contractor")));
  const items = [{ _id: "first", byRole: d.openedByRole, text: d.description, createdAt: d.createdAt }, ...d.comments];
  return (
    <ol className="space-y-5">
      {items.map((c) => (
        <li key={c._id} className="flex gap-3">
          <span className={cn("mt-1.5 size-2 shrink-0 rounded-full", c.byRole === "admin" ? "bg-brand" : c.byRole === "client" ? "bg-info" : "bg-warning")} aria-hidden />
          <div className="min-w-0 flex-1">
            <p className="text-xs text-muted-foreground">
              <span className="text-foreground">{name(c.byRole)}</span> · {formatDateTime(c.createdAt, lang)}
            </p>
            <p className="mt-1.5 whitespace-pre-wrap text-sm leading-relaxed">{c.text}</p>
          </div>
        </li>
      ))}
    </ol>
  );
}

function DisputeDetail({ id }: { id: string }) {
  const { t, lang } = useI18n();
  const nav = useNavigate();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: keys.dispute(id), queryFn: () => api<{ dispute: Dispute }>(`/api/admin/disputes/${id}`).then((r) => r.dispute) });
  const [reply, setReply] = useState("");
  const [decision, setDecision] = useState("");
  const refresh = () => {
    qc.invalidateQueries({ queryKey: keys.dispute(id) });
    qc.invalidateQueries({ queryKey: ["disputes"] });
    qc.invalidateQueries({ queryKey: keys.dashboard });
  };

  const comment = useMutation({
    mutationFn: (text: string) => api(`/api/admin/disputes/${id}/comments`, { method: "POST", body: { text } }),
    onSuccess: () => {
      setReply("");
      toast.success(t("Reply sent to both sides"));
      refresh();
    },
    onError: (e: Error) => toast.error(e.message),
  });
  const update = useMutation({
    mutationFn: (body: { status: string; resolution?: string }) => api(`/api/admin/disputes/${id}`, { method: "PATCH", body }),
    onSuccess: (_d, b) => {
      toast.success(b.status === "in_review" ? t("Marked as in review") : t("Decision saved and both sides notified"));
      refresh();
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const sendReply = (e: FormEvent) => {
    e.preventDefault();
    const text = clean(reply);
    if (text) comment.mutate(text.slice(0, 2000));
  };

  if (q.isPending) return <LoadingRows rows={6} />;
  if (q.isError)
    return (
      <Panel>
        <ErrorState error={q.error} onRetry={() => q.refetch()} />
      </Panel>
    );
  const d = q.data;
  const open = d.status === "open" || d.status === "in_review";

  return (
    <>
      <Button variant="ghost" size="sm" className="-ms-2 mb-3" onClick={() => nav("/disputes")}>
        <ArrowLeft className="rtl:-scale-x-100" data-icon="inline-start" />
        {t("All disputes")}
      </Button>
      <PageHeader
        title={d.project?.title ?? t("Deleted project")}
        description={`${t(DISPUTE_REASON[d.reason] ?? "Other")}${d.milestoneTitle ? ` · ${d.milestoneTitle}` : ""} · ${formatDate(d.createdAt, lang)}`}
        actions={<StatusPill tone={DISPUTE_STATUS[d.status]?.tone}>{t(DISPUTE_STATUS[d.status]?.label ?? d.status)}</StatusPill>}
      />
      <div className="grid gap-4 xl:grid-cols-[minmax(0,1fr)_360px]">
        <div className="space-y-4">
          <Panel title={t("Conversation")}>
            <Thread d={d} />
            {open && (
              <form onSubmit={sendReply} className="mt-6 border-t pt-5">
                <Label htmlFor="reply" className="sr-only">
                  {t("Reply")}
                </Label>
                <Textarea id="reply" value={reply} onChange={(e) => setReply(e.target.value)} maxLength={2000} rows={3} placeholder={t("Write to both sides")} />
                <div className="mt-2 flex items-center justify-between">
                  <span className="font-mono text-xs text-faint">{reply.length}/2000</span>
                  <Button type="submit" size="sm" disabled={comment.isPending || !clean(reply)}>
                    {comment.isPending ? <Loader2 className="animate-spin" data-icon="inline-start" /> : <Send className="rtl:-scale-x-100" data-icon="inline-start" />}
                    {t("Send reply")}
                  </Button>
                </div>
              </form>
            )}
          </Panel>

          {open ? (
            <Panel title={t("Decision")} description={t("Closing the dispute notifies the client and the contractor")}>
              <Textarea value={decision} onChange={(e) => setDecision(e.target.value)} maxLength={2000} rows={4} placeholder={t("What was decided and why")} aria-label={t("Decision")} />
              <div className="mt-3 flex flex-wrap gap-2">
                <Button disabled={update.isPending || !clean(decision)} onClick={() => update.mutate({ status: "resolved", resolution: clean(decision) })}>
                  {t("Resolve")}
                </Button>
                <Button variant="outline" disabled={update.isPending || !clean(decision)} onClick={() => update.mutate({ status: "rejected", resolution: clean(decision) })}>
                  {t("Reject dispute")}
                </Button>
                {d.status === "open" && (
                  <Button variant="ghost" disabled={update.isPending} onClick={() => update.mutate({ status: "in_review" })}>
                    {t("Mark in review")}
                  </Button>
                )}
              </div>
            </Panel>
          ) : (
            <Panel title={t("Decision")}>
              <p className="whitespace-pre-wrap text-sm leading-relaxed">{d.resolution}</p>
              <p className="mt-3 text-xs text-faint">{formatDateTime(d.resolvedAt, lang)}</p>
            </Panel>
          )}
        </div>

        <div className="space-y-4">
          <Panel title={t("People")}>
            <dl className="divide-y">
              {(["client", "contractor"] as const).map((r) => {
                const p = d[r];
                return (
                  <div key={r} className="py-3 first:pt-0 last:pb-0">
                    <p className="text-xs text-muted-foreground">{r === "client" ? t("Client") : t("Contractor")}</p>
                    <p className="mt-1 text-sm">{p?.name ?? "—"}</p>
                    {p?.email && <Ltr className="block text-xs text-faint">{p.email}</Ltr>}
                    {p?.phone && <Ltr className="block text-xs text-faint">{p.phone}</Ltr>}
                  </div>
                );
              })}
            </dl>
          </Panel>
          {d.contract && (
            <Panel title={t("Contract")} actions={<span className="font-mono text-sm tabular">{formatJod(d.contract.agreedPrice, lang)}</span>}>
              <ul className="space-y-2.5">
                {d.contract.milestones.map((m, i) => (
                  <li key={i} className={cn("flex items-center gap-3 text-sm", m.title === d.milestoneTitle && "text-warning")}>
                    <span className="min-w-0 flex-1 truncate">{m.title}</span>
                    <span className="text-xs text-faint">{t(MILESTONE_STATUS[m.status] ?? m.status)}</span>
                    <span className="w-24 text-end font-mono text-xs tabular text-muted-foreground">{formatJod(m.amount, lang)}</span>
                  </li>
                ))}
              </ul>
            </Panel>
          )}
          <Panel title={t("Details")}>
            <dl className="divide-y">
              <KeyValue label={t("Opened by")}>{d.openedByRole === "client" ? t("Client") : t("Contractor")}</KeyValue>
              <KeyValue label={t("Reason")}>{t(DISPUTE_REASON[d.reason] ?? "Other")}</KeyValue>
              <KeyValue label={t("Last update")}>{timeAgo(d.updatedAt, lang)}</KeyValue>
            </dl>
          </Panel>
        </div>
      </div>
    </>
  );
}

export function DisputesPage() {
  const { id } = useParams();
  const [status, setStatus] = useState("open");
  return id ? <DisputeDetail id={id} /> : <DisputeList status={status} setStatus={setStatus} />;
}
