const mongoose = require("mongoose");

// Append-only record of what happened on a project, shown to both parties
// and usable as evidence in a dispute. Never updated or deleted by the API.
const activityLogSchema = new mongoose.Schema(
  {
    project: { type: mongoose.Schema.Types.ObjectId, ref: "Project", required: true, index: true },
    contract: { type: mongoose.Schema.Types.ObjectId, ref: "Contract", default: null },
    actor: { type: mongoose.Schema.Types.ObjectId, refPath: "actorModel", default: null },
    actorModel: { type: String, enum: ["Client", "Contractor", "Admin"], default: null },
    action: { type: String, required: true }, // e.g. offer_sent, milestone_approved
    message: { type: String, default: "", maxlength: 500 },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

module.exports = mongoose.model("ActivityLog", activityLogSchema);
