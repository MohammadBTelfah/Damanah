const test = require("node:test");
const assert = require("node:assert");
const { buildMilestones } = require("../utils/milestones");

test("default stages add up to the price", () => {
  const m = buildMilestones(46500);
  assert.equal(m.length, 4);
  assert.equal(m.reduce((s, x) => s + x.amount, 0), 46500);
});

test("odd prices still add up exactly", () => {
  const m = buildMilestones(33333.33, [{ title: "A", percent: 33 }, { title: "B", percent: 33 }, { title: "C", percent: 34 }]);
  assert.equal(Math.round(m.reduce((s, x) => s + x.amount, 0) * 100) / 100, 33333.33);
});

test("custom stages must total 100%", () => {
  assert.throws(() => buildMilestones(1000, [{ title: "Half", percent: 50 }]), /add up to 100/);
});
