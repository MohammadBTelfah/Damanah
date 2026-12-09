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

// Public read; writes are admin-only
router.get("/", getMaterials);
router.get("/:id", getMaterialById);
router.post("/", protect, adminOnly, createMaterial);
router.put("/:id", protect, adminOnly, updateMaterial);
router.delete("/:id", protect, adminOnly, deleteMaterial);
router.post("/bulk", protect, adminOnly, bulkInsertMaterials);

module.exports = router;
