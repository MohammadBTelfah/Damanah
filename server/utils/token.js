const jwt = require("jsonwebtoken");

// Token lifetime is configurable; default 7 days (was 30).
const EXPIRES_IN = process.env.JWT_EXPIRES_IN || "7d";

function signToken(id, role) {
  return jwt.sign({ id: String(id), role }, process.env.JWT_SECRET, {
    algorithm: "HS256",
    expiresIn: EXPIRES_IN,
  });
}

function verifyToken(token) {
  return jwt.verify(token, process.env.JWT_SECRET, { algorithms: ["HS256"] });
}

module.exports = { signToken, verifyToken };
