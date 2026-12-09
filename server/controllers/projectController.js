const Project = require("../models/Project");
const { forContractor } = require("../utils/projectView");
const Contract = require("../models/Contract");
const Contractor = require("../models/Contractor");

const { generateBoqForProject } = require("../utils/boq");
const { normalizePlanAnalysis } = require("../utils/planAnalysis");
const { analyzeFloorPlanImage } = require("../utils/plan_vision");
const mongoose = require("mongoose");
const path = require("path");
// =======================
// Helpers
// =======================
function toInt(v) {
  if (v === null || v === undefined || v === "") return null;
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  return Math.trunc(n);
}

function toDouble(v) {
  if (v === null || v === undefined || v === "") return null;
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  return n;
}

function getBaseUrl(req) {
  return `${req.protocol}://${req.get("host")}`;
}

// =======================
// ✅ Available contractors (client)
// =======================
exports.getAvailableContractors = async (req, res) => {
  try {
  const contractors = await Contractor.find({
  role: "contractor",
  emailVerified: true,
  contractorStatus: "verified",
  isActive: true,
}).select("_id name email phone profileImage ratingAvg ratingCount completedProjects")
  .sort({ ratingAvg: -1, ratingCount: -1, completedProjects: -1 });


    const baseUrl = getBaseUrl(req);  // تأكد من أن baseUrl يحتوي على البروتوكول (http:// أو https://)
    const list = contractors.map((c) => {
      const obj = c.toObject();
      return {
        ...obj,
        profileImageUrl: obj.profileImage
          ? obj.profileImage.startsWith("http")  // إذا كان الرابط يحتوي على بروتوكول (مثل http:// أو https://)
            ? obj.profileImage  // إذا كان الرابط يحتوي على بروتوكول، نتركه كما هو
            : `${baseUrl}${obj.profileImage}`  // إذا كان الرابط محليًا، ندمج baseUrl مع المسار
          : null,  // إذا كانت الصورة غير موجودة، نضع القيمة null
      };
    });

    return res.json(list);  // إرجاع القائمة للمستعرض
  } catch (err) {
    console.error("getAvailableContractors error:", err);
    return res
      .status(500)
      .json({ message: "Failed to load contractors" });
  }
};

// =======================
// Create project
// =======================
exports.createProject = async (req, res) => {
  try {
    const {
      title,
      description,
      location,
      area,
      floors,
      finishingLevel,
      buildingType,
      planAnalysis,
      plotArea,
    } = req.body;

    if (!title || String(title).trim().length === 0) {
      return res.status(400).json({ message: "Title is required" });
    }

    const areaNum =
      area === null || area === undefined || area === "" ? null : Number(area);
    const floorsNum =
      floors === null || floors === undefined || floors === ""
        ? null
        : Number(floors);

    if (areaNum !== null && (!Number.isFinite(areaNum) || areaNum <= 0)) {
      return res.status(400).json({ message: "Invalid area" });
    }
    if (floorsNum !== null && (!Number.isFinite(floorsNum) || floorsNum <= 0)) {
      return res.status(400).json({ message: "Invalid floors" });
    }

    // معالجة مستوى التشطيب
    const level = String(finishingLevel || "basic").toLowerCase().trim();
    const allowedLevels = ["basic", "medium", "premium"];
    const safeLevel = allowedLevels.includes(level) ? level : "basic";

    // ✅ معالجة نوع البناء (بدون تحويل House إلى Villa)
    const bt = String(buildingType || "House").toLowerCase().trim();
    let safeBuildingType = "House"; // القيمة الافتراضية (House)

    if (bt === "villa") {
      safeBuildingType = "villa";
    } else if (bt === "commercial") {
      safeBuildingType = "commercial";
    } else {
      // أي شيء آخر (بما فيه house) سيصبح House
      safeBuildingType = "House";
    }

    const safePlanAnalysis = normalizePlanAnalysis(planAnalysis);
    const plotNum = Number(plotArea);

    const project = new Project({
      owner: req.user._id,
      title: String(title).trim(),
      description: description ? String(description).trim() : "",
      location: location ? String(location).trim() : "",
      area: areaNum,
      floors: floorsNum,
      finishingLevel: safeLevel,
      buildingType: safeBuildingType, // ✅ سيحفظ القيمة الصحيحة الآن
      planAnalysis: safePlanAnalysis,
      plotArea: Number.isFinite(plotNum) && plotNum > 0 ? plotNum : null,
      status: "draft",
    });

    await project.save();

    return res.status(201).json({
      message: "Project created successfully",
      project,
    });
  } catch (err) {
    console.error("createProject error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};


// =======================
// Contractor - Available projects
// =======================

exports.getAvailableProjectsForContractor = async (req, res) => {
  try {
    const contractorId = req.user._id;
    const baseUrl = getBaseUrl(req); // نستخدم الهيلبر الموجود عندك

    const projects = await Project.find({
      $or: [
        { status: "open", contractor: null }, 
        { contractor: contractorId, status: { $in: ["open", "in_progress"] } }
      ]
    })
    .sort({ createdAt: -1 })
    .populate("owner", "name profileImage city"); 

    // ✅ تعديل الروابط لتصبح كاملة قبل الإرسال
    const processedProjects = projects.map(project => {
      const p = forContractor(project, contractorId);
      if (p.owner && p.owner.profileImage) {
        p.owner.profileImage = p.owner.profileImage.startsWith('http') 
          ? p.owner.profileImage 
          : `${baseUrl}${p.owner.profileImage.replaceAll('\\', '/')}`;
      }
      return p;
    });

    return res.json(processedProjects);
  } catch (err) {
    console.error("Error in getAvailableProjectsForContractor:", err);
    return res.status(500).json({ message: "Server error" });
  }
};// =======================
// Contractor - My projects
// =======================
exports.getMyProjectsForContractor = async (req, res) => {
  try {
    const contractorId = req.user._id;
    const projects = await Project.find({
      contractor: contractorId,
    })
      // ✅ التعديل هنا: أضفنا profileImage و phone
      .populate("owner", "name email profileImage phone")
      .sort({ createdAt: -1 });

    return res.json({ projects: projects.map((p) => forContractor(p, contractorId)) });
  } catch (err) {
    console.error("getMyProjectsForContractor error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// =======================
// My projects (client)
// =======================
exports.getMyProjects = async (req, res) => {
  try {
    const projects = await Project.find({ owner: req.user._id })
      .populate("owner", "name email")
      .populate("contractor", "name email")
      .sort({ createdAt: -1 });

    return res.json(projects);
  } catch (err) {
    console.error("getMyProjects error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// =======================
// Open projects
// =======================
exports.getOpenProjects = async (req, res) => {
  try {
    const projects = await Project.find({
      status: "open",
      contractor: null,
    })
      .populate("owner", "name")
      .sort({ createdAt: -1 });

    return res.json(projects.map((p) => forContractor(p, req.user._id)));
  } catch (err) {
    console.error("getOpenProjects error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};


// =======================
// Get project by ID
// =======================
exports.getProjectById = async (req, res) => {
  try {
    const { projectId } = req.params;
    if (!mongoose.Types.ObjectId.isValid(projectId)) {
      return res.status(404).json({ message: "Project not found" });
    }
    const project = await Project.findById(projectId)
      // ✅ التعديل: أضفنا profileImage و phone
      .populate("owner", "name email profileImage phone") 
      .populate(
        "contractor",
        "_id name email phone profileImage contractorStatus isActive"
      )
      .populate("offers.contractor", "_id name email phone profileImage ratingAvg ratingCount completedProjects");

    if (!project) return res.status(404).json({ message: "Project not found" });

    // Access: owner, admin, assigned/offering/shared contractor, or any contractor if open & unassigned
    const uid = String(req.user._id);
    const role = req.user.role;
    const idOf = (x) => String(x?._id ?? x);
    const allowed =
      role === "admin" ||
      (role === "client" && idOf(project.owner) === uid) ||
      (role === "contractor" &&
        ((project.status === "open" && !project.contractor) ||
          idOf(project.contractor) === uid ||
          project.offers.some((o) => idOf(o.contractor) === uid) ||
          (project.sharedWith || []).some((s) => idOf(s) === uid)));
    if (!allowed) {
      return res.status(403).json({ message: "Not allowed to view this project" });
    }

    return res.json(role === "contractor" ? forContractor(project, uid) : project);
  } catch (err) {
    console.error("getProjectById error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};



// Get offers
// =======================
exports.getProjectOffers = async (req, res) => {
  try {
    const { projectId } = req.params;
    const project = await Project.findById(projectId)
      .populate("offers.contractor", "name email phone profileImage ratingAvg ratingCount completedProjects")
      .populate("owner", "name email");

    if (!project) return res.status(404).json({ message: "Project not found" });
    if (project.owner._id.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: "Not owner of this project" });
    }
    return res.json(project.offers);
  } catch (err) {
    console.error("getProjectOffers error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};


// =======================
// Accept offer (Modified & Fixed)
// =======================

// =======================
// Analyze Plan
// =======================
exports.analyzePlanOnly = async (req, res) => {
  try {
    if (!req.file)
      return res.status(400).json({ message: "Plan file is required" });

    const mime = req.file.mimetype || "";
    const name = (req.file.originalname || "").toLowerCase();
    const isImage =
      mime.startsWith("image/") ||
      [".png", ".jpg", ".jpeg", ".webp"].some((e) => name.endsWith(e));

    if (!isImage) {
      return res.status(400).json({
        message:
          "Vision analysis requires an IMAGE (png/jpg/webp). Convert PDF to image first.",
        mimetype: mime,
      });
    }

    try {
      const analysis = await analyzeFloorPlanImage(req.file.path);
      return res.json({ message: "Plan analyzed successfully", analysis });
    } catch (e) {
      console.error("Vision analyze error:", e);
      const isRateLimit =
        e?.status === 429 ||
        e?.code === "rate_limit_exceeded" ||
        e?.error?.code === "rate_limit_exceeded";
      if (isRateLimit) {
        return res.status(503).json({
          message: "AI is unavailable now. Fill details manually.",
          code: "AI_UNAVAILABLE",
          retryAfterSeconds: 20,
        });
      }
      return res.status(502).json({
        message: "Vision analysis failed",
        code: "VISION_FAILED",
        error: e?.message || "Unknown error",
      });
    }
  } catch (err) {
    console.error("analyzePlanOnly error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// =======================
// Estimate
// =======================
exports.estimateProject = async (req, res) => {
  try {
    const projectId = req.params.id || req.params.projectId;
    const selections = Array.isArray(req.body.selections)
      ? req.body.selections
      : [];

    const project = await Project.findById(projectId);
    if (!project) return res.status(404).json({ message: "Project not found" });

    if (!req.user?._id) return res.status(401).json({ message: "Unauthorized" });
    if (String(project.owner) !== String(req.user._id)) {
      return res.status(403).json({ message: "Not owner of this project" });
    }

    // ✅ التعديل الجوهري: تحديث بيانات المشروع بالقيم المعمارية الجديدة القادمة من الفرونت اند
    // لضمان أن دالة generateBoqForProject تستخدم أحدث الأرقام (المحيط، الارتفاع، إلخ)
    if (req.body.planAnalysis) {
      // القيم اللي عدّلها المستخدم (غير الفارغة) بتغلب على المحفوظة
      const base = normalizePlanAnalysis(project.planAnalysis) || {};
      const upd = normalizePlanAnalysis(req.body.planAnalysis) || {};
      const merge = (a, b) => {
        const out = { ...a };
        for (const [k, v] of Object.entries(b)) {
          if (v === null || v === undefined || (Array.isArray(v) && v.length === 0)) continue;
          out[k] = v && typeof v === "object" && !Array.isArray(v) ? merge(a[k] || {}, v) : v;
        }
        return out;
      };
      project.planAnalysis = merge(base, upd);
      project.markModified("planAnalysis");
    }
    const num = (v) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : null);
    if (num(req.body.area)) project.area = num(req.body.area);
    if (num(req.body.floors)) project.floors = Math.round(num(req.body.floors));
    if (num(req.body.plotArea)) project.plotArea = num(req.body.plotArea);

    // استدعاء محرك الحسابات المطور
    const estimation = await generateBoqForProject(project, { 
      selections,
      buildingType: project.buildingType 
    });

    // حفظ التقدير والبيانات المحدثة
    project.estimation = estimation;
    await project.save();

    return res.json({
      message: "Estimate generated successfully",
      items: estimation.items,
      totalCost: estimation.totalCost,
      labour: estimation.labour,
      labourCost: estimation.labourCost,
      grandTotal: estimation.grandTotal,
      currency: estimation.currency,
      finishingLevel: project.finishingLevel,
      buildingType: estimation.buildingType,
      // نرسل المساحات المحسوبة للتأكيد في الواجهة
      metadata: estimation.metadata 
    });
  } catch (err) {
    console.error("estimateProject error:", err);
    if (/Floor area is required/.test(err.message)) {
      return res.status(400).json({ message: err.message });
    }
    return res
      .status(500)
      .json({ message: "Estimate failed" });
  }
};
// =======================
// Save Project
// =======================
exports.saveProject = async (req, res) => {
  try {
    const project = await Project.findById(req.params.id);
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (String(project.owner) !== String(req.user._id)) {
      return res.status(403).json({ message: "Not owner of this project" });
    }
    project.isSaved = true;
    await project.save();
    return res.json({ message: "Project saved", project });
  } catch (err) {
    console.error("saveProject error:", err);
    return res
      .status(500)
      .json({ message: "Save failed" });
  }
};

// =======================
// Download
// =======================
exports.downloadEstimate = async (req, res) => {
  try {
    const project = await Project.findById(req.params.id);
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (String(project.owner) !== String(req.user._id)) {
      return res.status(403).json({ message: "Not owner of this project" });
    }

    const estimation = project.estimation || {
      items: [],
      totalCost: 0,
      currency: "JOD",
    };
    res.setHeader(
      "Content-Disposition",
      `attachment; filename="estimate-${project._id}.json"`
    );
    return res.json(estimation);
  } catch (err) {
    console.error("downloadEstimate error:", err);
    return res
      .status(500)
      .json({ message: "Download failed" });
  }
};



// =======================
// Get Recent Offers across all projects (Client Dashboard)
// =======================
exports.getClientRecentOffers = async (req, res) => {
  try {
    // 1. جلب مشاريع المستخدم مع العروض وتفاصيل المقاول
    const projects = await Project.find({ owner: req.user._id })
      .select("title offers")
      .populate({
        path: "offers.contractor",
        select: "name profileImage",
      });

    // 2. تجميع العروض في قائمة واحدة مسطحة
    let allOffers = [];
    projects.forEach((project) => {
      if (project.offers && project.offers.length > 0) {
        project.offers.forEach((offer) => {
          allOffers.push({
            offerId: offer._id,
            price: offer.price,
            message: offer.message,
            createdAt: offer.createdAt, // تاريخ العرض
            contractorName: offer.contractor ? offer.contractor.name : "Unknown",
            contractorImage: offer.contractor ? offer.contractor.profileImage : null,
            projectTitle: project.title, // اسم المشروع
            projectId: project._id,
          });
        });
      }
    });

    // 3. ترتيبها من الأحدث للأقدم
    allOffers.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

    // 4. إرجاع أول 5 عروض فقط
    return res.json(allOffers.slice(0, 5));
  } catch (err) {
    console.error("getClientRecentOffers error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};

// =======================
// Client - My Contractors (ONLY RELATED)
// =======================

exports.getMyContractors = async (req, res) => {
  try {
    const clientId = req.user._id;

    // 1. البحث في جدول العقود
    // نبحث عن كل عقد يكون فيه المستخدم الحالي هو "العميل"
    const contracts = await Contract.find({ client: clientId })
      .populate("contractor", "name email phone profileImage specialty city ratingAvg ratingCount completedProjects");

    console.log(`[DEBUG] Found ${contracts.length} contracts for user ${clientId}`);

    // 2. استخراج المقاولين من العقود (مع منع التكرار)
    const contractorsMap = new Map();

    contracts.forEach((contract) => {
      // نتأكد أن حقل المقاول موجود وتم جلبه بنجاح
      if (contract.contractor && contract.contractor._id) {
        contractorsMap.set(
          contract.contractor._id.toString(),
          contract.contractor
        );
      }
    });

    // تحويل الـ Map إلى مصفوفة
    const contractors = Array.from(contractorsMap.values());

    // 3. معالجة روابط الصور (لإصلاح مسارات السيرفر المحلي)
    const baseUrl = `${req.protocol}://${req.get("host")}`;
    
    const processedList = contractors.map((c) => {
      const obj = c.toObject ? c.toObject() : c;
      
      let profileImageUrl = null;
      if (obj.profileImage) {
        profileImageUrl = obj.profileImage.startsWith("http")
          ? obj.profileImage
          : `${baseUrl}${obj.profileImage.replace(/\\/g, '/')}`;
      }

      return {
        ...obj,
        profileImageUrl: profileImageUrl
      };
    });

    console.log(`[DEBUG] Returning ${processedList.length} unique contractors.`);
    return res.json(processedList);

  } catch (err) {
    console.error("getMyContractors error:", err);
    return res.status(500).json({ 
      message: "Server error" });
  }
};// =======================
// Contractor - My Submitted Offers (across all projects)
// GET /api/projects/contractor/my-offers
// =======================
exports.getContractorMyOffers = async (req, res) => {
  try {
    const contractorId = req.user._id.toString();

    // نجيب المشاريع اللي فيها offer للمقاول الحالي
    const projects = await Project.find({
      "offers.contractor": req.user._id,
    })
      .select("title offers createdAt")
      .populate({
        path: "owner",
        select: "name profileImage",
      })
      .populate({
        path: "offers.contractor",
        select: "name profileImage",
      })
      .sort({ createdAt: -1 });

    const baseUrl = getBaseUrl(req);

    const myOffers = [];

    projects.forEach((project) => {
      const p = project.toObject();

      // owner image full url (اختياري)
      if (p.owner && p.owner.profileImage) {
        p.owner.profileImage = p.owner.profileImage.startsWith("http")
          ? p.owner.profileImage
          : `${baseUrl}${p.owner.profileImage.replaceAll("\\", "/")}`;
      }

      (p.offers || []).forEach((offer) => {
        // بس عروض المقاول الحالي
        const offerContractorId =
          offer.contractor && offer.contractor._id
            ? offer.contractor._id.toString()
            : offer.contractor?.toString();

        if (offerContractorId !== contractorId) return;

        myOffers.push({
          offerId: offer._id,
          projectId: p._id,
          projectTitle: p.title,

          price: offer.price,
          message: offer.message || "",
          status: offer.status || "pending",
          createdAt: offer.createdAt,

          // معلومات صاحب المشروع (للواجهة إذا بدك)
          ownerName: p.owner?.name || "Unknown",
          ownerImage: p.owner?.profileImage || null,
        });
      });
    });

    // ترتيب من الأحدث للأقدم
    myOffers.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

    return res.json(myOffers);
  } catch (err) {
    console.error("getContractorMyOffers error:", err);
    return res.status(500).json({ message: "Server error" });
  }
};
