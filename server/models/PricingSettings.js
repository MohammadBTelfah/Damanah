const mongoose = require("mongoose");

// Single document (key "default") holding admin-editable pricing inputs.
const pricingSettingsSchema = new mongoose.Schema(
  {
    key: { type: String, default: "default", unique: true },
    // Labour rate per trade, JOD per unit of work (see utils/boq.js LABOUR_TRADES)
    labourRates: { type: Map, of: Number, default: {} },
    updatedBy: { type: mongoose.Schema.Types.ObjectId, ref: "Admin" },
  },
  { timestamps: true }
);

module.exports = mongoose.model("PricingSettings", pricingSettingsSchema);
