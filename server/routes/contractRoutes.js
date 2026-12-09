const express = require("express");
const router = express.Router();
const { validate } = require("../middleware/validate");

// انتبه: عندك هنا authMiddleware (مش authMiddleWare)
// خليها زي مشروعك الحالي
const { protect } = require("../middleware/authMiddleWare");
const contractController = require("../controllers/contractController");
const progress = require("../controllers/progressController");
const { uploadProgressPhotos } = require("../utils/upload");

// GET /api/contracts
router.get("/", protect, contractController.getMyContracts);

// GET /api/contracts/:id
router.get("/:id", protect, contractController.getContractById);

// ✅ NEW: POST /api/contracts (Create + Generate PDF)
router.post("/", protect, validate("createContract"), contractController.createContract);

// ✅ NEW: GET /api/contracts/:id/pdf (Download/Preview PDF)
router.get("/:id/pdf", protect, contractController.getContractPdf);

// Payment stages
router.post("/:id/milestones/:mid/submit", protect, uploadProgressPhotos.array("photos", 6), validate("milestoneNote"), progress.submitMilestone);
router.patch("/:id/milestones/:mid/approve", protect, validate("milestoneNote"), progress.approveMilestone);
router.patch("/:id/milestones/:mid/reject", protect, validate("milestoneReject"), progress.rejectMilestone);
router.patch("/:id/milestones/:mid/paid", protect, progress.markMilestonePaid);

module.exports = router;
