const Client = require("../models/Client");
const Contractor = require("../models/Contractor");
const Project = require("../models/Project");
const Contract = require("../models/Contract");
const Material = require("../models/Material");
const PriceChange = require("../models/PriceChange");
const ActivityLog = require("../models/ActivityLog");
const Dispute = require("../models/Dispute");
const { detectCategory } = require("../utils/boq");

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const r2 = (x) => Math.round(x * 100) / 100;

// Price of one variant at time t, from today's price and its change history (oldest first).
// Returns null when the variant did not exist then.
function priceAt(current, changes, t) {
  let lastBefore = null;
  let firstAfter = null;
  for (const c of changes) {
    if (c.createdAt <= t) lastBefore = c;
    else if (!firstAfter) firstAfter = c;
  }
  if (lastBefore) return lastBefore.newPrice;
  if (firstAfter) return firstAfter.oldPrice;
  return current;
}

// Average price of a category's variants at each month end, last 6 months
function buildTrend(materials, history) {
  const byVariant = new Map();
  for (const h of history) {
    if (h.kind !== "material" || !h.material) continue;
    const k = `${h.material}|${h.variantKey}`;
    if (!byVariant.has(k)) byVariant.set(k, []);
    byVariant.get(k).push(h);
  }
  const now = new Date();
  const points = [];
  for (let i = 5; i >= 0; i--) {
    const end = i === 0 ? now : new Date(now.getFullYear(), now.getMonth() - i + 1, 0, 23, 59, 59);
    const point = { name: MONTHS[end.getMonth()] };
    for (const cat of ["steel", "cement"]) {
      const prices = [];
      for (const m of materials.filter((x) => detectCategory(x) === cat)) {
        const keys = new Set((m.variants || []).map((v) => v.key));
        for (const v of m.variants || []) {
          const p = priceAt(v.pricePerUnit, byVariant.get(`${m._id}|${v.key}`) || [], end);
          if (p !== null && p !== undefined) prices.push(p);
        }
        // variants removed since then still count for that month
        for (const [k, list] of byVariant) {
          const [mid, vkey] = k.split("|");
          if (mid !== String(m._id) || keys.has(vkey)) continue;
          const p = priceAt(null, list, end);
          if (p !== null && p !== undefined) prices.push(p);
        }
      }
      point[cat] = prices.length ? r2(prices.reduce((s, p) => s + p, 0) / prices.length) : null;
    }
    points.push(point);
  }
  return points;
}

const ACTION_TEXT = {
  offer_sent: "sent an offer",
  offer_updated: "updated an offer",
  offer_accepted: "accepted an offer",
  offer_rejected: "rejected an offer",
  contract_created: "contract created",
  milestone_submitted: "submitted a stage",
  milestone_approved: "approved a stage",
  milestone_rejected: "asked for changes on a stage",
  milestone_paid: "recorded a payment",
  project_completed: "completed the project",
  project_cancelled: "cancelled the project",
  review_added: "left a review",
  dispute_opened: "opened a dispute",
  dispute_resolved: "dispute closed",
};

// GET /api/admin/dashboard
exports.getDashboard = async (req, res) => {
  try {
    const since30 = new Date(Date.now() - 30 * 24 * 3600 * 1000);

    const [
      clients, contractors, pendingContractors, materials, projectGroups, offerAgg,
      contracts, openDisputes, history, recentLogs, recentPrices, newUsers,
    ] = await Promise.all([
      Client.countDocuments(),
      Contractor.countDocuments(),
      Contractor.countDocuments({ contractorStatus: "pending" }),
      Material.find().lean(),
      Project.aggregate([{ $group: { _id: "$status", n: { $sum: 1 } } }]),
      Project.aggregate([{ $project: { n: { $size: { $ifNull: ["$offers", []] } } } }, { $group: { _id: null, n: { $sum: "$n" } } }]),
      Contract.find({ status: { $in: ["active", "completed"] } }).select("status agreedPrice milestones.amount milestones.status").lean(),
      Dispute.countDocuments({ status: { $in: ["open", "in_review"] } }),
      PriceChange.find({ kind: "material" }).sort({ createdAt: 1 }).lean(),
      ActivityLog.find().sort({ createdAt: -1 }).limit(8).populate("project", "title").lean(),
      PriceChange.find().sort({ createdAt: -1 }).limit(5).populate("admin", "name").lean(),
      Contractor.find({ createdAt: { $gte: since30 } }).sort({ createdAt: -1 }).limit(3).select("name createdAt").lean(),
    ]);

    const projects = { draft: 0, open: 0, in_progress: 0, completed: 0, cancelled: 0 };
    for (const g of projectGroups) if (g._id in projects) projects[g._id] = g.n;

    let contractValue = 0;
    let paidValue = 0;
    for (const c of contracts) {
      contractValue += Number(c.agreedPrice) || 0;
      for (const m of c.milestones || []) if (m.status === "paid") paidValue += Number(m.amount) || 0;
    }

    // Ticker: average variant price now vs 30 days ago, for materials with a change in that window
    const ticker = materials.slice(0, 40).map((m) => {
      const variants = m.variants || [];
      if (!variants.length) return null;
      const now = variants.reduce((s, v) => s + v.pricePerUnit, 0) / variants.length;
      const then = variants
        .map((v) => priceAt(v.pricePerUnit, history.filter((h) => String(h.material) === String(m._id) && h.variantKey === v.key), since30))
        .filter((p) => p !== null && p !== undefined);
      const before = then.length ? then.reduce((s, p) => s + p, 0) / then.length : now;
      return { name: m.name, unit: m.unit, price: r2(now), changePct: before > 0 ? r2(((now - before) / before) * 100) : 0 };
    }).filter(Boolean);
    ticker.sort((a, b) => Math.abs(b.changePct) - Math.abs(a.changePct));

    const recent = [
      ...recentLogs.map((l) => ({
        kind: "activity",
        text: `${l.project?.title ? `"${l.project.title}": ` : ""}${l.message || ACTION_TEXT[l.action] || l.action}`,
        at: l.createdAt,
      })),
      ...recentPrices.map((p) => ({
        kind: "price",
        text: `${p.admin?.name || "An admin"} ${p.newPrice === null ? "removed" : p.oldPrice === null ? "added" : "changed"} ${p.name}${p.variantLabel ? ` (${p.variantLabel})` : ""}${p.oldPrice !== null && p.newPrice !== null ? `: ${p.oldPrice} → ${p.newPrice} JOD` : ""}`,
        at: p.createdAt,
      })),
      ...newUsers.map((u) => ({ kind: "user", text: `New contractor: ${u.name}`, at: u.createdAt })),
    ]
      .sort((a, b) => new Date(b.at) - new Date(a.at))
      .slice(0, 8);

    return res.json({
      counts: {
        clients,
        contractors,
        pendingContractors,
        materials: materials.length,
        projects,
        offers: offerAgg[0]?.n || 0,
        activeContracts: contracts.filter((c) => c.status === "active").length,
        completedContracts: contracts.filter((c) => c.status === "completed").length,
        contractValue: r2(contractValue),
        paidValue: r2(paidValue),
        openDisputes,
      },
      ticker: ticker.slice(0, 6),
      priceTrend: buildTrend(materials, history),
      recent,
    });
  } catch (err) {
    console.error("admin dashboard:", err);
    return res.status(500).json({ message: "Could not load the dashboard" });
  }
};

exports._test = { priceAt, buildTrend };
