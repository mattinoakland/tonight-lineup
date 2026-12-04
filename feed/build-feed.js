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
    shows.push({ id, app: k, t, s: typeof s === 'number' ? s : null, g, status: ST[status] ? status : 'wait', note, blurb: blurb || '', kid: kid === 1 || kid === true, appName: a.name, color: a.c });
  }
}
for (const c of st.c || []) {
  const a = (cat.apps || {})[c.a]; if (!a) continue;
  shows.push({ id: c.id, app: c.a, t: c.t, s: null, g: '', status: ST[c.st] ? c.st : 'wait', note: '', custom: true, appName: a.name, color: a.c });
}
const hex = c => { let h = String(c || '#888888').replace('#', ''); if (h.length === 3) h = h.split('').map(x => x + x).join(''); return /^[0-9a-fA-F]{6}$/.test(h) ? '0x' + h.toUpperCase() + 'FF' : '0x888888FF'; };
const okKid = s => showKids || !s.kid;
const item = (s, rank) => ({
  t: s.t, appName: s.appName, color: hex(s.color), channelId: CH[s.app] || '', contentId: links[s.id] || '', mediaType: 'series',
  note: s.note || '', genre: s.g || '', status: s.status, statusText: ST[s.status], score: s.s == null ? '' : String(s.s),
  blurb: s.blurb || '', rank: rank ? String(rank) : '', liked: r[s.id] === 1, watching: !!w[s.id]
});
const byScore = (a, b) => (b.s ?? 101) - (a.s ?? 101);

const BAR = 80;
const qualifies = s => s.s == null || s.s >= BAR;
const vis = s => okKid(s) && r[s.id] !== -1 && !seen[s.id];
const fresh = s => (s.status === 'now' || s.status === 'soon') ? 0 : 1;

// Tonight: your shows, plus seen shows that are back. Empty list -> top-rated picks, like the page.
const mine = shows.filter(s => w[s.id] && (s.custom || (okKid(s) && r[s.id] !== -1)));
const sections = [];
const add = (key, title, list) => { if (list.length) sections.push({ key, title, items: list.map(s => item(s)) }); };
const back = shows.filter(s => !s.custom && seen[s.id] && !w[s.id] && r[s.id] !== -1 && okKid(s) && (s.status === 'now' || s.status === 'soon')).sort(byScore);
add('now', 'New episodes', mine.filter(s => s.status === 'now').sort(byScore));
add('back', 'Back with new episodes', back);
add('soon', 'Coming soon', mine.filter(s => s.status === 'soon').sort(byScore));
add('done', 'Ready to binge', mine.filter(s => s.status === 'done').sort(byScore));
add('wait', 'Waiting on next season', mine.filter(s => s.status === 'wait').sort(byScore));
if (!mine.length && !back.length)
  add('picks', 'Highest rated across your apps', shows.filter(s => s.s != null && vis(s)).sort((a, b) => b.s - a.s).slice(0, 5));

// Discover: everything that clears the bar and isn't on your list. New and airing first, then highest rated.
const discover = shows.filter(s => !s.custom && qualifies(s) && !w[s.id] && vis(s))
  .sort((a, b) => fresh(a) - fresh(b) || (a.s == null ? -1 : 0) - (b.s == null ? -1 : 0) || (b.s ?? 0) - (a.s ?? 0));

// By app: each app's shows that clear the bar, best first, ranked.
const appSections = [];
for (const [k, a] of Object.entries(cat.apps || {})) {
  const list = shows.filter(s => s.app === k && !s.custom && qualifies(s) && vis(s))
    .sort((x, y) => (x.s == null ? -1 : 0) - (y.s == null ? -1 : 0) || (y.s ?? 0) - (x.s ?? 0));
  let rk = 0;
  if (list.length) appSections.push({ key: 'app-' + k, title: a.name, items: list.map(s => item(s, s.s == null ? 0 : ++rk)) });
}
const views = {
  discover: discover.length ? [{ key: 'discover', title: 'Worth starting', items: discover.map(s => item(s)) }] : [],
  apps: appSections
};

let updated = '';
const at = new Date(cat.at || cat.asOf || Date.now());
if (!isNaN(at)) updated = at.toLocaleString('en-US', { timeZone: 'America/Los_Angeles', weekday: 'short', hour: 'numeric', minute: '2-digit' });
process.stdout.write(JSON.stringify({ updated, generatedAt: new Date().toISOString(), sections, views }, null, 1) + '\n');
