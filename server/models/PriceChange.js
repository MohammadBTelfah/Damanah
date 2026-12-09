const mongoose = require("mongoose");

// One row per price change an admin makes: a material variant or a labour rate.
const priceChangeSchema = new mongoose.Schema(
  {
    kind: { type: String, enum: ["material", "labour"], required: true },
    material: { type: mongoose.Schema.Types.ObjectId, ref: "Material", default: null },
    name: { type: String, required: true }, // material name or trade label
    variantKey: { type: String, default: null },
    variantLabel: { type: String, default: null },
    unit: { type: String, default: null },
    oldPrice: { type: Number, default: null }, // null: newly added
    newPrice: { type: Number, default: null }, // null: removed
    admin: { type: mongoose.Schema.Types.ObjectId, ref: "Admin" },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);
priceChangeSchema.index({ createdAt: -1 });

module.exports = mongoose.model("PriceChange", priceChangeSchema);
