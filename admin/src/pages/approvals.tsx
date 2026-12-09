import { useEffect, useState } from "react";
import { useSearchParams } from "react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, Loader2, ShieldCheck, X } from "lucide-react";
import { toast } from "sonner";
import { EmptyState, ErrorState, KeyValue, LoadingRows, Ltr, PageHeader, Panel, StatusPill } from "@/components/common";
import { Confirm } from "@/components/ConfirmButton";
import { DocumentPreview } from "@/components/DocumentPreview";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { api } from "@/lib/api";
import { formatDate, initials, timeAgo } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys, usePendingContractors, usePendingIdentities } from "@/lib/queries";
import { statusTone, statusWord } from "@/lib/status";
import type { IdentityDetails, User } from "@/lib/types";
import { cn } from "@/lib/utils";

type Tab = "identities" | "licences";

function PersonRow({ u, active, onClick }: { u: User; active: boolean; onClick: () => void }) {
  const { t, lang } = useI18n();
  return (
    <button
      onClick={onClick}
      aria-current={active || undefined}
      className={cn("flex w-full items-center gap-3 rounded-lg px-3 py-2.5 text-start transition-colors", active ? "bg-accent shadow-[inset_0_0_0_1px_var(--color-border)]" : "hover:bg-accent/60")}
    >
      <Avatar className="size-8">
        {u.profileImageUrl && <AvatarImage src={u.profileImageUrl} alt="" />}
        <AvatarFallback className="bg-raised text-xs">{initials(u.name)}</AvatarFallback>
      </Avatar>
      <div className="min-w-0 flex-1">
        <p className="truncate text-sm">{u.name}</p>
        <p className="truncate text-xs text-faint">{u.role === "contractor" ? t("Contractor") : t("Client")}</p>
      </div>
      <time className="shrink-0 text-xs text-faint">{timeAgo(u.createdAt, lang)}</time>
    </button>
  );
}

function IdentityReview({ user, onDone }: { user: User; onDone: () => void }) {
  const { t, lang } = useI18n();
  const qc = useQueryClient();
  const details = useQuery({
    queryKey: ["identity", user.role, user._id],
    queryFn: () => api<IdentityDetails>(`/api/admin/users/${user.role}/${user._id}/identity`),
  });
  const [nationalId, setNationalId] = useState("");
  useEffect(() => setNationalId(details.data?.nationalId ?? details.data?.identityData?.extractedNationalId ?? ""), [details.data]);

  const decide = useMutation({
    mutationFn: (status: "verified" | "rejected") =>
      api(`/api/admin/users/${user.role}/${user._id}/identity-status`, { method: "PATCH", body: { status, ...(status === "verified" && nationalId.trim() ? { nationalId: nationalId.trim() } : {}) } }),
    onSuccess: (_d, status) => {
      toast.success(status === "verified" ? t("Identity approved for {name}", { name: user.name }) : t("Identity rejected for {name}", { name: user.name }));
      qc.invalidateQueries({ queryKey: keys.identities });
      qc.invalidateQueries({ queryKey: keys.users });
      onDone();
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const d = details.data;
  const idName = d?.fullNameFromId || d?.extractedName;
  const mismatch = !!idName && !!d?.accountName && idName.trim().toLowerCase() !== d.accountName.trim().toLowerCase();
  const nidValid = !nationalId || /^\d{10}$/.test(nationalId.trim());

  return (
    <div className="grid gap-6 lg:grid-cols-[minmax(0,1.2fr)_minmax(0,1fr)]">
      <DocumentPreview url={d?.identityDocumentUrl ?? user.identityDocumentUrl} label={t("ID document")} />
      <div className="min-w-0">
        {details.isPending ? (
          <LoadingRows rows={4} />
        ) : details.isError ? (
          <ErrorState error={details.error} onRetry={() => details.refetch()} />
        ) : (
          <>
            <dl className="divide-y">
              <KeyValue label={t("Account name")}>{d?.accountName}</KeyValue>
              <KeyValue label={t("Name on ID")}>
                <span className={cn(mismatch && "text-warning")}>{idName ?? "—"}</span>
              </KeyValue>
              <KeyValue label={t("Email")}>
                <Ltr>{d?.email}</Ltr>
              </KeyValue>
              <KeyValue label={t("Phone")}>
                <Ltr>{d?.phone ?? "—"}</Ltr>
              </KeyValue>
              <KeyValue label={t("Signed up")}>{formatDate(d?.createdAt, lang)}</KeyValue>
            </dl>
            {mismatch && <p className="mt-3 rounded-lg bg-warning/10 px-3 py-2 text-xs text-warning">{t("The name on the ID does not match the account name. Check before approving.")}</p>}
            <div className="mt-5 space-y-2">
              <Label htmlFor="nid">{t("National ID number")}</Label>
              <Input id="nid" dir="ltr" inputMode="numeric" maxLength={10} value={nationalId} onChange={(e) => setNationalId(e.target.value.replace(/\D/g, ""))} aria-invalid={!nidValid || undefined} className="font-mono" />
              <p className={cn("text-xs", nidValid ? "text-faint" : "text-destructive")}>{nidValid ? t("Optional. 10 digits, as printed on the card.") : t("A national ID has 10 digits.")}</p>
            </div>
          </>
        )}
        <div className="mt-6 flex flex-wrap gap-2">
          <Button onClick={() => decide.mutate("verified")} disabled={decide.isPending || !nidValid || details.isPending}>
            {decide.isPending && decide.variables === "verified" ? <Loader2 className="animate-spin" data-icon="inline-start" /> : <Check data-icon="inline-start" />}
            {t("Approve identity")}
          </Button>
          <Confirm title={t("Reject this ID?")} description={t("{name} will be asked to upload a new document.", { name: user.name })} confirmLabel={t("Reject")} destructive onConfirm={() => decide.mutateAsync("rejected")}>
            <Button variant="outline" disabled={decide.isPending}>
              <X data-icon="inline-start" />
              {t("Reject")}
            </Button>
          </Confirm>
        </div>
      </div>
    </div>
  );
}

function LicenceReview({ user, onDone }: { user: User; onDone: () => void }) {
  const { t, lang } = useI18n();
  const qc = useQueryClient();
  const decide = useMutation({
    mutationFn: (status: "verified" | "rejected") => api(`/api/admin/contractors/${user._id}/status`, { method: "PATCH", body: { status } }),
    onSuccess: (_d, status) => {
      toast.success(status === "verified" ? t("Licence approved for {name}", { name: user.name }) : t("Licence rejected for {name}", { name: user.name }));
      qc.invalidateQueries({ queryKey: keys.contractorsPending });
      qc.invalidateQueries({ queryKey: keys.users });
      qc.invalidateQueries({ queryKey: keys.dashboard });
      onDone();
    },
    onError: (e: Error) => toast.error(e.message),
  });
  return (
    <div className="grid gap-6 lg:grid-cols-[minmax(0,1.2fr)_minmax(0,1fr)]">
      <DocumentPreview url={user.contractorDocumentUrl} label={t("Contractor licence")} />
      <div className="min-w-0">
        <dl className="divide-y">
          <KeyValue label={t("Name")}>{user.name}</KeyValue>
          <KeyValue label={t("Email")}>
            <Ltr>{user.email}</Ltr>
          </KeyValue>
          <KeyValue label={t("Phone")}>
            <Ltr>{user.phone ?? "—"}</Ltr>
          </KeyValue>
          <KeyValue label={t("Identity")}>
            <StatusPill tone={statusTone(user.identityStatus)}>{t(statusWord(user.identityStatus))}</StatusPill>
          </KeyValue>
          <KeyValue label={t("Signed up")}>{formatDate(user.createdAt, lang)}</KeyValue>
        </dl>
        <div className="mt-6 flex flex-wrap gap-2">
          <Button onClick={() => decide.mutate("verified")} disabled={decide.isPending}>
            {decide.isPending && decide.variables === "verified" ? <Loader2 className="animate-spin" data-icon="inline-start" /> : <Check data-icon="inline-start" />}
            {t("Approve licence")}
          </Button>
          <Confirm title={t("Reject this licence?")} description={t("{name} will not be able to send offers until a valid licence is approved.", { name: user.name })} confirmLabel={t("Reject")} destructive onConfirm={() => decide.mutateAsync("rejected")}>
            <Button variant="outline" disabled={decide.isPending}>
              <X data-icon="inline-start" />
              {t("Reject")}
            </Button>
          </Confirm>
        </div>
      </div>
    </div>
  );
}

export function ApprovalsPage() {
  const { t } = useI18n();
  const [params, setParams] = useSearchParams();
  const tab: Tab = params.get("tab") === "identities" ? "identities" : "licences";
  const ids = usePendingIdentities();
  const lic = usePendingContractors();
  const q = tab === "identities" ? ids : lic;
  const list = q.data ?? [];
  const [selected, setSelected] = useState<string | null>(null);
  const current = list.find((u) => u._id === selected) ?? list[0];

  return (
    <>
      <PageHeader title={t("Approvals")} description={t("Check documents before people can work on Damanah")} />
      <Tabs
        value={tab}
        onValueChange={(v) => {
          setParams({ tab: v });
          setSelected(null);
        }}
        className="mb-4"
      >
        <TabsList>
          <TabsTrigger value="licences">
            {t("Contractor licences")}
            <span className="ms-1.5 font-mono text-xs text-faint">{lic.data?.length ?? "·"}</span>
          </TabsTrigger>
          <TabsTrigger value="identities">
            {t("ID documents")}
            <span className="ms-1.5 font-mono text-xs text-faint">{ids.data?.length ?? "·"}</span>
          </TabsTrigger>
        </TabsList>
      </Tabs>

      {q.isPending ? (
        <LoadingRows rows={4} />
      ) : q.isError ? (
        <Panel>
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        </Panel>
      ) : list.length === 0 ? (
        <Panel>
          <EmptyState icon={<ShieldCheck className="size-4.5 text-positive" />} title={t("Nothing to review")} description={tab === "licences" ? t("Every contractor licence has been reviewed.") : t("Every ID document has been reviewed.")} />
        </Panel>
      ) : (
        <div className="grid gap-4 lg:grid-cols-[280px_minmax(0,1fr)]">
          <Panel bodyClassName="p-2" title={t("Waiting")} actions={<span className="font-mono text-xs text-faint">{list.length}</span>}>
            <div className="flex flex-col gap-0.5">
              {list.map((u) => (
                <PersonRow key={u._id} u={u} active={u._id === current?._id} onClick={() => setSelected(u._id)} />
              ))}
            </div>
          </Panel>
          {current && (
            <Panel title={current.name} description={current.role === "contractor" ? t("Contractor") : t("Client")}>
              {tab === "identities" ? <IdentityReview key={current._id} user={current} onDone={() => setSelected(null)} /> : <LicenceReview key={current._id} user={current} onDone={() => setSelected(null)} />}
            </Panel>
          )}
        </div>
      )}
    </>
  );
}
