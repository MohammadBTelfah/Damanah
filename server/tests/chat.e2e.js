// E2E for project chat. Needs the server on :5000 and the local Claude accounts
// (node scripts/seedClaudeAccounts.js). Cleans up after itself.
require("dotenv").config({ quiet: true });
const mongoose = require("mongoose");
const creds = require("../claude-credentials.local.json");
const B = "http://localhost:5000";
let pass = 0, fail = 0;
const check = (name, got, ok) => { const good = ok.includes(got); good ? pass++ : fail++; console.log(`${good ? "ok  " : "FAIL"} ${name} -> ${got}`); };
const call = async (m, p, t, b) => {
  const r = await fetch(B + p, { method: m, headers: { "Content-Type": "application/json", ...(t ? { Authorization: `Bearer ${t}` } : {}) }, body: b ? JSON.stringify(b) : undefined });
  return { s: r.status, j: await r.json().catch(() => null) };
};
const login = async (e) => (await call("POST", `/api/auth/${creds[e].role}/login`, null, { email: e, password: creds[e].password })).j.token;

(async () => {
  const cl = await login("claude.client@damanah.local");
  const co = await login("claude.contractor@damanah.local");

  const pids = [];
  const mk = async (title) => { const id = (await call("POST", "/api/projects", cl, { title, area: 150, floors: 1, location: "Irbid" })).j.project._id; pids.push(id); return id; };
  try {
    const pid = await mk("Chat e2e");
    const lonely = await mk("Chat e2e, no offer");
    await call("PATCH", `/api/projects/${pid}/publish`, cl);
    await call("PATCH", `/api/projects/${lonely}/publish`, cl);

    check("contractor without offer refused", (await call("POST", "/api/chats/open", co, { projectId: pid })).s, [403]);
    await call("POST", `/api/projects/${pid}/offers`, co, { price: 30000, durationMonths: 6 });

    const opened = await call("POST", "/api/chats/open", co, { projectId: pid });
    check("contractor opens after offer", opened.s, [200]);
    const cid = opened.j.conversation._id;
    check("opening twice gives same conversation", (await call("POST", "/api/chats/open", co, { projectId: pid })).j.conversation._id, [cid]);
    check("other project still refused", (await call("POST", "/api/chats/open", co, { projectId: lonely })).s, [403]);

    const contractorId = String((await call("GET", `/api/projects/${pid}/offers`, cl)).j[0].contractor._id);
    const clientOpen = await call("POST", "/api/chats/open", cl, { projectId: pid, contractorId });
    check("client opens same conversation", clientOpen.j?.conversation?._id, [cid]);
    check("client without contractor refused", (await call("POST", "/api/chats/open", cl, { projectId: pid })).s, [400]);

    check("empty message refused", (await call("POST", `/api/chats/${cid}/messages`, co, { text: "   " })).s, [400]);
    check("send", (await call("POST", `/api/chats/${cid}/messages`, co, { text: "Hello, is the plot flat?" })).s, [201]);
    await call("POST", `/api/chats/${cid}/messages`, co, { text: "I can start next month" });

    check("client unread = 2", (await call("GET", "/api/chats/unread-count", cl)).j.count >= 2 ? "yes" : "no", ["yes"]);
    const list = (await call("GET", "/api/chats", cl)).j.conversations.find((c) => c._id === cid);
    check("list shows last message", list?.lastMessage?.text, ["I can start next month"]);

    const notes = (await call("GET", "/api/notifications", cl)).j.notifications.filter((n) => String(n.conversationId) === cid);
    check("one notification for the burst", notes.length, [1]);

    const read = await call("GET", `/api/chats/${cid}/messages`, cl);
    check("client reads 2 messages", read.j.messages.length, [2]);
    check("reading clears unread", (await call("GET", "/api/chats", cl)).j.conversations.find((c) => c._id === cid).unread, [0]);

    const last = read.j.messages[1].createdAt;
    await call("POST", `/api/chats/${cid}/messages`, cl, { text: "Yes, it is flat" });
    const poll = await call("GET", `/api/chats/${cid}/messages?after=${encodeURIComponent(last)}`, co);
    check("polling returns only the new one", poll.j.messages.map((m) => m.text).join("|"), ["Yes, it is flat"]);

    check("unknown conversation 404", (await call("GET", `/api/chats/${"0".repeat(24)}/messages`, cl)).s, [404]);
    check("bad id 404", (await call("GET", "/api/chats/abc/messages", cl)).s, [404]);
    check("no token 401", (await call("GET", `/api/chats/${cid}/messages`)).s, [401]);

  } finally {
    await mongoose.connect(process.env.MONGO_URI);
    const db = mongoose.connection.db;
    const ids = pids.map((p) => new mongoose.Types.ObjectId(p));
    const convs = await db.collection("conversations").find({ project: { $in: ids } }).toArray();
    await db.collection("messages").deleteMany({ conversation: { $in: convs.map((c) => c._id) } });
    await db.collection("conversations").deleteMany({ project: { $in: ids } });
    await db.collection("notifications").deleteMany({ projectId: { $in: ids } });
    await db.collection("activitylogs").deleteMany({ project: { $in: ids } });
    await db.collection("projects").deleteMany({ _id: { $in: ids } });
    await mongoose.disconnect();
  }
  console.log(`${pass} passed, ${fail} failed (test data removed)`);
  process.exit(fail ? 1 : 0);
})();
