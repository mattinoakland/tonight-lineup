// Builds feed.json (what the Roku app reads) from the page's data.
// Usage: node build-feed.js catalog.json state.json [deeplinks.json] > feed.json
const fs = require('fs');
const [catPath, statePath, linkPath] = process.argv.slice(2);
const cat = JSON.parse(fs.readFileSync(catPath, 'utf8'));
const st = JSON.parse(fs.readFileSync(statePath, 'utf8') || '{}');
let links = {};
try { if (linkPath) links = JSON.parse(fs.readFileSync(linkPath, 'utf8')); } catch (e) {}

const CH = { netflix: '12', hulu: '2285', disney: '291097', prime: '13', hbomax: '61322', peacock: '593099', paramount: '31440', apple: '551012' };
const ST = { now: 'New episodes', soon: 'Coming soon', wait: 'Waiting', done: 'Ready to binge' };
const slug = s => String(s).toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const w = st.w || {}, r = st.r || {}, seen = st.s || {}, showKids = st.kids === true;

const shows = [];
for (const [k, a] of Object.entries(cat.apps || {})) {
  for (const row of a.shows || []) {
    const [t, s, g, status, note, blurb, kid] = row;
    const id = k + ':' + slug(t);
    shows.push({ id, app: k, t, s: typeof s === 'number' ? s : null, g, status: ST[status] ? status : 'wait', note, kid: kid === 1 || kid === true, appName: a.name, color: a.c });
  }
}
for (const c of st.c || []) {
  const a = (cat.apps || {})[c.a]; if (!a) continue;
  shows.push({ id: c.id, app: c.a, t: c.t, s: null, g: '', status: ST[c.st] ? c.st : 'wait', note: '', custom: true, appName: a.name, color: a.c });
}
const hex = c => { let h = String(c || '#888888').replace('#', ''); if (h.length === 3) h = h.split('').map(x => x + x).join(''); return /^[0-9a-fA-F]{6}$/.test(h) ? '0x' + h.toUpperCase() + 'FF' : '0x888888FF'; };
const okKid = s => showKids || !s.kid;
const item = s => ({
  t: s.t, appName: s.appName, color: hex(s.color), channelId: CH[s.app] || '', contentId: links[s.id] || '', mediaType: 'series',
  note: s.note || '', genre: s.g || '', status: s.status, statusText: ST[s.status], score: s.s == null ? '' : String(s.s)
});
const byScore = (a, b) => (b.s ?? 101) - (a.s ?? 101);

const mine = shows.filter(s => w[s.id] && (s.custom || (okKid(s) && r[s.id] !== -1)));
const sections = [];
const add = (key, title, list) => { if (list.length) sections.push({ key, title, items: list.map(item) }); };
add('now', 'New episodes', mine.filter(s => s.status === 'now').sort(byScore));
add('back', 'Back with new episodes', shows.filter(s => !s.custom && seen[s.id] && !w[s.id] && r[s.id] !== -1 && okKid(s) && (s.status === 'now' || s.status === 'soon')).sort(byScore));
add('soon', 'Coming soon', mine.filter(s => s.status === 'soon').sort(byScore));
add('done', 'Ready to binge', mine.filter(s => s.status === 'done').sort(byScore));
add('wait', 'Waiting on next season', mine.filter(s => s.status === 'wait').sort(byScore));
const fresh = s => (s.status === 'now' || s.status === 'soon') ? 0 : 1;
add('discover', 'Worth starting', shows.filter(s => !s.custom && !w[s.id] && !seen[s.id] && r[s.id] !== -1 && okKid(s) && (s.s == null || s.s >= 80))
  .sort((a, b) => fresh(a) - fresh(b) || (a.s == null ? -1 : 0) - (b.s == null ? -1 : 0) || (b.s ?? 0) - (a.s ?? 0)).slice(0, 15));

let updated = '';
const at = new Date(cat.at || cat.asOf || Date.now());
if (!isNaN(at)) updated = at.toLocaleString('en-US', { timeZone: 'America/Los_Angeles', weekday: 'short', hour: 'numeric', minute: '2-digit' });
process.stdout.write(JSON.stringify({ updated, generatedAt: new Date().toISOString(), sections }, null, 1) + '\n');
