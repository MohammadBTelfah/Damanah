// Dev seed: materials catalogue + one verified test account per role.
// Usage (from server/):  node scripts/seed.js
// - Materials are upserted by name (safe to re-run; prices are placeholders, edit from the admin panel).
// - Test accounts get random passwords, written to server/seed-credentials.local.json (gitignored).
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const mongoose = require("mongoose");
const bcrypt = require("bcryptjs");

const Material = require("../models/Material");
const Client = require("../models/Client");
const Contractor = require("../models/Contractor");
const Admin = require("../models/Admin");

const v = (key, label, pricePerUnit) => ({ key, label, pricePerUnit, quantityPerM2: 0 });

// Names must contain the keywords utils/boq.js matches on.
const MATERIALS = [
  { name: "Cement - أسمنت", unit: "Ton", variants: [v("local", "Local", 95), v("sulfate", "Sulfate resistant", 110)] },
  { name: "Steel Rebar - حديد", unit: "Ton", variants: [v("local", "Local", 540), v("imported", "Imported", 600)] },
  { name: "Hollow Block - طوب", unit: "Piece", variants: [v("b15", "15 cm", 0.35), v("b20", "20 cm", 0.45)] },
  { name: "Porcelain Tiles - بورسلان", unit: "m2", variants: [v("basic", "Basic", 8), v("medium", "Medium", 12), v("premium", "Premium", 18)] },
  { name: "Paint - دهان", unit: "Gallon", variants: [v("basic", "Basic", 12), v("medium", "Medium", 18), v("premium", "Premium", 25)] },
  { name: "Internal Door - أبواب داخلية", unit: "Piece", variants: [v("basic", "MDF", 120), v("medium", "Semi-solid", 180), v("premium", "Solid wood", 250)] },
  { name: "Aluminum Windows - شبابيك", unit: "m2", variants: [v("basic", "Basic", 45), v("medium", "Thermal break", 65), v("premium", "Premium", 90)] },
  { name: "Stone Cladding - حجر", unit: "m2", variants: [v("basic", "Machine cut", 18), v("medium", "Mattabeh", 25), v("premium", "Hand dressed", 35)] },
  { name: "Roof Insulation - عزل أسطح", unit: "m2", variants: [v("basic", "Bitumen", 4), v("premium", "Membrane + foam", 6)] },
  { name: "Interlock - انترلوك", unit: "m2", variants: [v("basic", "6 cm", 7), v("premium", "8 cm", 10)] },
  { name: "Water Tank - خزانات", unit: "Piece", variants: [v("basic", "2 m3 plastic", 120), v("premium", "3 m3 steel", 180)] },
];

const ACCOUNTS = [
  { Model: Client, role: "client", email: "client.test@damanah.local", name: "Test Client" },
  { Model: Contractor, role: "contractor", email: "contractor.test@damanah.local", name: "Test Contractor", extra: { contractorStatus: "verified", identityStatus: "verified" } },
  { Model: Contractor, role: "contractor", email: "contractor2.test@damanah.local", name: "Test Contractor 2", extra: { contractorStatus: "verified", identityStatus: "verified" } },
  { Model: Admin, role: "admin", email: "admin.test@damanah.local", name: "Test Admin" },
];

(async () => {
  if (!process.env.MONGO_URI) throw new Error("MONGO_URI missing in server/.env");
  await mongoose.connect(process.env.MONGO_URI);

  for (const m of MATERIALS) {
    await Material.updateOne({ name: m.name }, { $set: m }, { upsert: true });
  }
  console.log(`Materials upserted: ${MATERIALS.length}`);

  const credsFile = path.join(__dirname, "..", "seed-credentials.local.json");
  const creds = fs.existsSync(credsFile) ? JSON.parse(fs.readFileSync(credsFile, "utf8")) : {};

  for (const a of ACCOUNTS) {
    if (await a.Model.exists({ email: a.email })) {
      console.log(`Exists: ${a.role} ${a.email}`);
      continue;
    }
    const password = crypto.randomBytes(9).toString("base64url");
    await a.Model.create({
      name: a.name,
      email: a.email,
      phone: "0790000000",
      password: await bcrypt.hash(password, 10),
      emailVerified: true,
      isActive: true,
      ...(a.extra || {}),
    });
    creds[a.email] = { role: a.role, password };
    console.log(`Created: ${a.role} ${a.email}`);
  }

  fs.writeFileSync(credsFile, JSON.stringify(creds, null, 2));
  console.log("Credentials file: server/seed-credentials.local.json");
  await mongoose.disconnect();
})().catch(async (e) => {
  console.error("Seed failed:", e.message);
  await mongoose.disconnect();
  process.exit(1);
});
