import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { Dashboard, Dispute, Material, PriceChange, Trade, User } from "@/lib/types";

// Shared reads. Writes live next to the screen that makes them and
// invalidate these keys afterwards.

export const keys = {
  dashboard: ["dashboard"] as const,
  users: ["users"] as const,
  identities: ["identities"] as const,
  contractorsPending: ["contractors-pending"] as const,
  disputes: (status: string) => ["disputes", status] as const,
  dispute: (id: string) => ["dispute", id] as const,
  materials: ["materials"] as const,
  labour: ["labour"] as const,
  history: ["price-history"] as const,
  me: ["me"] as const,
  health: ["health"] as const,
};

export const useDashboard = () => useQuery({ queryKey: keys.dashboard, queryFn: () => api<Dashboard>("/api/admin/dashboard"), refetchInterval: 60_000 });
export const useUsers = () => useQuery({ queryKey: keys.users, queryFn: () => api<User[]>("/api/admin/users") });
export const usePendingIdentities = () => useQuery({ queryKey: keys.identities, queryFn: () => api<User[]>("/api/admin/users/pending-identity") });
export const usePendingContractors = () => useQuery({ queryKey: keys.contractorsPending, queryFn: () => api<User[]>("/api/admin/contractors/pending") });
export const useDisputes = (status: string) =>
  useQuery({
    queryKey: keys.disputes(status),
    queryFn: () => api<{ disputes: Dispute[] }>(`/api/admin/disputes${status === "all" ? "" : `?status=${encodeURIComponent(status)}`}`).then((r) => r.disputes),
  });
export const useMaterials = () => useQuery({ queryKey: keys.materials, queryFn: () => api<Material[]>("/api/materials", { auth: false }) });
export const useLabour = () => useQuery({ queryKey: keys.labour, queryFn: () => api<{ trades: Trade[] }>("/api/admin/pricing/labour").then((r) => r.trades) });
export const usePriceHistory = () => useQuery({ queryKey: keys.history, queryFn: () => api<{ history: PriceChange[] }>("/api/admin/pricing/history?limit=100").then((r) => r.history) });
export const useHealth = () =>
  useQuery({
    queryKey: keys.health,
    queryFn: () => api<{ ok: boolean }>("/api/health", { auth: false }),
    refetchInterval: 30_000,
    retry: false,
  });
