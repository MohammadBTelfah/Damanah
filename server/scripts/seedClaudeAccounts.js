// Local test accounts for Claude (the coding assistant) to sign in and check screens on localhost.
// Separate from the shared test accounts in seed-credentials.local.json.
// Usage (from server/):  node scripts/seedClaudeAccounts.js
// - Creates a verified client, contractor and admin if missing, or resets their password.
// - Writes server/claude-credentials.local.json (gitignored). Never run against production.
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const mongoose = require("mongoose");
const bcrypt = require("bcryptjs");
const Client = require("../models/Client");
const Contractor = require("../models/Contractor");
const Admin = require("../models/Admin");

const ACCOUNTS = [
  { Model: Client, role: "client", email: "claude.client@damanah.local", name: "Claude Client" },
  {
    Model: Contractor, role: "contractor", email: "claude.contractor@damanah.local", name: "Claude Contractor",
    extra: { contractorStatus: "verified", identityStatus: "verified" },
  },
  { Model: Admin, role: "admin", email: "claude.admin@damanah.local", name: "Claude Admin" },
];

(async () => {
  if (process.env.NODE_ENV === "production") throw new Error("Refusing to run with NODE_ENV=production");
  if (!process.env.MONGO_URI) throw new Error("MONGO_URI missing in server/.env");
  await mongoose.connect(process.env.MONGO_URI);

  const creds = {};
  for (const a of ACCOUNTS) {
    const password = crypto.randomBytes(a.role === "admin" ? 18 : 12).toString("base64url");
    const hash = await bcrypt.hash(password, 10);
    const existing = await a.Model.findOne({ email: a.email });
    if (existing) {
      existing.password = hash;
      await existing.save();
      console.log(`Password reset: ${a.role} ${a.email}`);
    } else {
      await a.Model.create({
        name: a.name, email: a.email, password: hash, phone: "0790000001",
        emailVerified: true, isActive: true, ...(a.extra || {}),
      });
      console.log(`Created: ${a.role} ${a.email}`);
    }
    creds[a.email] = { role: a.role, password };
  }

  const file = path.join(__dirname, "..", "claude-credentials.local.json");
  fs.writeFileSync(file, JSON.stringify(creds, null, 2));
  console.log("Credentials file: server/claude-credentials.local.json");
  await mongoose.disconnect();
})().catch(async (e) => {
  console.error("Failed:", e.message);
  await mongoose.disconnect().catch(() => {});
  process.exit(1);
});
