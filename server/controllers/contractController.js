const mongoose = require("mongoose"); // ✅ ضروري للدالة safeId
const fs = require("fs");
const path = require("path");
const os = require("os");
const Contract = require("../models/Contract");
const generateContractPdf = require("../utils/pdf/generateContractPdf");
const Project = require("../models/Project");
const { buildMilestones } = require("../utils/milestones");
const { logActivity } = require("../utils/activity");

// ✅ تصحيح: استدعاء ملف الإعدادات الذي يحتوي على مكتبة Cloudinary الأصلية
const cloudinary = require("../config/cloudinaryConfig"); 

// ========================
// Helpers
// ========================
// Never expose secrets or ID images of contract parties
const PARTY_SAFE_FIELDS =
  "-password -emailVerificationToken -emailVerificationExpires -resetPasswordToken -resetPasswordExpires -identityDocument";

function safeId(id) {
  return mongoose.Types.ObjectId.isValid(id);
}

// ========================
// GET /api/contracts
// ✅ Get My Contracts (Client OR Contractor)
// ========================
exports.getMyContracts = async (req, res) => {
  try {
    if (!req.user || !req.user._id) {
      return res.status(401).json({ message: "Unauthorized" });
    }

    const userId = req.user._id;

    // ✅ يطلع العقد لو المستخدم هو العميل أو المقاول
    const contracts = await Contract.find({
      $or: [{ client: userId }, { contractor: userId }],
    })
      .populate("project")
      .populate("client", PARTY_SAFE_FIELDS)
      .populate("contractor", PARTY_SAFE_FIELDS)
      .sort({ createdAt: -1 });

    return res.status(200).json({ contracts });
  } catch (err) {
    console.error("getMyContracts error:", err);
    return res
      .status(500)
      .json({ message: "Server error" });
  }
};

// ========================
// GET /api/contracts/:id
// ========================
exports.getContractById = async (req, res) => {
  try {
    const { id } = req.params;
    if (!safeId(id)) {
      return res
        .status(400)
        .json({ success: false, message: "Invalid id" });
    }

    const contract = await Contract.findById(id)
      .populate("project")
      .populate("client", PARTY_SAFE_FIELDS)
      .populate("contractor", PARTY_SAFE_FIELDS);

    if (!contract) {
      return res
        .status(404)
        .json({ success: false, message: "Contract not found" });
    }

    // ✅ صلاحيات الوصول: عميل أو مقاول
    const userId = String(req.user._id);
    const isAllowed =
      String(contract.client?._id) === userId ||
      String(contract.contractor?._id) === userId;

    if (!isAllowed) {
      return res
        .status(403)
        .json({ success: false, message: "Forbidden" });
    }

    // Contracts made before payment stages existed get the default stages once
    if (contract.status === "active" && !contract.milestones.length) {
      contract.milestones = buildMilestones(contract.agreedPrice);
      await contract.save();
    }

    return res.json({ success: true, data: contract });
  } catch (err) {
    console.error("contractController:", err);
    return res.status(500).json({ success: false, message: "Server error" });
  }
};

// Creates the contract of a project whose offer was accepted: stages, PDF, private upload.
// Used by POST /api/contracts (contractor) and automatically when the client accepts an offer.
// Throws an Error with .status for rule violations.
async function issueContract(projectData, actor, body = {}) {
  const fail = (status, message) => Object.assign(new Error(message), { status });

  if (projectData.status !== "in_progress" || !projectData.acceptedOffer?.offerId || !projectData.contractor) {
    throw fail(400, "The project has no accepted offer");
  }
  if (await Contract.exists({ project: projectData._id })) {
    throw fail(409, "A contract already exists for this project");
  }

  // Parties and price come from the project, never from the request body
  const agreedPrice = projectData.agreedPrice;
  let milestones;
  try {
    milestones = buildMilestones(agreedPrice, body.milestones);
  } catch (e) {
    throw fail(e.status || 400, e.message);
  }

  let finalMaterials = [];
  if (body.materialsAndServices && body.materialsAndServices.length > 0) {
    finalMaterials = body.materialsAndServices;
  } else if (projectData.estimation && projectData.estimation.items) {
    finalMaterials = projectData.estimation.items.map((item) => `${item.name} (الكمية: ${item.quantity} ${item.unit || ""})`);
  }

  // Completion time from the body, else the accepted offer; the end date follows from it
  const durationMonths = body.durationMonths ?? projectData.acceptedOffer?.durationMonths ?? null;
  const startDate = body.startDate ? new Date(body.startDate) : new Date();
  let endDate = body.endDate ?? null;
  if (!endDate && durationMonths) {
    endDate = new Date(startDate);
    endDate.setMonth(endDate.getMonth() + durationMonths);
  }

  const newContract = await Contract.create({
    project: projectData._id,
    client: projectData.owner,
    contractor: projectData.contractor,
    agreedPrice,
    durationMonths,
    paymentTerms: body.paymentTerms || milestones.map((m) => `${m.title}: ${m.percent}%`).join("، "),
    projectDescription: body.projectDescription || projectData.description || "",
    materialsAndServices: finalMaterials,
    terms: body.terms,
    startDate,
    endDate,
    milestones,
    status: "active",
  });

  const tempFilePath = path.join(os.tmpdir(), `contract-${newContract._id}.pdf`);
  // If anything below fails, remove the contract so it can be retried
  let populatedContract;
  let uploadResult;
  try {
    // Identity data + official name for the printed contract
    populatedContract = await Contract.findById(newContract._id)
      .populate("project")
      .populate("client", "name fullNameFromId identityData nationalId phone email address city")
      .populate("contractor", "name fullNameFromId identityData nationalId phone email address city");
    await generateContractPdf(populatedContract, tempFilePath);
    uploadResult = await cloudinary.uploader.upload(tempFilePath, {
      folder: "damanah_contracts",
      resource_type: "raw",
      type: "authenticated", // private: served only as short-lived links (utils/privateAsset.js)
      public_id: `contract_${newContract._id}`,
    });
  } catch (pdfErr) {
    await Contract.deleteOne({ _id: newContract._id });
    throw pdfErr;
  } finally {
    if (fs.existsSync(tempFilePath)) fs.unlinkSync(tempFilePath);
  }

  populatedContract.contractFile = uploadResult.secure_url;
  await populatedContract.save();

  await logActivity({ project: projectData._id, contract: newContract._id, user: actor,
    action: "contract_created", message: `Contract for ${agreedPrice} JOD in ${milestones.length} stages` });

  return populatedContract;
}
exports.issueContract = issueContract;

// ========================
// POST /api/contracts
// The accepted contractor creates the contract (if it was not created on acceptance)
// ========================
exports.createContract = async (req, res) => {
  try {
    const projectId = req.body.project;
    if (!safeId(projectId)) {
      return res.status(400).json({ message: "Invalid project id" });
    }
    const projectData = await Project.findById(projectId);
    if (!projectData) {
      return res.status(404).json({ message: "Project not found" });
    }
    if (req.user.role !== "contractor" || String(projectData.contractor) !== String(req.user._id)) {
      return res.status(403).json({ message: "Only the accepted contractor can create this contract" });
    }

    const contract = await issueContract(projectData, req.user, req.body);
    return res.status(201).json({
      success: true,
      message: "Contract created successfully",
      contract,
      pdfUrl: contract.contractFile,
    });
  } catch (err) {
    console.error("contractController:", err);
    if (err.status) return res.status(err.status).json({ message: err.message });
    console.error("Create Contract Error:", err);
    return res.status(500).json({ success: false, message: "Could not create the contract" });
  }
};


// ========================
// GET /api/contracts/:id/pdf
// ✅ Redirect to Cloudinary PDF
// ========================
exports.getContractPdf = async (req, res) => {
  try {
    const { id } = req.params;
    if (!safeId(id)) {
      return res
        .status(400)
        .json({ success: false, message: "Invalid id" });
    }

    const contract = await Contract.findById(id)
      .populate("project")
      .populate("client", PARTY_SAFE_FIELDS)
      .populate("contractor", PARTY_SAFE_FIELDS);

    if (!contract) {
      return res
        .status(404)
        .json({ success: false, message: "Contract not found" });
    }

    // ✅ صلاحيات الوصول
    const userId = String(req.user._id);
    const isAllowed =
      String(contract.client?._id) === userId ||
      String(contract.contractor?._id) === userId;

    if (!isAllowed) {
      return res
        .status(403)
        .json({ success: false, message: "Forbidden" });
    }

    if (!contract.contractFile) {
      return res
        .status(404)
        .json({ success: false, message: "PDF not generated yet" });
    }

    // ✅ لأنه URL على Cloudinary
    return res.redirect(contract.contractFile);
  } catch (err) {
    console.error("contractController:", err);
    return res.status(500).json({ success: false, message: "Server error" });
  }
};