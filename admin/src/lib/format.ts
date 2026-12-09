import type { Lang } from "@/lib/i18n";

// Numbers stay in Western digits in both languages (same as the app), so
// columns of figures line up and match what users type.
const nf = (digits = 0) => new Intl.NumberFormat("en-US", { maximumFractionDigits: digits, minimumFractionDigits: 0 });

export const formatNumber = (n: number | null | undefined, digits = 0) => (n === null || n === undefined || Number.isNaN(n) ? "—" : nf(digits).format(n));

export function formatJod(n: number | null | undefined, lang: Lang, digits = 0) {
  if (n === null || n === undefined || Number.isNaN(n)) return "—";
  return `${nf(digits).format(n)} ${lang === "ar" ? "د.أ" : "JOD"}`;
}

export function formatPct(n: number | null | undefined) {
  if (n === null || n === undefined || Number.isNaN(n)) return "—";
  const v = Math.round(n * 10) / 10;
  return `${v > 0 ? "+" : ""}${v}%`;
}

const MONTHS_AR = ["كانون الثاني", "شباط", "آذار", "نيسان", "أيار", "حزيران", "تموز", "آب", "أيلول", "تشرين الأول", "تشرين الثاني", "كانون الأول"];
const MONTHS_EN = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

export function monthName(index: number, lang: Lang) {
  return (lang === "ar" ? MONTHS_AR : MONTHS_EN)[index] ?? "";
}

/** "Mar" from the server → month name in the current language */
export function monthFromShort(short: string, lang: Lang) {
  const i = MONTHS_EN.indexOf(short);
  return i < 0 ? short : monthName(i, lang);
}

export function formatDate(iso: string | null | undefined, lang: Lang) {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "—";
  return `${d.getDate()} ${monthName(d.getMonth(), lang)} ${d.getFullYear()}`;
}

export function formatDateTime(iso: string | null | undefined, lang: Lang) {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "—";
  const hh = String(d.getHours()).padStart(2, "0");
  const mm = String(d.getMinutes()).padStart(2, "0");
  return `${formatDate(iso, lang)}, ${hh}:${mm}`;
}

export function timeAgo(iso: string | null | undefined, lang: Lang) {
  if (!iso) return "";
  const s = Math.max(0, (Date.now() - new Date(iso).getTime()) / 1000);
  const ar = lang === "ar";
  if (s < 60) return ar ? "الآن" : "now";
  const m = Math.floor(s / 60);
  if (m < 60) return ar ? `قبل ${m} د` : `${m}m ago`;
  const h = Math.floor(m / 60);
  if (h < 24) return ar ? `قبل ${h} س` : `${h}h ago`;
  const d = Math.floor(h / 24);
  if (d < 7) return ar ? `قبل ${d} يوم` : `${d}d ago`;
  return formatDate(iso, lang);
}

export function initials(name: string | null | undefined) {
  const parts = String(name ?? "").trim().split(/\s+/).filter(Boolean);
  return ((parts[0]?.[0] ?? "") + (parts[1]?.[0] ?? "")).toUpperCase() || "?";
}
