import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { api, readSession, setUnauthorizedHandler, writeSession, type AdminUser, type Session } from "@/lib/api";

type LoginResponse = { token: string; user: AdminUser };
type Ctx = { session: Session | null; login: (email: string, password: string) => Promise<void>; logout: () => void; setAdmin: (a: AdminUser) => void };

const AuthContext = createContext<Ctx | null>(null);

function tokenExpired(token: string) {
  try {
    const payload = JSON.parse(atob(token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/")));
    return typeof payload.exp === "number" && payload.exp * 1000 < Date.now();
  } catch {
    return true;
  }
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const [session, setSession] = useState<Session | null>(() => {
    const s = readSession();
    return s && !tokenExpired(s.token) ? s : null;
  });

  const logout = useCallback(() => {
    writeSession(null);
    setSession(null);
    qc.clear();
  }, [qc]);

  useEffect(() => {
    setUnauthorizedHandler(logout);
    return () => setUnauthorizedHandler(null);
  }, [logout]);

  const login = useCallback(async (email: string, password: string) => {
    const data = await api<LoginResponse>("/api/auth/admin/login", { method: "POST", body: { email, password }, auth: false });
    const s = { token: data.token, admin: data.user };
    writeSession(s);
    setSession(s);
  }, []);

  const setAdmin = useCallback((a: AdminUser) => {
    setSession((prev) => {
      if (!prev) return prev;
      const next = { ...prev, admin: a };
      writeSession(next);
      return next;
    });
  }, []);

  const value = useMemo(() => ({ session, login, logout, setAdmin }), [session, login, logout, setAdmin]);
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const c = useContext(AuthContext);
  if (!c) throw new Error("useAuth outside AuthProvider");
  return c;
}
