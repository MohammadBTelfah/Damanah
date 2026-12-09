// =====================================================================
// Damanah BOQ engine — preliminary Bill of Quantities from a floor plan.
//
// Construction system assumed (typical Jordanian residential practice):
//   RC frame, isolated/strip footings with tie beams, ribbed (hordi) slabs
//   25 cm block + 7 cm topping, external walls = stone 5 cm + concrete
//   backing + 10 cm hollow block, internal partitions 10 cm hollow block,
//   cement plaster inside, emulsion paint, porcelain floors.
//
// All geometry inputs are PER TYPICAL FLOOR; the plan is assumed to repeat
// on every floor. Every default is listed in DEFAULTS and every value that
// was assumed (not read from the plan or the user) is reported in
// metadata.assumptions so the user can correct it.
//
// Accuracy: this is a design-stage estimate (typically ±10–15 % against a
// detailed structural take-off). It is NOT a substitute for structural drawings.
// =====================================================================
const Material = require("../models/Material");
const PricingSettings = require("../models/PricingSettings");
const { normalizePlanAnalysis } = require("./planAnalysis");

const DEFAULTS = {
  clearHeight: { House: 3.0, Villa: 3.2, Commercial: 3.5 }, // m, floor finish to ceiling
  slabThickness: 0.32, // m, ribbed slab 25 block + 7 topping
  parapetHeight: 1.0, // m, roof parapet (stone clad)
  plinthHeight: 0.3, // m, exposed base above ground
  extWallThickness: 0.35, // m, stone + backing + block (for net floor area)
  intWallThickness: 0.12, // m, 10 block + plaster
  voidWallThickness: 0.25, // m
  perimeterShapeFactor: 1.1, // outline articulation vs. a 1:1.5 rectangle
  internalWallsPerM2: 0.3, // m of partition per m² floor (if not measured)
  windowRatio: { House: 0.12, Villa: 0.15, Commercial: 0.2 }, // of net floor area
  windowUnitArea: 1.8, // m² per window when only the count is known
  intDoor: { w: 0.9, h: 2.1 },
  entranceDoor: { w: 1.2, h: 2.2 },

  // Concrete (m³)
  foundationPerM2Footprint: 0.15, // footings + tie beams + neck columns + blinding
  groundSlabThickness: 0.1, // slab on grade
  columnsPerM2Floor: 0.035,
  beamsPerM2Slab: 0.045,
  ribbedSlabPerM2: 0.155, // equivalent concrete thickness of 25+7 ribbed slab
  stairPerFloor: 3.0, // m³ per flight between floors
  stoneBackingThickness: 0.15, // m concrete behind the stone

  // Reinforcement kg per m³ of concrete
  steelRatio: { foundation: 90, groundSlab: 25, columns: 180, beams: 160, slab: 85, stairs: 100, stoneBacking: 0 },

  // Cement (tonnes)
  cementPerM3Concrete: 0.35, // B300 site mix (only when ready-mix is NOT selected)
  cementPerM2Plaster: 0.009, // 2.5 cm cement plaster, 3 coats
  cementPerM2BlockWall: 0.004, // masonry mortar, 10 cm block
  cementPerM2TileBed: 0.01, // bedding mortar under floor tiles

  blocksPerM2Wall: 12.5, // 40×20 face
  slabBlocksPerM2: 8, // hordi blocks per m² of ribbed slab
  wetWallTilePerBath: 19, // m² wall tiling per bathroom (to ~2.4 m)
  wetWallTilePerKitchen: 6, // m² backsplash
  paintCoats: 2,
  paintCoveragePerGallon: 40, // m² per gallon per coat (emulsion)
  primerCoveragePerGallon: 45,
  skirtingHeight: 0.1,
  roofUpturn: 0.3, // m insulation turned up the parapet
  pavedShareOfYard: 0.6, // share of (plot − footprint) that is paved
  yardFallbackRatio: 0.3, // paved area / footprint when plot area unknown

  waste: {
    concrete: 1.03, steel: 1.05, cement: 1.05, blocks: 1.05, slabBlocks: 1.03,
    porcelain: 1.07, paint: 1.05, stone: 1.05, insulation: 1.1, interlock: 1.05,
  },
};

const GALLON_L = 3.785;

// Labour by trade, priced per unit of net work (no waste). A trade is included
// only when one of the material categories it installs is in the estimate.
// Default rates are typical Amman subcontract rates; admins change them in the panel.
// Doors, windows and tanks are priced supplied-and-installed, so they have no line here.
const LABOUR_TRADES = [
  { key: "structure", label: "Structure: formwork, steel fixing, pouring", unit: "m3", needs: ["readymix", "cement", "steel"], rate: 50 },
  { key: "blockwork", label: "Blockwork", unit: "m2", needs: ["hollow_block"], rate: 3.5 },
  { key: "plaster", label: "Plastering", unit: "m2", needs: ["cement"], rate: 3 },
  { key: "tiling", label: "Floor tiling and skirting", unit: "m2", needs: ["porcelain"], rate: 5 },
  { key: "painting", label: "Painting", unit: "m2", needs: ["paint"], rate: 1.5 },
  { key: "stone", label: "Stone cladding", unit: "m2", needs: ["stone"], rate: 12 },
  { key: "insulation", label: "Roof insulation", unit: "m2", needs: ["roof_insulation"], rate: 2 },
  { key: "interlock", label: "Interlock paving", unit: "m2", needs: ["interlock"], rate: 3 },
];
const DEFAULT_LABOUR_RATES = Object.fromEntries(LABOUR_TRADES.map((t) => [t.key, t.rate]));

// Defaults overlaid with whatever the admin saved
async function loadLabourRates() {
  const doc = await PricingSettings.findOne({ key: "default" }).lean();
  const saved = doc?.labourRates || {};
  const out = { ...DEFAULT_LABOUR_RATES };
  for (const k of Object.keys(out)) if (typeof saved[k] === "number" && saved[k] >= 0) out[k] = saved[k];
  return out;
}

function computeLabour(work, cats, rates) {
  const items = [];
  for (const t of LABOUR_TRADES) {
    if (!t.needs.some((c) => cats.includes(c))) continue;
    const quantity = r2(work[t.key] || 0);
    if (quantity <= 0) continue;
    const rate = Number(rates[t.key] ?? t.rate);
    items.push({ trade: t.key, label: t.label, quantity, unit: t.unit, rate, total: r2(quantity * rate) });
  }
  return { items, total: r2(items.reduce((s, i) => s + i.total, 0)) };
}

function normalizeBuildingType(t) {
  const v = String(t || "").trim().toLowerCase();
  if (v === "villa") return "Villa";
  if (v === "commercial") return "Commercial";
  return "House";
}

const r2 = (x) => Math.round(x * 100) / 100;
const pos = (v) => (Number(v) > 0 ? Number(v) : null);

// ---------------------------------------------------------------------
// 1) Geometry (per typical floor) + assumptions
// ---------------------------------------------------------------------
function computeGeometry(input) {
  const D = DEFAULTS;
  const assumptions = [];
  const warnings = [];
  const a = input.analysis || {};
  const bt = normalizeBuildingType(input.buildingType);

  const A = pos(input.area) || pos(a.totalArea);
  if (!A) throw new Error("Floor area is required for the estimate");
  const F = Math.max(1, Math.round(pos(input.floors) || pos(a.floors) || 1));

  let h = Number(a.ceilingHeight);
  if (!(h >= 2.4 && h <= 6)) {
    if (a.ceilingHeight) warnings.push(`Ceiling height ${a.ceilingHeight} m ignored (outside 2.4–6 m)`);
    h = D.clearHeight[bt];
    assumptions.push(`Clear ceiling height ${h} m`);
  }
  const Hs = h + D.slabThickness; // storey height

  const voidA = Math.min(pos(a.voids?.area) || 0, A * 0.3);
  const voidP = pos(a.voids?.perimeter) || (voidA > 0 ? 4 * Math.sqrt(voidA) : 0);
  const slabA = A - voidA;

  let Pext = pos(a.externalPerimeter);
  if (!Pext) {
    // rectangle with sides 1 : 1.5 has P = 2(√(1.5A) + √(A/1.5)) ≈ 4.08 √A
    Pext = 4.08 * Math.sqrt(A) * D.perimeterShapeFactor;
    assumptions.push(`External perimeter estimated from area: ${r2(Pext)} m`);
  }

  let Lint;
  const Ltot = pos(a.wallLengthTotal) || 0;
  if (Ltot > Pext) {
    Lint = Ltot - Pext;
  } else {
    Lint = D.internalWallsPerM2 * A;
    assumptions.push(`Internal wall length estimated: ${r2(Lint)} m (${D.internalWallsPerM2} m per m²)`);
    if (Ltot > 0) warnings.push(`Total wall length ${Ltot} m is not larger than the external perimeter; ignored`);
  }

  const wallFootprint = Pext * D.extWallThickness + Lint * D.intWallThickness + voidP * D.voidWallThickness;
  const netFloor = Math.max(slabA - wallFootprint, slabA * 0.7);

  let rooms = pos(a.rooms);
  if (!rooms) { rooms = Math.max(2, Math.round(A / 45)); assumptions.push(`Rooms per floor: ${rooms}`); }
  let baths = pos(a.bathrooms);
  if (!baths) { baths = Math.max(1, Math.round(A / 80)); assumptions.push(`Bathrooms per floor: ${baths}`); }
  let kitchens = Number.isFinite(Number(a.kitchens)) && a.kitchens !== null ? Number(a.kitchens) : null;
  if (kitchens === null) { kitchens = 1; assumptions.push("Kitchens per floor: 1"); }

  let winA = pos(a.windows?.area);
  if (!winA) {
    const wc = pos(a.windows?.count);
    if (wc) {
      winA = wc * D.windowUnitArea;
      assumptions.push(`Window area = ${wc} windows × ${D.windowUnitArea} m²`);
    } else {
      winA = D.windowRatio[bt] * netFloor;
      assumptions.push(`Window area = ${D.windowRatio[bt] * 100}% of net floor area`);
    }
  }

  let intDoors = pos(a.internalDoors?.count);
  if (!intDoors) {
    intDoors = rooms + baths + kitchens;
    assumptions.push(`Internal doors per floor = rooms + bathrooms + kitchens = ${intDoors}`);
  }
  let entr = pos(a.entranceDoors?.count);
  if (!entr) { entr = 1; assumptions.push("One entrance door per floor"); }

  const intDoorA = D.intDoor.w * D.intDoor.h;
  const entrA = D.entranceDoor.w * D.entranceDoor.h;

  // Masonry (block) wall areas per floor, openings deducted
  const extMasonry = Math.max(0, (Pext + voidP) * h - winA - entr * entrA);
  const intMasonry = Math.max(0, Lint * h - intDoors * intDoorA);

  // Plastered surfaces per floor: both faces of partitions, inner face of external walls, ceiling
  const plasterWalls = 2 * intMasonry + extMasonry;
  const ceiling = netFloor;

  // Wall tiling in wet rooms replaces paint there
  const wetTile = baths * D.wetWallTilePerBath + kitchens * D.wetWallTilePerKitchen;

  // Facade (stone) — whole building; only windows on the outer facade are deducted
  const facadeH = F * Hs + D.parapetHeight + D.plinthHeight;
  const outerWinShare = Pext / (Pext + voidP);
  const stoneA = Math.max(0, Pext * facadeH - F * (winA * outerWinShare + entr * entrA));

  const roofA = slabA + Pext * D.roofUpturn;

  let paved;
  if (pos(input.plotArea) > A) paved = (pos(input.plotArea) - A) * D.pavedShareOfYard;
  else {
    paved = A * D.yardFallbackRatio;
    assumptions.push(`Paved yard area assumed ${r2(paved)} m² (enter plot area for accuracy)`);
  }

  return {
    buildingType: bt, A, F, h, Hs, voidA, voidP, slabA, Pext, Lint, netFloor,
    rooms, baths, kitchens, winA, intDoors, entr, extMasonry, intMasonry,
    plasterWalls, ceiling, wetTile, stoneA, roofA, paved, facadeH,
    assumptions, warnings,
  };
}

// ---------------------------------------------------------------------
// 2) Quantities by category (base units) — pure, unit-tested
// ---------------------------------------------------------------------
function computeQuantities(g, { readyMixSelected = false } = {}) {
  const D = DEFAULTS;
  const W = D.waste;

  // Concrete by element (m³, whole building, net)
  const conc = {
    foundation: g.A * D.foundationPerM2Footprint,
    groundSlab: g.A * D.groundSlabThickness,
    columns: g.A * g.F * D.columnsPerM2Floor,
    beams: g.slabA * g.F * D.beamsPerM2Slab,
    slab: g.slabA * g.F * D.ribbedSlabPerM2,
    stairs: (g.F - 1) * D.stairPerFloor,
    stoneBacking: g.stoneA * D.stoneBackingThickness,
  };
  const concreteNet = Object.values(conc).reduce((s, v) => s + v, 0);
  const steelKg = Object.entries(conc).reduce((s, [k, v]) => s + v * D.steelRatio[k], 0);

  const blockWallArea = (g.extMasonry + g.intMasonry) * g.F;
  const plasterArea = (g.plasterWalls + g.ceiling) * g.F;
  const floorTileArea = g.netFloor * g.F;
  const skirting = Math.max(
    0,
    ((2 * g.Lint + g.Pext + g.voidP) - g.intDoors * D.intDoor.w) * D.skirtingHeight * g.F
  );
  const paintArea = Math.max(0, plasterArea - g.wetTile * g.F);

  const cementParts = {
    concrete: readyMixSelected ? 0 : concreteNet * D.cementPerM3Concrete,
    plaster: plasterArea * D.cementPerM2Plaster,
    masonry: blockWallArea * D.cementPerM2BlockWall,
    tileBed: floorTileArea * D.cementPerM2TileBed,
  };
  const cementT = Object.values(cementParts).reduce((s, v) => s + v, 0);

  const paintGal = paintArea * (D.paintCoats / D.paintCoveragePerGallon + 1 / D.primerCoveragePerGallon);

  return {
    readymix: {
      qty: concreteNet * W.concrete, unit: "m3",
      basis: `Foundations ${r2(conc.foundation)} + ground slab ${r2(conc.groundSlab)} + columns ${r2(conc.columns)} + beams ${r2(conc.beams)} + ribbed slabs ${r2(conc.slab)} + stairs ${r2(conc.stairs)} + stone backing ${r2(conc.stoneBacking)} m³, +3% waste`,
    },
    cement: {
      qty: cementT * W.cement, unit: "Ton",
      basis: `${readyMixSelected ? "Concrete is ready-mix (excluded)" : `Site-mixed concrete ${r2(concreteNet)} m³ × ${D.cementPerM3Concrete} t/m³`} + plaster ${r2(plasterArea)} m² + block mortar ${r2(blockWallArea)} m² + tile bedding ${r2(floorTileArea)} m², +5% waste`,
    },
    steel: {
      qty: (steelKg / 1000) * W.steel, unit: "Ton",
      basis: `Footings ${D.steelRatio.foundation}, columns ${D.steelRatio.columns}, beams ${D.steelRatio.beams}, slabs ${D.steelRatio.slab}, stairs ${D.steelRatio.stairs}, ground slab ${D.steelRatio.groundSlab} kg/m³ of concrete → ${r2(steelKg / 1000)} t, +5% cutting`,
    },
    hollow_block: {
      qty: blockWallArea * D.blocksPerM2Wall * W.blocks, unit: "Piece",
      basis: `Walls ${r2(blockWallArea)} m² (openings deducted) × ${D.blocksPerM2Wall} blocks/m², +5% waste`,
    },
    slab_block: {
      qty: g.slabA * g.F * D.slabBlocksPerM2 * W.slabBlocks, unit: "Piece",
      basis: `Ribbed slabs ${r2(g.slabA * g.F)} m² × ${D.slabBlocksPerM2} blocks/m², +3% waste`,
    },
    porcelain: {
      qty: (floorTileArea + skirting) * W.porcelain, unit: "m2",
      basis: `Net floor ${r2(floorTileArea)} m² (walls & voids deducted) + skirting ${r2(skirting)} m², +7% cutting`,
    },
    paint: {
      qty: paintGal * W.paint, unit: "Gallon",
      basis: `Walls + ceilings ${r2(paintArea)} m² (wet-room tiling deducted) × ${D.paintCoats} coats @ ${D.paintCoveragePerGallon} m²/gal + primer @ ${D.primerCoveragePerGallon} m²/gal, +5%`,
    },
    internal_door: {
      qty: g.intDoors * g.F, unit: "Piece",
      basis: `${g.intDoors} doors × ${g.F} floor(s)`,
    },
    windows: {
      qty: g.winA * g.F, unit: "m2",
      basis: `${r2(g.winA)} m² per floor × ${g.F} floor(s) (made to measure, no waste)`,
    },
    stone: {
      qty: g.stoneA * W.stone, unit: "m2",
      basis: `Perimeter ${r2(g.Pext)} m × facade height ${r2(g.facadeH)} m (incl. parapet & plinth) − openings, +5% waste`,
    },
    roof_insulation: {
      qty: g.roofA * W.insulation, unit: "m2",
      basis: `Roof ${r2(g.slabA)} m² + ${D.roofUpturn} m upturn on parapet, +10% overlaps`,
    },
    interlock: {
      qty: g.paved * W.interlock, unit: "m2",
      basis: `Paved yard ${r2(g.paved)} m², +5% cutting`,
    },
    water_tank: {
      qty: Math.max(1, g.F), unit: "Piece",
      basis: "One tank per floor (dwelling unit)",
    },
    _totals: { concreteNet, steelKg, cementParts, conc },
    // Net work quantities for labour (no waste)
    _work: {
      structure: concreteNet,
      blockwork: blockWallArea,
      plaster: plasterArea,
      tiling: floorTileArea + skirting,
      painting: paintArea,
      stone: g.stoneA,
      insulation: g.roofA,
      interlock: g.paved,
    },
  };
}

// ---------------------------------------------------------------------
// 3) Material → category, and unit conversion to the material's price unit
// ---------------------------------------------------------------------
const CATEGORY_KEYWORDS = [
  ["readymix", ["ready mix", "ready-mix", "readymix", "concrete", "باطون", "خرسانة"]],
  ["cement", ["cement", "أسمنت", "اسمنت", "إسمنت"]],
  ["steel", ["steel", "rebar", "حديد"]],
  ["slab_block", ["slab block", "hordi", "هوردي", "طوب سقف", "طوب عقدة"]],
  ["hollow_block", ["block", "طوب"]],
  ["porcelain", ["porcelain", "tile", "بورسلان", "بلاط", "سيراميك"]],
  ["paint", ["paint", "دهان"]],
  ["internal_door", ["door", "باب", "أبواب", "ابواب"]],
  ["windows", ["aluminum", "aluminium", "window", "shutter", "شبابيك", "ألمنيوم", "المنيوم", "أباجور"]],
  ["stone", ["stone", "حجر"]],
  ["roof_insulation", ["insulation", "عزل"]],
  ["interlock", ["interlock", "انترلوك"]],
  ["water_tank", ["tank", "خزان"]],
];
const CATEGORIES = CATEGORY_KEYWORDS.map(([c]) => c);

function detectCategory(mat) {
  if (mat.category && CATEGORIES.includes(mat.category)) return mat.category;
  const n = String(mat.name || "").toLowerCase();
  for (const [cat, keys] of CATEGORY_KEYWORDS) if (keys.some((k) => n.includes(k))) return cat;
  return null;
}

const UNIT_ALIASES = {
  ton: ["ton", "tons", "t", "tonne", "طن"],
  kg: ["kg", "كغ", "كيلو"],
  bag: ["bag", "bags", "كيس", "شوال"],
  m2: ["m2", "m²", "sqm", "م2", "متر مربع"],
  m3: ["m3", "m³", "cbm", "م3", "متر مكعب", "كوب"],
  gallon: ["gallon", "gal", "جالون", "غالون"],
  liter: ["l", "liter", "litre", "لتر"],
  piece: ["piece", "pieces", "pcs", "pc", "unit", "حبة", "قطعة"],
};
function canonUnit(u) {
  const v = String(u || "").trim().toLowerCase();
  for (const [k, list] of Object.entries(UNIT_ALIASES)) if (list.includes(v)) return k;
  return null;
}
const CONVERT = {
  "ton>kg": 1000, "kg>ton": 0.001,
  "ton>bag": 20, "bag>ton": 0.05, // 50 kg cement bag
  "gallon>liter": GALLON_L, "liter>gallon": 1 / GALLON_L,
};
// Converts qty from the formula unit to the material's price unit.
function convert(qty, from, to) {
  if (!to) return { qty, unit: from, ok: true };
  const f = canonUnit(from);
  const t = canonUnit(to);
  if (t && f === t) return { qty, unit: to, ok: true };
  const k = t && CONVERT[`${f}>${t}`];
  if (k) return { qty: qty * k, unit: to, ok: true };
  return { qty, unit: from, ok: false };
}

function roundQty(qty, unit) {
  return ["piece", "bag"].includes(canonUnit(unit)) ? Math.ceil(qty) : r2(qty);
}

// ---------------------------------------------------------------------
// 4) Main entry: project + selections → priced BOQ
// ---------------------------------------------------------------------
async function generateBoqForProject(project, options = {}) {
  const selections = Array.isArray(options.selections) ? options.selections : [];
  const buildingType = normalizeBuildingType(options.buildingType || project.buildingType);
  if (selections.length === 0) {
    return { items: [], totalCost: 0, currency: "JOD", buildingType, error: "No materials selected" };
  }

  const selectedById = new Map(
    selections.filter((s) => s?.materialId && s?.variantKey).map((s) => [String(s.materialId), String(s.variantKey)])
  );
  const mats = await Material.find({ _id: { $in: [...selectedById.keys()] } }).lean();

  const analysis = normalizePlanAnalysis(project.planAnalysis) || {};
  const g = computeGeometry({
    area: project.area,
    floors: project.floors,
    plotArea: project.plotArea,
    buildingType,
    analysis,
  });

  const cats = mats.map(detectCategory);
  const q = computeQuantities(g, { readyMixSelected: cats.includes("readymix") });

  const items = [];
  const unmatched = [];
  mats.forEach((mat, i) => {
    const variant = (mat.variants || []).find((v) => String(v.key) === selectedById.get(String(mat._id)));
    if (!variant) return;
    const cat = cats[i];
    const calc = cat && q[cat];
    if (!calc) {
      unmatched.push(mat.name);
      return;
    }
    const conv = convert(calc.qty, calc.unit, mat.unit);
    if (!conv.ok) g.warnings.push(`${mat.name}: price unit "${mat.unit}" cannot be converted from ${calc.unit}`);
    const quantity = roundQty(conv.qty, conv.unit);
    const price = Number(variant.pricePerUnit || 0);
    items.push({
      name: mat.name,
      quantity,
      unit: conv.unit,
      pricePerUnit: price,
      total: r2(quantity * price),
      variantLabel: variant.label || variant.key,
      materialId: mat._id,
      variantKey: variant.key,
      category: cat,
      basis: calc.basis,
    });
  });
  if (unmatched.length) g.warnings.push(`No formula for: ${unmatched.join(", ")} (excluded from total)`);

  const totalCost = r2(items.reduce((s, i) => s + i.total, 0));
  const totalArea = g.A * g.F;
  const rates = options.labourRates || (await loadLabourRates());
  const labour = computeLabour(q._work, items.map((i) => i.category), rates);
  const grandTotal = r2(totalCost + labour.total);

  return {
    items,
    totalCost, // materials only
    labour,
    labourCost: labour.total,
    grandTotal, // materials + labour, what a contractor's offer should be compared with
    currency: "JOD",
    buildingType,
    metadata: {
      floorArea: g.A,
      floors: g.F,
      totalBuiltArea: totalArea,
      netFloorAreaPerFloor: r2(g.netFloor),
      externalPerimeter: r2(g.Pext),
      internalWallLength: r2(g.Lint),
      windowAreaPerFloor: r2(g.winA),
      facadeStoneArea: r2(g.stoneA),
      concreteM3: r2(q._totals.concreteNet),
      steelTons: r2(q._totals.steelKg / 1000),
      concretePerM2: r2(q._totals.concreteNet / totalArea),
      steelKgPerM2: r2(q._totals.steelKg / totalArea),
      costPerM2: r2(totalCost / totalArea),
      grandCostPerM2: r2(grandTotal / totalArea),
      assumptions: g.assumptions,
      warnings: g.warnings,
      accuracyNote: "Preliminary estimate (±10–15%). Final quantities require structural drawings.",
    },
  };
}

module.exports = {
  generateBoqForProject,
  computeGeometry,
  computeQuantities,
  detectCategory,
  convert,
  normalizeBuildingType,
  DEFAULTS,
  CATEGORIES,
  LABOUR_TRADES,
  DEFAULT_LABOUR_RATES,
  loadLabourRates,
  computeLabour,
};
