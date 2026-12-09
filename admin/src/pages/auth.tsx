import { useEffect, useState, type FormEvent, type ReactNode } from "react";
import { Link, Navigate, useNavigate, useParams } from "react-router";
import { CheckCircle2, Eye, EyeOff, Languages, Loader2, XCircle } from "lucide-react";
import logo from "@/assets/logo.png";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { api, ApiError } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useI18n } from "@/lib/i18n";

const STRONG = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?#&]).{8,}$/;

/** A floor plan drawn in hairlines: the one rich moment on the sign-in screen */
function PlanArt() {
  return (
    <svg viewBox="0 0 420 320" className="h-auto w-full max-w-md" aria-hidden>
      <defs>
        <pattern id="grid" width="20" height="20" patternUnits="userSpaceOnUse">
          <path d="M20 0H0V20" fill="none" stroke="currentColor" strokeOpacity=".06" />
        </pattern>
      </defs>
      <rect width="420" height="320" fill="url(#grid)" className="text-foreground" />
      <g fill="none" stroke="#ededed" strokeOpacity=".55" strokeWidth="2.5" strokeLinecap="square">
        <path d="M60 60H360V260H60Z" />
        <path d="M200 60V150M200 190V260M60 160H150M180 160H200M260 60V120M260 150V260M260 200H360" />
      </g>
      <rect x="62" y="62" width="136" height="96" fill="#63c795" fillOpacity=".12" />
      <g fill="#63c795" fontFamily="IBM Plex Mono, monospace" fontSize="11">
        <text x="72" y="84">LIVING 63 m²</text>
      </g>
      <g stroke="#a1a1a6" strokeOpacity=".5" fill="none">
        <path d="M60 285H360M60 280V290M360 280V290" />
        <path d="M385 60V260M380 60H390M380 260H390" />
      </g>
      <g fill="#a1a1a6" fontFamily="IBM Plex Mono, monospace" fontSize="10" textAnchor="middle">
        <text x="210" y="302">20.00</text>
        <text x="400" y="164" transform="rotate(90 400 164)">14.00</text>
      </g>
    </svg>
  );
}

function AuthLayout({ title, subtitle, children }: { title: string; subtitle?: string; children: ReactNode }) {
  const { t, lang, setLang } = useI18n();
  return (
    <div className="grid min-h-dvh lg:grid-cols-[minmax(0,1fr)_minmax(0,1.1fr)]">
      <div className="flex flex-col px-6 py-6 sm:px-10">
        <div className="flex items-center justify-between">
          <img src={logo} alt={t("Damanah")} className="h-6 w-auto" />
          <Button variant="ghost" size="sm" onClick={() => setLang(lang === "ar" ? "en" : "ar")}>
            <Languages data-icon="inline-start" />
            {lang === "ar" ? "English" : "العربية"}
          </Button>
        </div>
        <div className="mx-auto flex w-full max-w-sm flex-1 flex-col justify-center py-12">
          <h1 className="text-2xl font-medium tracking-tight">{title}</h1>
          {subtitle && <p className="mt-2 text-sm text-muted-foreground">{subtitle}</p>}
          <div className="mt-8">{children}</div>
        </div>
        <p className="text-xs text-faint">{t("Damanah admin · for the Damanah team only")}</p>
      </div>
      <div className="relative hidden items-center justify-center overflow-hidden border-s bg-deepest p-12 lg:flex">
        <div className="w-full max-w-md">
          <PlanArt />
          <p className="mt-10 text-lg font-medium leading-snug">{t("Approvals, disputes and prices for every building project on Damanah")}</p>
          <p className="mt-2 text-sm text-muted-foreground">{t("Review contractor licences, settle disputes between clients and contractors, and keep material prices current.")}</p>
        </div>
      </div>
    </div>
  );
}

function Field({ id, label, hint, error, children }: { id: string; label: string; hint?: ReactNode; error?: string | null; children: ReactNode }) {
  return (
    <div className="space-y-2">
      <div className="flex items-baseline justify-between gap-2">
        <Label htmlFor={id}>{label}</Label>
        {hint}
      </div>
      {children}
      {error && (
        <p id={`${id}-error`} className="text-xs text-destructive">
          {error}
        </p>
      )}
    </div>
  );
}

function PasswordInput({ id, value, onChange, autoComplete, invalid }: { id: string; value: string; onChange: (v: string) => void; autoComplete: string; invalid?: boolean }) {
  const [show, setShow] = useState(false);
  const { t } = useI18n();
  return (
    <div className="relative">
      <Input id={id} type={show ? "text" : "password"} dir="ltr" value={value} onChange={(e) => onChange(e.target.value)} autoComplete={autoComplete} required aria-invalid={invalid || undefined} className="h-10 pr-10" />
      <button type="button" onClick={() => setShow((s) => !s)} className="absolute inset-y-0 right-0 grid w-10 place-items-center text-muted-foreground hover:text-foreground" aria-label={show ? t("Hide password") : t("Show password")}>
        {show ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
      </button>
    </div>
  );
}

function FormError({ message }: { message: string | null }) {
  if (!message) return null;
  return (
    <p role="alert" className="rounded-lg border border-destructive/30 bg-destructive/10 px-3 py-2.5 text-sm text-destructive">
      {message}
    </p>
  );
}

function errorText(e: unknown, t: (s: string) => string) {
  if (e instanceof ApiError) return e.status === 0 ? t("Could not reach the server. Check your connection.") : e.message;
  return t("Something went wrong");
}

export function LoginPage() {
  const { session, login } = useAuth();
  const { t } = useI18n();
  const nav = useNavigate();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (session) return <Navigate to="/" replace />;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await login(email.trim(), password);
      nav("/", { replace: true });
    } catch (err) {
      setError(errorText(err, t));
    } finally {
      setBusy(false);
    }
  };

  return (
    <AuthLayout title={t("Sign in")} subtitle={t("Use your Damanah admin account")}>
      <form onSubmit={submit} className="space-y-5" noValidate>
        <FormError message={error} />
        <Field id="email" label={t("Email")}>
          <Input id="email" type="email" dir="ltr" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} required className="h-10" />
        </Field>
        <Field
          id="password"
          label={t("Password")}
          hint={
            <Link to="/admin/forgot-password" className="text-xs text-muted-foreground hover:text-foreground">
              {t("Forgot password?")}
            </Link>
          }
        >
          <PasswordInput id="password" value={password} onChange={setPassword} autoComplete="current-password" />
        </Field>
        <Button type="submit" className="h-10 w-full" disabled={busy || !email || !password}>
          {busy && <Loader2 className="animate-spin" data-icon="inline-start" />}
          {t("Sign in")}
        </Button>
        <p className="text-center text-sm text-muted-foreground">
          {t("New team member?")}{" "}
          <Link to="/admin/register" className="text-foreground underline-offset-4 hover:underline">
            {t("Create an admin account")}
          </Link>
        </p>
      </form>
    </AuthLayout>
  );
}

export function RegisterPage() {
  const { t } = useI18n();
  const [form, setForm] = useState({ name: "", email: "", phone: "", password: "", secret: "" });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);
  const set = (k: keyof typeof form) => (v: string) => setForm((f) => ({ ...f, [k]: v }));
  const weak = form.password.length > 0 && !STRONG.test(form.password);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (!STRONG.test(form.password)) return setError(t("Password must be at least 8 characters with upper and lower case letters, a number and a symbol."));
    setBusy(true);
    setError(null);
    try {
      const fd = new FormData();
      fd.append("name", form.name.trim());
      fd.append("email", form.email.trim());
      fd.append("phone", form.phone.trim());
      fd.append("password", form.password);
      await api("/api/auth/admin/register", { method: "POST", body: fd, auth: false, headers: { "x-admin-secret": form.secret } });
      setDone(true);
    } catch (err) {
      setError(errorText(err, t));
    } finally {
      setBusy(false);
    }
  };

  if (done)
    return (
      <AuthLayout title={t("Check your email")} subtitle={t("We sent a verification link to {email}. Open it to activate the account, then sign in.", { email: form.email })}>
        <Button asChild variant="outline" className="h-10 w-full">
          <Link to="/admin/login">{t("Back to sign in")}</Link>
        </Button>
      </AuthLayout>
    );

  return (
    <AuthLayout title={t("Create an admin account")} subtitle={t("You need the team's admin secret to do this.")}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        <FormError message={error} />
        <Field id="name" label={t("Full name")}>
          <Input id="name" autoComplete="name" value={form.name} onChange={(e) => set("name")(e.target.value)} required className="h-10" />
        </Field>
        <Field id="r-email" label={t("Email")}>
          <Input id="r-email" type="email" dir="ltr" autoComplete="email" value={form.email} onChange={(e) => set("email")(e.target.value)} required className="h-10" />
        </Field>
        <Field id="phone" label={t("Phone")}>
          <Input id="phone" type="tel" dir="ltr" autoComplete="tel" value={form.phone} onChange={(e) => set("phone")(e.target.value)} required className="h-10" />
        </Field>
        <Field id="r-password" label={t("Password")} error={weak ? t("Password must be at least 8 characters with upper and lower case letters, a number and a symbol.") : null}>
          <PasswordInput id="r-password" value={form.password} onChange={set("password")} autoComplete="new-password" invalid={weak} />
        </Field>
        <Field id="secret" label={t("Admin secret")}>
          <PasswordInput id="secret" value={form.secret} onChange={set("secret")} autoComplete="off" />
        </Field>
        <Button type="submit" className="h-10 w-full" disabled={busy || !form.name || !form.email || !form.password || !form.secret}>
          {busy && <Loader2 className="animate-spin" data-icon="inline-start" />}
          {t("Create account")}
        </Button>
        <p className="text-center text-sm text-muted-foreground">
          <Link to="/admin/login" className="hover:text-foreground">
            {t("Back to sign in")}
          </Link>
        </p>
      </form>
    </AuthLayout>
  );
}

export function VerifyEmailPage() {
  const { token = "" } = useParams();
  const { t } = useI18n();
  const [state, setState] = useState<"busy" | "ok" | "fail">("busy");
  const [message, setMessage] = useState("");

  useEffect(() => {
    let live = true;
    api<{ message: string }>(`/api/auth/admin/verify-email/${encodeURIComponent(token)}`, { auth: false })
      .then((r) => live && (setState("ok"), setMessage(r.message)))
      .catch((e) => live && (setState("fail"), setMessage(errorText(e, t))));
    return () => {
      live = false;
    };
  }, [token, t]);

  return (
    <AuthLayout title={state === "busy" ? t("Verifying your email") : state === "ok" ? t("Email verified") : t("Verification failed")}>
      <div className="flex items-start gap-3 rounded-xl border bg-card p-4 text-sm">
        {state === "busy" ? <Loader2 className="mt-0.5 size-4 animate-spin text-muted-foreground" /> : state === "ok" ? <CheckCircle2 className="mt-0.5 size-4 text-positive" /> : <XCircle className="mt-0.5 size-4 text-destructive" />}
        <p className="text-muted-foreground">{state === "busy" ? t("One moment") : message}</p>
      </div>
      {state !== "busy" && (
        <Button asChild className="mt-5 h-10 w-full">
          <Link to="/admin/login">{t("Go to sign in")}</Link>
        </Button>
      )}
    </AuthLayout>
  );
}

export function ForgotPasswordPage() {
  const { t } = useI18n();
  const nav = useNavigate();
  const [step, setStep] = useState<"email" | "code">("email");
  const [email, setEmail] = useState("");
  const [otp, setOtp] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);

  const send = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const r = await api<{ message: string }>("/api/admin/account/forgot-password", { method: "POST", body: { role: "admin", email: email.trim() }, auth: false });
      setInfo(r.message);
      setStep("code");
    } catch (err) {
      setError(errorText(err, t));
    } finally {
      setBusy(false);
    }
  };

  const reset = async (e: FormEvent) => {
    e.preventDefault();
    if (!STRONG.test(password)) return setError(t("Password must be at least 8 characters with upper and lower case letters, a number and a symbol."));
    setBusy(true);
    setError(null);
    try {
      await api("/api/admin/account/reset-password", { method: "POST", body: { role: "admin", email: email.trim(), otp: otp.trim(), newPassword: password }, auth: false });
      nav("/admin/login", { replace: true });
    } catch (err) {
      setError(errorText(err, t));
    } finally {
      setBusy(false);
    }
  };

  return (
    <AuthLayout title={t("Reset your password")} subtitle={step === "email" ? t("We will email you a 6-digit code.") : (info ?? undefined)}>
      {step === "email" ? (
        <form onSubmit={send} className="space-y-5" noValidate>
          <FormError message={error} />
          <Field id="f-email" label={t("Email")}>
            <Input id="f-email" type="email" dir="ltr" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} required className="h-10" />
          </Field>
          <Button type="submit" className="h-10 w-full" disabled={busy || !email}>
            {busy && <Loader2 className="animate-spin" data-icon="inline-start" />}
            {t("Send code")}
          </Button>
        </form>
      ) : (
        <form onSubmit={reset} className="space-y-5" noValidate>
          <FormError message={error} />
          <Field id="otp" label={t("6-digit code")}>
            <Input id="otp" inputMode="numeric" dir="ltr" autoComplete="one-time-code" maxLength={6} value={otp} onChange={(e) => setOtp(e.target.value.replace(/\D/g, ""))} required className="h-10 font-mono tracking-[0.3em]" />
          </Field>
          <Field id="n-password" label={t("New password")}>
            <PasswordInput id="n-password" value={password} onChange={setPassword} autoComplete="new-password" />
          </Field>
          <Button type="submit" className="h-10 w-full" disabled={busy || otp.length !== 6 || !password}>
            {busy && <Loader2 className="animate-spin" data-icon="inline-start" />}
            {t("Set new password")}
          </Button>
        </form>
      )}
      <p className="mt-5 text-center text-sm text-muted-foreground">
        <Link to="/admin/login" className="hover:text-foreground">
          {t("Back to sign in")}
        </Link>
      </p>
    </AuthLayout>
  );
}
