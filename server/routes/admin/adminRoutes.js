const express = require("express");
const router = express.Router();

router.get("/health", (req, res) => {
  return res.json({ ok: true, service: "admin" });
});

// ✅ بعدها الحماية لباقي المسارات
const {
  getAllUsers,
  getUserById,
  updateUserByAdmin,
  deleteUserByAdmin,
  toggleUserActiveStatus,
  getPendingIdentities,
  updateIdentityStatus,
  getPendingContractors,
  updateContractorStatus,
  getUserIdentityDetails,
  getInactiveUsers,
  activateUserManually,
} = require("../../controllers/adminController");

const { protect, adminOnly, verifiedAndActive } = require("../../middleware/authMiddleWare");
const { validate } = require("../../middleware/validate");

router.use(protect);
router.use(adminOnly);
router.use(verifiedAndActive);

/* Users */
router.get("/users", getAllUsers);
router.get("/users/inactive", getInactiveUsers);          // ✅ NEW
router.patch("/users/:role/:id/activate", activateUserManually); // ✅ NEW

router.get("/users/:role/:id", getUserById);
router.patch("/users/:role/:id", validate("adminUserUpdate"), updateUserByAdmin);
router.delete("/users/:role/:id", deleteUserByAdmin);
router.patch("/users/:role/:id/toggle-active", toggleUserActiveStatus);

/* Identity */
router.get("/users/pending-identity", getPendingIdentities);
router.get("/users/:role/:id/identity", getUserIdentityDetails);
router.patch("/users/:role/:id/identity-status", updateIdentityStatus);

/* Contractors */
router.get("/contractors/pending", getPendingContractors);

// Pricing: labour rates, price history, re-estimating open projects
const pricing = require("../../controllers/pricingController");
router.get("/pricing/labour", pricing.getLabour);
router.put("/pricing/labour", validate("labourRates"), pricing.updateLabour);
router.get("/pricing/history", pricing.getHistory);
router.post("/pricing/reestimate", validate("reestimate"), pricing.reestimate);
router.patch("/contractors/:id/status", updateContractorStatus);

/* Dashboard and disputes */
const { getDashboard } = require("../../controllers/adminDashboardController");
const disputes = require("../../controllers/disputeController");
const disputeId = (req, res, next) =>
  /^[a-f\d]{24}$/i.test(req.params.id) ? next() : res.status(404).json({ message: "Dispute not found" });

router.get("/dashboard", getDashboard);
router.get("/disputes", disputes.adminList);
router.get("/disputes/:id", disputeId, disputes.adminGet);
router.patch("/disputes/:id", disputeId, validate("disputeUpdate"), disputes.adminUpdate);
router.post("/disputes/:id/comments", disputeId, validate("disputeComment"), disputes.adminComment);

module.exports = router;
