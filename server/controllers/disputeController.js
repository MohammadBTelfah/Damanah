const Dispute = require("../models/Dispute");
const Contract = require("../models/Contract");
require("../models/Project"); // populated below
require("../models/Client");
require("../models/Contractor");
const Notification = require("../models/Notification");
const { logActivity } = require("../utils/activity");

const OPEN = ["open", "in_review"];
const MAX_OPEN_PER_PROJECT = 3;
const REASON_TEXT = { quality: "Work quality", delay: "Delay", payment: "Payment", scope: "Scope of work", other: "Other" };

const notify = (user, userModel, title, body, projectId) =>
  Notification.create({ user, userModel, title, body, type: "dispute", projectId }).catch(() => {});

// Which side of this dispute the user is on, or null
const sideOf = (d, user) => {
  if (user.role === "client" && String(d.client?._id ?? d.client) === String(user._id)) return "client";
  if (user.role === "contractor" && String(d.contractor?._id ?? d.contractor) === String(user._id)) return "contractor";
  return null;
};

const shape = (d) => ({
  _id: d._id,
  project: d.project,
  milestoneId: d.milestoneId,
  milestoneTitle: d.milestoneTitle,
  openedByRole: d.openedByRole,
  reason: d.reason,
  description: d.description,
  status: d.status,
  resolution: d.resolution,
  resolvedAt: d.resolvedAt,
  comments: (d.comments || []).map((c) => ({ _id: c._id, byRole: c.byRole, text: c.text, createdAt: c.createdAt })),
  client: d.client,
  contractor: d.contractor,
  createdAt: d.createdAt,
  updatedAt: d.updatedAt,
});

// POST /api/disputes  {projectId, reason, description, milestoneId?}
exports.open = async (req, res) => {
  try {
    const { projectId, reason, description, milestoneId } = req.body;
    const contract = await Contract.findOne({ project: projectId }).populate("project", "title");
    if (!contract) return res.status(404).json({ message: "Disputes can be opened only on a project with a contract" });

    const role = req.user.role;
    const mine = role === "client" ? contract.client : contract.contractor;
    if (String(mine) !== String(req.user._id)) return res.status(403).json({ message: "You are not part of this contract" });

    let milestoneTitle = null;
    if (milestoneId) {
      const m = (contract.milestones || []).find((x) => String(x._id) === String(milestoneId));
      if (!m) return res.status(400).json({ message: "That stage is not in the contract" });
      milestoneTitle = m.title;
    }

    const openCount = await Dispute.countDocuments({ project: projectId, status: { $in: OPEN } });
    if (openCount >= MAX_OPEN_PER_PROJECT) {
      return res.status(409).json({ message: "This project already has open disputes. Wait for the admin to review them" });
    }

    const d = await Dispute.create({
      project: projectId,
      contract: contract._id,
      client: contract.client,
      contractor: contract.contractor,
      milestoneId: milestoneId || null,
      milestoneTitle,
      openedByRole: role,
      reason,
      description,
    });

    const title = contract.project?.title || "your project";
    const peerIsClient = role === "contractor";
    await notify(
      peerIsClient ? contract.client : contract.contractor,
      peerIsClient ? "Client" : "Contractor",
      "A dispute was opened",
      `${REASON_TEXT[reason]} on "${title}"${milestoneTitle ? `, stage "${milestoneTitle}"` : ""}. The Damanah team will review it`,
      projectId
    );
    await logActivity({ project: projectId, contract: contract._id, user: req.user, action: "dispute_opened", message: `Dispute opened: ${REASON_TEXT[reason]}` });

    return res.status(201).json({ dispute: shape(d) });
  } catch (err) {
    console.error("dispute open:", err);
    return res.status(500).json({ message: "Could not open the dispute" });
  }
};

// GET /api/disputes/project/:projectId
exports.forProject = async (req, res) => {
  try {
    const key = req.user.role === "client" ? "client" : "contractor";
    const list = await Dispute.find({ project: req.params.projectId, [key]: req.user._id }).sort({ createdAt: -1 }).lean();
    return res.json({ disputes: list.map(shape) });
  } catch (err) {
    console.error("dispute list:", err);
    return res.status(500).json({ message: "Could not load disputes" });
  }
};

async function addComment(req, res, byRole) {
  const d = await Dispute.findById(req.params.id).populate("project", "title");
  if (!d) return res.status(404).json({ message: "Dispute not found" });
  if (byRole !== "admin" && sideOf(d, req.user) !== byRole) return res.status(404).json({ message: "Dispute not found" });
  if (!OPEN.includes(d.status)) return res.status(409).json({ message: "This dispute is closed" });
  if (d.comments.length >= 200) return res.status(409).json({ message: "Too many comments on this dispute" });

  d.comments.push({ byRole, by: req.user._id, text: req.body.text });
  await d.save();

  const title = d.project?.title || "your project";
  const who = byRole === "admin" ? "The Damanah team" : byRole === "client" ? "The client" : "The contractor";
  if (byRole !== "client") await notify(d.client, "Client", "New reply on a dispute", `${who} replied on "${title}"`, d.project?._id);
  if (byRole !== "contractor") await notify(d.contractor, "Contractor", "New reply on a dispute", `${who} replied on "${title}"`, d.project?._id);

  return res.status(201).json({ dispute: shape(d) });
}

// POST /api/disputes/:id/comments  {text}
exports.comment = async (req, res) => {
  try {
    return await addComment(req, res, req.user.role);
  } catch (err) {
    console.error("dispute comment:", err);
    return res.status(500).json({ message: "Could not add the reply" });
  }
};

/* ---------- Admin ---------- */

// GET /api/admin/disputes?status=open
exports.adminList = async (req, res) => {
  try {
    const status = String(req.query.status || "");
    const filter = ["open", "in_review", "resolved", "rejected"].includes(status) ? { status } : {};
    const list = await Dispute.find(filter)
      .sort({ createdAt: -1 })
      .limit(200)
      .populate("project", "title status")
      .populate("client", "name email phone")
      .populate("contractor", "name email phone")
      .lean();
    return res.json({ disputes: list.map(shape) });
  } catch (err) {
    console.error("admin disputes:", err);
    return res.status(500).json({ message: "Could not load disputes" });
  }
};

// GET /api/admin/disputes/:id
exports.adminGet = async (req, res) => {
  try {
    const d = await Dispute.findById(req.params.id)
      .populate("project", "title status")
      .populate("client", "name email phone")
      .populate("contractor", "name email phone")
      .populate("contract", "agreedPrice status milestones.title milestones.amount milestones.status")
      .lean();
    if (!d) return res.status(404).json({ message: "Dispute not found" });
    return res.json({ dispute: { ...shape(d), contract: d.contract } });
  } catch (err) {
    console.error("admin dispute:", err);
    return res.status(500).json({ message: "Could not load the dispute" });
  }
};

// PATCH /api/admin/disputes/:id  {status, resolution?}
exports.adminUpdate = async (req, res) => {
  try {
    const { status, resolution } = req.body;
    const d = await Dispute.findById(req.params.id).populate("project", "title");
    if (!d) return res.status(404).json({ message: "Dispute not found" });
    if (!OPEN.includes(d.status)) return res.status(409).json({ message: "This dispute is already closed" });

    const closing = status === "resolved" || status === "rejected";
    if (closing && !resolution) return res.status(400).json({ message: "Write the decision before closing" });

    d.status = status;
    if (closing) {
      d.resolution = resolution;
      d.resolvedBy = req.user._id;
      d.resolvedAt = new Date();
    }
    await d.save();

    const title = d.project?.title || "your project";
    const head = closing ? (status === "resolved" ? "Dispute resolved" : "Dispute closed") : "Dispute under review";
    const body = closing ? `"${title}": ${resolution.slice(0, 160)}` : `The Damanah team is reviewing the dispute on "${title}"`;
    await notify(d.client, "Client", head, body, d.project?._id);
    await notify(d.contractor, "Contractor", head, body, d.project?._id);
    if (closing) {
      await logActivity({ project: d.project?._id, contract: d.contract, user: req.user, action: "dispute_resolved", message: `${head}: ${resolution}` });
    }

    return res.json({ dispute: shape(d) });
  } catch (err) {
    console.error("admin dispute update:", err);
    return res.status(500).json({ message: "Could not update the dispute" });
  }
};

// POST /api/admin/disputes/:id/comments  {text}
exports.adminComment = async (req, res) => {
  try {
    return await addComment(req, res, "admin");
  } catch (err) {
    console.error("admin dispute comment:", err);
    return res.status(500).json({ message: "Could not add the reply" });
  }
};
