// Security checks against a RUNNING local server (never run against production).
// Usage (from server/, with `node index.js` running and `npm run seed` done):
//   node tests/security.e2e.js
require("dotenv").config({ path: require("path").join(__dirname, "..", ".env"), quiet: true });
const creds = require("../seed-credentials.local.json");

const B = process.env.E2E_BASE_URL || "http://localhost:5000";
if (!/^http:\/\/(localhost|127\.0\.0\.1)/.test(B)) throw new Error("Local server only");
let pass = 0;
let fail = 0;

async function call(method, path, { token, body, headers = {} } = {}) {
  const r = await fetch(B + path, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}), ...headers },
    body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
  });
  return { s: r.status, h: r.headers, j: await r.json().catch(() => null) };
}
function check(label, got, expected) {
  const ok = expected.includes(got);
  ok ? pass++ : fail++;
  console.log(`${ok ? "PASS" : "FAIL"}  ${label}: ${got}${ok ? "" : ` (expected ${expected.join("/")})`}`);
}

(async () => {
  const root = await call("GET", "/api/health");
  check("HSTS header", Boolean(root.h.get("strict-transport-security")), [true]);
  check("CSP header", Boolean(root.h.get("content-security-policy")), [true]);
  check("X-Frame-Options", root.h.get("x-frame-options"), ["SAMEORIGIN", "DENY"]);
  check("X-Content-Type-Options", root.h.get("x-content-type-options"), ["nosniff"]);
  check("X-Powered-By hidden", root.h.get("x-powered-by"), [null]);
  check("unknown route is JSON 404", (await call("GET", "/api/nope")).s, [404]);
  check("bad JSON is 400", (await call("POST", "/api/auth/client/login", { body: "{bad" })).s, [400]);

  // Tips are shown to everyone: adding one needs an admin
  check("tip without login refused", (await call("POST", "/api/tips", { body: { title: "x", subtitle: "x", content: "x", imageUrl: "https://x.y/z.png" } })).s, [401]);

  // Injection attempt on login
  check("operator injection in login refused", (await call("POST", "/api/auth/client/login", { body: { email: { $gt: "" }, password: "x" } })).s, [400]);

  // Login with the seeded client, then rate limit on a throwaway e-mail
  const email = "client.test@damanah.local";
  const login = await call("POST", "/api/auth/client/login", { body: { email, password: creds[email].password } });
  check("valid login", login.s, [200]);
  const token = login.j.token;
  const payload = JSON.parse(Buffer.from(token.split(".")[1], "base64url").toString());
  check("token lifetime ≤ 7 days", payload.exp - payload.iat <= 7 * 24 * 3600, [true]);
  check("forged alg=none token refused", (await call("GET", "/api/projects/my", {
    token: `${Buffer.from('{"alg":"none","typ":"JWT"}').toString("base64url")}.${token.split(".")[1]}.`,
  })).s, [401]);

  let last;
  for (let i = 0; i < 11; i++) {
    last = await call("POST", "/api/auth/client/login", { body: { email: "nobody@damanah.local", password: "wrong" } });
  }
  check("11th failed login is rate limited", last.s, [429]);
  check("other account still can log in", (await call("POST", "/api/auth/client/login", { body: { email, password: creds[email].password } })).s, [200]);

  // Password reset needs e-mail; random OTP guesses are rejected
  check("reset without e-mail refused", (await call("POST", "/api/client/account/reset-password", { body: { role: "client", otp: "123456", newPassword: "Aa1!aaaaaa" } })).s, [400]);
  check("reset with wrong OTP refused", (await call("POST", "/api/client/account/reset-password", { body: { role: "client", email, otp: "123456", newPassword: "Aa1!aaaaaa" } })).s, [400]);

  // Admin sign-up disabled while the configured secret is short/wrong
  check("admin register without secret", (await call("POST", "/api/auth/admin/register", { body: {} })).s, [403]);

  // Validation on business endpoints
  check("offer with text price refused", (await call("POST", "/api/projects/000000000000000000000000/offers", {
    token: (await call("POST", "/api/auth/contractor/login", { body: { email: "contractor.test@damanah.local", password: creds["contractor.test@damanah.local"].password } })).j.token,
    body: { price: "abc" },
  })).s, [400]);
  check("contract with bad project id refused", (await call("POST", "/api/contracts", { token, body: { project: "x" } })).s, [400]);

  console.log(`\n${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => {
  console.error("ERROR:", e.message);
  process.exit(1);
});
