const Tip = require("../models/Tip");

exports.getAllTips = async (req, res) => {
  try {
    const tips = await Tip.find().sort({ createdAt: -1 });
    return res.json(tips);
  } catch (err) {
    console.error("getAllTips error:", err);
    return res.status(500).json({ message: "Could not load tips" });
  }
};
// إضافة نصيحة جديدة
exports.createTip = async (req, res) => {
  try {
    const { title, subtitle, content, imageUrl, category } = req.body;
    const tip = new Tip({ title, subtitle, content, imageUrl, category });
    await tip.save();
    return res.status(201).json(tip);
  } catch (err) {
    console.error("createTip error:", err);
    return res.status(400).json({ message: "Could not save the tip" });
  }
};