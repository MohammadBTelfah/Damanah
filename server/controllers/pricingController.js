const PricingSettings = require("../models/PricingSettings");
const PriceChange = require("../models/PriceChange");
const Project = require("../models/Project");
const Notification = require("../models/Notification");
const { LABOUR_TRADES, loadLabourRates, generateBoqForProject } = require("../utils/boq");

// GET /api/admin/pricing/labour
exports.getLabour = async (req, res) => {
  try {
    const rates = await loadLabourRates();
    return res.json({
      trades: LABOUR_TRADES.map((t) => ({ key: t.key, label: t.label, unit: t.unit, rate: rates[t.key], defaultRate: t.rate })),
    });
  } catch (err) {
    console.error("getLabour error:", err);
    return res.status(500).json({ message: "Could not load labour rates" });
  }
};

// PUT /api/admin/pricing/labour  { rates: { structure: 50, ... } }
exports.updateLabour = async (req, res) => {
  try {
    const before = await loadLabourRates();
    const doc = (await PricingSettings.findOne({ key: "default" })) || new PricingSettings({ key: "default" });
    const changes = [];
    for (const t of LABOUR_TRADES) {
      const next = req.body.rates[t.key];
      if (next === undefined || next === before[t.key]) continue;
      doc.labourRates.set(t.key, next);
      changes.push({ kind: "labour", name: t.label, variantKey: t.key, unit: t.unit, oldPrice: before[t.key], newPrice: next, admin: req.user._id });
    }
    doc.updatedBy = req.user._id;
    await doc.save();
    if (changes.length) await PriceChange.insertMany(changes);
    return res.json({ message: changes.length ? "Labour rates saved" : "Nothing changed", changed: changes.length });
  } catch (err) {
    console.error("updateLabour error:", err);
    return res.status(500).json({ message: "Could not save labour rates" });
  }
};

// GET /api/admin/pricing/history?limit=100
exports.getHistory = async (req, res) => {
  try {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 100, 1), 300);
    const rows = await PriceChange.find().sort({ createdAt: -1 }).limit(limit).populate("admin", "name email").lean();
    return res.json({ history: rows });
  } catch (err) {
    console.error("getHistory error:", err);
    return res.status(500).json({ message: "Could not load price history" });
  }
};

const selectionsOf = (project) =>
  (project.estimation?.items || [])
    .filter((i) => i.materialId && i.variantKey)
    .map((i) => ({ materialId: String(i.materialId), variantKey: String(i.variantKey) }));

// POST /api/admin/pricing/reestimate  { dryRun?: boolean }
// Re-prices estimates of projects still collecting offers (draft or open) with today's prices.
// In-progress and finished projects keep the estimate their contract was based on.
exports.reestimate = async (req, res) => {
  try {
    const dryRun = req.body?.dryRun === true;
    const projects = await Project.find({ status: { $in: ["draft", "open"] }, "estimation.items.0": { $exists: true } });
    const labourRates = await loadLabourRates();
    const results = [];
    for (const p of projects) {
      const before = p.estimation.grandTotal || p.estimation.totalCost || 0;
      try {
        const est = await generateBoqForProject(p, { selections: selectionsOf(p), buildingType: p.buildingType, labourRates });
        if (est.error) continue;
        const after = est.grandTotal;
        const pct = before > 0 ? Math.round(((after - before) / before) * 1000) / 10 : null;
        results.push({ projectId: p._id, title: p.title, status: p.status, before, after, changePct: pct });
        if (dryRun || Math.abs(after - before) < 0.01) continue;
        p.estimation = est;
        await p.save();
        if (pct !== null && Math.abs(pct) >= 1) {
          await Notification.create({
            user: p.owner,
            userModel: "Client",
            title: "Your estimate was updated",
            body: `Material and labour prices changed. "${p.title}" is now ${after.toLocaleString("en-US")} JOD (${pct > 0 ? "+" : ""}${pct}%).`,
            type: "estimate_updated",
            projectId: p._id,
          }).catch(() => {});
        }
      } catch (e) {
        results.push({ projectId: p._id, title: p.title, status: p.status, error: e.message });
      }
    }
    const changed = results.filter((r) => !r.error && Math.abs((r.after ?? 0) - (r.before ?? 0)) >= 0.01).length;
    return res.json({ dryRun, checked: projects.length, changed, results });
  } catch (err) {
    console.error("reestimate error:", err);
    return res.status(500).json({ message: "Could not update estimates" });
  }
};
