const rateLimit = require("express-rate-limit");

exports.forgotPasswordLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 3,
  message: { message: "Too many OTP requests. Try again later." },
  standardHeaders: true,
  legacyHeaders: false,
});

exports.resetPasswordLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 8,
  message: { message: "Too many reset attempts. Try again later." },
  standardHeaders: true,
  legacyHeaders: false,
});
module.exports = exports;
const make = (windowMs, max, message, extra = {}) =>
  rateLimit({ windowMs, max, message: { message }, standardHeaders: true, legacyHeaders: false, ...extra });

// Whole API, per IP
exports.apiLimiter = make(15 * 60 * 1000, 600, "Too many requests. Try again later.");

// Login: per IP + email, only failed attempts count
exports.loginLimiter = make(15 * 60 * 1000, 10, "Too many login attempts. Try again in 15 minutes.", {
  skipSuccessfulRequests: true,
  keyGenerator: (req) =>
    `${rateLimit.ipKeyGenerator(req.ip)}|${String(req.body?.email || "").trim().toLowerCase()}`,
});

// Registration (uploads files) and verification e-mails
exports.registerLimiter = make(60 * 60 * 1000, 10, "Too many sign-up attempts. Try again later.");
exports.emailLimiter = make(60 * 60 * 1000, 5, "Too many e-mail requests. Try again later.");

// AI plan analysis costs money: per signed-in user
exports.aiLimiter = make(60 * 60 * 1000, 20, "Plan analysis limit reached. Try again in an hour.", {
  keyGenerator: (req) => String(req.user?._id || rateLimit.ipKeyGenerator(req.ip)),
});
