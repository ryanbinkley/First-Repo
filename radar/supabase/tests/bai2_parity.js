// What the browser does with a BAI2 file, for checking the database's bank inbox against it.
// Runs Radar's own reader, sorting rules and fingerprinting, taken straight from dashboard.html.
//
//   node bai2_parity.js dashboard.html file.bai2 rules.json > expected.json
//
// rules.json is radar_state() -> 'importRules'. Prints {sha256, txns: [{fp, line, rule}], balances, issues}.
const fs = require("fs"), crypto = require("crypto");
const [html, bai2, rulesFile] = process.argv.slice(2);
const src = fs.readFileSync(html, "utf8");

// lift a top-level `function name(...) {...}` or `const name = ...;` out of the page
function lift(name) {
  let i = src.indexOf(`function ${name}(`);
  if (i >= 0) {
    let depth = 0, j = src.indexOf("{", i);
    for (; j < src.length; j++) { if (src[j] === "{") depth++; else if (src[j] === "}" && --depth === 0) break; }
    return src.slice(i, j + 1);
  }
  i = src.indexOf(`const ${name} =`);
  if (i < 0) throw new Error(`${name} not found in ${html}`);
  return src.slice(i, src.indexOf(";\n", i) + 1);
}
const code = ["squash", "BAI_CODES", "readBAI2", "matchRule", "internalTransfer", "categorize"].map(lift).join("\n");
const state = { importRules: JSON.parse(fs.readFileSync(rulesFile, "utf8") || "[]") };
const fmt = v => String(v), fmtDate = d => d;   // only used in readBAI2's messages
const run = new Function("state", "fmt", "fmtDate", code + "\nreturn { readBAI2, categorize };");
const { readBAI2, categorize } = run(state, fmt, fmtDate);

// the browser's FileReader + TextDecoder: UTF-8, a leading byte-order mark dropped
const text = new TextDecoder().decode(fs.readFileSync(bai2));
const sha = s => crypto.createHash("sha256").update(s, "utf8").digest("hex");
const read = readBAI2(text), pi = { txns: read.txns };
categorize(pi);
// cloudImportFile(): the fingerprint of each transaction
const seen = {}, txns = [];
for (const t of pi.txns) {
  const k = [t.acct, t.date, t.amount.toFixed(2), t.desc, t.ref, t.ref2, t.text, t.type, t.trc].join("|");
  seen[k] = (seen[k] || 0) + 1;
  txns.push({ fp: sha(k + "#" + seen[k]), acct: t.acct, date: t.date, amount: t.amount.toFixed(2), desc: t.desc,
              ref: t.ref, ref2: t.ref2, text: t.text, type: t.type, line: t.lineId || "", rule: t.ruleId || "" });
}
process.stdout.write(JSON.stringify({ sha256: sha(text), txns, balances: read.balances, issues: read.issues.length }));
