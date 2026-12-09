// One place for every call to the Damanah API.
// The token lives in localStorage under the same key the old panel used, so a
// signed-in admin stays signed in after the switch. Every request carries the
// panel language so the server answers in Arabic or English.

const RAW_BASE = import.meta.env.VITE_API_BASE_URL || import.meta.env.REACT_APP_API_BASE_URL || "http://localhost:5000";
export const API_BASE = String(RAW_BASE).replace(/\/+$/, "");

export const SESSION_KEY = "adminSession";
export const LANG_KEY = "admin_lang";

export type Session = { token: string; admin: AdminUser | null };
export type AdminUser = { id?: string; _id?: string; name: string; email: string; phone?: string; profileImage?: string | null };

export function readSession(): Session | null {
  try {
    const raw = localStorage.getItem(SESSION_KEY);
    if (!raw) return null;
    const s = JSON.parse(raw);
    return typeof s?.token === "string" && s.token ? s : null;
  } catch {
    return null;
  }
}

export function writeSession(s: Session | null) {
  if (s) localStorage.setItem(SESSION_KEY, JSON.stringify(s));
  else localStorage.removeItem(SESSION_KEY);
}

export class ApiError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

// Set by the auth provider: what to do when the server says the session is over
let onUnauthorized: (() => void) | null = null;
export function setUnauthorizedHandler(fn: (() => void) | null) {
  onUnauthorized = fn;
}

type Options = { method?: string; body?: unknown; auth?: boolean; headers?: Record<string, string> };

export async function api<T = unknown>(path: string, { method = "GET", body, auth = true, headers = {} }: Options = {}): Promise<T> {
  const h: Record<string, string> = { Accept: "application/json", "Accept-Language": localStorage.getItem(LANG_KEY) === "ar" ? "ar" : "en", ...headers };
  const isForm = typeof FormData !== "undefined" && body instanceof FormData;
  if (body !== undefined && !isForm) h["Content-Type"] = "application/json";
  if (auth) {
    const s = readSession();
    if (s) h.Authorization = `Bearer ${s.token}`;
  }

  let res: Response;
  try {
    res = await fetch(`${API_BASE}${path}`, {
      method,
      headers: h,
      body: body === undefined ? undefined : isForm ? (body as FormData) : JSON.stringify(body),
    });
  } catch {
    throw new ApiError(0, "network");
  }

  const text = await res.text();
  let data: unknown = null;
  if (text) {
    try {
      data = JSON.parse(text);
    } catch {
      data = null;
    }
  }
  if (!res.ok) {
    if (res.status === 401 && auth && onUnauthorized) onUnauthorized();
    const msg = (data && typeof data === "object" && "message" in data && typeof (data as { message: unknown }).message === "string")
      ? (data as { message: string }).message
      : `HTTP ${res.status}`;
    throw new ApiError(res.status, msg);
  }
  return data as T;
}
