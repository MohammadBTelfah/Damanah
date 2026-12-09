// Checks that every tr('...') key in lib/ has an Arabic entry in lib/i18n/ar.json.
// Usage (from client/damanah_app):  node tool/check_ar.js
const fs = require("fs");
const path = require("path");
const lib = path.join(__dirname, "..", "lib");
const map = JSON.parse(fs.readFileSync(path.join(lib, "i18n", "ar.json"), "utf8"));
const files = [];
(function walk(d) {
  for (const f of fs.readdirSync(d)) {
    const p = path.join(d, f);
    if (fs.statSync(p).isDirectory()) { if (f !== "i18n") walk(p); }
    else if (p.endsWith(".dart")) files.push(p);
  }
})(lib);
const re = /\btr\(\s*(?:[^'"()]*\?\s*)?'((?:\\.|[^'\\])*)'/g;
const missing = [];
let used = 0;
for (const f of files) {
  const s = fs.readFileSync(f, "utf8");
  for (const m of s.matchAll(re)) {
    const key = m[1].replace(/\\(['$\\])/g, "$1");
    if (key.startsWith("${")) continue; // dynamic value, e.g. a stage title
    used++;
    if (!(key in map)) missing.push(`${path.relative(lib, f)}: ${key}`);
  }
}
console.log(missing.length ? missing.join("\n") : `ok: ${used} tr() calls, all have Arabic`);
process.exit(missing.length ? 1 : 0);
