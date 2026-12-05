// Applies marks the Roku app left in inbox/ to the page's watch state.
// Usage: node feed/apply-inbox.js state.json inbox/ out-state.json
// Prints {"changed": bool, "applied": [file paths]}. Writes out-state.json (the full state, other fields kept).
// Marks: {"id":"netflix:arcane","act":"watch"|"unwatch"|"seen"|"pass","at":<unix seconds>}. Oldest first; the TV's mark wins.
// seen = "I've seen it" (state.s, as the page marks it); pass = "Not interested" (state.r = -1). Both hide the show.
const fs = require('fs');
const path = require('path');
const [statePath, inboxDir, outPath] = process.argv.slice(2);
const state = JSON.parse(fs.readFileSync(statePath, 'utf8') || '{}') || {};
let files = [];
try { files = fs.readdirSync(inboxDir).filter(f => f.endsWith('.json')); } catch (e) {}
const marks = [];
for (const f of files) {
  const p = path.join(inboxDir, f);
  try {
    const m = JSON.parse(fs.readFileSync(p, 'utf8'));
    if (typeof m.id === 'string' && /^[a-z0-9]+:[a-z0-9-]+$/.test(m.id) && ['watch', 'unwatch', 'seen', 'pass'].includes(m.act)) marks.push({ ...m, p });
    else marks.push({ bad: true, p });
  } catch (e) { marks.push({ bad: true, p }); }
}
marks.sort((a, b) => (a.at || 0) - (b.at || 0) || a.p.localeCompare(b.p));
const w = { ...(state.w || {}) }, s = { ...(state.s || {}) }, r = { ...(state.r || {}) };
let changed = false;
for (const m of marks) {
  if (m.bad) continue;
  if (m.act === 'watch') {
    if (!w[m.id]) { w[m.id] = (m.at || Math.floor(Date.now() / 1000)) * 1000; changed = true; }
    if (s[m.id]) { delete s[m.id]; changed = true; }
  } else if (m.act === 'seen') {
    if (!s[m.id]) { s[m.id] = (m.at || Math.floor(Date.now() / 1000)) * 1000; changed = true; }
    if (w[m.id]) { delete w[m.id]; changed = true; }
  } else if (m.act === 'pass') {
    if (r[m.id] !== -1) { r[m.id] = -1; changed = true; }
    if (w[m.id]) { delete w[m.id]; changed = true; }
  } else if (w[m.id]) { delete w[m.id]; changed = true; }
}
const out = { ...state, w, s };
if (Object.keys(r).length || state.r) out.r = r;
if (changed) out.at = Date.now();
fs.writeFileSync(outPath, JSON.stringify(out));
process.stdout.write(JSON.stringify({ changed, applied: marks.map(m => m.p) }) + '\n');
