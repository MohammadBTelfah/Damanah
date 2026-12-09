// Re-renders every contract's PDF with the current template and replaces the file on Cloudinary.
// Run after changing utils/pdf/templates/contract.hbs:  node scripts/regenerateContractPdfs.js
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const fs = require("fs");
const os = require("os");
const path = require("path");
const mongoose = require("mongoose");
const Contract = require("../models/Contract");
require("../models/Client");
require("../models/Contractor");
require("../models/Project");
const cloudinary = require("../config/cloudinaryConfig");
const generateContractPdf = require("../utils/pdf/generateContractPdf");

(async () => {
  await mongoose.connect(process.env.MONGO_URI);
  const contracts = await Contract.find({})
    .populate("project")
    .populate("client", "name fullNameFromId identityData nationalId phone email address city")
    .populate("contractor", "name fullNameFromId identityData nationalId phone email address city");
  let done = 0;
  for (const c of contracts) {
    const file = path.join(os.tmpdir(), `contract-${c._id}.pdf`);
    try {
      await generateContractPdf(c, file);
      const up = await cloudinary.uploader.upload(file, {
        folder: "damanah_contracts",
        resource_type: "raw",
        type: "authenticated",
        public_id: `contract_${c._id}`,
        overwrite: true,
        invalidate: true,
      });
      await Contract.updateOne({ _id: c._id }, { contractFile: up.secure_url });
      done++;
      console.log(`updated: ${c.project?.title ?? c._id}`);
    } catch (e) {
      console.error(`failed: ${c.project?.title ?? c._id}: ${e.message}`);
    } finally {
      if (fs.existsSync(file)) fs.unlinkSync(file);
    }
  }
  console.log(`${done}/${contracts.length} contract PDFs regenerated`);
  await mongoose.disconnect();
})();
