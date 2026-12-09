import adminApi from "./adminApi";

const BASE = "/api/admin/disputes";

export async function listDisputes(status) {
  const res = await adminApi.get(BASE, { params: status ? { status } : undefined });
  return res.data.disputes;
}

export async function getDispute(id) {
  const res = await adminApi.get(`${BASE}/${id}`);
  return res.data.dispute;
}

// status: in_review | resolved | rejected; resolution is required to close
export async function updateDispute(id, status, resolution) {
  const res = await adminApi.patch(`${BASE}/${id}`, { status, ...(resolution ? { resolution } : {}) });
  return res.data.dispute;
}

export async function replyDispute(id, text) {
  const res = await adminApi.post(`${BASE}/${id}/comments`, { text });
  return res.data.dispute;
}
