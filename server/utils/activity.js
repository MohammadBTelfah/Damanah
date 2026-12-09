const ActivityLog = require("../models/ActivityLog");

const MODEL = { client: "Client", contractor: "Contractor", admin: "Admin" };

// Never throws: a failed log must not fail the action it records.
async function logActivity({ project, contract = null, user = null, action, message = "" }) {
  try {
    await ActivityLog.create({
      project: project?._id ?? project,
      contract: contract?._id ?? contract,
      actor: user?._id ?? null,
      actorModel: user ? MODEL[user.role] ?? null : null,
      action,
      message: String(message).slice(0, 500),
    });
  } catch (e) {
    console.error(`activity ${action} failed:`, e.message);
  }
}

module.exports = { logActivity };
