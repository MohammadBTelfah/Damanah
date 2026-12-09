const multer = require("multer");
const { CloudinaryStorage } = require("multer-storage-cloudinary");
const cloudinary = require("../config/cloudinaryConfig");

// 1. تخزين صور البروفايل (صور فقط)
const profileStorage = new CloudinaryStorage({
  cloudinary: cloudinary,
  params: {
    folder: "damanah/profiles",
    allowed_formats: ["jpg", "png", "jpeg", "webp"],
  },
});

// 2. تخزين الهويات والمستندات (يدعم PDF وصور)
const docStorage = new CloudinaryStorage({
  cloudinary: cloudinary,
  params: {
    folder: "damanah/documents",
    resource_type: "auto",
    // ID cards and licences are private: only reachable through short-lived signed links (utils/privateAsset.js)
    type: "authenticated",
    allowed_formats: ["jpg", "png", "jpeg", "pdf"],
  },
});

const planStorage = new CloudinaryStorage({
  cloudinary: cloudinary,
  params: {
    folder: "damanah/plans", // سيتم حفظها في مجلد منفصل ومرتب
    resource_type: "auto",   // يدعم PDF والصور
    allowed_formats: ["jpg", "png", "jpeg", "pdf"],
  },
});

// Site photos of a client's home: private, served as signed links
const progressStorage = new CloudinaryStorage({
  cloudinary: cloudinary,
  params: {
    folder: "damanah/progress",
    type: "authenticated",
    allowed_formats: ["jpg", "png", "jpeg", "webp"],
  },
});

const MB = 1024 * 1024;
// By extension: the Flutter http client sends application/octet-stream.
// Cloudinary allowed_formats still verifies the real format.
const IMAGE_TYPES = ["jpg", "jpeg", "png", "webp"];
const DOC_TYPES = ["jpg", "jpeg", "png", "pdf"];

// Size/count limits and a type check before anything is sent to Cloudinary
function uploader(storage, allowed, fileSizeMb, files) {
  return multer({
    storage,
    limits: { fileSize: fileSizeMb * MB, files, fields: 30 },
    fileFilter: (req, file, cb) =>
      allowed.includes(String(file.originalname || "").split(".").pop().toLowerCase()) ? cb(null, true) : cb(new Error("Unsupported file type")),
  });
}

const uploadProfileImage = uploader(profileStorage, IMAGE_TYPES, 5, 1);
const uploadIdentityDoc = uploader(docStorage, DOC_TYPES, 10, 2);
const uploadContractorDoc = uploader(docStorage, DOC_TYPES, 10, 3);
const uploadPlan = uploader(planStorage, DOC_TYPES, 15, 1);
const uploadProgressPhotos = uploader(progressStorage, IMAGE_TYPES, 8, 6);
module.exports = {
  uploadProfileImage,
  uploadIdentityDoc,
  uploadContractorDoc,
  uploadPlan,
  uploadProgressPhotos,
};