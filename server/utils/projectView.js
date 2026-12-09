// What a contractor may see of a project. Other contractors' offers (price,
// message, contact) stay hidden so nobody can undercut a competitor; only the
// number of offers is kept. The client's phone and e-mail are shown only to
// the contractor who won the project.

const idOf = (x) => String(x?._id ?? x ?? "");

function forContractor(project, contractorId) {
  if (!project) return project;
  const p = typeof project.toObject === "function" ? project.toObject() : { ...project };
  const uid = String(contractorId);
  const offers = Array.isArray(p.offers) ? p.offers : [];
  p.offerCount = offers.length;
  p.offers = offers.filter((o) => idOf(o.contractor) === uid);
  // acceptedOffer is a copy of the winning offer: only its contractor sees it
  if (p.acceptedOffer && idOf(p.acceptedOffer.contractor) !== uid) {
    p.acceptedOffer = null;
  }
  if (p.owner && typeof p.owner === "object" && idOf(p.contractor) !== uid) {
    const { email, phone, ...rest } = p.owner;
    p.owner = rest;
  }
  delete p.sharedWith;
  return p;
}

module.exports = { forContractor };
