// Client reviews of contractors: one per completed project.
const mongoose = require("mongoose");
const Review = require("../models/Review");
const Project = require("../models/Project");
const Contractor = require("../models/Contractor");
const Notification = require("../models/Notification");
const { logActivity } = require("../utils/activity");

const validId = (id) => mongoose.Types.ObjectId.isValid(id);
const same = (a, b) => String(a?._id ?? a) === String(b?._id ?? b);
const r1 = (n) => Math.round(n * 10) / 10;

// Recomputes the contractor's average from all their reviews (no drift from incremental maths).
async function refreshRating(contractorId) {
  const [agg] = await Review.aggregate([
    { $match: { contractor: new mongoose.Types.ObjectId(String(contractorId)) } },
    { $group: { _id: null, avg: { $avg: "$overall" }, count: { $sum: 1 } } },
  ]);
  await Contractor.updateOne({ _id: contractorId }, { ratingAvg: agg ? r1(agg.avg) : 0, ratingCount: agg?.count ?? 0 });
}

// POST /api/reviews/project/:id  (the project's client, after completion)
exports.createReview = async (req, res) => {
  try {
    const { id } = req.params;
    if (!validId(id)) return res.status(404).json({ message: "Project not found" });
    const project = await Project.findById(id).select("owner contractor status title").lean();
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!same(project.owner, req.user._id)) return res.status(403).json({ message: "Only the client of this project can review it" });
    if (project.status !== "completed" || !project.contractor) {
      return res.status(400).json({ message: "You can review the contractor once the project is completed" });
    }
    if (await Review.exists({ project: id })) return res.status(409).json({ message: "You already reviewed this project" });

    const { quality, timeliness, value, comment } = req.body;
    const review = await Review.create({
      project: id,
      client: req.user._id,
      contractor: project.contractor,
      quality,
      timeliness,
      value,
      overall: r1((quality + timeliness + value) / 3),
      comment,
    });
    await refreshRating(project.contractor);

    try {
      await Notification.create({
        user: project.contractor, userModel: "Contractor", title: "New review",
        body: `The client rated your work on "${project.title}" ${review.overall}/5.`,
        type: "review_created", projectId: id, read: false,
      });
    } catch (_) {}
    await logActivity({ project: id, user: req.user, action: "review_created", message: `${review.overall}/5` });

    return res.status(201).json({ message: "Thanks for your review", review });
  } catch (err) {
    if (err?.code === 11000) return res.status(409).json({ message: "You already reviewed this project" });
    console.error("createReview error:", err);
    return res.status(500).json({ message: "Review failed" });
  }
};

// GET /api/reviews/project/:id  (client or contractor of the project) -> { review | null }
exports.getProjectReview = async (req, res) => {
  try {
    const { id } = req.params;
    if (!validId(id)) return res.status(404).json({ message: "Project not found" });
    const project = await Project.findById(id).select("owner contractor").lean();
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!same(project.owner, req.user._id) && !same(project.contractor, req.user._id)) {
      return res.status(403).json({ message: "Forbidden" });
    }
    const review = await Review.findOne({ project: id }).lean();
    return res.json({ review });
  } catch (err) {
    console.error("getProjectReview error:", err);
    return res.status(500).json({ message: "Could not load the review" });
  }
};

// GET /api/reviews/contractor/:id  (any signed-in user) -> summary + latest reviews
exports.getContractorReviews = async (req, res) => {
  try {
    const { id } = req.params;
    if (!validId(id)) return res.status(404).json({ message: "Contractor not found" });
    const contractor = await Contractor.findById(id).select("name ratingAvg ratingCount completedProjects").lean();
    if (!contractor) return res.status(404).json({ message: "Contractor not found" });

    const reviews = await Review.find({ contractor: id })
      .sort({ createdAt: -1 })
      .limit(50)
      .populate("client", "name")
      .populate("project", "title")
      .lean();
    const avg = (k) => (reviews.length ? r1(reviews.reduce((s, r) => s + r[k], 0) / reviews.length) : 0);

    return res.json({
      summary: {
        ratingAvg: contractor.ratingAvg,
        ratingCount: contractor.ratingCount,
        completedProjects: contractor.completedProjects,
        quality: avg("quality"),
        timeliness: avg("timeliness"),
        value: avg("value"),
      },
      reviews: reviews.map((r) => ({
        _id: r._id,
        overall: r.overall,
        quality: r.quality,
        timeliness: r.timeliness,
        value: r.value,
        comment: r.comment,
        createdAt: r.createdAt,
        clientName: r.client?.name ? r.client.name.split(" ")[0] : "Client", // first name only
        projectTitle: r.project?.title ?? "",
      })),
    });
  } catch (err) {
    console.error("getContractorReviews error:", err);
    return res.status(500).json({ message: "Could not load reviews" });
  }
};
