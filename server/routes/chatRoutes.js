const express = require("express");
const router = express.Router();
const chat = require("../controllers/chatController");
const { protect } = require("../middleware/authMiddleWare");
const { validate } = require("../middleware/validate");
const { chatSendLimiter, pollLimiter } = require("../middleware/rateLimiters");

// Clients and contractors only
const partiesOnly = (req, res, next) =>
  ["client", "contractor"].includes(req.user?.role) ? next() : res.status(403).json({ message: "Clients and contractors only" });

const checkId = (req, res, next) =>
  /^[a-f\d]{24}$/i.test(req.params.id) ? next() : res.status(404).json({ message: "Conversation not found" });

router.use(protect, partiesOnly);

router.get("/", chat.listMine);
router.get("/unread-count", pollLimiter, chat.unreadCount);
router.post("/open", validate("chatOpen"), chat.open);
router.get("/:id/messages", checkId, pollLimiter, chat.messages);
router.post("/:id/messages", checkId, chatSendLimiter, validate("chatMessage"), chat.send);

module.exports = router;
