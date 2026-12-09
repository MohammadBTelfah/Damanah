// E2E for disputes and the admin dashboard. Needs the server on :5000 and the
// local Claude accounts (node scripts/seedClaudeAccounts.js). Admin actions are
// called on the controller directly (no admin login). Cleans up after itself.
require("dotenv").config({ quiet: true });
const mongoose = require("mongoose");
const creds = require("../claude-credentials.local.json");
const disputes = require("../controllers/disputeController");
const { getDashboard, _test } = require("../controllers/adminDashboardController");
const B = "http://localhost:5000";
let pass = 0, fail = 0;
const check = (name, got, ok) => { const good = ok.includes(got); good ? pass++ : fail++; console.log(`${good ? "ok  " : "FAIL"} ${name} -> ${got}`); };
const call = async (m, p, t, b) => {
  const r = await fetch(B + p, { method: m, headers: { "Content-Type": "application/json", ...(t ? { Authorization: `Bearer ${t}` } : {}) }, body: b ? JSON.stringify(b) : undefined });
  return { s: r.status, j: await r.json().catch(() => null) };
};
const login = async (e) => (await call("POST", `/api/auth/${creds[e].role}/login`, null, { email: e, password: creds[e].password })).j.token;
// Runs a controller like Express would and returns {s, j}
const direct = (fn, req) => new Promise((done) => {
  const res = { code: 200, status(c) { this.code = c; return this; }, json(j) { done({ s: this.code, j }); } };
  fn(req, res);
});

(async () => {
  const cl = await login("claude.client@damanah.local");
  const co = await login("claude.contractor@damanah.local");
  await mongoose.connect(process.env.MONGO_URI);
  const admin = { _id: new mongoose.Types.ObjectId(), role: "admin", name: "Test admin" };

  const pids = [];
  try {
    console.log("— Price history maths —");
    const t = (d) => new Date(`2026-0${d}-15`);
    const hist = [{ createdAt: t(3), oldPrice: 500, newPrice: 520 }, { createdAt: t(5), oldPrice: 520, newPrice: 540 }];
    check("price before any change is the first old price", _test.priceAt(540, hist, t(2)), [500]);
    check("price between changes", _test.priceAt(540, hist, t(4)), [520]);
    check("price after last change", _test.priceAt(540, hist, t(6)), [540]);
    check("no history uses today's price", _test.priceAt(77, [], t(1)), [77]);

    console.log("— Disputes —");
    const pid = (await call("POST", "/api/projects", cl, { title: "Dispute e2e", area: 150, floors: 1 })).j.project._id;
    pids.push(pid);
    await call("PATCH", `/api/projects/${pid}/publish`, cl);
    check("no contract yet refused", (await call("POST", "/api/disputes", cl, { projectId: pid, reason: "delay", description: "Nothing happened for weeks" })).s, [404]);
    await call("POST", `/api/projects/${pid}/offers`, co, { price: 30000, durationMonths: 6 });
    const p = (await call("GET", `/api/projects/${pid}`, cl)).j;
    const acc = await call("PATCH", `/api/projects/${pid}/offers/${p.offers[0]._id}/accept`, cl);
    const contract = (await call("GET", `/api/contracts/${acc.j.contractId}`, cl)).j.data;
    const stage = contract.milestones[0];

    check("short description refused", (await call("POST", "/api/disputes", cl, { projectId: pid, reason: "delay", description: "late" })).s, [400]);
    check("unknown reason refused", (await call("POST", "/api/disputes", cl, { projectId: pid, reason: "money", description: "Nothing happened for weeks" })).s, [400]);
    check("stage from another contract refused", (await call("POST", "/api/disputes", cl, { projectId: pid, milestoneId: "0".repeat(24), reason: "quality", description: "The plaster is cracked" })).s, [400]);

    const opened = await call("POST", "/api/disputes", cl, { projectId: pid, milestoneId: stage._id, reason: "quality", description: "The foundation concrete looks honeycombed" });
    check("client opens a dispute on a stage", opened.s, [201]);
    const did = opened.j.dispute._id;
    check("  stage title kept", opened.j.dispute.milestoneTitle, [stage.title]);

    const coList = await call("GET", `/api/disputes/project/${pid}`, co);
    check("contractor sees it", coList.j.disputes.length, [1]);
    const noteCo = (await call("GET", "/api/notifications", co)).j.notifications.filter((n) => n.type === "dispute" && String(n.projectId) === pid);
    check("contractor notified", noteCo.length, [1]);

    check("contractor replies", (await call("POST", `/api/disputes/${did}/comments`, co, { text: "We will test a core sample on Sunday" })).s, [201]);
    check("empty reply refused", (await call("POST", `/api/disputes/${did}/comments`, cl, { text: "  " })).s, [400]);
    check("bad id 404", (await call("POST", "/api/disputes/abc/comments", cl, { text: "hi" })).s, [404]);
    check("no token 401", (await call("GET", `/api/disputes/project/${pid}`)).s, [401]);

    await call("POST", "/api/disputes", co, { projectId: pid, reason: "payment", description: "Stage two payment is late" });
    await call("POST", "/api/disputes", cl, { projectId: pid, reason: "delay", description: "Work stopped for two weeks" });
    check("fourth open dispute refused", (await call("POST", "/api/disputes", cl, { projectId: pid, reason: "other", description: "Another problem here" })).s, [409]);

    console.log("— Admin —");
    const list = await direct(disputes.adminList, { query: { status: "open" }, user: admin });
    check("admin lists open disputes", list.j.disputes.filter((d) => String(d.project?._id) === pid).length, [3]);
    const one = await direct(disputes.adminGet, { params: { id: did }, user: admin });
    check("admin sees comments and contract", `${one.j.dispute.comments.length}/${one.j.dispute.contract?.agreedPrice}`, ["1/30000"]);
    check("closing without decision refused", (await direct(disputes.adminUpdate, { params: { id: did }, body: { status: "resolved" }, user: admin })).s, [400]);
    check("admin marks in review", (await direct(disputes.adminUpdate, { params: { id: did }, body: { status: "in_review" }, user: admin })).j.dispute?.status, ["in_review"]);
    check("admin replies", (await direct(disputes.adminComment, { params: { id: did }, body: { text: "Please share the test result" }, user: admin })).s, [201]);
    const closed = await direct(disputes.adminUpdate, { params: { id: did }, body: { status: "resolved", resolution: "Contractor redoes the affected footing at own cost" }, user: admin });
    check("admin resolves with a decision", closed.j.dispute?.status, ["resolved"]);
    check("closed dispute takes no replies", (await call("POST", `/api/disputes/${did}/comments`, cl, { text: "Thanks" })).s, [409]);
    const mine = (await call("GET", `/api/disputes/project/${pid}`, cl)).j.disputes.find((d) => d._id === did);
    check("client sees the decision", mine.resolution, ["Contractor redoes the affected footing at own cost"]);

    const dash = await direct(getDashboard, { user: admin });
    check("dashboard loads", dash.s, [200]);
    check("  counts open disputes", dash.j.counts.openDisputes >= 2 ? "yes" : "no", ["yes"]);
    check("  six trend points", dash.j.priceTrend.length, [6]);
    check("  contract value counted", dash.j.counts.contractValue >= 30000 ? "yes" : "no", ["yes"]);
    check("  recent activity has the dispute", dash.j.recent.some((r) => /Dispute/.test(r.text)) ? "yes" : "no", ["yes"]);
  } finally {
    const db = mongoose.connection.db;
    const ids = pids.map((p) => new mongoose.Types.ObjectId(p));
    await db.collection("disputes").deleteMany({ project: { $in: ids } });
    await db.collection("contracts").deleteMany({ project: { $in: ids } });
    await db.collection("notifications").deleteMany({ projectId: { $in: ids } });
    await db.collection("activitylogs").deleteMany({ project: { $in: ids } });
    await db.collection("projects").deleteMany({ _id: { $in: ids } });
    await mongoose.disconnect();
  }
  console.log(`${pass} passed, ${fail} failed (test data removed)`);
  process.exit(fail ? 1 : 0);
})();
