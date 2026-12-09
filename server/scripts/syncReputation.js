// Recomputes every contractor's completedProjects / ratingAvg / ratingCount from the data.
// Safe to run any time: node scripts/syncReputation.js
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const mongoose = require("mongoose");

(async () => {
  await mongoose.connect(process.env.MONGO_URI);
  const db = mongoose.connection.db;
  const done = await db.collection("projects").aggregate([{ $match: { status: "completed", contractor: { $ne: null } } }, { $group: { _id: "$contractor", n: { $sum: 1 } } }]).toArray();
  const rated = await db.collection("reviews").aggregate([{ $group: { _id: "$contractor", a: { $avg: "$overall" }, n: { $sum: 1 } } }]).toArray();
  const doneBy = new Map(done.map((d) => [String(d._id), d.n]));
  const rateBy = new Map(rated.map((r) => [String(r._id), r]));
  const all = await db.collection("contractors").find({}, { projection: { _id: 1 } }).toArray();
  for (const { _id } of all) {
    const r = rateBy.get(String(_id));
    await db.collection("contractors").updateOne({ _id }, { $set: {
      completedProjects: doneBy.get(String(_id)) ?? 0,
      ratingAvg: r ? Math.round(r.a * 10) / 10 : 0,
      ratingCount: r?.n ?? 0,
    } });
  }
  console.log(`synced ${all.length} contractors`);
  await mongoose.disconnect();
})();
