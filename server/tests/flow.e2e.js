// End-to-end check of the project lifecycle against a RUNNING local server.
// Usage (from server/, with `node index.js` running and `npm run seed` done):
//   node tests/flow.e2e.js
// Creates projects titled "FLOW-TEST ..." and deletes them (and their contracts/notifications) at the end.
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const mongoose = require("mongoose");
const creds = require("../seed-credentials.local.json");

const B = process.env.E2E_BASE_URL || "http://localhost:5000";
let pass = 0;
let fail = 0;

async function call(method, path, token, body) {
  const r = await fetch(B + path, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { s: r.status, j: await r.json().catch(() => null) };
}
function check(label, got, expected) {
  const ok = expected.includes(got);
  ok ? pass++ : fail++;
  console.log(`${ok ? "PASS" : "FAIL"}  ${label}: ${got}${ok ? "" : ` (expected ${expected.join("/")})`}`);
}
async function login(email) {
  const c = creds[email];
  const r = await call("POST", `/api/auth/${c.role}/login`, null, { email, password: c.password });
  if (!r.j?.token) throw new Error(`login ${email}: ${r.s}`);
  return r.j.token;
}
const getProject = async (id, tok) => (await call("GET", `/api/projects/${id}`, tok)).j;
const offerOf = (p, name) => p.offers.find((o) => o.contractor?.name === name);

(async () => {
  const cl = await login("client.test@damanah.local");
  const c1 = await login("contractor.test@damanah.local");
  const c2 = await login("contractor2.test@damanah.local");

  console.log("\n— Public project —");
  const pid = (await call("POST", "/api/projects", cl, { title: "FLOW-TEST public", area: 150, floors: 1 })).j.project._id;
  check("offer on draft refused", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: 1000 })).s, [400]);
  check("publish draft", (await call("PATCH", `/api/projects/${pid}/publish`, cl)).s, [200]);
  check("c1 offers", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: 30000 })).s, [201]);
  check("c2 offers", (await call("POST", `/api/projects/${pid}/offers`, c2, { price: 28000 })).s, [201]);
  check("c1 updates own offer", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: 29000 })).s, [200]);
  check("invalid price refused", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: -5 })).s, [400]);
  {
    // A contractor must not see competing offers or the client's contact details
    const seen = (await call("GET", `/api/projects/${pid}`, c1)).j;
    check("c1 sees only own offer", (seen.offers || []).length === 1 && seen.offers[0].price === 29000, [true]);
    check("c1 sees offer count", seen.offerCount, [2]);
    check("client contact hidden from bidder", Boolean(seen.owner?.email || seen.owner?.phone), [false]);
    const open = (await call("GET", "/api/projects/contractor/available", c2)).j;
    const inList = (Array.isArray(open) ? open : []).find((p) => String(p._id) === String(pid));
    check("open list hides competing offers", inList ? inList.offers.every((o) => o.price !== 29000) : true, [true]);
    const all = (await call("GET", `/api/projects/${pid}`, cl)).j;
    check("client still sees every offer", (all.offers || []).length, [2]);
  }
  check("assign while offers pending refused", (await call("PATCH", `/api/projects/${pid}/assign`, cl, { contractorId: "000000000000000000000000" })).s, [400]);

  let p = await getProject(pid, cl);
  const o1 = offerOf(p, "Test Contractor")._id;
  const o2 = offerOf(p, "Test Contractor 2")._id;

  const rej = await call("PATCH", `/api/projects/${pid}/offers/${o2}/reject`, cl);
  check("reject c2's offer", rej.s, [200]);
  check("  project still open (not cancelled)", rej.j.project.status, ["open"]);
  check("c2 cannot revive rejected offer", (await call("POST", `/api/projects/${pid}/offers`, c2, { price: 27000 })).s, [400]);
  check("reject same offer twice refused", (await call("PATCH", `/api/projects/${pid}/offers/${o2}/reject`, cl)).s, [400]);
  check("accept rejected offer refused", (await call("PATCH", `/api/projects/${pid}/offers/${o2}/accept`, cl)).s, [400]);
  check("contractor cannot accept", (await call("PATCH", `/api/projects/${pid}/offers/${o1}/accept`, c1)).s, [403]);

  const acc = await call("PATCH", `/api/projects/${pid}/offers/${o1}/accept`, cl);
  check("accept c1's offer", acc.s, [200]);
  check("  project in progress", acc.j.project.status, ["in_progress"]);
  check("  agreed price", acc.j.project.agreedPrice, [29000]);
  check("accept again refused", (await call("PATCH", `/api/projects/${pid}/offers/${o1}/accept`, cl)).s, [400]);
  check("new offer on in-progress refused", (await call("POST", `/api/projects/${pid}/offers`, c2, { price: 1 })).s, [400]);
  check("re-publish in-progress refused", (await call("PATCH", `/api/projects/${pid}/publish`, cl)).s, [400]);

  check("complete before stages approved refused", (await call("PATCH", `/api/projects/${pid}/status`, c1, { status: "completed" })).s, [400]);
  check("invalid transition refused", (await call("PATCH", `/api/projects/${pid}/status`, c1, { status: "open" })).s, [400]);
  check("other contractor cannot change status", (await call("PATCH", `/api/projects/${pid}/status`, c2, { status: "completed" })).s, [403]);

  check("  contract created on accept", acc.j.contractId ? "yes" : "no", ["yes"]);
  check("second contract refused", (await call("POST", "/api/contracts", c1, { project: pid, durationMonths: 6 })).s, [409]);
  const k = { j: { contract: (await call("GET", `/api/contracts/${acc.j.contractId}`, c1)).j.data } };
  // Every stage needs client approval before completion (tests/progress.e2e.js covers the rules)
  const png = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");
  for (const m of k.j.contract.milestones) {
    const fd = new FormData();
    fd.append("photos", new Blob([png], { type: "image/png" }), "site.png");
    await fetch(`${B}/api/contracts/${k.j.contract._id}/milestones/${m._id}/submit`, { method: "POST", headers: { Authorization: `Bearer ${c1}` }, body: fd });
    await call("PATCH", `/api/contracts/${k.j.contract._id}/milestones/${m._id}/approve`, cl, {});
  }
  check("mark completed", (await call("PATCH", `/api/projects/${pid}/status`, c1, { status: "completed" })).s, [200]);
  const myContracts = (await call("GET", "/api/contracts", cl)).j.contracts;
  const kc = myContracts.find((c) => String(c.project?._id ?? c.project) === pid);
  check("  contract completed too", kc?.status, ["completed"]);
  check("cancel completed project refused", (await call("PATCH", `/api/projects/${pid}/cancel`, cl)).s, [400]);

  console.log("\n— Direct request —");
  const did = (await call("POST", "/api/projects", cl, { title: "FLOW-TEST direct", area: 120, floors: 1 })).j.project._id;
  const c1Id = (await getProject(pid, cl)).contractor._id;
  check("request c1 directly", (await call("PATCH", `/api/projects/${did}/assign`, cl, { contractorId: c1Id })).s, [200]);
  check("c2 cannot offer on c1's request", (await call("POST", `/api/projects/${did}/offers`, c2, { price: 20000 })).s, [403]);
  check("c1 offers", (await call("POST", `/api/projects/${did}/offers`, c1, { price: 21000 })).s, [201]);
  p = await getProject(did, cl);
  const dr = await call("PATCH", `/api/projects/${did}/offers/${p.offers[0]._id}/reject`, cl);
  check("reject direct-request offer", dr.s, [200]);
  check("  back to draft", dr.j.project.status, ["draft"]);
  check("  contractor unassigned", dr.j.project.contractor, [null]);
  check("publish after rejection", (await call("PATCH", `/api/projects/${did}/publish`, cl)).s, [200]);
  check("c2 can now offer", (await call("POST", `/api/projects/${did}/offers`, c2, { price: 19500 })).s, [201]);

  const cancel = await call("PATCH", `/api/projects/${did}/cancel`, cl);
  check("client cancels project", cancel.s, [200]);
  check("  pending offers rejected", cancel.j.project.offers.every((o) => o.status === "rejected") ? "yes" : "no", ["yes"]);
  check("offer on cancelled refused", (await call("POST", `/api/projects/${did}/offers`, c2, { price: 1 })).s, [400]);
  check("contractor cannot cancel via client route", (await call("PATCH", `/api/projects/${did}/cancel`, c1)).s, [403]);

  // Clean up
  await mongoose.connect(process.env.MONGO_URI);
  const db = mongoose.connection.db;
  const ids = (await db.collection("projects").find({ title: /^FLOW-TEST/ }).project({ _id: 1 }).toArray()).map((x) => x._id);
  await db.collection("contracts").deleteMany({ project: { $in: ids } });
  await db.collection("notifications").deleteMany({ projectId: { $in: ids } });
  await db.collection("activitylogs").deleteMany({ project: { $in: ids } });
  await db.collection("contractors").updateOne({ _id: new mongoose.Types.ObjectId(String(c1Id)) }, { $inc: { completedProjects: -1 } });
  await db.collection("projects").deleteMany({ _id: { $in: ids } });
  await mongoose.disconnect();

  console.log(`\n${pass} passed, ${fail} failed (test data removed)`);
  process.exit(fail ? 1 : 0);
})().catch(async (e) => {
  console.error("ERROR:", e.message);
  await mongoose.disconnect().catch(() => {});
  process.exit(1);
});
