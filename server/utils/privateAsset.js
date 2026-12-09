// Private Cloudinary files (ID documents, licences, contracts) are uploaded with type "authenticated".
// Their stored URL is never handed out as-is: on every read it becomes a download link that
// expires after LINK_TTL_SECONDS (30 min). Old public files keep working unchanged.
const cloudinary = require("../config/cloudinaryConfig");

const LINK_TTL_SECONDS = 30 * 60;
const AUTH_URL =
  /^https?:\/\/res\.cloudinary\.com\/[^/]+\/(image|raw|video)\/authenticated\/(?:s--[^/]+--\/)?(?:v\d+\/)?(.+)$/;

function signPrivateUrl(url) {
  if (typeof url !== "string") return url;
  const m = url.match(AUTH_URL);
  if (!m) return url;
  const [, resourceType, rest] = m;
  const path = decodeURIComponent(rest.split("?")[0]);
  const dot = path.lastIndexOf(".");
  // raw files keep their extension in the public id; images/pdf pages are id + format
  const publicId = resourceType === "raw" || dot < 0 ? path : path.slice(0, dot);
  const format = resourceType === "raw" || dot < 0 ? "" : path.slice(dot + 1);
  return cloudinary.utils.private_download_url(publicId, format, {
    resource_type: resourceType,
    type: "authenticated",
    expires_at: Math.floor(Date.now() / 1000) + LINK_TTL_SECONDS,
  });
}

module.exports = { signPrivateUrl, LINK_TTL_SECONDS };
