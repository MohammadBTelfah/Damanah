// =====================================================================
// Project lifecycle: publish / direct request / offers / accept / reject /
// cancel / complete. One place for the rules.
//
//   draft ──publish──────────────► open (public: any verified contractor may offer)
//   draft ──assign(contractor)───► open (direct request: only that contractor may offer)
//   open  ──client accepts offer─► in_progress (other pending offers rejected)
//   open  ──client rejects offer─► open (public)  |  draft (direct request, contractor unassigned)
//   draft/open/in_progress ──client cancels──► cancelled
//   in_progress ──contractor: completed (contract required) / cancelled
//   completed, cancelled: final
// =====================================================================
const mongoose = require("mongoose");
const { forContractor } = require("../utils/projectView");
const Project = require("../models/Project");
const Contract = require("../models/Contract");
const Contractor = require("../models/Contractor");
const Notification = require("../models/Notification");
const { logActivity } = require("../utils/activity");
const { issueContract } = require("./contractController");

const MAX_PRICE = 100_000_000; // JOD
const MAX_MESSAGE = 1000;

const same = (a, b) => String(a?._id ?? a) === String(b?._id ?? b);
const validId = (id) => mongoose.Types.ObjectId.isValid(id);

async function notify(user, userModel, title, body, type, projectId) {
  try {
    await Notification.create({ user, userModel, title, body, type, projectId, read: false });
  } catch (e) {
    console.error(`notification ${type} failed:`, e.message);
  }
}

// Loads the project and checks the caller owns it. Returns null after responding on failure.
async function loadOwnedProject(req, res, id) {
  if (!validId(id)) {
    res.status(404).json({ message: "Project not found" });
    return null;
  }
  const project = await Project.findById(id);
  if (!project) {
    res.status(404).json({ message: "Project not found" });
    return null;
  }
  if (!same(project.owner, req.user._id)) {
    res.status(403).json({ message: "Not owner of this project" });
    return null;
  }
  return project;
}

async function loadEligibleContractor(id) {
  if (!validId(id)) return { error: [404, "Contractor not found"] };
  const c = await Contractor.findById(id).select("name isActive emailVerified contractorStatus").lean();
  if (!c) return { error: [404, "Contractor not found"] };
  if (!c.isActive || c.emailVerified === false || c.contractorStatus !== "verified") {
    return { error: [400, "Contractor is not verified or not active"] };
  }
  return { contractor: c };
}

const fail = (res, [status, message]) => res.status(status).json({ message });

// ---------------------------------------------------------------------
// PATCH /api/projects/:projectId/publish  (client) — open to all contractors
// ---------------------------------------------------------------------
exports.publishProject = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.projectId);
    if (!project) return;
    if (!["draft", "open"].includes(project.status)) {
      return res.status(400).json({ message: `Cannot publish a ${project.status} project` });
    }
    // A direct request becomes public: the previously requested contractor can still offer.
    project.status = "open";
    project.contractor = null;
    project.sharedWith = [];
    project.isSaved = true;
    await project.save();
    return res.json({ message: "Project published to all contractors", project });
  } catch (err) {
    console.error("publishProject error:", err);
    return res.status(500).json({ message: "Publish failed" });
  }
};

// ---------------------------------------------------------------------
// PATCH /api/projects/:id/assign  (client) — direct request to one contractor
// ---------------------------------------------------------------------
exports.assignContractor = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.id);
    if (!project) return;

    const hasPending = project.offers.some((o) => o.status === "pending");
    const canAssign =
      project.status === "draft" || (project.status === "open" && !project.contractor && !hasPending);
    if (!canAssign) {
      return res.status(400).json({
        message: "A contractor can only be requested for a draft project, or an open one without offers",
      });
    }

    const { contractor, error } = await loadEligibleContractor(req.body.contractorId);
    if (error) return fail(res, error);

    project.contractor = contractor._id;
    project.status = "open";
    project.isSaved = true;
    await project.save();

    await notify(contractor._id, "Contractor", "New project request",
      `You have a new client request for project "${project.title}".`, "contractor_assigned", project._id);

    return res.json({ message: "Contractor requested; project opened for their offer", project });
  } catch (err) {
    console.error("assignContractor error:", err);
    return res.status(500).json({ message: "Assign failed" });
  }
};

// ---------------------------------------------------------------------
// POST /api/projects/:id/share  (client) — let a contractor view the project
// ---------------------------------------------------------------------
exports.shareProject = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.id);
    if (!project) return;
    if (!["draft", "open"].includes(project.status)) {
      return res.status(400).json({ message: `Cannot share a ${project.status} project` });
    }
    const { contractor, error } = await loadEligibleContractor(req.body.contractorId);
    if (error) return fail(res, error);

    project.sharedWithModel = "Contractor";
    if (!project.sharedWith.some((id) => same(id, contractor._id))) project.sharedWith.push(contractor._id);
    await project.save();

    await notify(contractor._id, "Contractor", "Project shared",
      `A project was shared with you: "${project.title}".`, "project_shared", project._id);

    return res.json({ message: "Project shared", project });
  } catch (err) {
    console.error("shareProject error:", err);
    return res.status(500).json({ message: "Share failed" });
  }
};

// ---------------------------------------------------------------------
// POST /api/projects/:projectId/offers  (contractor) — create or update own offer
// ---------------------------------------------------------------------
exports.createOffer = async (req, res) => {
  try {
    const { projectId } = req.params;
    const price = Number(req.body.price);
    const message = String(req.body.message ?? "").trim().slice(0, MAX_MESSAGE);
    const durationMonths = req.body.durationMonths ?? null; // validated by the offer schema

    if (!Number.isFinite(price) || price <= 0 || price > MAX_PRICE) {
      return res.status(400).json({ message: "Enter a valid price" });
    }
    if (req.user.contractorStatus !== "verified") {
      return res.status(403).json({ message: "Your contractor account must be verified to send offers" });
    }
    if (!validId(projectId)) return res.status(404).json({ message: "Project not found" });

    const project = await Project.findById(projectId);
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (project.status !== "open") {
      return res.status(400).json({ message: "Offers are only allowed on open projects" });
    }
    if (project.contractor && !same(project.contractor, req.user._id)) {
      return res.status(403).json({ message: "This project was requested from another contractor" });
    }

    const existing = project.offers.find((o) => same(o.contractor, req.user._id));
    if (existing) {
      if (existing.status !== "pending") {
        return res.status(400).json({ message: "This offer can no longer be changed" });
      }
      existing.price = price;
      existing.message = message;
      existing.durationMonths = durationMonths;
      existing.createdAt = new Date();
      await project.save();
      await logActivity({ project, user: req.user, action: "offer_updated", message: `${price} JOD` });
      await notify(project.owner, "Client", "Offer updated",
        `A contractor updated their offer on "${project.title}".`, "offer_created", project._id);
      return res.status(200).json({ message: "Offer updated", project: forContractor(project, req.user._id) });
    }

    project.offers.push({ contractor: req.user._id, price, message, durationMonths });
    await project.save();
    await logActivity({ project, user: req.user, action: "offer_sent", message: `${price} JOD` });
    await notify(project.owner, "Client", "New offer received",
      `A contractor submitted an offer on "${project.title}".`, "offer_created", project._id);
    return res.status(201).json({ message: "Offer submitted", project: forContractor(project, req.user._id) });
  } catch (err) {
    console.error("createOffer error:", err);
    return res.status(500).json({ message: "Offer failed" });
  }
};

// ---------------------------------------------------------------------
// PATCH /api/projects/:projectId/offers/:offerId/accept  (client)
// ---------------------------------------------------------------------
exports.acceptOffer = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.projectId);
    if (!project) return;
    if (project.status !== "open") {
      return res.status(400).json({ message: `Cannot accept offers on a ${project.status} project` });
    }
    const offer = validId(req.params.offerId) ? project.offers.id(req.params.offerId) : null;
    if (!offer) return res.status(404).json({ message: "Offer not found" });
    if (offer.status !== "pending") {
      return res.status(400).json({ message: `This offer is already ${offer.status}` });
    }

    const losers = [];
    project.offers.forEach((o) => {
      if (same(o._id, offer._id)) o.status = "accepted";
      else if (o.status === "pending") {
        o.status = "rejected";
        losers.push(o.contractor);
      }
    });
    project.contractor = offer.contractor;
    project.status = "in_progress";
    project.agreedPrice = offer.price;
    project.acceptedOffer = {
      contractor: offer.contractor,
      price: offer.price,
      message: offer.message || "",
      durationMonths: offer.durationMonths ?? null,
      offerId: offer._id,
      acceptedAt: new Date(),
    };
    await project.save();

    await logActivity({ project, user: req.user, action: "offer_accepted", message: `${offer.price} JOD` });
    // The contract (stages + PDF) is created right away. If that fails the accept still
    // stands and the contractor can create it from the project page.
    let contract = null;
    try {
      contract = await issueContract(project, req.user);
    } catch (e) {
      console.error("auto contract failed:", e.message);
    }

    await notify(offer.contractor, "Contractor", "Offer accepted",
      contract
        ? `Your offer for "${project.title}" was accepted. The contract is ready.`
        : `Your offer for "${project.title}" was accepted. Please create the contract now.`,
      "offer_accepted", project._id);
    for (const c of losers) {
      await notify(c, "Contractor", "Offer not selected",
        `The client chose another offer for "${project.title}".`, "offer_rejected", project._id);
    }

    return res.json({
      message: contract ? "Offer accepted. The contract is ready." : "Offer accepted. The contractor will create the contract.",
      project,
      contractId: contract?._id ?? null,
    });
  } catch (err) {
    console.error("acceptOffer error:", err);
    return res.status(500).json({ message: "Accept failed" });
  }
};

// ---------------------------------------------------------------------
// PATCH /api/projects/:projectId/offers/:offerId/reject  (client)
// Rejects ONE offer. The project stays open; a direct request goes back to draft.
// ---------------------------------------------------------------------
exports.rejectOffer = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.projectId);
    if (!project) return;
    if (project.status !== "open") {
      return res.status(400).json({ message: `Cannot reject offers on a ${project.status} project` });
    }
    const offer = validId(req.params.offerId) ? project.offers.id(req.params.offerId) : null;
    if (!offer) return res.status(404).json({ message: "Offer not found" });
    if (offer.status !== "pending") {
      return res.status(400).json({ message: `This offer is already ${offer.status}` });
    }

    offer.status = "rejected";
    const wasDirectRequest = project.contractor && same(project.contractor, offer.contractor);
    if (wasDirectRequest) {
      project.contractor = null;
      project.status = "draft";
    }
    await project.save();

    await logActivity({ project, user: req.user, action: "offer_rejected", message: `${offer.price} JOD` });
    await notify(offer.contractor, "Contractor", "Offer rejected",
      `Your offer for "${project.title}" was rejected.`, "offer_rejected", project._id);

    return res.json({
      message: wasDirectRequest
        ? "Offer rejected. You can request another contractor or publish the project."
        : "Offer rejected. The project is still open for other offers.",
      project,
    });
  } catch (err) {
    console.error("rejectOffer error:", err);
    return res.status(500).json({ message: "Reject failed" });
  }
};

// ---------------------------------------------------------------------
// PATCH /api/projects/:id/cancel  (client)
// ---------------------------------------------------------------------
exports.cancelProject = async (req, res) => {
  try {
    const project = await loadOwnedProject(req, res, req.params.id);
    if (!project) return;
    if (!["draft", "open", "in_progress"].includes(project.status)) {
      return res.status(400).json({ message: `Project is already ${project.status}` });
    }

    const toNotify = new Set();
    project.offers.forEach((o) => {
      if (o.status === "pending") {
        o.status = "rejected";
        toNotify.add(String(o.contractor));
      }
    });
    if (project.contractor) toNotify.add(String(project.contractor));
    project.status = "cancelled";
    await project.save();
    await Contract.updateMany({ project: project._id, status: { $in: ["pending", "active"] } }, { status: "cancelled" });
    await logActivity({ project, user: req.user, action: "project_cancelled" });

    for (const c of toNotify) {
      await notify(c, "Contractor", "Project cancelled",
        `The client cancelled "${project.title}".`, "project_cancelled", project._id);
    }
    return res.json({ message: "Project cancelled", project });
  } catch (err) {
    console.error("cancelProject error:", err);
    return res.status(500).json({ message: "Cancel failed" });
  }
};

// ---------------------------------------------------------------------
// PATCH /api/projects/:id/status  (assigned contractor) — completed | cancelled
// ---------------------------------------------------------------------
const CONTRACTOR_TRANSITIONS = { in_progress: ["completed", "cancelled"] };

exports.updateProjectStatus = async (req, res) => {
  try {
    const { id } = req.params;
    const next = String(req.body.status || "");
    if (!validId(id)) return res.status(404).json({ message: "Project not found" });

    const project = await Project.findById(id);
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!same(project.contractor, req.user._id)) {
      return res.status(403).json({ message: "Only the assigned contractor can change the status" });
    }
    if (project.status === next) return res.json({ message: "Status unchanged", project: forContractor(project, req.user._id) });

    const allowed = CONTRACTOR_TRANSITIONS[project.status] || [];
    if (!allowed.includes(next)) {
      return res.status(400).json({ message: `Cannot change status from ${project.status} to ${next}` });
    }

    const contract = await Contract.findOne({ project: project._id, status: { $in: ["pending", "active"] } });
    if (next === "completed" && !contract) {
      return res.status(400).json({ message: "Create the contract before completing the project" });
    }
    if (next === "completed" && contract.milestones.some((m) => !["approved", "paid"].includes(m.status))) {
      return res.status(400).json({ message: "Every stage must be approved by the client first" });
    }

    project.status = next;
    await project.save();
    if (contract) {
      contract.status = next === "completed" ? "completed" : "cancelled";
      if (next === "completed" && !contract.endDate) contract.endDate = new Date();
      await contract.save();
    }

    await notify(project.owner, "Client",
      next === "completed" ? "Project completed" : "Project cancelled by contractor",
      `"${project.title}" is now ${next}.`, `project_${next}`, project._id);
    await logActivity({ project, contract, user: req.user, action: `project_${next}` });
    if (next === "completed") await Contractor.updateOne({ _id: project.contractor }, { $inc: { completedProjects: 1 } });

    return res.json({ message: "Status updated", project: forContractor(project, req.user._id) });
  } catch (err) {
    console.error("updateProjectStatus error:", err);
    return res.status(500).json({ message: "Status update failed" });
  }
};
