// End-to-end check of payment stages, the activity log and reviews against a RUNNING local server.
// Usage (from server/, with `node index.js` running and `npm run seed` done):
//   node tests/progress.e2e.js
// Uploads tiny test photos to Cloudinary. Creates "PROGRESS-TEST" data and deletes it at the end.
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const mongoose = require("mongoose");
const creds = require("../seed-credentials.local.json");

const B = process.env.E2E_BASE_URL || "http://localhost:5000";
let pass = 0, fail = 0;
// 1x1 PNG
const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");

async function call(method, path, token, body) {
  const r = await fetch(B + path, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { s: r.status, j: await r.json().catch(() => null) };
}
async function submit(cid, mid, token, photos = 1, note = "") {
  const fd = new FormData();
  for (let i = 0; i < photos; i++) fd.append("photos", new Blob([PNG], { type: "image/png" }), `site${i}.png`);
  fd.append("note", note);
  const r = await fetch(`${B}/api/contracts/${cid}/milestones/${mid}/submit`, { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: fd });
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

(async () => {
  const cl = await login("client.test@damanah.local");
  const c1 = await login("contractor.test@damanah.local");
  const c2 = await login("contractor2.test@damanah.local");

  console.log("\n— Contract with stages —");
  const pid = (await call("POST", "/api/projects", cl, { title: "PROGRESS-TEST", area: 150, floors: 1 })).j.project._id;
  await call("PATCH", `/api/projects/${pid}/publish`, cl);
  check("completion time out of range refused", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: 40000, durationMonths: 0 })).s, [400]);
  check("offer with completion time", (await call("POST", `/api/projects/${pid}/offers`, c1, { price: 40000, durationMonths: 8 })).s, [201]);
  let p = (await call("GET", `/api/projects/${pid}`, cl)).j;
  check("offer shows contractor rating fields", typeof p.offers[0].contractor.ratingAvg, ["number"]);
  const acc = await call("PATCH", `/api/projects/${pid}/offers/${p.offers[0]._id}/accept`, cl);
  check("contract created when the offer is accepted", acc.j?.contractId ? "yes" : "no", ["yes"]);
  check("client sees it", (await call("GET", `/api/contracts/${acc.j.contractId}`, cl)).s, [200]);
  check("second contract refused", (await call("POST", "/api/contracts", c1, { project: pid })).s, [409]);
  const cid = acc.j.contractId;
  const kdata = (await call("GET", `/api/contracts/${cid}`, c1)).j.data;
  check("  contract takes the offer completion time", kdata.durationMonths, [8]);
  check("  end date set from it", kdata.endDate ? "yes" : "no", ["yes"]);
  let ms = kdata.milestones;
  check("  4 default stages", ms.length, [4]);
  check("  amounts add up to the price", ms.reduce((s, m) => s + m.amount, 0), [40000]);

  console.log("\n— Stage rules —");
  check("second stage before first refused", (await submit(cid, ms[1]._id, c1)).s, [400]);
  check("client cannot submit", (await submit(cid, ms[0]._id, cl)).s, [403]);
  check("other contractor cannot submit", (await submit(cid, ms[0]._id, c2)).s, [403]);
  check("submit without photo refused", (await submit(cid, ms[0]._id, c1, 0)).s, [400]);
  check("approve pending stage refused", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/approve`, cl, {})).s, [400]);
  const sub = await submit(cid, ms[0]._id, c1, 2, "Footings poured");
  check("contractor submits stage 1 with 2 photos", sub.s, [200]);
  check("  photos are signed links", /^https:\/\//.test(sub.j?.contract?.milestones?.[0]?.photos?.[0]?.url) ? "yes" : "no", ["yes"]);
  check("contractor cannot approve", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/approve`, c1, {})).s, [403]);
  check("reject without a reason refused", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/reject`, cl, { note: "" })).s, [400]);
  check("client sends it back", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/reject`, cl, { note: "Show the rebar spacing" })).s, [200]);
  check("pay before approval refused", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/paid`, cl)).s, [400]);
  check("contractor resubmits (keeps old photos)", (await submit(cid, ms[0]._id, c1, 0, "Added close-ups")).s, [200]);
  check("client approves", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/approve`, cl, { note: "Good" })).s, [200]);
  check("client records payment", (await call("PATCH", `/api/contracts/${cid}/milestones/${ms[0]._id}/paid`, cl)).s, [200]);
  check("complete with stages left refused", (await call("PATCH", `/api/projects/${pid}/status`, c1, { status: "completed" })).s, [400]);
  check("review before completion refused", (await call("POST", `/api/reviews/project/${pid}`, cl, { quality: 5, timeliness: 5, value: 5 })).s, [400]);

  for (const m of ms.slice(1)) {
    await submit(cid, m._id, c1);
    await call("PATCH", `/api/contracts/${cid}/milestones/${m._id}/approve`, cl, {});
  }
  check("complete after all stages approved", (await call("PATCH", `/api/projects/${pid}/status`, c1, { status: "completed" })).s, [200]);
  check("submit on completed contract refused", (await submit(cid, ms[0]._id, c1)).s, [400]);

  console.log("\n— Activity log —");
  check("outsider cannot read activity", (await call("GET", `/api/projects/${pid}/activity`, c2)).s, [403]);
  const act = (await call("GET", `/api/projects/${pid}/activity`, cl)).j.activity.map((a) => a.action);
  for (const a of ["offer_sent", "offer_accepted", "contract_created", "milestone_rejected", "milestone_paid", "project_completed"]) {
    check(`  has ${a}`, act.includes(a) ? "yes" : "no", ["yes"]);
  }

  console.log("\n— Reviews —");
  check("contractor cannot review", (await call("POST", `/api/reviews/project/${pid}`, c1, { quality: 5, timeliness: 5, value: 5 })).s, [403]);
  check("score out of range refused", (await call("POST", `/api/reviews/project/${pid}`, cl, { quality: 6, timeliness: 5, value: 5 })).s, [400]);
  const rv = await call("POST", `/api/reviews/project/${pid}`, cl, { quality: 5, timeliness: 4, value: 3, comment: "Solid work" });
  check("client reviews", rv.s, [201]);
  check("  overall is the average", rv.j?.review?.overall, [4]);
  check("second review refused", (await call("POST", `/api/reviews/project/${pid}`, cl, { quality: 1, timeliness: 1, value: 1 })).s, [409]);
  const c1Id = (await call("GET", `/api/projects/${pid}`, cl)).j.contractor._id;
  const sum = (await call("GET", `/api/reviews/contractor/${c1Id}`, c2)).j;
  check("contractor reviews visible", sum.reviews.some((r) => r.comment === "Solid work") ? "yes" : "no", ["yes"]);
  check("  only client first name shown", sum.reviews[0].clientName.includes(" ") ? "full" : "first", ["first"]);
  check("  rating count updated", sum.summary.ratingCount >= 1 ? "yes" : "no", ["yes"]);

  // Clean up and put the contractor's reputation back
  await mongoose.connect(process.env.MONGO_URI);
  const db = mongoose.connection.db;
  const ids = (await db.collection("projects").find({ title: /^PROGRESS-TEST/ }).project({ _id: 1 }).toArray()).map((x) => x._id);
  for (const c of ["contracts", "reviews", "activitylogs"]) await db.collection(c).deleteMany({ project: { $in: ids } });
  await db.collection("notifications").deleteMany({ projectId: { $in: ids } });
  await db.collection("projects").deleteMany({ _id: { $in: ids } });
  const oid = new mongoose.Types.ObjectId(String(c1Id));
  const [agg] = await db.collection("reviews").aggregate([{ $match: { contractor: oid } }, { $group: { _id: null, a: { $avg: "$overall" }, n: { $sum: 1 } } }]).toArray();
  await db.collection("contractors").updateOne({ _id: oid }, { $set: { ratingAvg: agg ? Math.round(agg.a * 10) / 10 : 0, ratingCount: agg?.n ?? 0 }, $inc: { completedProjects: -1 } });
  await mongoose.disconnect();

  console.log(`\n${pass} passed, ${fail} failed (test data removed; photos stay in Cloudinary damanah/progress)`);
  process.exit(fail ? 1 : 0);
})().catch(async (e) => {
  console.error("ERROR:", e.message);
  await mongoose.disconnect().catch(() => {});
  process.exit(1);
});
