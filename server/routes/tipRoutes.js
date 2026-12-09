const express = require("express");
const router = express.Router();
const tipController = require("../controllers/tipController");
const { protect, adminOnly, verifiedAndActive } = require("../middleware/authMiddleWare");
const { validate } = require("../middleware/validate");

router.get("/", tipController.getAllTips);
// Tips are shown to every user, so only an admin may add them
router.post("/", protect, adminOnly, verifiedAndActive, validate("tip"), tipController.createTip);

module.exports = router;
