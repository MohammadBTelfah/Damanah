const fs = require("fs");
const path = require("path");
const puppeteer = require("puppeteer");
const Handlebars = require("handlebars");

const ASSETS = path.join(__dirname, "assets");
const TEMPLATE = path.join(__dirname, "templates", "contract.hbs");

// Fonts and logo are embedded as data URIs: no network needed while rendering.
let embedded = null;
function assets() {
  if (embedded) return embedded;
  const uri = (file, mime) => `data:${mime};base64,${fs.readFileSync(path.join(ASSETS, file)).toString("base64")}`;
  embedded = {
    logo: uri("logo.png", "image/png"),
    fonts: {
      regular: uri("IBMPlexSansArabic-Regular.ttf", "font/ttf"),
      medium: uri("IBMPlexSansArabic-Medium.ttf", "font/ttf"),
      semibold: uri("IBMPlexSansArabic-SemiBold.ttf", "font/ttf"),
      mono: uri("IBMPlexMono-Regular.ttf", "font/ttf"),
      monoMedium: uri("IBMPlexMono-Medium.ttf", "font/ttf"),
    },
  };
  return embedded;
}

const DASH = "—";
const text = (v) => (v === undefined || v === null || String(v).trim() === "" ? DASH : String(v).trim());
const money = (n) => Number(n || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });

function formatDate(d) {
  const date = d ? new Date(d) : null;
  if (!date || Number.isNaN(date.getTime())) return DASH;
  return date.toLocaleDateString("en-GB"); // dd/mm/yyyy
}

function arabicMonths(n) {
  const m = Number(n);
  if (!m) return "غير محددة";
  if (m === 1) return "شهر واحد";
  if (m === 2) return "شهران";
  if (m <= 10) return `${m} أشهر`;
  return `${m} شهراً`;
}

// The official name on the ID wins over the account name
function officialName(user = {}) {
  return text(user.fullNameFromId || user.identityData?.extractedName || user.name);
}

const STAGES = {
  Foundations: "الأساسات",
  Structure: "الهيكل الإنشائي (العظم)",
  "Plaster and services": "القصارة والتمديدات",
  "Finishing and handover": "التشطيب والتسليم",
};
const BUILDING = { House: "منزل سكني", house: "منزل سكني", villa: "فيلا", commercial: "مبنى تجاري" };
const FINISHING = { basic: "عادي", standard: "متوسط", medium: "متوسط", premium: "ممتاز", luxury: "فاخر" };
const UNITS = {
  m3: "م³", "m³": "م³", m2: "م²", "m²": "م²", m: "م.ط", ton: "طن", tons: "طن", t: "طن", kg: "كغ",
  piece: "قطعة", pieces: "قطعة", gallon: "جالون", bag: "كيس", bags: "كيس", liter: "لتر", l: "لتر",
};

// "Ready-mix Concrete - باطون جاهز" -> "باطون جاهز"
function arabicPart(name) {
  const s = text(name);
  const ar = s.split(" - ").find((p) => /[؀-ۿ]/.test(p));
  return (ar || s).trim();
}

function qty(n) {
  const v = Number(n);
  if (!Number.isFinite(v)) return DASH;
  return v.toLocaleString("en-US", { maximumFractionDigits: Math.abs(v) >= 100 ? 0 : 1 });
}

function party(user, role) {
  return {
    role,
    name: officialName(user),
    nationalId: text(user.nationalId),
    phone: text(user.phone || user.mobile),
    email: text(user.email),
    address: [user.address, user.city].filter(Boolean).join("، "),
  };
}

function buildData(contract) {
  const client = contract.client || {};
  const contractor = contract.contractor || {};
  const project = contract.project || {};
  const id = String(contract._id);

  const items = Array.isArray(project.estimation?.items) ? project.estimation.items : [];
  const materials = items.map((it, i) => ({
    no: i + 1,
    name: arabicPart(it.name),
    variant: it.variantLabel || "",
    qty: qty(it.quantity),
    unit: UNITS[String(it.unit || "").toLowerCase()] || text(it.unit),
  }));

  const stages = (contract.milestones || []).map((m, i) => ({
    no: i + 1,
    title: STAGES[m.title] || m.title,
    percent: m.percent,
    amount: money(m.amount),
  }));

  // paymentTerms is auto-filled from the stages; only show it when someone wrote something else
  const stagesSummary = (contract.milestones || []).map((m) => `${m.title}: ${m.percent}%`).join("، ");
  const paymentNote = contract.paymentTerms && contract.paymentTerms !== stagesSummary ? contract.paymentTerms : "";

  return {
    ...assets(),
    contractNo: `DMN-${id.slice(-6).toUpperCase()}`,
    reference: id,
    contractDate: formatDate(contract.createdAt || new Date()),
    parties: [party(client, "الطرف الأول · صاحب العمل"), party(contractor, "الطرف الثاني · المقاول")],
    agreedPrice: money(contract.agreedPrice),
    duration: arabicMonths(contract.durationMonths),
    startDate: formatDate(contract.startDate),
    endDate: formatDate(contract.endDate),
    project: {
      title: text(project.title || project.name),
      location: text(project.location || project.address),
      type: BUILDING[project.buildingType] || text(project.buildingType),
      finishing: FINISHING[String(project.finishingLevel || "").toLowerCase()] || text(project.finishingLevel),
      area: project.area ? `<span class="num">${qty(project.area)}</span> م²` : DASH,
      floors: text(project.floors),
      description: String(contract.projectDescription || project.description || "").trim(),
    },
    stages,
    materials,
    services: materials.length ? [] : contract.materialsAndServices || [],
    customTerms: String(contract.terms || "").trim(),
    paymentNote: String(paymentNote || "").trim(),
  };
}

const footer = (no, ref) => `
  <div style="width:100%;padding:0 12mm;font-family:monospace;font-size:7.5px;color:#7a7d85;display:flex;justify-content:space-between;">
    <span>Damanah · Contract ${no} · Ref ${ref}</span>
    <span><span class="pageNumber"></span> / <span class="totalPages"></span></span>
  </div>`;

let compiled = null;

module.exports = async function generateContractPdf(contract, absPdfPath) {
  compiled = compiled || Handlebars.compile(fs.readFileSync(TEMPLATE, "utf8"));
  const data = buildData(contract);
  const html = compiled(data);

  const browser = await puppeteer.launch({
    headless: "new",
    args: ["--no-sandbox", "--disable-setuid-sandbox", "--disable-dev-shm-usage", "--disable-gpu"],
  });
  try {
    const page = await browser.newPage();
    page.setDefaultNavigationTimeout(60000);
    await page.setContent(html, { waitUntil: "load" });
    await page.evaluate(() => document.fonts.ready);
    await page.pdf({
      path: absPdfPath,
      format: "A4",
      printBackground: true,
      displayHeaderFooter: true,
      headerTemplate: "<span></span>",
      footerTemplate: footer(data.contractNo, data.reference),
      margin: { top: "14mm", right: "12mm", bottom: "16mm", left: "12mm" },
    });
    return true;
  } finally {
    await browser.close();
  }
};

module.exports.buildData = buildData;
