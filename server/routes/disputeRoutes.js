const express = require("express");
const router = express.Router();
const disputes = require("../controllers/disputeController");
const { protect } = require("../middleware/authMiddleWare");
const { validate } = require("../middleware/validate");
const { disputeLimiter } = require("../middleware/rateLimiters");

const partiesOnly = (req, res, next) =>
  ["client", "contractor"].includes(req.user?.role) ? next() : res.status(403).json({ message: "Clients and contractors only" });

const checkId = (name) => (req, res, next) =>
  /^[a-f\d]{24}$/i.test(req.params[name]) ? next() : res.status(404).json({ message: "Not found" });

router.use(protect, partiesOnly);

router.post("/", disputeLimiter, validate("disputeOpen"), disputes.open);
router.get("/project/:projectId", checkId("projectId"), disputes.forProject);
router.post("/:id/comments", checkId("id"), disputeLimiter, validate("disputeComment"), disputes.comment);

module.exports = router;
