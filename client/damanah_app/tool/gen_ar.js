// Generates lib/i18n/ar.dart from lib/i18n/ar.json.
// Usage (from client/damanah_app):  node tool/gen_ar.js
const fs = require("fs");
const path = require("path");
const src = path.join(__dirname, "..", "lib", "i18n", "ar.json");
const out = path.join(__dirname, "..", "lib", "i18n", "ar.dart");
const map = JSON.parse(fs.readFileSync(src, "utf8"));
const q = (s) => "'" + s.replace(/\\/g, "\\\\").replace(/'/g, "\\'").replace(/\$/g, "\\$").replace(/\n/g, "\\n") + "'";
const lines = Object.entries(map).map(([k, v]) => `  ${q(k)}: ${q(v)},`);
fs.writeFileSync(
  out,
  `// GENERATED from ar.json by tool/gen_ar.js. Edit ar.json, then run: node tool/gen_ar.js\n` +
    `// English text is the key; {name} marks a placeholder.\n\n` +
    `const Map<String, String> ar = {\n${lines.join("\n")}\n};\n`
);
console.log(`ar.dart: ${lines.length} entries`);
