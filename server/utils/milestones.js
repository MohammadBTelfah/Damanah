// Default payment stages for a house build in Jordan (share of the agreed price).
const DEFAULT_MILESTONES = [
  { title: "Foundations", percent: 20 },
  { title: "Structure", percent: 35 },
  { title: "Plaster and services", percent: 20 },
  { title: "Finishing and handover", percent: 25 },
];

// Validates custom stages (must total 100%) or falls back to the defaults,
// then splits the price so the amounts add up exactly to it.
function buildMilestones(price, custom) {
  const list = Array.isArray(custom) && custom.length ? custom : DEFAULT_MILESTONES;
  const total = list.reduce((s, m) => s + Number(m.percent), 0);
  if (Math.round(total) !== 100) {
    const err = new Error("Milestone percentages must add up to 100");
    err.status = 400;
    throw err;
  }
  let allocated = 0;
  return list.map((m, i) => {
    const amount = i === list.length - 1 ? Math.round((price - allocated) * 100) / 100
      : Math.round(price * Number(m.percent)) / 100;
    allocated += amount;
    return { title: String(m.title).trim().slice(0, 80), percent: Number(m.percent), amount };
  });
}

module.exports = { DEFAULT_MILESTONES, buildMilestones };
