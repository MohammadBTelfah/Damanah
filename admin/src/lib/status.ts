import type { Tone } from "@/components/common";

// English words here are translation keys (see lib/ar.ts)

export const statusWord = (s?: string | null) => (s === "verified" ? "Verified" : s === "rejected" ? "Rejected" : s === "pending" ? "Pending review" : "Not submitted");
export const statusTone = (s?: string | null): Tone => (s === "verified" ? "positive" : s === "rejected" ? "negative" : s === "pending" ? "warning" : "neutral");

export const DISPUTE_STATUS: Record<string, { label: string; tone: Tone }> = {
  open: { label: "Open", tone: "warning" },
  in_review: { label: "In review", tone: "info" },
  resolved: { label: "Resolved", tone: "positive" },
  rejected: { label: "Rejected", tone: "neutral" },
};

export const DISPUTE_REASON: Record<string, string> = {
  quality: "Work quality",
  delay: "Delay",
  payment: "Payment",
  scope: "Scope of work",
  other: "Other",
};

export const MILESTONE_STATUS: Record<string, string> = {
  pending: "Not started",
  submitted: "Submitted",
  approved: "Approved",
  rejected: "Rejected",
  paid: "Paid",
};
