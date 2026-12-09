const mongoose = require("mongoose");

// A problem raised by the client or the contractor on a project with a contract.
// Both sides and the admin add comments; only the admin closes it.
const commentSchema = new mongoose.Schema(
  {
    byRole: { type: String, enum: ["client", "contractor", "admin"], required: true },
    by: { type: mongoose.Schema.Types.ObjectId, required: true },
    text: { type: String, required: true, maxlength: 2000 },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

const disputeSchema = new mongoose.Schema(
  {
    project: { type: mongoose.Schema.Types.ObjectId, ref: "Project", required: true },
    contract: { type: mongoose.Schema.Types.ObjectId, ref: "Contract", default: null },
    client: { type: mongoose.Schema.Types.ObjectId, ref: "Client", required: true },
    contractor: { type: mongoose.Schema.Types.ObjectId, ref: "Contractor", required: true },
    milestoneId: { type: mongoose.Schema.Types.ObjectId, default: null }, // the stage it is about, if any
    milestoneTitle: { type: String, default: null },
    openedByRole: { type: String, enum: ["client", "contractor"], required: true },
    reason: { type: String, enum: ["quality", "delay", "payment", "scope", "other"], required: true },
    description: { type: String, required: true, maxlength: 2000 },
    status: { type: String, enum: ["open", "in_review", "resolved", "rejected"], default: "open" },
    resolution: { type: String, default: "", maxlength: 2000 }, // the admin's decision, shown to both sides
    resolvedBy: { type: mongoose.Schema.Types.ObjectId, ref: "Admin", default: null },
    resolvedAt: { type: Date, default: null },
    comments: { type: [commentSchema], default: [] },
  },
  { timestamps: true }
);
disputeSchema.index({ status: 1, createdAt: -1 });
disputeSchema.index({ project: 1, createdAt: -1 });

module.exports = mongoose.model("Dispute", disputeSchema);
