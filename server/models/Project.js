// models/Project.js
const mongoose = require("mongoose");

const projectSchema = new mongoose.Schema(
  {
    owner: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Client",
      required: true,
    },

    contractor: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Contractor",
      default: null,
    },

    title: { type: String, required: true },
    description: { type: String, default: "" },
    location: { type: String, default: "" },

    area: { type: Number }, // مساحة الطابق الواحد (م²)
    floors: { type: Number },
    plotArea: { type: Number, default: null }, // مساحة الأرض (لحساب الانترلوك)
    finishingLevel: { type: String, default: "basic" },

    buildingType: {
      type: String,
      enum: ["House", "villa", "commercial"],
      default: "House",
    },

    // =============================
    // Status
    // =============================
    status: {
      type: String,
      enum: ["draft", "open", "in_progress", "completed", "cancelled"],
      default: "draft",
    },

    planFile: { type: String, default: null },

    // شكل موحّد من utils/planAnalysis.js (normalizePlanAnalysis)
    planAnalysis: { type: mongoose.Schema.Types.Mixed, default: null },

    // =============================
    // Program Estimation (مرجع فقط)
    // =============================
    estimation: {
      items: [
        {
          name: String,
          quantity: Number,
          unit: String,
          pricePerUnit: Number,
          total: Number,
          materialId: String,
          variantKey: String,
          variantLabel: String, // أضفته لضمان عرض اسم النوع (Basic/Premium)
          category: String,
          basis: String, // طريقة الحساب (للعرض والتدقيق)
        },
      ],
      totalCost: { type: Number, default: 0 }, // materials only
      labour: {
        items: [{ _id: false, trade: String, label: String, quantity: Number, unit: String, rate: Number, total: Number }],
        total: { type: Number, default: 0 },
      },
      labourCost: { type: Number, default: 0 },
      grandTotal: { type: Number, default: 0 }, // materials + labour
      currency: { type: String, default: "JOD" },
      finishingLevel: { type: String, default: "basic" },
      // إضافة metadata لتخزين تفاصيل الحسابات النهائية للرجوع إليها
      metadata: mongoose.Schema.Types.Mixed 
    },

    // =============================
    // ✅ السعر المتفق عليه
    // =============================
    agreedPrice: {
      type: Number,
      default: null,
    },

    // =============================
    // ✅ العرض المقبول (snapshot)
    // =============================
    acceptedOffer: {
      contractor: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "Contractor",
      },
      price: Number,
      message: String,
      durationMonths: Number,
      offerId: mongoose.Schema.Types.ObjectId,
      acceptedAt: Date,
    },

    isSaved: { type: Boolean, default: false },

    sharedWith: [
      {
        type: mongoose.Schema.Types.ObjectId,
        refPath: "sharedWithModel",
      },
    ],
    sharedWithModel: {
      type: String,
      enum: ["Contractor"],
      default: "Contractor",
    },

    // =============================
    // Offers
    // =============================
    offers: [
      {
        contractor: {
          type: mongoose.Schema.Types.ObjectId,
          ref: "Contractor",
          required: true,
        },
        price: { type: Number, required: true },
        message: { type: String, default: "" },
        durationMonths: { type: Number, default: null, min: 1, max: 120 }, // contractor's promised completion time
        status: {
          type: String,
          enum: ["pending", "accepted", "rejected"],
          default: "pending",
        },
        createdAt: { type: Date, default: Date.now },
      },
    ],
  },
  { timestamps: true }
);

module.exports = mongoose.model("Project", projectSchema);