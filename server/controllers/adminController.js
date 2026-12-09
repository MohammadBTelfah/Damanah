const Client = require("../models/Client");
const Contractor = require("../models/Contractor");
const Admin = require("../models/Admin");
const sendEmail = require("../utils/sendEmail");

/* ===================== Helpers ===================== */

function getBaseUrl(req) {
  return `${req.protocol}://${req.get("host")}`;
}

// ✅ FIX: تعديل الدالة لتدعم Cloudinary والملفات المحلية معاً
function toPublicUrls(doc, baseUrl) {
  const obj = doc.toObject();

  // دالة مساعدة صغيرة لتحديد نوع الرابط
  const formatUrl = (path) => {
    if (!path) return null;
    // إذا كان الرابط يبدأ بـ http (يعني Cloudinary)، رجعه كما هو
    if (path.startsWith("http")) return path;
    // إذا كان لا (ملف محلي قديم)، ادمجه مع رابط السيرفر
    return `${baseUrl}${path}`;
  };

  return {
    ...obj,
    profileImageUrl: formatUrl(obj.profileImage),
    identityDocumentUrl: formatUrl(obj.identityDocument),
    contractorDocumentUrl: formatUrl(obj.contractorDocument),
  };
}

function getModelByRole(role) {
  if (role === "client") return Client;
  if (role === "contractor") return Contractor;
  if (role === "admin") return Admin;
  return null;
}

// ✅ ensure email/phone is unique across ALL collections (excluding current user)
async function ensureUniqueAcrossAllExcept({ email, phone, excludeId }) {
  const queries = [];

  if (email) {
    queries.push(Client.findOne({ email, _id: { $ne: excludeId } }));
    queries.push(Contractor.findOne({ email, _id: { $ne: excludeId } }));
    queries.push(Admin.findOne({ email, _id: { $ne: excludeId } }));
  }

  if (phone) {
    queries.push(Client.findOne({ phone, _id: { $ne: excludeId } }));
    queries.push(Contractor.findOne({ phone, _id: { $ne: excludeId } }));
    queries.push(Admin.findOne({ phone, _id: { $ne: excludeId } }));
  }

  const results = await Promise.all(queries);
  const exists = results.find(Boolean);

  if (exists) {
    const err = new Error("Email or phone already used");
    err.statusCode = 409;
    throw err;
  }
}

/* ===================== Emails ===================== */

async function sendIdentityApprovedEmail(user) {
  await sendEmail({
    to: user.email,
    subject: "Your identity has been approved ✅",
    html: `
      <h2>Hello ${user.name},</h2>
      <p>Your identity has been <b>approved</b> ✅</p>
      <p>You can now use all features that require a verified identity.</p>
      <br />
      <p>— Damana Team</p>
    `,
  });
}

async function sendIdentityRejectedEmail(user) {
  await sendEmail({
    to: user.email,
    subject: "Your identity verification was rejected ❌",
    html: `
      <h2>Hello ${user.name},</h2>
      <p>Your identity verification was <b>rejected</b> ❌</p>
      <p>Please upload a clearer identity document and try again.</p>
      <br />
      <p>— Damana Team</p>
    `,
  });
}

async function sendContractorApprovedEmail(user) {
  await sendEmail({
    to: user.email,
    subject: "Your contractor account has been approved ✅",
    html: `
      <h2>Hello ${user.name},</h2>
      <p>Your contractor documents have been <b>approved</b> ✅</p>
      <p>You can now use your contractor dashboard.</p>
      <br />
      <p>— Damana Team</p>
    `,
  });
}

async function sendAccountActivatedEmail(user) {
  await sendEmail({
    to: user.email,
    subject: "Your account has been activated 🎉",
    html: `
      <h2>Hello ${user.name},</h2>
      <p>Your account has been manually <b>activated</b> by the administration 🎉</p>
      <p>You can now log in and use the platform.</p>
      <br />
      <p>— Damana Team</p>
    `,
  });
}

async function sendContractorRejectedEmail(user) {
  await sendEmail({
    to: user.email,
    subject: "Your contractor verification was rejected ❌",
    html: `
      <h2>Hello ${user.name},</h2>
      <p>Your contractor verification was <b>rejected</b> ❌</p>
      <p>Please upload valid/clear contractor documents and try again.</p>
      <br />
      <p>— Damana Team</p>
    `,
  });
}

/* ===================== Activation Logic ===================== */

function computeContractorActive(contractor) {
  // ✅ active only if email verified + statuses ok
  const identityOk =
    contractor.identityStatus === "verified" || contractor.identityStatus === "none";
  const contractorOk =
    contractor.contractorStatus === "verified" || contractor.contractorStatus === "none";

  return contractor.emailVerified === true && identityOk && contractorOk;
}

/* ===================== Users ===================== */

// GET /api/admin/users?role=client/contractor/admin (اختياري)
exports.getAllUsers = async (req, res) => {
  try {
    const role = req.query.role;

    if (role) {
      const Model = getModelByRole(role);
      if (!Model) return res.status(400).json({ message: "Invalid role" });

      const users = await Model.find({}).select("-password");
      const baseUrl = getBaseUrl(req);

      const mapped = users.map((u) => {
        const out = toPublicUrls(u, baseUrl);
        out.role = role;
        return out;
      });

      return res.json(mapped);
    }

    const [clients, contractors, admins] = await Promise.all([
      Client.find({}).select("-password"),
      Contractor.find({}).select("-password"),
      Admin.find({}).select("-password"),
    ]);

    const baseUrl = getBaseUrl(req);

    const result = [
      ...clients.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "client" })),
      ...contractors.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "contractor" })),
      ...admins.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "admin" })),
    ];

    return res.json(result);
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// GET /api/admin/users/:role/:id
exports.getUserById = async (req, res) => {
  try {
    const { role, id } = req.params;

    const Model = getModelByRole(role);
    if (!Model) return res.status(400).json({ message: "Invalid role" });

    const user = await Model.findById(id).select("-password");
    if (!user) return res.status(404).json({ message: "User not found" });

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(user, baseUrl);
    out.role = role;

    res.json(out);
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// PATCH /api/admin/users/:role/:id
exports.updateUserByAdmin = async (req, res) => {
  try {
    const { role, id } = req.params;
    const Model = getModelByRole(role);
    if (!Model) return res.status(400).json({ message: "Invalid role" });

    // Only these fields can be changed here (allowlist; validated by zod)
    const updates = {};
    for (const k of ["name", "email", "phone"]) if (req.body[k] !== undefined) updates[k] = req.body[k];

    // ✅ تحقق uniqueness عند تعديل email/phone
    if (updates.email || updates.phone) {
      await ensureUniqueAcrossAllExcept({
        email: updates.email,
        phone: updates.phone,
        excludeId: id,
      });
    }

    const user = await Model.findByIdAndUpdate(id, updates, { new: true }).select(
      "-password"
    );
    if (!user) return res.status(404).json({ message: "User not found" });

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(user, baseUrl);
    out.role = role;

    res.json({ message: "User updated", user: out });
  } catch (err) {
    console.error("adminController:", err);
    res.status(err.statusCode || 500).json({ message: err.statusCode ? err.message : "Server error" });
  }
};

// DELETE /api/admin/users/:role/:id
exports.deleteUserByAdmin = async (req, res) => {
  try {
    const { role, id } = req.params;
    const Model = getModelByRole(role);
    if (!Model) return res.status(400).json({ message: "Invalid role" });

    if (role === "admin" && req.user?.id?.toString() === id.toString()) {
      return res
        .status(400)
        .json({ message: "You cannot delete your own admin account" });
    }

    const user = await Model.findByIdAndDelete(id);
    if (!user) return res.status(404).json({ message: "User not found" });

    res.json({ message: "User deleted" });
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// PATCH /api/admin/users/:role/:id/toggle-active
exports.toggleUserActiveStatus = async (req, res) => {
  try {
    const { role, id } = req.params;
    const Model = getModelByRole(role);
    if (!Model) return res.status(400).json({ message: "Invalid role" });

    if (role === "admin" && req.user?.id?.toString() === id.toString()) {
      return res.status(400).json({ message: "You cannot disable your own admin account" });
    }

    const user = await Model.findById(id);
    if (!user) return res.status(404).json({ message: "User not found" });

    user.isActive = !user.isActive;
    await user.save();

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(user, baseUrl);
    out.role = role;

    res.json({ message: "User active status updated", user: out });
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

/* ===================== Identity ===================== */

// GET /api/admin/users/pending-identity
exports.getPendingIdentities = async (req, res) => {
  try {
    const [clients, contractors] = await Promise.all([
      Client.find({
        identityStatus: "pending",
        identityDocument: { $ne: null },
      }).select("-password"),

      Contractor.find({
        identityStatus: "pending",
        identityDocument: { $ne: null },
      }).select("-password"),
    ]);

    const baseUrl = getBaseUrl(req);

    const mapped = [
      ...clients.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "client" })),
      ...contractors.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "contractor" })),
    ];

    res.json(mapped);
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// PATCH /api/admin/users/:role/:id/identity-status
// body: { status: "verified" or "rejected", nationalId?: "..." }
exports.updateIdentityStatus = async (req, res) => {
  try {
    const { role, id } = req.params;

    if (!["client", "contractor"].includes(role)) {
      return res.status(400).json({
        message: "Identity exists only for client/contractor",
      });
    }

    const { status, nationalId } = req.body;
    if (!["verified", "rejected"].includes(status)) {
      return res.status(400).json({ message: "Invalid identity status" });
    }

    const Model = role === "client" ? Client : Contractor;

    const user = await Model.findById(id).select("-password");
    if (!user) return res.status(404).json({ message: "User not found" });

    const prevStatus = user.identityStatus;

    user.identityStatus = status;

    if (typeof nationalId === "string" && nationalId.trim().length > 0) {
      user.nationalId = nationalId.trim();
      user.identityExtractedAt = new Date();
      user.nationalIdConfidence = null;
    }

    // ✅ للمقاول: فعّل فقط إذا كل الشروط تمام
    if (role === "contractor") {
      user.isActive = computeContractorActive(user);
    }

    await user.save();

    // ✅ Send email only if status changed
    if (prevStatus !== status) {
      if (status === "verified") await sendIdentityApprovedEmail(user);
      if (status === "rejected") await sendIdentityRejectedEmail(user);
    }

    return res.json({ message: "Identity status updated", user });
  } catch (err) {
    console.error("adminController:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// GET /api/admin/users/:role/:id/identity
exports.getUserIdentityDetails = async (req, res) => {
  try {
    const { role, id } = req.params;

    if (!["client", "contractor"].includes(role)) {
      return res
        .status(400)
        .json({ message: "Identity exists only for client/contractor" });
    }

    const Model = role === "client" ? Client : Contractor;

    const user = await Model.findById(id).select("-password");
    if (!user) {
      return res.status(404).json({ message: "User not found" });
    }

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(user, baseUrl);

    // ✅ إضافة الأسماء بشكل واضح
    out.role = role;
    out.accountName = user.name; // اسم الحساب
    out.fullNameFromId = user.fullNameFromId || null; // الاسم الذي أدخله المستخدم من الهوية
    out.extractedName = user.identityData?.extractedName || null; // الاسم من OCR

    // ✅ اسم رسمي جاهز للاستخدام في الواجهة
    out.officialName =
      user.fullNameFromId ||
      user.identityData?.extractedName ||
      user.name;

    res.json(out);
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};


/* ===================== Contractors ===================== */

// GET /api/admin/contractors/pending
exports.getPendingContractors = async (req, res) => {
  try {
    const contractors = await Contractor.find({
      contractorStatus: "pending",
    }).select("-password");

    const baseUrl = getBaseUrl(req);
    const mapped = contractors.map((u) => ({
      ...toPublicUrls(u, baseUrl),
      role: "contractor",
    }));

    res.json(mapped);
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};

// PATCH /api/admin/contractors/:id/status
// body: { status: "verified" or "rejected" }
exports.updateContractorStatus = async (req, res) => {
  try {
    const { status } = req.body;
    if (!["verified", "rejected"].includes(status)) {
      return res.status(400).json({ message: "Invalid contractor status" });
    }

    const contractor = await Contractor.findById(req.params.id).select("-password");
    if (!contractor) {
      return res.status(404).json({ message: "Contractor not found" });
    }

    const prev = contractor.contractorStatus;

    contractor.contractorStatus = status;

    // ✅ حساب isActive الصحيح للمقاول
    contractor.isActive = computeContractorActive(contractor);

    await contractor.save();

    // ✅ Send email only if status changed
    if (prev !== status) {
      if (status === "verified") await sendContractorApprovedEmail(contractor);
      if (status === "rejected") await sendContractorRejectedEmail(contractor);
    }

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(contractor, baseUrl);
    out.role = "contractor";

    res.json({ message: "Contractor status updated", contractor: out });
  } catch (err) {
    console.error("adminController:", err);
    res.status(500).json({ message: "Server error" });
  }
};
/* ===================== Inactive Accounts ===================== */

// GET /api/admin/users/inactive?role=client|contractor|admin (اختياري)
exports.getInactiveUsers = async (req, res) => {
  try {
    const role = req.query.role;
    const baseUrl = getBaseUrl(req);

    if (role) {
      const Model = getModelByRole(role);
      if (!Model) return res.status(400).json({ message: "Invalid role" });

      const users = await Model.find({ isActive: false }).select("-password");

      const mapped = users.map((u) => {
        const out = toPublicUrls(u, baseUrl);
        out.role = role;
        return out;
      });

      return res.json(mapped);
    }

    const [clients, contractors, admins] = await Promise.all([
      Client.find({ isActive: false }).select("-password"),
      Contractor.find({ isActive: false }).select("-password"),
      Admin.find({ isActive: false }).select("-password"),
    ]);

    const result = [
      ...clients.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "client" })),
      ...contractors.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "contractor" })),
      ...admins.map((u) => ({ ...toPublicUrls(u, baseUrl), role: "admin" })),
    ];

    return res.json(result);
  } catch (err) {
    console.error("adminController:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// PATCH /api/admin/users/:role/:id/activate
exports.activateUserManually = async (req, res) => {
  try {
    const { role, id } = req.params;

    const Model = getModelByRole(role);
    if (!Model) return res.status(400).json({ message: "Invalid role" });

    const user = await Model.findById(id).select("-password");
    if (!user) return res.status(404).json({ message: "User not found" });

    // ✅ Activate + Email Verify by admin
    user.isActive = true;
    user.emailVerified = true;

    // ✅ clear verification token fields (important)
    user.emailVerificationToken = undefined;
    user.emailVerificationExpires = undefined;

    await user.save();

    // (اختياري) تبعث ايميل إنه الحساب تفعل
    // await sendAccountActivatedEmail(user);

    const baseUrl = getBaseUrl(req);
    const out = toPublicUrls(user, baseUrl);
    out.role = role;

    return res.json({ message: "Account activated & email verified", user: out });
  } catch (err) {
    console.error("adminController:", err);
    return res.status(500).json({ message: "Server error" });
  }
};