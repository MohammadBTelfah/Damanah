// E2E for estimate labour, what-if preview and Excel export. Needs the server on :5000
// and the local Claude accounts (node scripts/seedClaudeAccounts.js). Cleans up after itself.
require("dotenv").config({ quiet: true });
const mongoose = require("mongoose");
const creds = require("../claude-credentials.local.json");
const B = "http://localhost:5000";
let pass = 0, fail = 0;
const check = (name, got, ok) => { const good = ok.includes(got); good ? pass++ : fail++; console.log(`${good ? "ok  " : "FAIL"} ${name} -> ${got}`); };
const call = async (m, p, t, b) => { const r = await fetch(B + p, { method: m, headers: { "Content-Type": "application/json", ...(t ? { Authorization: `Bearer ${t}` } : {}) }, body: b ? JSON.stringify(b) : undefined }); const ct = r.headers.get("content-type") || ""; return { s: r.status, ct, j: ct.includes("json") ? await r.json() : null, buf: ct.includes("json") ? null : Buffer.from(await r.arrayBuffer()) }; };
const login = async (e) => (await call("POST", `/api/auth/${creds[e].role}/login`, null, { email: e, password: creds[e].password })).j.token;

(async () => {
  const cl = await login("claude.client@damanah.local");
  const co = await login("claude.contractor@damanah.local");
  const mats = (await call("GET", "/api/materials", cl)).j;
  const sel = mats.filter((m) => m.variants?.length).map((m) => ({ materialId: m._id, variantKey: m.variants[0].key }));
  const pid = (await call("POST", "/api/projects", cl, { title: "BOQ e2e", area: 200, floors: 2, location: "Amman" })).j.project._id;
  try {
    const est = (await call("POST", `/api/projects/${pid}/estimate`, cl, { selections: sel })).j;
    check("estimate has labour lines", est.labour?.items?.length > 0 ? "yes" : "no", ["yes"]);
    check("grand total = materials + labour", Math.abs(est.grandTotal - (est.totalCost + est.labourCost)) < 0.02 ? "yes" : "no", ["yes"]);

    // what-if: swap every material with more than one variant to its last variant
    const alt = mats.filter((m) => m.variants?.length).map((m) => ({ materialId: m._id, variantKey: m.variants[m.variants.length - 1].key }));
    const pv = await call("POST", `/api/projects/${pid}/estimate/preview`, cl, { selections: alt });
    check("preview 200", pv.s, [200]);
    const saved = (await call("GET", `/api/projects/${pid}`, cl)).j;
    const savedTotal = (saved.project || saved).estimation.grandTotal;
    check("preview does not save", Math.abs(savedTotal - est.grandTotal) < 0.02 ? "yes" : "no", ["yes"]);
    check("preview bad id refused", (await call("POST", `/api/projects/${pid}/estimate/preview`, cl, { selections: [{ materialId: "x", variantKey: "a" }] })).s, [400]);
    check("preview by contractor refused", (await call("POST", `/api/projects/${pid}/estimate/preview`, co, { selections: alt })).s, [403]);

    const link = await call("POST", `/api/projects/${pid}/estimate/export-link`, cl);
    check("export link 200", link.s, [200]);
    const x = await call("GET", link.j.url);
    check("xlsx served", x.ct.includes("spreadsheetml") ? "yes" : "no", ["yes"]);
    check("xlsx is a zip", x.buf?.slice(0, 2).toString() === "PK" ? "yes" : "no", ["yes"]);
    check("xlsx without token refused", (await call("GET", `/api/projects/${pid}/estimate.xlsx`)).s, [401]);
    check("xlsx token for other project refused", (await call("GET", link.j.url.replace(pid, "0".repeat(24)))).s, [403]);
    check("login token cannot download", (await call("GET", `/api/projects/${pid}/estimate.xlsx?t=${cl}`)).s, [401]);
    check("export link by contractor refused", (await call("POST", `/api/projects/${pid}/estimate/export-link`, co)).s, [403]);
  } finally {
    await mongoose.connect(process.env.MONGO_URI);
    await mongoose.connection.db.collection("projects").deleteOne({ _id: new mongoose.Types.ObjectId(pid) });
    await mongoose.connection.db.collection("activitylogs").deleteMany({ project: new mongoose.Types.ObjectId(pid) });
    await mongoose.disconnect();
  }
  console.log(`${pass} passed, ${fail} failed (test data removed)`);
  process.exit(fail ? 1 : 0);
})();
