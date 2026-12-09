import adminApi from "./adminApi";

const BASE = "/api/admin/pricing";

export async function getLabourRates() {
  const res = await adminApi.get(`${BASE}/labour`);
  return res.data.trades;
}

export async function saveLabourRates(rates) {
  const res = await adminApi.put(`${BASE}/labour`, { rates });
  return res.data;
}

export async function getPriceHistory(limit = 100) {
  const res = await adminApi.get(`${BASE}/history`, { params: { limit } });
  return res.data.history;
}

// dryRun: true lists what would change without saving or notifying anyone
export async function reestimateOpenProjects(dryRun) {
  const res = await adminApi.post(`${BASE}/reestimate`, { dryRun });
  return res.data;
}
