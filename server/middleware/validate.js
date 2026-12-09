// Request body validation (zod). Unknown keys are dropped; types are coerced where the app sends strings.
const { z } = require("zod");

const objectId = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const email = z.string().trim().toLowerCase().email().max(254);
const role = z.enum(["client", "contractor", "admin"]);
const text = (max) => z.string().trim().max(max);
// "" and null from forms mean "not given"
const blankable = (schema) => z.preprocess((v) => (v === "" || v === null ? undefined : v), schema.optional());

// An empty variant key falls back to the label, so the admin form can leave it blank
const variantKeyFromLabel = (v) =>
  v && typeof v === "object" && !String(v.key ?? "").trim()
    ? { ...v, key: String(v.label ?? "").trim().toLowerCase().replace(/\s+/g, "_") }
    : v;
const materialSchema = z.object({
  name: text(120).min(1),
  unit: text(30).min(1),
  category: blankable(text(40)),
  variants: z.array(z.preprocess(variantKeyFromLabel, z.object({
    key: text(60).min(1),
    label: text(120).min(1),
    pricePerUnit: z.coerce.number().min(0).max(1000000),
    quantityPerM2: z.coerce.number().min(0).max(100000).optional().default(0),
  }))).max(30).default([]),
});

const schemas = {
  login: z.object({ email, password: z.string().min(1).max(128) }),
  resendVerification: z.object({ email }),
  forgotPassword: z.object({ role, email }),
  resetPassword: z.object({
    role,
    email,
    otp: z.string().trim().regex(/^[1-9]\d{5}$/, "OTP must be 6 digits"),
    newPassword: z.string().min(8).max(128),
  }),
  offer: z.object({
    price: z.coerce.number().positive().max(100_000_000),
    message: text(1000).optional().default(""),
    durationMonths: blankable(z.coerce.number().int().min(1).max(120)),
  }),
  contractorRef: z.object({ contractorId: objectId }),
  labourRates: z.object({
    rates: z.partialRecord(z.enum(["structure", "blockwork", "plaster", "tiling", "painting", "stone", "insulation", "interlock"]), z.coerce.number().min(0).max(10000)),
  }),
  reestimate: z.object({ dryRun: z.boolean().optional() }),
  adminUserUpdate: z.object({
    name: text(80).pipe(z.string().min(2)).optional(),
    email: email.optional(),
    phone: z.string().trim().regex(/^\+?\d{7,15}$/, "Invalid phone").optional(),
  }).strict(),
  tip: z.object({
    title: text(120).pipe(z.string().min(1)),
    subtitle: text(200).pipe(z.string().min(1)),
    content: text(5000).pipe(z.string().min(1)),
    imageUrl: z.string().trim().url().max(500).refine((u) => u.startsWith("https://"), "Use an https link"),
    category: text(40).optional(),
  }),
  material: materialSchema,
  materialBulk: z.array(materialSchema).min(1).max(200),
  chatOpen: z.object({ projectId: objectId, contractorId: objectId.optional() }),
  chatMessage: z.object({
    // control characters other than newline and tab are dropped
    text: z.string().transform((s) => s.replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "").trim()).pipe(z.string().min(1, "Write a message").max(2000)),
  }),
  disputeOpen: z.object({
    projectId: objectId,
    milestoneId: objectId.optional(),
    reason: z.enum(["quality", "delay", "payment", "scope", "other"]),
    description: z.string().transform((s) => s.replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "").trim()).pipe(z.string().min(10, "Describe the problem in a few words").max(2000)),
  }),
  disputeComment: z.object({
    text: z.string().transform((s) => s.replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "").trim()).pipe(z.string().min(1, "Write a reply").max(2000)),
  }),
  disputeUpdate: z.object({
    status: z.enum(["in_review", "resolved", "rejected"]),
    resolution: z.string().transform((s) => s.replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "").trim()).pipe(z.string().max(2000)).optional(),
  }),
  estimatePreview: z.object({
    selections: z.array(z.object({ materialId: objectId, variantKey: text(60).min(1) })).min(1).max(60),
  }),
  projectStatus: z.object({ status: z.enum(["completed", "cancelled"]) }),
  milestoneNote: z.object({ note: text(1000).optional().default("") }),
  milestoneReject: z.object({ note: z.string().trim().min(3, "Say what needs to change").max(1000) }),
  review: z.object({
    quality: z.coerce.number().int().min(1).max(5),
    timeliness: z.coerce.number().int().min(1).max(5),
    value: z.coerce.number().int().min(1).max(5),
    comment: text(1000).optional().default(""),
  }),
  createContract: z.object({
    project: objectId,
    milestones: z
      .array(z.object({ title: z.string().trim().min(2).max(80), percent: z.coerce.number().min(1).max(100) }))
      .max(10)
      .optional(),
    durationMonths: blankable(z.coerce.number().int().min(1).max(120)),
    paymentTerms: text(3000).optional(),
    projectDescription: text(3000).optional(),
    terms: text(5000).optional(),
    startDate: blankable(z.coerce.date()),
    endDate: blankable(z.coerce.date()),
    materialsAndServices: z.array(text(300)).max(200).optional(),
  }),
};

function validate(name) {
  const schema = schemas[name];
  if (!schema) throw new Error(`Unknown schema ${name}`);
  return (req, res, next) => {
    const result = schema.safeParse(req.body ?? {});
    if (!result.success) {
      const issue = result.error.issues[0];
      const field = issue.path.join(".") || "body";
      return res.status(400).json({ message: `Invalid ${field}: ${issue.message}` });
    }
    req.body = result.data;
    next();
  };
}

module.exports = { validate, schemas };
