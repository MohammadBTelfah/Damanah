import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { DirectionProvider } from "@/components/ui/direction";
import { LANG_KEY } from "@/lib/api";
import { ar } from "@/lib/ar";

// English text is the key; Arabic comes from lib/ar.ts. Placeholders look
// like {name}, filled from the second argument. Missing Arabic falls back to English.

export type Lang = "en" | "ar";

type Ctx = { lang: Lang; dir: "ltr" | "rtl"; setLang: (l: Lang) => void; t: (en: string, args?: Record<string, string | number | null | undefined>) => string };

const I18nContext = createContext<Ctx | null>(null);

function initialLang(): Lang {
  const saved = localStorage.getItem(LANG_KEY);
  if (saved === "ar" || saved === "en") return saved;
  return navigator.language?.toLowerCase().startsWith("ar") ? "ar" : "en";
}

function fill(s: string, args?: Record<string, string | number | null | undefined>) {
  if (!args) return s;
  return s.replace(/\{(\w+)\}/g, (m, k) => (k in args ? String(args[k] ?? "") : m));
}

export function I18nProvider({ children }: { children: ReactNode }) {
  const [lang, setLangState] = useState<Lang>(initialLang);
  const dir = lang === "ar" ? "rtl" : "ltr";

  useEffect(() => {
    localStorage.setItem(LANG_KEY, lang);
    document.documentElement.lang = lang;
    document.documentElement.dir = dir;
  }, [lang, dir]);

  const t = useCallback(
    (en: string, args?: Record<string, string | number | null | undefined>) => fill(lang === "ar" ? (ar[en] ?? en) : en, args),
    [lang],
  );

  const value = useMemo(() => ({ lang, dir: dir as "ltr" | "rtl", setLang: setLangState, t }), [lang, dir, t]);
  return (
    <I18nContext.Provider value={value}>
      <DirectionProvider dir={dir}>{children}</DirectionProvider>
    </I18nContext.Provider>
  );
}

export function useI18n() {
  const c = useContext(I18nContext);
  if (!c) throw new Error("useI18n outside I18nProvider");
  return c;
}
