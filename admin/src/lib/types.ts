// Shapes returned by the admin API (server/controllers/adminController.js and friends)

export type Role = "client" | "contractor" | "admin";
export type ReviewStatus = "none" | "pending" | "verified" | "rejected";

export type User = {
  _id: string;
  role: Role;
  name: string;
  email: string;
  phone?: string;
  isActive?: boolean;
  emailVerified?: boolean;
  createdAt?: string;
  profileImageUrl?: string | null;
  identityStatus?: ReviewStatus;
  identityDocumentUrl?: string | null;
  nationalId?: string | null;
  fullNameFromId?: string | null;
  contractorStatus?: ReviewStatus;
  contractorDocumentUrl?: string | null;
  ratingAvg?: number;
  ratingCount?: number;
  completedProjects?: number;
};

export type IdentityDetails = User & {
  accountName?: string;
  extractedName?: string | null;
  officialName?: string;
  identityData?: { extractedName?: string; extractedNationalId?: string; confidence?: number } | null;
  nationalIdConfidence?: number | null;
};

export type Dashboard = {
  counts: {
    clients: number;
    contractors: number;
    pendingContractors: number;
    materials: number;
    projects: { draft: number; open: number; in_progress: number; completed: number; cancelled: number };
    offers: number;
    activeContracts: number;
    completedContracts: number;
    contractValue: number;
    paidValue: number;
    openDisputes: number;
  };
  ticker: { name: string; unit: string; price: number; changePct: number }[];
  priceTrend: { name: string; steel: number | null; cement: number | null }[];
  recent: { kind: "activity" | "price" | "user"; text: string; at: string }[];
};

export type Party = { _id: string; name: string; email?: string; phone?: string };

export type DisputeStatus = "open" | "in_review" | "resolved" | "rejected";
export type Dispute = {
  _id: string;
  project: { _id: string; title: string; status?: string } | null;
  milestoneId?: string | null;
  milestoneTitle?: string | null;
  openedByRole: "client" | "contractor";
  reason: "quality" | "delay" | "payment" | "scope" | "other";
  description: string;
  status: DisputeStatus;
  resolution?: string | null;
  resolvedAt?: string | null;
  comments: { _id: string; byRole: "client" | "contractor" | "admin"; text: string; createdAt: string }[];
  client: Party | null;
  contractor: Party | null;
  createdAt: string;
  updatedAt: string;
  contract?: { agreedPrice: number; status: string; milestones: { title: string; amount: number; status: string }[] } | null;
};

export type Variant = { key: string; label: string; pricePerUnit: number; quantityPerM2?: number };
export type Material = { _id: string; name: string; unit: string; category?: string | null; variants: Variant[]; updatedAt?: string };

export type Trade = { key: string; label: string; unit: string; rate: number; defaultRate: number };
export type PriceChange = {
  _id: string;
  kind: "material" | "labour";
  name: string;
  variantLabel?: string | null;
  unit?: string | null;
  oldPrice: number | null;
  newPrice: number | null;
  admin?: { name: string } | null;
  createdAt: string;
};
export type ReestimateResult = {
  dryRun: boolean;
  checked: number;
  changed: number;
  results: { projectId: string; title: string; status: string; before?: number; after?: number; changePct?: number; error?: string }[];
};
