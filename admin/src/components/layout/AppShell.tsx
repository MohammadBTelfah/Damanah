import { useState, type ReactNode } from "react";
import { NavLink, Outlet, useLocation } from "react-router";
import { Gavel, Languages, LayoutGrid, LogOut, Menu, Package, ShieldCheck, TrendingUp, UserRound, Users } from "lucide-react";
import logo from "@/assets/logo.png";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Sheet, SheetContent, SheetTitle } from "@/components/ui/sheet";
import { useAuth } from "@/lib/auth";
import { initials } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { useDashboard, useHealth, usePendingContractors, usePendingIdentities } from "@/lib/queries";
import { cn } from "@/lib/utils";

type Item = { to: string; label: string; icon: ReactNode; count?: number };

function useNav(): { group: string; items: Item[] }[] {
  const { t } = useI18n();
  const ids = usePendingIdentities();
  const lic = usePendingContractors();
  const dash = useDashboard();
  const approvals = (ids.data?.length ?? 0) + (lic.data?.length ?? 0);
  return [
    {
      group: t("Operations"),
      items: [
        { to: "/", label: t("Overview"), icon: <LayoutGrid /> },
        { to: "/approvals", label: t("Approvals"), icon: <ShieldCheck />, count: approvals },
        { to: "/disputes", label: t("Disputes"), icon: <Gavel />, count: dash.data?.counts.openDisputes ?? 0 },
        { to: "/users", label: t("Users"), icon: <Users /> },
      ],
    },
    {
      group: t("Pricing"),
      items: [
        { to: "/materials", label: t("Materials"), icon: <Package /> },
        { to: "/pricing", label: t("Labour and history"), icon: <TrendingUp /> },
      ],
    },
  ];
}

function NavList({ onNavigate }: { onNavigate?: () => void }) {
  const nav = useNav();
  return (
    <nav className="flex flex-col gap-6 px-3">
      {nav.map((g) => (
        <div key={g.group}>
          <p className="px-2.5 pb-2 text-xs text-faint">{g.group}</p>
          <ul className="flex flex-col gap-0.5">
            {g.items.map((it) => (
              <li key={it.to}>
                <NavLink
                  to={it.to}
                  end={it.to === "/"}
                  onClick={onNavigate}
                  className={({ isActive }) =>
                    cn(
                      "group flex h-9 items-center gap-2.5 rounded-lg px-2.5 text-sm transition-colors duration-150 [&_svg]:size-4 [&_svg]:shrink-0",
                      isActive ? "bg-sidebar-accent text-foreground shadow-[inset_0_0_0_1px_var(--color-border)]" : "text-muted-foreground hover:bg-sidebar-accent/60 hover:text-foreground",
                    )
                  }
                >
                  {({ isActive }) => (
                    <>
                      <span className={cn(isActive ? "text-brand" : "text-faint group-hover:text-muted-foreground")}>{it.icon}</span>
                      <span className="flex-1 truncate">{it.label}</span>
                      {!!it.count && <span className="min-w-5 rounded-md bg-brand-soft px-1.5 text-center font-mono text-xs leading-5 text-brand tabular">{it.count}</span>}
                    </>
                  )}
                </NavLink>
              </li>
            ))}
          </ul>
        </div>
      ))}
    </nav>
  );
}

/** Signature: a live dot that says whether the API answers */
function ServerStatus() {
  const { t } = useI18n();
  const h = useHealth();
  const ok = h.isSuccess && h.data?.ok;
  const label = h.isPending ? t("Checking server") : ok ? t("Server online") : t("Server unreachable");
  return (
    <div className="flex items-center gap-2 px-5 text-xs text-faint" role="status" aria-live="polite">
      <span className="relative flex size-2">
        {ok && <span className="absolute inline-flex size-full animate-ping rounded-full bg-positive/60 [animation-duration:2.4s]" />}
        <span className={cn("relative inline-flex size-2 rounded-full", h.isPending ? "bg-faint" : ok ? "bg-positive" : "bg-destructive")} />
      </span>
      {label}
    </div>
  );
}

function Brand() {
  const { t } = useI18n();
  return (
    <div className="flex h-14 items-center gap-2.5 px-5">
      <img src={logo} alt="" className="h-5 w-auto" />
      <span className="text-sm text-faint">·</span>
      <span className="text-sm text-muted-foreground">{t("Admin")}</span>
    </div>
  );
}

function Sidebar({ onNavigate }: { onNavigate?: () => void }) {
  return (
    <div className="flex h-full flex-col bg-sidebar">
      <Brand />
      <div className="flex-1 overflow-y-auto pt-4">
        <NavList onNavigate={onNavigate} />
      </div>
      <div className="border-t py-4">
        <ServerStatus />
      </div>
    </div>
  );
}

function LanguageToggle() {
  const { lang, setLang, t } = useI18n();
  return (
    <Button variant="ghost" size="sm" onClick={() => setLang(lang === "ar" ? "en" : "ar")} aria-label={t("Switch language")}>
      <Languages data-icon="inline-start" />
      {lang === "ar" ? "English" : "العربية"}
    </Button>
  );
}

function AccountMenu() {
  const { session, logout } = useAuth();
  const { t } = useI18n();
  const a = session?.admin;
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <button className="flex items-center gap-2 rounded-lg p-1 pe-2 text-start hover:bg-accent" aria-label={t("Account")}>
          <Avatar className="size-7">
            {a?.profileImage && <AvatarImage src={a.profileImage} alt="" />}
            <AvatarFallback className="bg-raised text-xs">{initials(a?.name)}</AvatarFallback>
          </Avatar>
          <span className="hidden max-w-36 truncate text-sm sm:block">{a?.name ?? t("Admin")}</span>
        </button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-56">
        <DropdownMenuLabel className="font-normal">
          <p className="truncate text-sm">{a?.name}</p>
          <p className="truncate text-xs text-muted-foreground" dir="ltr">{a?.email}</p>
        </DropdownMenuLabel>
        <DropdownMenuSeparator />
        <DropdownMenuItem asChild>
          <NavLink to="/profile">
            <UserRound />
            {t("Profile and password")}
          </NavLink>
        </DropdownMenuItem>
        <DropdownMenuItem variant="destructive" onSelect={logout}>
          <LogOut />
          {t("Sign out")}
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

export function AppShell() {
  const [open, setOpen] = useState(false);
  const { t, dir } = useI18n();
  const loc = useLocation();
  return (
    <div className="min-h-dvh lg:grid lg:grid-cols-[256px_1fr]">
      <aside className="sticky top-0 hidden h-dvh border-e lg:block">
        <Sidebar />
      </aside>

      <Sheet open={open} onOpenChange={setOpen}>
        <SheetContent side={dir === "rtl" ? "right" : "left"} className="w-72 p-0">
          <SheetTitle className="sr-only">{t("Menu")}</SheetTitle>
          <Sidebar onNavigate={() => setOpen(false)} />
        </SheetContent>
      </Sheet>

      <div className="min-w-0">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-2 border-b bg-background/85 px-4 backdrop-blur supports-[backdrop-filter]:bg-background/70 sm:px-6">
          <Button variant="ghost" size="icon" className="lg:hidden" onClick={() => setOpen(true)} aria-label={t("Open menu")}>
            <Menu />
          </Button>
          <div className="flex-1" />
          <LanguageToggle />
          <AccountMenu />
        </header>
        <main key={loc.pathname} className="mx-auto w-full max-w-[1440px] px-4 py-6 animate-in fade-in-0 slide-in-from-bottom-1 duration-300 sm:px-6 lg:px-8 lg:py-8">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
