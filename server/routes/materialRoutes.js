const express = require("express");
const router = express.Router();

const {
  createMaterial,
  getMaterials,
  getMaterialById,
  updateMaterial,
  deleteMaterial,
  bulkInsertMaterials
} = require("../controllers/materialController");

const { protect, adminOnly } = require("../middleware/authMiddleWare");
const { validate } = require("../middleware/validate");

// Public read; writes are admin-only
router.get("/", getMaterials);
router.get("/:id", getMaterialById);
router.post("/", protect, adminOnly, validate("material"), createMaterial);
router.put("/:id", protect, adminOnly, validate("material"), updateMaterial);
router.delete("/:id", protect, adminOnly, deleteMaterial);
router.post("/bulk", protect, adminOnly, validate("materialBulk"), bulkInsertMaterials);

module.exports = router;
