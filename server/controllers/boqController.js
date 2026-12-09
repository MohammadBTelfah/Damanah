const jwt = require("jsonwebtoken");
const ExcelJS = require("exceljs");
const Project = require("../models/Project");
const { generateBoqForProject } = require("../utils/boq");

const EXPORT_TTL = "2m";
// Separate key so an export link can never pass as a login token
const exportSecret = () => `${process.env.JWT_SECRET}:boq-export`;

const isOwner = (project, user) => String(project.owner) === String(user?._id);

// POST /api/projects/:id/estimate/preview  { selections }
// Prices another choice of materials without saving it ("what if").
exports.previewEstimate = async (req, res) => {
  try {
    const project = await Project.findById(req.params.id);
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!isOwner(project, req.user)) return res.status(403).json({ message: "Not owner of this project" });

    const estimation = await generateBoqForProject(project, {
      selections: req.body.selections,
      buildingType: project.buildingType,
    });
    if (estimation.error) return res.status(400).json({ message: estimation.error });
    return res.json({ estimation });
  } catch (err) {
    console.error("previewEstimate error:", err);
    if (/Floor area is required/.test(err.message)) return res.status(400).json({ message: err.message });
    return res.status(500).json({ message: "Could not price these materials" });
  }
};

// POST /api/projects/:id/estimate/export-link
// Short-lived link so the file opens in a browser tab without the auth header.
exports.exportLink = async (req, res) => {
  try {
    const project = await Project.findById(req.params.id).select("owner estimation.items");
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (!isOwner(project, req.user)) return res.status(403).json({ message: "Not owner of this project" });
    if (!project.estimation?.items?.length) return res.status(400).json({ message: "This project has no estimate yet" });

    const t = jwt.sign({ p: String(project._id), u: String(req.user._id) }, exportSecret(), {
      expiresIn: EXPORT_TTL,
      algorithm: "HS256",
    });
    return res.json({ url: `/api/projects/${project._id}/estimate.xlsx?t=${encodeURIComponent(t)}` });
  } catch (err) {
    console.error("exportLink error:", err);
    return res.status(500).json({ message: "Could not prepare the file" });
  }
};

// Excel treats text starting with these as a formula
const safe = (v) => {
  const s = String(v ?? "");
  return /^[=+\-@\t\r]/.test(s) ? `'${s}` : s;
};

// GET /api/projects/:id/estimate.xlsx?t=<export token>
exports.exportXlsx = async (req, res) => {
  let claims;
  try {
    claims = jwt.verify(String(req.query.t || ""), exportSecret(), { algorithms: ["HS256"] });
  } catch {
    return res.status(401).json({ message: "This download link has expired. Download again from the app" });
  }
  if (claims.p !== String(req.params.id)) return res.status(403).json({ message: "Link does not match this project" });

  try {
    const project = await Project.findById(req.params.id).lean();
    if (!project) return res.status(404).json({ message: "Project not found" });
    if (String(project.owner) !== claims.u) return res.status(403).json({ message: "Not owner of this project" });

    const est = project.estimation || {};
    const items = est.items || [];
    const labour = est.labour?.items || [];
    const meta = est.metadata || {};

    const wb = new ExcelJS.Workbook();
    wb.creator = "Damanah";
    wb.created = new Date();
    const ws = wb.addWorksheet("BOQ", { properties: { defaultRowHeight: 18 } });
    ws.columns = [
      { key: "a", width: 34 },
      { key: "b", width: 16 },
      { key: "c", width: 12 },
      { key: "d", width: 9 },
      { key: "e", width: 13 },
      { key: "f", width: 15 },
      { key: "g", width: 70 },
    ];
    const money = '#,##0.00 "JOD"';
    const green = "FF1F7A4F";
    const headFill = { type: "pattern", pattern: "solid", fgColor: { argb: "FFEAF3EE" } };
    const hair = { style: "thin", color: { argb: "FFD9D9D9" } };

    ws.addRow([`Bill of quantities · ${safe(project.title)}`]).font = { bold: true, size: 14, color: { argb: green } };
    ws.addRow([`${safe(project.location || "")}  ·  ${project.area || "—"} m² × ${project.floors || 1} floor(s)  ·  ${safe(est.buildingType || project.buildingType || "")}`]).font = { color: { argb: "FF666666" } };
    ws.addRow([`Prepared ${new Date().toISOString().slice(0, 10)} by Damanah. ${meta.accuracyNote || "Preliminary estimate"}`]).font = { italic: true, color: { argb: "FF666666" } };
    ws.addRow([]);

    const header = (labels) => {
      const r = ws.addRow(labels);
      r.font = { bold: true };
      r.eachCell((c) => { c.fill = headFill; c.border = { bottom: hair }; });
      return r;
    };
    const sumRow = (label, fromRow, toRow) => {
      const r = ws.addRow([label, "", "", "", "", toRow >= fromRow ? { formula: `SUM(F${fromRow}:F${toRow})` } : 0]);
      r.font = { bold: true };
      r.getCell(6).numFmt = money;
      r.getCell(6).border = { top: hair };
      return r;
    };

    // Materials
    ws.addRow(["Materials"]).font = { bold: true, size: 12 };
    header(["Item", "Type", "Quantity", "Unit", "Unit price", "Total", "How the quantity is worked out"]);
    const mFrom = ws.rowCount + 1;
    for (const i of items) {
      const r = ws.addRow([safe(i.name), safe(i.variantLabel || i.variantKey), i.quantity, safe(i.unit), i.pricePerUnit, null, safe(i.basis)]);
      r.getCell(6).value = { formula: `C${r.number}*E${r.number}`, result: i.total };
      r.getCell(5).numFmt = money;
      r.getCell(6).numFmt = money;
      r.getCell(7).alignment = { wrapText: true, vertical: "top" };
    }
    const mSum = sumRow("Materials subtotal", mFrom, ws.rowCount);
    ws.addRow([]);

    // Labour
    let lSum = null;
    if (labour.length) {
      ws.addRow(["Labour"]).font = { bold: true, size: 12 };
      header(["Trade", "", "Quantity", "Unit", "Rate", "Total", ""]);
      const lFrom = ws.rowCount + 1;
      for (const l of labour) {
        const r = ws.addRow([safe(l.label), "", l.quantity, safe(l.unit), l.rate, null, ""]);
        r.getCell(6).value = { formula: `C${r.number}*E${r.number}`, result: l.total };
        r.getCell(5).numFmt = money;
        r.getCell(6).numFmt = money;
      }
      lSum = sumRow("Labour subtotal", lFrom, ws.rowCount);
      ws.addRow([]);
    } else {
      ws.addRow(["Labour is not in this estimate. It was made before labour was added; estimate again in the app to include it"]).font = { italic: true, color: { argb: "FF666666" } };
      ws.addRow([]);
    }

    const g = ws.addRow([lSum ? "Total, materials and labour" : "Total, materials only", "", "", "", "", { formula: lSum ? `F${mSum.number}+F${lSum.number}` : `F${mSum.number}` }]);
    g.font = { bold: true, size: 12, color: { argb: green } };
    g.getCell(6).numFmt = money;

    // Assumptions
    const as = wb.addWorksheet("Assumptions");
    as.columns = [{ width: 110 }];
    as.addRow(["Assumptions used for this estimate"]).font = { bold: true };
    for (const a of meta.assumptions || []) as.addRow([safe(typeof a === "string" ? a : JSON.stringify(a))]);
    if ((meta.warnings || []).length) {
      as.addRow([]);
      as.addRow(["Warnings"]).font = { bold: true };
      for (const w of meta.warnings) as.addRow([safe(w)]);
    }

    const name = `damanah-boq-${String(project._id).slice(-6)}.xlsx`;
    res.setHeader("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
    res.setHeader("Content-Disposition", `attachment; filename="${name}"`);
    res.setHeader("Cache-Control", "no-store");
    await wb.xlsx.write(res);
    return res.end();
  } catch (err) {
    console.error("exportXlsx error:", err);
    if (!res.headersSent) return res.status(500).json({ message: "Could not build the file" });
    return res.end();
  }
};
