const mongoose = require("mongoose");

// One conversation per (project, contractor): the project's client and that contractor.
const conversationSchema = new mongoose.Schema(
  {
    project: { type: mongoose.Schema.Types.ObjectId, ref: "Project", required: true },
    client: { type: mongoose.Schema.Types.ObjectId, ref: "Client", required: true },
    contractor: { type: mongoose.Schema.Types.ObjectId, ref: "Contractor", required: true },
    lastMessage: {
      text: { type: String, default: "" },
      senderRole: { type: String, enum: ["client", "contractor", null], default: null },
      at: { type: Date, default: null },
    },
    // Messages each side has not opened yet
    unread: {
      client: { type: Number, default: 0 },
      contractor: { type: Number, default: 0 },
    },
  },
  { timestamps: true }
);
conversationSchema.index({ project: 1, contractor: 1 }, { unique: true });
conversationSchema.index({ client: 1, updatedAt: -1 });
conversationSchema.index({ contractor: 1, updatedAt: -1 });

module.exports = mongoose.model("Conversation", conversationSchema);
