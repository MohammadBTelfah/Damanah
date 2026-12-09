// Normalizes plan-analysis data coming from the AI (plan_vision.js), the Flutter app,
// or older saved projects into ONE canonical shape used by the BOQ engine.
//
// Canonical shape (all lengths m, areas m², per TYPICAL FLOOR unless stated):
// {
//   totalArea, floors, ceilingHeight,
//   externalPerimeter,          // outer building outline length
//   wallLengthTotal,            // all wall centre-lines, external + internal
//   rooms, bathrooms, kitchens, // counts per typical floor
//   wetArea,                    // bathrooms + kitchens floor area
//   windows: { count, area }, internalDoors: { count }, entranceDoors: { count },
//   voids: { count, area, perimeter },
//   roomsDetails: [{ name, area, type }],
//   confidence, notes: []
// }

function num(v) {
  if (v === null || v === undefined || v === "") return null;
  const n = Number(v);
  return Number.isFinite(n) && n >= 0 ? n : null;
}

function int(v) {
  const n = num(v);
  return n === null ? null : Math.round(n);
}

// First non-null numeric value among candidates
function pick(...vals) {
  for (const v of vals) {
    const n = num(v);
    if (n !== null) return n;
  }
  return null;
}

function normalizePlanAnalysis(raw) {
  if (!raw || typeof raw !== "object") return null;
  const o = raw.openings || {};
  const win = raw.windows || o.windows || {};
  const doors = raw.internalDoors || o.internalDoors || {};
  const entr = raw.entranceDoors || o.entranceDoors || {};
  const vds = raw.voids || o.voids || {};

  const roomsDetails = Array.isArray(raw.roomsDetails)
    ? raw.roomsDetails
    : Array.isArray(raw.rooms)
    ? raw.rooms
    : [];
  const cleanRooms = roomsDetails
    .filter((r) => r && typeof r === "object")
    .map((r) => ({
      name: String(r.name || "").slice(0, 60),
      area: num(r.area),
      type: ["wet", "dry"].includes(r.type) ? r.type : "dry",
    }));

  const isBath = (r) => /bath|wc|toilet|حمام|مرحاض/i.test(r.name);
  const isKitchen = (r) => /kitchen|مطبخ/i.test(r.name);
  const wetRooms = cleanRooms.filter((r) => r.type === "wet" || isBath(r) || isKitchen(r));

  const roomsCount = Array.isArray(raw.rooms)
    ? cleanRooms.filter((r) => !isBath(r) && !isKitchen(r) && r.type !== "wet").length || null
    : int(raw.rooms ?? raw.bedrooms);

  return {
    totalArea: pick(raw.totalArea, raw.area),
    floors: int(raw.floors),
    ceilingHeight: pick(raw.ceilingHeight, raw.ceilingHeightDefault),
    externalPerimeter: pick(raw.externalPerimeter, raw.outerPerimeter),
    wallLengthTotal: pick(raw.wallLengthTotal, raw.wallPerimeterLinear, raw.wallPerimeter),
    rooms: roomsCount,
    bathrooms: Array.isArray(raw.bathrooms)
      ? raw.bathrooms.length
      : int(raw.bathrooms) ?? (cleanRooms.length ? cleanRooms.filter(isBath).length : null),
    kitchens: int(raw.kitchens) ?? (cleanRooms.length ? cleanRooms.filter(isKitchen).length : null),
    wetArea:
      pick(raw.wetArea) ??
      (wetRooms.length && wetRooms.every((r) => r.area !== null)
        ? wetRooms.reduce((s, r) => s + r.area, 0)
        : null),
    windows: {
      count: int(pick(raw.windowsCount, win.count)),
      area: pick(win.area, win.totalArea, win.estimatedTotalArea),
    },
    internalDoors: { count: int(pick(raw.internalDoorsCount, doors.count)) },
    entranceDoors: { count: int(pick(raw.entranceDoorsCount, entr.count)) },
    voids: {
      count: int(vds.count),
      area: pick(vds.area, vds.totalArea, vds.totalVoidArea),
      perimeter: pick(vds.perimeter, vds.voidPerimeter),
    },
    roomsDetails: cleanRooms,
    confidence: num(raw.confidence),
    notes: Array.isArray(raw.notes) ? raw.notes.map(String).slice(0, 20) : [],
  };
}

module.exports = { normalizePlanAnalysis };
