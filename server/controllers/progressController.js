// =====================================================================
// Contract progress: payment stages (milestones), progress photos and the
// activity log. Rules:
//   - only an ACTIVE contract can move
//   - the contractor submits a pending/rejected stage with at least one photo
//   - the client approves or rejects a submitted stage, then records payment
//   - stages are done in order: a stage can be submitted once every earlier one is approved/paid
// =====================================================================
const mongoose = require("mongoose");
const Contract = require("../models/Contract");
const ActivityLog = require("../models/ActivityLog");
const Notification = require("../models/Notification");
const Project = require("../models/Project");
const { logActivity } = require("../utils/activity");
const { t } = require("../utils/i18n");

const same = (a, b) => String(a?._id ?? a) === String(b?._id ?? b);
const validId = (id) => mongoose.Types.ObjectId.isValid(id);
const DONE = ["approved", "paid"];

async function notify(user, userModel, title, body, type, projectId) {
  try {
    await Notification.create({ user, userModel, title, body, type, projectId, read: false });
  } catch (e) {
    console.error(`notification ${type} failed:`, e.message);
  }
}

// Loads the contract + stage and checks the caller's side. Responds and returns null on failure.
async function load(req, res, side) {
  const { id, mid } = req.params;
  if (!validId(id) || !validId(mid)) {
    res.status(404).json({ message: "Not found" });
    return null;
  }
  const contract = await Contract.findById(id);
  if (!contract) {
    res.status(404).json({ message: "Contract not found" });
    return null;
  }
  const party = side === "client" ? contract.client : contract.contractor;
  if (req.user.role !== side || !same(party, req.user._id)) {
    res.status(403).json({ message: `Only the ${side} of this contract can do this` });
    return null;
  }
  if (contract.status !== "active") {
    res.status(400).json({ message: `The contract is ${contract.status}` });
    return null;
  }
  const milestone = contract.milestones.id(mid);
  if (!milestone) {
    res.status(404).json({ message: "Stage not found" });
    return null;
  }
  return { contract, milestone };
}

const titleOf = async (contract) => (await Project.findById(contract.project).select("title").lean())?.title || "your project";

// POST /api/contracts/:id/milestones/:mid/submit  (contractor, multipart: photos[], note)
exports.submitMilestone = async (req, res) => {
  try {
    const ctx = await load(req, res, "contractor");
    if (!ctx) return;
    const { contract, milestone } = ctx;

    if (!["pending", "rejected"].includes(milestone.status)) {
      return res.status(400).json({ message: `This stage is already ${milestone.status}` });
    }
    const idx = contract.milestones.findIndex((m) => same(m._id, milestone._id));
    if (contract.milestones.slice(0, idx).some((m) => !DONE.includes(m.status))) {
      return res.status(400).json({ message: "Finish the earlier stages first" });
    }
    const files = req.files || [];
    if (!files.length && !milestone.photos.length) {
      return res.status(400).json({ message: "Add at least one photo of the work" });
    }

    milestone.photos.push(...files.map((f) => ({ url: f.path })));
    milestone.contractorNote = String(req.body.note ?? "").trim().slice(0, 1000);
    milestone.clientNote = "";
    milestone.status = "submitted";
    milestone.submittedAt = new Date();
    await contract.save();

    const title = await titleOf(contract);
    await notify(contract.client, "Client", "Stage ready for review",
      `"${milestone.title}" on "${title}" is ready for your review.`, "milestone_submitted", contract.project);
    await logActivity({ project: contract.project, contract, user: req.user, action: "milestone_submitted",
      message: `${milestone.title} submitted with ${milestone.photos.length} photo(s)` });

    return res.json({ message: "Stage submitted", contract });
  } catch (err) {
    console.error("submitMilestone error:", err);
    return res.status(500).json({ message: "Submit failed" });
  }
};

// PATCH /api/contracts/:id/milestones/:mid/approve  (client)
exports.approveMilestone = async (req, res) => {
  try {
    const ctx = await load(req, res, "client");
    if (!ctx) return;
    const { contract, milestone } = ctx;
    if (milestone.status !== "submitted") {
      return res.status(400).json({ message: "Only a submitted stage can be approved" });
    }
    milestone.status = "approved";
    milestone.approvedAt = new Date();
    milestone.clientNote = String(req.body.note ?? "").trim().slice(0, 1000);
    await contract.save();

    const title = await titleOf(contract);
    await notify(contract.contractor, "Contractor", "Stage approved",
      `The client approved "${milestone.title}" on "${title}".`, "milestone_approved", contract.project);
    await logActivity({ project: contract.project, contract, user: req.user, action: "milestone_approved",
      message: milestone.title });
    return res.json({ message: "Stage approved", contract });
  } catch (err) {
    console.error("approveMilestone error:", err);
    return res.status(500).json({ message: "Approve failed" });
  }
};

// PATCH /api/contracts/:id/milestones/:mid/reject  (client, { note } required)
exports.rejectMilestone = async (req, res) => {
  try {
    const ctx = await load(req, res, "client");
    if (!ctx) return;
    const { contract, milestone } = ctx;
    if (milestone.status !== "submitted") {
      return res.status(400).json({ message: "Only a submitted stage can be sent back" });
    }
    milestone.status = "rejected";
    milestone.clientNote = req.body.note;
    await contract.save();

    const title = await titleOf(contract);
    await notify(contract.contractor, "Contractor", "Stage sent back",
      `The client asked for changes on "${milestone.title}" for "${title}".`, "milestone_rejected", contract.project);
    await logActivity({ project: contract.project, contract, user: req.user, action: "milestone_rejected",
      message: `${milestone.title}: ${req.body.note}` });
    return res.json({ message: "Stage sent back to the contractor", contract });
  } catch (err) {
    console.error("rejectMilestone error:", err);
    return res.status(500).json({ message: "Reject failed" });
  }
};

// PATCH /api/contracts/:id/milestones/:mid/paid  (client records the payment it made)
exports.markMilestonePaid = async (req, res) => {
  try {
    const ctx = await load(req, res, "client");
    if (!ctx) return;
    const { contract, milestone } = ctx;
    if (milestone.status !== "approved") {
      return res.status(400).json({ message: "Approve the stage before recording its payment" });
    }
    milestone.status = "paid";
    milestone.paidAt = new Date();
    await contract.save();

    const title = await titleOf(contract);
    await notify(contract.contractor, "Contractor", "Payment recorded",
      `The client recorded ${milestone.amount} JOD for "${milestone.title}" on "${title}".`, "milestone_paid", contract.project);
    await logActivity({ project: contract.project, contract, user: req.user, action: "milestone_paid",
      message: `${milestone.title}: ${milestone.amount} JOD` });
    return res.json({ message: "Payment recorded", contract });
  } catch (err) {
    console.error("markMilestonePaid error:", err);
    return res.status(500).json({ message: "Could not record the payment" });
  }
};

// GET /api/projects/:id/activity  (the project's client or contractor)
exports.getProjectActivity = async (req, res) => {
  try {
    const { id } = req.params;
    if (!validId(id)) return res.status(404).json({ message: "Project not found" });
    const project = await Project.findById(id).select("owner contractor").lean();
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!same(project.owner, req.user._id) && !same(project.contractor, req.user._id)) {
      return res.status(403).json({ message: "Forbidden" });
    }
    const items = await ActivityLog.find({ project: id })
      .sort({ createdAt: -1 })
      .limit(200)
      .populate("actor", "name")
      .lean();
    return res.json({ activity: items.map((a) => (a.message ? { ...a, message: t(req, a.message) } : a)) });
  } catch (err) {
    console.error("getProjectActivity error:", err);
    return res.status(500).json({ message: "Could not load activity" });
  }
};
