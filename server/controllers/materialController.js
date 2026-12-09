const Material = require("../models/Material");

// =======================
// إضافة Material
// =======================
const PriceChange = require("../models/PriceChange");

// Records added, removed and re-priced variants. Never blocks the save.
async function logPriceChanges(before, after, adminId) {
  try {
    const old = new Map((before?.variants || []).map((v) => [v.key, v]));
    const now = new Map((after?.variants || []).map((v) => [v.key, v]));
    const rows = [];
    const base = { kind: "material", material: after?._id || before?._id, name: (after || before).name, unit: (after || before).unit, admin: adminId };
    for (const [k, v] of now) {
      const o = old.get(k);
      if (!o || Number(o.pricePerUnit) !== Number(v.pricePerUnit))
        rows.push({ ...base, variantKey: k, variantLabel: v.label, oldPrice: o ? Number(o.pricePerUnit) : null, newPrice: Number(v.pricePerUnit) });
    }
    for (const [k, o] of old) if (!now.has(k)) rows.push({ ...base, variantKey: k, variantLabel: o.label, oldPrice: Number(o.pricePerUnit), newPrice: null });
    if (rows.length) await PriceChange.insertMany(rows);
  } catch (e) {
    console.error("logPriceChanges:", e.message);
  }
}

exports.createMaterial = async (req, res) => {
  try {
    const material = await Material.create(req.body);
    await logPriceChanges(null, material, req.user?._id);
    res.status(201).json(material);
  } catch (err) {
    console.error("materialController:", err);
    res.status(400).json({ message: "Invalid data" });
  }
};

// =======================
// جلب كل Materials
// =======================
exports.getMaterials = async (req, res) => {
  try {
    const materials = await Material.find().sort({ createdAt: -1 });
    res.json(materials);
  } catch (err) {
    console.error("materialController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// =======================
// جلب Material واحد
// =======================
exports.getMaterialById = async (req, res) => {
  try {
    const material = await Material.findById(req.params.id);
    if (!material)
      return res.status(404).json({ message: "Material not found" });

    res.json(material);
  } catch (err) {
    console.error("materialController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// =======================
// تحديث Material
// =======================
exports.updateMaterial = async (req, res) => {
  try {
    const before = await Material.findById(req.params.id).lean();
    if (!before) return res.status(404).json({ message: "Material not found" });
    const material = await Material.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
    await logPriceChanges(before, material, req.user?._id);
    res.json(material);
  } catch (err) {
    console.error("materialController:", err);
    res.status(400).json({ message: "Invalid data" });
  }
};

// =======================
// حذف Material
// =======================
exports.deleteMaterial = async (req, res) => {
  try {
    const removed = await Material.findByIdAndDelete(req.params.id);
    if (removed) await logPriceChanges(removed, { ...removed.toObject(), variants: [] }, req.user?._id);
    res.json({ message: "Material deleted" });
  } catch (err) {
    console.error("materialController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

exports.bulkInsertMaterials = async (req, res) => {
  try {
    if (!Array.isArray(req.body)) {
      return res.status(400).json({ message: "Body must be an array" });
    }
    const inserted = await Material.insertMany(req.body, { ordered: false });
    res.status(201).json({ count: inserted.length, inserted });
  } catch (err) {
    console.error("materialController:", err);
    res.status(400).json({ message: "Invalid data" });
  }
};
