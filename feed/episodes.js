// Episode numbers and dates for the TV app, read from a show's note (after dates became {YYYY-MM-DD} tokens).
const fs = require('fs'), path = require('path');

// Shows whose app releases episodes on a different day than TMDB says (TMDB has the cable airing).
// release-days.json: { "<show id>": { "from": <weekday TMDB uses, 0 = Sunday>, "days": <shift> } }
// Only dates on that weekday move, so a date that's already right is left alone.
let RELEASE = {};
try { RELEASE = JSON.parse(fs.readFileSync(path.join(__dirname, 'release-days.json'), 'utf8')); } catch (e) {}
function shiftDates(id, t) {
  const r = RELEASE[id];
  if (!r) return t;
  return String(t || '').replace(/\{(\d{4}-\d{2}-\d{2})\}/g, (all, iso) => {
    const d = new Date(iso + 'T12:00:00Z');
    if (d.getUTCDay() !== r.from) return all;
    d.setUTCDate(d.getUTCDate() + r.days);
    return '{' + d.toISOString().slice(0, 10) + '}';
  });
}

// [[season * 1000 + episode, "YYYY-MM-DD"], ...]: the episodes a note dates. A date of "" means out, day unknown.
// prev: what the last feed had. Kept when the note no longer says which episode is the latest one out
// ("Next season TBA"), so a finale you haven't watched isn't forgotten.
function episodesOf(noteT, today, prev) {
  const t = String(noteT || ''), D = '\\{(\\d{4}-\\d{2}-\\d{2})\\}', ev = [];
  let m, base = 0;
  const put = (s, e, d) => { ev.push([s * 1000 + e, d]); };
  for (m of t.matchAll(new RegExp('S(\\d+)E(\\d+)(?:[–-]E?(\\d+))? out ' + D, 'g'))) {
    put(+m[1], +(m[3] || m[2]), m[4]);
    // The next episode is dated, so the ones before it are out.
    if (m[4] > today && +m[2] > 1) put(+m[1], +m[2] - 1, '');
  }
  for (m of t.matchAll(new RegExp('S(\\d+): eps? (\\d+)(?:[–-](\\d+))? out ' + D, 'g'))) put(+m[1], +(m[3] || m[2]), m[4]);
  if ((m = t.match(new RegExp('all (\\d+) eps out ' + D, 'i'))) && /limited series/i.test(t)) put(1, +m[1], m[2]);
  for (const [v] of ev) base = Math.max(base, v);
  if (base) for (m of t.matchAll(new RegExp('(?:new episode|finale) ' + D, 'g'))) ev.push([base + 1, m[1]]);
  for (m of t.matchAll(new RegExp('S(\\d+) premieres ' + D + '(?: \\((\\d+) eps\\))?', 'g'))) put(+m[1], +(m[3] || 1), m[2]);
  const dated = ev.filter(e => e[1] && e[1] <= today).length;
  if (!dated) {
    const out = (prev || []).filter(e => e[1] <= today);
    const top = Math.max(0, ...out.map(e => e[0]));
    // Keep the real date of an episode we only inferred was out.
    const rest = ev.filter(e => !(e[1] === '' && e[0] <= top));
    return [...out.filter(e => e[0] === top), ...rest];
  }
  return ev;
}
module.exports = { shiftDates, episodesOf };
