const mongoose = require("mongoose");
const { signPrivateUrl } = require("../utils/privateAsset");

// A payment stage of the contract. Contractor submits it with photos;
// the client approves (or sends it back), then records the payment.
//   pending ──contractor submits──► submitted ──client approves──► approved ──client records payment──► paid
//                                    submitted ──client rejects──► rejected ──contractor resubmits──► submitted
const photoSchema = new mongoose.Schema(
  {
    url: { type: String, required: true, get: signPrivateUrl }, // private: signed link on read
    uploadedAt: { type: Date, default: Date.now },
  },
  { _id: false, toJSON: { getters: true }, toObject: { getters: true } }
);

const milestoneSchema = new mongoose.Schema(
  {
    title: { type: String, required: true, trim: true, maxlength: 80 },
    percent: { type: Number, required: true, min: 1, max: 100 },
    amount: { type: Number, required: true, min: 0 },
    status: {
      type: String,
      enum: ["pending", "submitted", "approved", "rejected", "paid"],
      default: "pending",
    },
    photos: { type: [photoSchema], default: [] },
    contractorNote: { type: String, default: "", maxlength: 1000 },
    clientNote: { type: String, default: "", maxlength: 1000 },
    submittedAt: { type: Date, default: null },
    approvedAt: { type: Date, default: null },
    paidAt: { type: Date, default: null },
  },
  { toJSON: { getters: true }, toObject: { getters: true } }
);

const contractSchema = new mongoose.Schema(
  {
    project: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Project", // ✅ تأكد أن موديل المشروع مسجل باسم "Project"
      required: true,
    },
    client: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Client", // ✅ تم التعديل من "client" إلى "Client" (أو "User" إذا كان العميل يستخدم موديل User)
      required: true,
    },
    contractor: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Contractor", // ✅ تم التعديل من "contractor" إلى "Contractor" ليطابق الموديل المسجل
      required: true,
    },

    agreedPrice: {
      type: Number,
      required: true,
    },

    durationMonths: {
      type: Number,
      default: null,
    },

    paymentTerms: {
      type: String,
      default: "",
    },

    projectDescription: {
      type: String,
      default: "",
    },

    materialsAndServices: {
      type: [String],
      default: [],
    },

    terms: {
      type: String,
      default: "",
    },

    status: {
      type: String,
      enum: ["pending", "active", "completed", "cancelled"],
      default: "active",
    },

    startDate: {
      type: Date,
      default: Date.now,
    },
    endDate: {
      type: Date,
      default: null,
    },

    milestones: { type: [milestoneSchema], default: [] },

    // Stored as the private Cloudinary URL; read as a short-lived download link
    contractFile: {
      type: String,
      default: null,
      get: signPrivateUrl,
    },
  },
  { timestamps: true, toJSON: { getters: true }, toObject: { getters: true } }
);

module.exports = mongoose.model("Contract", contractSchema);