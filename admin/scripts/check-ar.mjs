// Lists English strings passed to t(...) (and label tables) that have no Arabic in src/lib/ar.ts.
// Usage: node scripts/check-ar.mjs [--list]
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

const root = new URL("../src/", import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, "$1");
const files = [];
(function walk(d) {
  for (const f of readdirSync(d)) {
    const p = join(d, f);
    if (statSync(p).isDirectory()) {
      if (f !== "ui") walk(p);
    } else if (/\.(tsx?|mjs)$/.test(f) && !p.endsWith("ar.ts")) files.push(p);
  }
})(root);

const found = new Set();
const call = /\bt\(\s*"((?:[^"\\]|\\.)*)"/g;
// label tables: lines like  key: "English text",  or { key: "x", label: "English" }
const table = /(?:label|^\s*[a-z_]+):\s*"([A-Z][^"]*)"/gm;
for (const f of files) {
  const s = readFileSync(f, "utf8");
  for (const m of s.matchAll(call)) found.add(m[1]);
  if (/status\.ts$|pricing\.tsx$|materials\.tsx$|overview\.tsx$|users\.tsx$/.test(f)) for (const m of s.matchAll(table)) found.add(m[1]);
}

const arSrc = readFileSync(join(root, "lib", "ar.ts"), "utf8");
const have = new Set([...arSrc.matchAll(/^\s*"((?:[^"\\]|\\.)*)":/gm)].map((m) => m[1]));
const missing = [...found].filter((k) => !have.has(k)).sort();
if (process.argv.includes("--list")) console.log(JSON.stringify(missing, null, 1));
console.log(`${found.size} strings, ${missing.length} without Arabic`);
process.exit(missing.length ? 1 : 0);
