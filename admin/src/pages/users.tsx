import { useMemo, useState, type FormEvent } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { Ban, CheckCircle2, Loader2, MoreHorizontal, Pencil, Search, Trash2, UserCheck } from "lucide-react";
import { toast } from "sonner";
import { z } from "zod";
import { EmptyState, ErrorState, KeyValue, LoadingRows, Ltr, PageHeader, Panel, StatusPill } from "@/components/common";
import { Confirm } from "@/components/ConfirmButton";
import { DocumentPreview } from "@/components/DocumentPreview";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from "@/components/ui/sheet";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { formatDate, initials } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys, useUsers } from "@/lib/queries";
import { statusTone, statusWord } from "@/lib/status";
import type { User } from "@/lib/types";

const ROLE_LABEL = { client: "Client", contractor: "Contractor", admin: "Admin" } as const;

const editSchema = z.object({
  name: z.string().trim().min(2, "Name is too short").max(80),
  email: z.string().trim().email("Enter a valid email"),
  phone: z.string().trim().regex(/^\+?\d{7,15}$/, "Phone must be 7 to 15 digits"),
});

function useUserActions() {
  const qc = useQueryClient();
  const { t } = useI18n();
  const done = (msg: string) => {
    toast.success(msg);
    qc.invalidateQueries({ queryKey: keys.users });
    qc.invalidateQueries({ queryKey: keys.dashboard });
  };
  const fail = (e: Error) => toast.error(e.message);
  return {
    toggle: useMutation({
      mutationFn: (u: User) => api(`/api/admin/users/${u.role}/${u._id}/toggle-active`, { method: "PATCH" }),
      onSuccess: (_d, u) => done(u.isActive ? t("{name} was disabled", { name: u.name }) : t("{name} was enabled", { name: u.name })),
      onError: fail,
    }),
    activate: useMutation({
      mutationFn: (u: User) => api(`/api/admin/users/${u.role}/${u._id}/activate`, { method: "PATCH" }),
      onSuccess: (_d, u) => done(t("{name} was activated", { name: u.name })),
      onError: fail,
    }),
    remove: useMutation({
      mutationFn: (u: User) => api(`/api/admin/users/${u.role}/${u._id}`, { method: "DELETE" }),
      onSuccess: (_d, u) => done(t("{name} was deleted", { name: u.name })),
      onError: fail,
    }),
    edit: useMutation({
      mutationFn: ({ u, body }: { u: User; body: z.infer<typeof editSchema> }) => api(`/api/admin/users/${u.role}/${u._id}`, { method: "PATCH", body }),
      onSuccess: (_d, { u }) => done(t("{name} was updated", { name: u.name })),
      onError: fail,
    }),
  };
}

function EditDialog({ user, onClose }: { user: User | null; onClose: () => void }) {
  const { t } = useI18n();
  const { edit } = useUserActions();
  const [form, setForm] = useState({ name: "", email: "", phone: "" });
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [lastId, setLastId] = useState<string | null>(null);
  if (user && user._id !== lastId) {
    setLastId(user._id);
    setForm({ name: user.name ?? "", email: user.email ?? "", phone: user.phone ?? "" });
    setErrors({});
  }

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const r = editSchema.safeParse(form);
    if (!r.success) {
      setErrors(Object.fromEntries(r.error.issues.map((i) => [String(i.path[0]), t(i.message)])));
      return;
    }
    if (user) edit.mutate({ u: user, body: r.data }, { onSuccess: onClose });
  };

  const field = (k: keyof typeof form, label: string, type = "text") => (
    <div className="space-y-2">
      <Label htmlFor={`edit-${k}`}>{label}</Label>
      <Input id={`edit-${k}`} type={type} dir={k === "name" ? undefined : "ltr"} value={form[k]} onChange={(e) => setForm((f) => ({ ...f, [k]: e.target.value }))} aria-invalid={!!errors[k] || undefined} />
      {errors[k] && <p className="text-xs text-destructive">{errors[k]}</p>}
    </div>
  );

  return (
    <Dialog open={!!user} onOpenChange={(o) => !o && onClose()}>
      <DialogContent>
        <form onSubmit={submit} noValidate>
          <DialogHeader>
            <DialogTitle>{t("Edit user")}</DialogTitle>
            <DialogDescription>{t("Only name, email and phone can be changed here.")}</DialogDescription>
          </DialogHeader>
          <div className="my-5 space-y-4">
            {field("name", t("Name"))}
            {field("email", t("Email"), "email")}
            {field("phone", t("Phone"), "tel")}
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>
              {t("Cancel")}
            </Button>
            <Button type="submit" disabled={edit.isPending}>
              {edit.isPending && <Loader2 className="animate-spin" data-icon="inline-start" />}
              {t("Save changes")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}

function UserSheet({ user, onClose }: { user: User | null; onClose: () => void }) {
  const { t, lang, dir } = useI18n();
  return (
    <Sheet open={!!user} onOpenChange={(o) => !o && onClose()}>
      <SheetContent side={dir === "rtl" ? "left" : "right"} className="w-full overflow-y-auto sm:max-w-md">
        {user && (
          <>
            <SheetHeader className="border-b">
              <div className="flex items-center gap-3">
                <Avatar className="size-10">
                  {user.profileImageUrl && <AvatarImage src={user.profileImageUrl} alt="" />}
                  <AvatarFallback className="bg-raised">{initials(user.name)}</AvatarFallback>
                </Avatar>
                <div className="min-w-0">
                  <SheetTitle className="truncate">{user.name}</SheetTitle>
                  <SheetDescription>{t(ROLE_LABEL[user.role])}</SheetDescription>
                </div>
              </div>
            </SheetHeader>
            <div className="space-y-6 p-4">
              <dl className="divide-y">
                <KeyValue label={t("Email")}>
                  <Ltr>{user.email}</Ltr>
                </KeyValue>
                <KeyValue label={t("Phone")}>
                  <Ltr>{user.phone || "—"}</Ltr>
                </KeyValue>
                <KeyValue label={t("Account")}>
                  <StatusPill tone={user.isActive ? "positive" : "negative"}>{user.isActive ? t("Active") : t("Disabled")}</StatusPill>
                </KeyValue>
                <KeyValue label={t("Email verified")}>{user.emailVerified ? t("Yes") : t("No")}</KeyValue>
                {user.role !== "admin" && (
                  <KeyValue label={t("Identity")}>
                    <StatusPill tone={statusTone(user.identityStatus)}>{t(statusWord(user.identityStatus))}</StatusPill>
                  </KeyValue>
                )}
                {user.role === "contractor" && (
                  <KeyValue label={t("Licence")}>
                    <StatusPill tone={statusTone(user.contractorStatus)}>{t(statusWord(user.contractorStatus))}</StatusPill>
                  </KeyValue>
                )}
                {user.nationalId && (
                  <KeyValue label={t("National ID number")}>
                    <Ltr className="font-mono">{user.nationalId}</Ltr>
                  </KeyValue>
                )}
                <KeyValue label={t("Signed up")}>{formatDate(user.createdAt, lang)}</KeyValue>
              </dl>
              {user.role !== "admin" && <DocumentPreview url={user.identityDocumentUrl} label={t("ID document")} />}
              {user.role === "contractor" && <DocumentPreview url={user.contractorDocumentUrl} label={t("Contractor licence")} />}
            </div>
          </>
        )}
      </SheetContent>
    </Sheet>
  );
}

function RowMenu({ u, onEdit }: { u: User; onEdit: () => void }) {
  const { t } = useI18n();
  const { session } = useAuth();
  const a = useUserActions();
  const self = u.role === "admin" && (u._id === session?.admin?.id || u._id === session?.admin?._id);
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button variant="ghost" size="icon" aria-label={t("Actions for {name}", { name: u.name })} onClick={(e) => e.stopPropagation()}>
          <MoreHorizontal />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" onClick={(e) => e.stopPropagation()}>
        {u.role !== "admin" && (
          <DropdownMenuItem onSelect={onEdit}>
            <Pencil />
            {t("Edit")}
          </DropdownMenuItem>
        )}
        {!u.emailVerified && (
          <DropdownMenuItem onSelect={() => a.activate.mutate(u)}>
            <UserCheck />
            {t("Activate without email")}
          </DropdownMenuItem>
        )}
        {!self && (
          <DropdownMenuItem onSelect={() => a.toggle.mutate(u)}>
            {u.isActive ? <Ban /> : <CheckCircle2 />}
            {u.isActive ? t("Disable account") : t("Enable account")}
          </DropdownMenuItem>
        )}
        {u.role !== "admin" && (
          <>
            <DropdownMenuSeparator />
            <Confirm title={t("Delete {name}?", { name: u.name })} description={t("The account is removed for good. Their projects and contracts stay.")} confirmLabel={t("Delete")} destructive onConfirm={() => a.remove.mutateAsync(u)}>
              <DropdownMenuItem variant="destructive" onSelect={(e) => e.preventDefault()}>
                <Trash2 />
                {t("Delete")}
              </DropdownMenuItem>
            </Confirm>
          </>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

export function UsersPage() {
  const { t, lang } = useI18n();
  const q = useUsers();
  const [search, setSearch] = useState("");
  const [role, setRole] = useState("all");
  const [state, setState] = useState("all");
  const [viewing, setViewing] = useState<User | null>(null);
  const [editing, setEditing] = useState<User | null>(null);

  const rows = useMemo(() => {
    const s = search.trim().toLowerCase();
    return (q.data ?? [])
      .filter((u) => role === "all" || u.role === role)
      .filter((u) => state === "all" || (state === "active" ? u.isActive : state === "disabled" ? !u.isActive : !u.emailVerified))
      .filter((u) => !s || [u.name, u.email, u.phone].some((v) => v?.toLowerCase().includes(s)))
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)));
  }, [q.data, search, role, state]);

  const counts = useMemo(() => {
    const all = q.data ?? [];
    return { all: all.length, client: all.filter((u) => u.role === "client").length, contractor: all.filter((u) => u.role === "contractor").length, admin: all.filter((u) => u.role === "admin").length };
  }, [q.data]);

  return (
    <>
      <PageHeader title={t("Users")} description={t("{n} accounts: {c} clients, {k} contractors, {a} admins", { n: counts.all, c: counts.client, k: counts.contractor, a: counts.admin })} />
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <div className="relative min-w-60 flex-1 sm:max-w-sm">
          <Search className="pointer-events-none absolute inset-y-0 start-3 my-auto size-4 text-faint" />
          <Input value={search} onChange={(e) => setSearch(e.target.value)} placeholder={t("Name, email or phone")} aria-label={t("Search users")} className="h-9 ps-9" />
        </div>
        <Select value={role} onValueChange={setRole}>
          <SelectTrigger className="h-9 w-40" aria-label={t("Role")}>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">{t("All roles")}</SelectItem>
            <SelectItem value="client">{t("Clients")}</SelectItem>
            <SelectItem value="contractor">{t("Contractors")}</SelectItem>
            <SelectItem value="admin">{t("Admins")}</SelectItem>
          </SelectContent>
        </Select>
        <Select value={state} onValueChange={setState}>
          <SelectTrigger className="h-9 w-44" aria-label={t("Account state")}>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">{t("Any state")}</SelectItem>
            <SelectItem value="active">{t("Active")}</SelectItem>
            <SelectItem value="disabled">{t("Disabled")}</SelectItem>
            <SelectItem value="unverified">{t("Email not verified")}</SelectItem>
          </SelectContent>
        </Select>
      </div>

      <Panel bodyClassName="p-0">
        {q.isPending ? (
          <LoadingRows rows={8} className="p-4" />
        ) : q.isError ? (
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        ) : rows.length === 0 ? (
          <EmptyState title={t("No users match")} description={t("Try another name or clear the filters.")} />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[760px] text-sm">
              <thead>
                <tr className="border-b text-xs text-muted-foreground">
                  <th className="px-5 py-3 text-start font-normal">{t("Name")}</th>
                  <th className="px-3 py-3 text-start font-normal">{t("Role")}</th>
                  <th className="px-3 py-3 text-start font-normal">{t("Verification")}</th>
                  <th className="px-3 py-3 text-start font-normal">{t("Account")}</th>
                  <th className="px-3 py-3 text-start font-normal">{t("Signed up")}</th>
                  <th className="w-12 px-3 py-3" />
                </tr>
              </thead>
              <tbody>
                {rows.map((u) => {
                  const v = u.role === "contractor" ? u.contractorStatus : u.role === "client" ? u.identityStatus : null;
                  return (
                    <tr key={`${u.role}-${u._id}`} onClick={() => setViewing(u)} className="cursor-pointer border-b transition-colors last:border-0 hover:bg-accent/50">
                      <td className="px-5 py-2.5">
                        <div className="flex items-center gap-3">
                          <Avatar className="size-8">
                            {u.profileImageUrl && <AvatarImage src={u.profileImageUrl} alt="" />}
                            <AvatarFallback className="bg-raised text-xs">{initials(u.name)}</AvatarFallback>
                          </Avatar>
                          <div className="min-w-0">
                            <p className="truncate">{u.name}</p>
                            <p className="truncate text-xs text-faint" dir="ltr">
                              {u.email}
                            </p>
                          </div>
                        </div>
                      </td>
                      <td className="px-3 py-2.5 text-muted-foreground">{t(ROLE_LABEL[u.role])}</td>
                      <td className="px-3 py-2.5">{v !== null ? <StatusPill tone={statusTone(v)}>{t(statusWord(v))}</StatusPill> : <span className="text-faint">—</span>}</td>
                      <td className="px-3 py-2.5">
                        {!u.emailVerified ? <StatusPill tone="warning">{t("Email not verified")}</StatusPill> : <StatusPill tone={u.isActive ? "positive" : "negative"}>{u.isActive ? t("Active") : t("Disabled")}</StatusPill>}
                      </td>
                      <td className="px-3 py-2.5 text-muted-foreground">{formatDate(u.createdAt, lang)}</td>
                      <td className="px-3 py-2.5">
                        <RowMenu u={u} onEdit={() => setEditing(u)} />
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Panel>

      <UserSheet user={viewing} onClose={() => setViewing(null)} />
      <EditDialog user={editing} onClose={() => setEditing(null)} />
    </>
  );
}
