import { useRef, useState, type FormEvent } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Camera, Loader2 } from "lucide-react";
import { toast } from "sonner";
import { z } from "zod";
import { ErrorState, LoadingRows, Ltr, PageHeader, Panel } from "@/components/common";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { api, type AdminUser } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { initials } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { keys } from "@/lib/queries";

const STRONG = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?#&]).{8,}$/;
const detailsSchema = z.object({
  name: z.string().trim().min(2, "Name is too short").max(80),
  phone: z.string().trim().regex(/^\+?\d{7,15}$/, "Phone must be 7 to 15 digits"),
});
const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp"];

function Details({ me }: { me: AdminUser }) {
  const { t } = useI18n();
  const { setAdmin } = useAuth();
  const [name, setName] = useState(me.name ?? "");
  const [phone, setPhone] = useState(me.phone ?? "");
  const [image, setImage] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const file = useRef<HTMLInputElement>(null);

  const save = useMutation({
    mutationFn: (fd: FormData) => api<{ user: AdminUser & { _id: string } }>("/api/admin/account/me", { method: "PUT", body: fd }),
    onSuccess: (r) => {
      setAdmin({ id: r.user._id, name: r.user.name, email: r.user.email, phone: r.user.phone, profileImage: r.user.profileImage });
      setImage(null);
      toast.success(t("Profile saved"));
    },
    onError: (e: Error) => setError(e.message),
  });

  const pick = (f?: File) => {
    if (!f) return;
    if (!IMAGE_TYPES.includes(f.type)) return setError(t("Use a JPG, PNG or WebP image"));
    if (f.size > 3 * 1024 * 1024) return setError(t("The image is larger than 3 MB"));
    setError(null);
    setImage(f);
    setPreview(URL.createObjectURL(f));
  };

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const r = detailsSchema.safeParse({ name, phone });
    if (!r.success) return setError(t(r.error.issues[0].message));
    setError(null);
    const fd = new FormData();
    fd.append("name", r.data.name);
    fd.append("phone", r.data.phone);
    if (image) fd.append("profileImage", image);
    save.mutate(fd);
  };

  return (
    <Panel title={t("Your details")}>
      <form onSubmit={submit} className="space-y-5" noValidate>
        <div className="flex items-center gap-4">
          <Avatar className="size-16">
            {(preview || me.profileImage) && <AvatarImage src={preview ?? me.profileImage ?? undefined} alt="" />}
            <AvatarFallback className="bg-raised text-lg">{initials(me.name)}</AvatarFallback>
          </Avatar>
          <input ref={file} type="file" accept={IMAGE_TYPES.join(",")} className="hidden" onChange={(e) => pick(e.target.files?.[0])} />
          <Button type="button" variant="outline" size="sm" onClick={() => file.current?.click()}>
            <Camera data-icon="inline-start" />
            {t("Change photo")}
          </Button>
        </div>
        <div className="space-y-2">
          <Label htmlFor="p-name">{t("Name")}</Label>
          <Input id="p-name" value={name} maxLength={80} onChange={(e) => setName(e.target.value)} />
        </div>
        <div className="space-y-2">
          <Label htmlFor="p-email">{t("Email")}</Label>
          <Input id="p-email" value={me.email} dir="ltr" disabled />
        </div>
        <div className="space-y-2">
          <Label htmlFor="p-phone">{t("Phone")}</Label>
          <Input id="p-phone" type="tel" dir="ltr" value={phone} onChange={(e) => setPhone(e.target.value)} />
        </div>
        {error && (
          <p role="alert" className="text-sm text-destructive">
            {error}
          </p>
        )}
        <Button type="submit" disabled={save.isPending}>
          {save.isPending && <Loader2 className="animate-spin" data-icon="inline-start" />}
          {t("Save changes")}
        </Button>
      </form>
    </Panel>
  );
}

function Password() {
  const { t } = useI18n();
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const change = useMutation({
    mutationFn: () => api<{ message: string }>("/api/admin/account/change-password", { method: "PUT", body: { currentPassword: current, newPassword: next } }),
    onSuccess: (r) => {
      toast.success(r.message);
      setCurrent("");
      setNext("");
      setConfirm("");
    },
    onError: (e: Error) => setError(e.message),
  });
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (!STRONG.test(next)) return setError(t("Password must be at least 8 characters with upper and lower case letters, a number and a symbol."));
    if (next !== confirm) return setError(t("The new passwords do not match"));
    if (next === current) return setError(t("Pick a password you have not used here"));
    setError(null);
    change.mutate();
  };
  const pw = (id: string, label: string, v: string, set: (s: string) => void, ac: string) => (
    <div className="space-y-2">
      <Label htmlFor={id}>{label}</Label>
      <Input id={id} type="password" dir="ltr" autoComplete={ac} value={v} onChange={(e) => set(e.target.value)} />
    </div>
  );
  return (
    <Panel title={t("Password")} description={t("At least 8 characters with upper and lower case letters, a number and a symbol")}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        {pw("cur", t("Current password"), current, setCurrent, "current-password")}
        {pw("new", t("New password"), next, setNext, "new-password")}
        {pw("again", t("Repeat new password"), confirm, setConfirm, "new-password")}
        {error && (
          <p role="alert" className="text-sm text-destructive">
            {error}
          </p>
        )}
        <Button type="submit" variant="outline" disabled={change.isPending || !current || !next || !confirm}>
          {change.isPending && <Loader2 className="animate-spin" data-icon="inline-start" />}
          {t("Change password")}
        </Button>
      </form>
    </Panel>
  );
}

export function ProfilePage() {
  const { t } = useI18n();
  const q = useQuery({ queryKey: keys.me, queryFn: () => api<{ user: AdminUser }>("/api/admin/account/me").then((r) => r.user) });
  return (
    <>
      <PageHeader title={t("Profile and password")} actions={q.data && <Ltr className="text-sm text-muted-foreground">{q.data.email}</Ltr>} />
      {q.isPending ? (
        <LoadingRows rows={6} />
      ) : q.isError ? (
        <Panel>
          <ErrorState error={q.error} onRetry={() => q.refetch()} />
        </Panel>
      ) : (
        <div className="grid max-w-4xl gap-4 lg:grid-cols-2">
          <Details me={q.data} />
          <Password />
        </div>
      )}
    </>
  );
}
