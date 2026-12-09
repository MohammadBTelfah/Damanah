const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");
const dotenv = require("dotenv");
const helmet = require("helmet");
const { apiLimiter } = require("./middleware/rateLimiters");

dotenv.config();

const app = express();

// Render runs behind one proxy: needed for correct client IPs in rate limiting
app.set("trust proxy", 1);
app.use(helmet({
  contentSecurityPolicy: {
    useDefaults: true,
    directives: { "img-src": ["'self'", "data:", "https://res.cloudinary.com"] },
  },
  hsts: { maxAge: 31536000, includeSubDomains: true },
  crossOriginResourcePolicy: { policy: "cross-origin" },
}));

// ============================================================
// 🔴 (1) التعديل الحاسم: إعداد مجلد الصور في البداية
// ============================================================

// نستخدم __dirname لأن مجلد uploads موجود بجانب ملف index.js مباشرة

// ============================================================
// 🟢 (2) باقي الـ Middlewares تأتي بعد الصور
// ============================================================

app.use(cors({
  // Admin panel origins; set ADMIN_URL when the panel is hosted somewhere else
  origin: [...new Set(['http://localhost:3000', 'https://damanah-admin.vercel.app', process.env.ADMIN_URL].filter(Boolean).map((u) => String(u).replace(/\/+$/, "")))],
  credentials: true
}));
app.use(require("./middleware/lang"));
app.use(express.json({ limit: "1mb" }));
app.use("/api", apiLimiter);

// Routes imports
const ClientAuthRoutes = require("./routes/Auth/clientAuthRoutes");
const ContractorAuthRoutes = require("./routes/Auth/contractorAuthRoutes");
const AdminAuthRoutes = require("./routes/Auth/adminAuthRoutes");
const adminRoutes = require("./routes/admin/adminRoutes");
const projectRoutes = require("./routes/projectRoutes");
const contractorAccountRoutes = require("./routes/contractor/accountRoutes");
const clientAccountRoutes = require("./routes/client/accountRoutes");
const adminAccountRoutes = require("./routes/admin/accountRoutes");
const healthRoutes = require("./routes/healthRoutes");
const materialRoutes = require("./routes/materialRoutes");
const notificationRoutes = require("./routes/notificationRoutes");
const publicRoutes = require("./routes/publicRoutes");
const tipRoutes = require("./routes/tipRoutes");
const contractRoutes = require("./routes/contractRoutes");

app.get("/", (req, res) => {
  res.json({ message: "Damanah API is running 🚀" });
});

// API routes
app.use("/api/health", healthRoutes);

app.use("/api/auth/client", ClientAuthRoutes);
app.use("/api/auth/contractor", ContractorAuthRoutes);
app.use("/api/auth/admin", AdminAuthRoutes);

// الترتيب: المحدد قبل العام
app.use("/api/admin/account", adminAccountRoutes);
app.use("/api/admin", adminRoutes);

app.use("/api/projects", projectRoutes);
app.use("/api/contractor/account", contractorAccountRoutes);
app.use("/api/client/account", clientAccountRoutes);
app.use("/api/materials", materialRoutes);

app.use("/api/notifications", notificationRoutes);
app.use("/api/public", publicRoutes);
app.use("/api/tips", tipRoutes);
app.use("/api/contracts", contractRoutes);
app.use("/api/reviews", require("./routes/reviewRoutes"));
app.use("/api/chats", require("./routes/chatRoutes"));
app.use("/api/disputes", require("./routes/disputeRoutes"));

// Unknown routes and errors: JSON, no stack traces
app.use((req, res) => res.status(404).json({ message: "Not found" }));
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err?.name === "MulterError") {
    const status = err.code === "LIMIT_FILE_SIZE" ? 413 : 400;
    return res.status(status).json({ message: err.code === "LIMIT_FILE_SIZE" ? "File is too large" : "Upload failed" });
  }
  if (err?.type === "entity.too.large") return res.status(413).json({ message: "Request is too large" });
  if (err?.type === "entity.parse.failed") return res.status(400).json({ message: "Invalid JSON" });
  if (/format|file type/i.test(err?.message || "")) return res.status(400).json({ message: "Unsupported file type" });
  console.error("Unhandled error:", err);
  return res.status(500).json({ message: "Server error" });
});

// MongoDB connection
const PORT = process.env.PORT || 5000;
const HOST = "0.0.0.0";
const MONGO_URI = process.env.MONGO_URI;

app.listen(PORT, HOST, () => {
  console.log(`🚀 Server running on http://${HOST}:${PORT}`);
});

mongoose
  .connect(MONGO_URI)
  .then(() => {
    console.log("✅ MongoDB Connected");
  })
  .catch((err) => {
    console.error("❌ MongoDB connection error:", err.message);
  });