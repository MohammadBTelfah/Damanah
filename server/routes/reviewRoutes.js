const express = require("express");
const router = express.Router();
const { protect } = require("../middleware/authMiddleWare");
const { validate } = require("../middleware/validate");
const reviews = require("../controllers/reviewController");

const clientOnly = (req, res, next) =>
  req.user?.role === "client" ? next() : res.status(403).json({ message: "Clients only" });

router.post("/project/:id", protect, clientOnly, validate("review"), reviews.createReview);
router.get("/project/:id", protect, reviews.getProjectReview);
router.get("/contractor/:id", protect, reviews.getContractorReviews);

module.exports = router;
