const express = require("express");
const router = express.Router();

const projectController = require("../controllers/projectController");
const flow = require("../controllers/projectFlowController");
const {
  protect,
  clientOnly,
  contractorOnly,
} = require("../middleware/authMiddleWare");

// ✅ التعديل 1: استدعاء الأداة المناسبة (uploadPlan)
// نستخدمها لأنها تدعم رفع الصور والملفات (PDF) وهو المناسب للمخططات
const { uploadPlan } = require("../utils/upload");// ================================
// ✅ Contractor routes (لازم قبل :projectId)
// ================================
router.get(
  "/contractor/available",
  protect,
  contractorOnly,
  projectController.getAvailableProjectsForContractor
);

router.get(
  "/contractor/my",
  protect,
  contractorOnly,
  projectController.getMyProjectsForContractor
);

// ================================
// Client routes
// ================================
router.post("/", protect, clientOnly, projectController.createProject);
router.get("/my", protect, clientOnly, projectController.getMyProjects);
router.get("/open", protect, contractorOnly, projectController.getOpenProjects);

// ✅ Contractors list for picker (client)
router.get(
  "/contractors/available",
  protect,
  clientOnly,
  projectController.getAvailableContractors
);

// ================================
// ✅ Project Actions
// ================================

// 🔥 NEW: Publish to all contractors
router.patch(
  "/:projectId/publish",
  protect,
  clientOnly,
  flow.publishProject
);

// Estimate / Save / Download / Share / Assign
router.post("/:id/estimate", protect, clientOnly, projectController.estimateProject);
router.patch("/:id/save", protect, clientOnly, projectController.saveProject);
router.get("/:id/estimate/download", protect, clientOnly, projectController.downloadEstimate);
router.post("/:id/share", protect, clientOnly, flow.shareProject);
router.patch("/:id/assign", protect, clientOnly, flow.assignContractor);
router.patch("/:id/cancel", protect, clientOnly, flow.cancelProject);

// ================================
// Offers
// ================================
router.post(
  "/:projectId/offers",
  protect,
  contractorOnly,
  flow.createOffer
);

router.get(
  "/contractor/my-offers",
  protect,
  contractorOnly,
  projectController.getContractorMyOffers
);

router.get(
  "/:projectId/offers",
  protect,
  clientOnly,
  projectController.getProjectOffers
);

router.patch(
  "/:projectId/offers/:offerId/accept",
  protect,
  clientOnly,
  flow.acceptOffer
);

router.patch(
  "/:projectId/offers/:offerId/reject",
  protect,
  clientOnly, // ✅ أضفنا هذا للتأكد أن العميل فقط هو من يرفض
  flow.rejectOffer
);
// ================================
// Plan analyze
// ================================
router.post(
  "/plan/analyze",
  protect,
  clientOnly,
  // ✅ التعديل 2: استخدام uploadPlan بدلاً من upload
  uploadPlan.single("planFile"),
  projectController.analyzePlanOnly
);

router.get(
  "/my-contractors",  // ✅ الصحيح: بدون تكرار clients
  protect,
  clientOnly,
  projectController.getMyContractors
);

// ... (تأكد أنك تضعه قبل الراوتات التي تحتوي على :id لتجنب التضارب)
router.get("/client/recent-offers", protect, projectController.getClientRecentOffers);


router.get("/:projectId", protect, projectController.getProjectById);

router.patch('/:id/status', protect, contractorOnly, flow.updateProjectStatus);

module.exports = router;