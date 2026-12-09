const mongoose = require("mongoose");

const score = { type: Number, required: true, min: 1, max: 5 };

// One review per completed project, written by its client about its contractor.
const reviewSchema = new mongoose.Schema(
  {
    project: { type: mongoose.Schema.Types.ObjectId, ref: "Project", required: true, unique: true },
    client: { type: mongoose.Schema.Types.ObjectId, ref: "Client", required: true },
    contractor: { type: mongoose.Schema.Types.ObjectId, ref: "Contractor", required: true, index: true },
    quality: score,
    timeliness: score,
    value: score,
    overall: { type: Number, required: true, min: 1, max: 5 },
    comment: { type: String, default: "", maxlength: 1000 },
  },
  { timestamps: true }
);

module.exports = mongoose.model("Review", reviewSchema);
