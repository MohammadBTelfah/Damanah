// Creates the contract for every in-progress project that has an accepted offer but no contract
// (projects accepted before contracts were created automatically). Safe to re-run.
//   node scripts/issueMissingContracts.js
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const mongoose = require("mongoose");
const Project = require("../models/Project");
const Contract = require("../models/Contract");
require("../models/Client"); // registered for populate
require("../models/Contractor");
const { issueContract } = require("../controllers/contractController");

(async () => {
  await mongoose.connect(process.env.MONGO_URI);
  const projects = await Project.find({ status: "in_progress", "acceptedOffer.offerId": { $ne: null } });
  let made = 0;
  for (const p of projects) {
    if (await Contract.exists({ project: p._id })) continue;
    try {
      await issueContract(p, null);
      made++;
      console.log(`contract created: ${p.title}`);
    } catch (e) {
      console.error(`failed: ${p.title}: ${e.message}`);
    }
  }
  console.log(`${made} contract(s) created`);
  await mongoose.disconnect();
})();
