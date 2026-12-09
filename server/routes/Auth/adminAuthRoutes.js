const router = require("express").Router();
const { validate } = require("../../middleware/validate");
const { loginLimiter, registerLimiter, emailLimiter } = require("../../middleware/rateLimiters");
const adminAuth = require("../../controllers/Auth/adminauthcontroller");

// ✅ NEW: استدعاء إعدادات Cloudinary بدلاً من الـ Multer المحلي
const { uploadProfileImage } = require("../../utils/upload");
/* ================== ROUTES (NO AUTH) ================== */

router.post("/register", registerLimiter, adminAuth.requireAdminSecret, uploadProfileImage.single("profileImage"), adminAuth.register);
router.post("/login", loginLimiter, validate("login"), adminAuth.login);

// email verification
router.get("/verify-email/:token", adminAuth.verifyEmail);
router.post("/resend-verification", emailLimiter, validate("resendVerification"), adminAuth.resendVerificationEmail);

module.exports = router;