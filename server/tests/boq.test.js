// Unit tests for the BOQ engine. Run from server/:  npm test
// Expected values below are worked out by hand from the formulas in utils/boq.js.
const test = require("node:test");
const assert = require("node:assert/strict");
const { computeGeometry, computeQuantities, detectCategory, convert } = require("../utils/boq");
const { normalizePlanAnalysis } = require("../utils/planAnalysis");

const near = (actual, expected, tol = 0.01) =>
  assert.ok(Math.abs(actual - expected) <= tol, `expected ≈ ${expected}, got ${actual}`);

// Reference: 20 m × 10 m single-storey house, fully measured plan
const REF = {
  area: 200,
  floors: 1,
  plotArea: 500, // → paved yard (500 − 200) × 0.6 = 180 m²
  buildingType: "House",
  analysis: {
    ceilingHeight: 3,
    externalPerimeter: 60,
    wallLengthTotal: 110, // → internal walls 50 m
    rooms: 3,
    bathrooms: 2,
    kitchens: 1,
    windows: { area: 20 },
    internalDoors: { count: 8 },
    entranceDoors: { count: 1 },
    voids: {},
  },
};

test("geometry of the reference house", () => {
  const g = computeGeometry(REF);
  near(g.Lint, 50);
  near(g.extMasonry, 157.36); // 60×3 − 20 − 1.2×2.2
  near(g.intMasonry, 134.88); // 50×3 − 8×0.9×2.1
  near(g.netFloor, 173); // 200 − (60×0.35 + 50×0.12)
  near(g.stoneA, 254.56); // 60×(3.32+1.0+0.3) − (20 + 2.64)
  assert.deepEqual(g.assumptions, []); // nothing assumed: everything was measured
});

test("quantities of the reference house", () => {
  const q = computeQuantities(computeGeometry(REF));
  // concrete: 30 + 20 + 7 + 9 + 31 + 0 + 254.56×0.15
  near(q._totals.concreteNet, 135.184);
  near(q.readymix.qty, 135.184 * 1.03);
  // steel: 30×90 + 20×25 + 7×180 + 9×160 + 31×85 = 8535 kg, +5%
  near(q.steel.qty, 8.535 * 1.05);
  near(q.hollow_block.qty, (157.36 + 134.88) * 12.5 * 1.05);
  near(q.slab_block.qty, 200 * 8 * 1.03);
  near(q.porcelain.qty, (173 + 15.28) * 1.07); // skirting (2×50 + 60 − 8×0.9)×0.1
  // paint: (2×134.88 + 157.36 + 173) − wet tiling (2×19 + 6) = 556.12 m²
  near(q.paint.qty, 556.12 * (2 / 40 + 1 / 45) * 1.05);
  near(q.internal_door.qty, 8);
  near(q.windows.qty, 20);
  near(q.stone.qty, 254.56 * 1.05);
  near(q.roof_insulation.qty, (200 + 60 * 0.3) * 1.1);
  near(q.water_tank.qty, 1);
  near(q.interlock.qty, 180 * 1.05);
});

test("cement excludes concrete when ready-mix is selected", () => {
  const g = computeGeometry(REF);
  const site = computeQuantities(g).cement.qty;
  const rmx = computeQuantities(g, { readyMixSelected: true }).cement.qty;
  near(site - rmx, 135.184 * 0.35 * 1.05);
});

test("multi-storey: floors multiply per-floor items, foundations do not", () => {
  const one = computeQuantities(computeGeometry(REF));
  const two = computeQuantities(computeGeometry({ ...REF, floors: 2 }));
  near(two.internal_door.qty, 2 * one.internal_door.qty);
  near(two.slab_block.qty, 2 * one.slab_block.qty);
  near(two._totals.conc.foundation, one._totals.conc.foundation);
  near(two._totals.conc.stairs, 3);
});

test("sanity: unmeasured 200 m² × 2 floors stays within Jordanian norms", () => {
  const g = computeGeometry({ area: 200, floors: 2, buildingType: "House", analysis: {} });
  const q = computeQuantities(g);
  const built = 400;
  const concPerM2 = q._totals.concreteNet / built;
  const steelPerM2 = q._totals.steelKg / built;
  const cementPerM2 = q.cement.qty / built;
  assert.ok(concPerM2 > 0.4 && concPerM2 < 0.65, `concrete ${concPerM2} m³/m²`);
  assert.ok(steelPerM2 > 30 && steelPerM2 < 55, `steel ${steelPerM2} kg/m²`);
  assert.ok(cementPerM2 > 0.15 && cementPerM2 < 0.3, `cement ${cementPerM2} t/m²`);
  assert.ok(g.assumptions.length > 0, "assumptions must be reported");
});

test("rejects missing area", () => {
  assert.throws(() => computeGeometry({ area: 0, floors: 1, analysis: {} }), /Floor area/);
});

test("ignores absurd ceiling height and reports it", () => {
  const g = computeGeometry({ ...REF, analysis: { ...REF.analysis, ceilingHeight: 30 } });
  near(g.h, 3.0);
  assert.ok(g.warnings.some((w) => /Ceiling height/.test(w)));
});

test("material category detection", () => {
  assert.equal(detectCategory({ name: "Cement - أسمنت" }), "cement");
  assert.equal(detectCategory({ name: "طوب هوردي 25" }), "slab_block");
  assert.equal(detectCategory({ name: "Hollow Block 15" }), "hollow_block");
  assert.equal(detectCategory({ name: "باطون جاهز B300" }), "readymix");
  assert.equal(detectCategory({ name: "حديد تسليح" }), "steel");
  assert.equal(detectCategory({ name: "Something else" }), null);
  assert.equal(detectCategory({ name: "x", category: "paint" }), "paint");
});

test("unit conversion to the material's price unit", () => {
  assert.deepEqual(convert(2, "Ton", "bag"), { qty: 40, unit: "bag", ok: true });
  near(convert(1, "Gallon", "Liter").qty, 3.785);
  near(convert(1.5, "Ton", "kg").qty, 1500);
  assert.equal(convert(1, "m2", "m²").ok, true);
  assert.equal(convert(1, "m2", "box").ok, false);
});

test("normalizer maps AI, app and legacy field names", () => {
  const n = normalizePlanAnalysis({
    totalArea: "180",
    wallPerimeter: 95,
    ceilingHeightDefault: 3.1,
    rooms: [
      { name: "Bedroom", area: 16, type: "dry" },
      { name: "Bathroom", area: 6, type: "wet" },
      { name: "Kitchen", area: 12, type: "wet" },
    ],
    openings: {
      windows: { count: 9, estimatedTotalArea: 18 },
      voids: { count: 1, totalVoidArea: 4, voidPerimeter: 8 },
    },
  });
  assert.equal(n.totalArea, 180);
  assert.equal(n.wallLengthTotal, 95);
  assert.equal(n.ceilingHeight, 3.1);
  assert.equal(n.rooms, 1);
  assert.equal(n.bathrooms, 1);
  assert.equal(n.kitchens, 1);
  assert.equal(n.wetArea, 18);
  assert.deepEqual(n.windows, { count: 9, area: 18 });
  assert.deepEqual(n.voids, { count: 1, area: 4, perimeter: 8 });
  assert.equal(normalizePlanAnalysis(null), null);
});

// ---- Labour ----
const { computeLabour, DEFAULT_LABOUR_RATES } = require("../utils/boq");

test("labour includes only trades whose materials are selected", () => {
  const work = { structure: 100, blockwork: 200, plaster: 300, tiling: 150, painting: 400, stone: 120, insulation: 90, interlock: 50 };
  const l = computeLabour(work, ["readymix", "steel", "paint"], DEFAULT_LABOUR_RATES);
  assert.deepEqual(l.items.map((i) => i.trade), ["structure", "painting"]);
  assert.equal(l.total, 100 * DEFAULT_LABOUR_RATES.structure + 400 * DEFAULT_LABOUR_RATES.painting);
});

test("labour uses the rates passed in", () => {
  const l = computeLabour({ blockwork: 10 }, ["hollow_block"], { ...DEFAULT_LABOUR_RATES, blockwork: 7 });
  assert.equal(l.total, 70);
  assert.equal(l.items[0].rate, 7);
});

test("labour skips zero quantities", () => {
  const l = computeLabour({ interlock: 0 }, ["interlock"], DEFAULT_LABOUR_RATES);
  assert.equal(l.items.length, 0);
  assert.equal(l.total, 0);
});
