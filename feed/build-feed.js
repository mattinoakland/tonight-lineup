// Builds feed.json (what the Roku app reads) from the page's data.
// Usage: node build-feed.js catalog.json state.json [deeplinks.json] > feed.json
const fs = require('fs');
const [catPath, statePath, linkPath] = process.argv.slice(2);
const cat = JSON.parse(fs.readFileSync(catPath, 'utf8'));
const st = JSON.parse(fs.readFileSync(statePath, 'utf8') || '{}');
let links = {};
try { if (linkPath) links = JSON.parse(fs.readFileSync(linkPath, 'utf8')); } catch (e) {}
// Poster and backdrop art from TMDB, kept by fetch-art.js next to this script.
let art = {};
try { art = JSON.parse(fs.readFileSync(require('path').join(__dirname, 'art.json'), 'utf8')); } catch (e) {}
const IMG = 'https://image.tmdb.org/t/p/';
const artOf = (id, i, size) => { const a = art[id]; return a && a[i] ? IMG + size + a[i] : ''; };
// Where each show streams, from JustWatch, kept by fetch-links.js. Turned into a Roku deep link per app below.
let jw = {};
try { jw = JSON.parse(fs.readFileSync(require('path').join(__dirname, 'links.json'), 'utf8')); } catch (e) {}
// Show-page deep links, by app, in the form each Roku app accepts (tested on the TV). Apps not listed open to their home screen.
//   netflix: the title number from netflix.com/title/<n>
//   apple:   a tv.apple.com show URL built from the umc.cmc show id (opens the show page)
//   hulu:    the series id (plays your next episode)
//   disney:  the entity id from disneyplus.com/browse/entity-<id> (resumes where you left off, after picking a profile)
//   prime:   the ASIN in JustWatch's Roku link (resumes where you left off; starts S1E1 for a show you haven't begun)
//   hbomax:  the video id from play.hbomax.com/video/watch/<id> (resumes where you left off; Max's show ids don't work)
const DEEP = {
  netflix: u => { const m = u.match(/netflix\.com\/(?:[a-z-]+\/)?title\/(\d+)/); return m ? m[1] : ''; },
  hulu: (u, s, j) => j.s || '',
  prime: (u, s, j) => { const m = String(j.r || '').match(/^launch\/13\?contentID=([A-Z0-9]{10})\b/); return m ? m[1] : ''; },
  disney: u => { const m = u.match(/entity-([0-9a-f-]{36})/); return m ? m[1] : ''; },
  hbomax: u => { const m = u.match(/\/video\/watch\/([0-9a-f-]{36})/); return m ? m[1] : ''; },
  apple: (u, s) => {
    const m = u.match(/[?&]showId=(umc\.cmc\.[a-z0-9]+)/i) || u.match(/\/show\/[^/]+\/(umc\.cmc\.[a-z0-9]+)/i);
    return m ? 'https://tv.apple.com/us/show/' + slug(s.t) + '/' + m[1] : '';
  },
};
const contentIdOf = s => {
  let id = links[s.id] || '';
  if (!id && DEEP[s.app] && jw[s.id] && jw[s.id].w) id = DEEP[s.app](jw[s.id].w, s, jw[s.id]);
  return id ? encodeURIComponent(id) : '';
};

// Each show's episodes out so far come from its note, or from the last committed feed when the note stops saying.
const { shiftDates, episodesOf } = require('./episodes.js');
const prevEps = {};
try {
  const old = JSON.parse(require('child_process').execFileSync('git', ['show', 'HEAD:./feed.json'], { cwd: require('path').join(__dirname, '..'), maxBuffer: 1e8, stdio: ['ignore', 'pipe', 'ignore'] }));
  for (const secs of [old.sections || [], ...Object.values(old.views || {})]) for (const sec of secs) for (const it of sec.items || []) if (it.eps) prevEps[it.id] = it.eps;
} catch (e) { console.error('No earlier feed to carry episodes from: ' + e.message.split('\n')[0]); }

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
// The library (fetch-library.js): well-reviewed shows that aren't airing now. The top LIB_PER_APP per app you haven't
// added, seen or passed on, plus any you've added. Skipped when the catalog has the show, or you've dealt with it on another app.
const LIB_PER_APP = 50;
// Library titles the catalog or your lists know by a shorter name.
const SAME_AS = { 'arcane-league-of-legends': 'arcane', 'tom-clancy-s-jack-ryan': 'jack-ryan', 'star-wars-skeleton-crew': 'skeleton-crew' };
let library = [];
try { library = JSON.parse(fs.readFileSync(require('path').join(__dirname, 'library.json'), 'utf8')); } catch (e) {}
const bare = id => id.slice(id.indexOf(':') + 1);
const inCat = new Set(shows.map(s => bare(s.id)));
const dealt = new Set([...Object.keys(w), ...Object.keys(seen), ...Object.keys(r).filter(id => r[id] === -1)].map(bare));
const yearOf = {}, libCount = {};
for (const [k, t, s, g, blurb, kid, seasons, poster, backdrop, year] of library) {
  const b = SAME_AS[slug(t)] || slug(t), id = k + ':' + slug(t), a = (cat.apps || {})[k];
  yearOf[b] = year;
  if (!a || inCat.has(b) || seen[id] || r[id] === -1) continue;
  if (!w[id]) {
    if (dealt.has(b) || (kid && !showKids) || (libCount[k] || 0) >= LIB_PER_APP) continue;
    libCount[k] = (libCount[k] || 0) + 1;
  }
  shows.push({ id, app: k, t, s, g, status: 'done', note: seasons + (seasons === 1 ? ' season' : ' seasons'), blurb, kid: !!kid, appName: a.name, color: a.c, lib: true, poster, backdrop });
}
for (const c of st.c || []) {
  const a = (cat.apps || {})[c.a]; if (!a) continue;
  shows.push({ id: c.id, app: c.a, t: c.t, s: null, g: '', status: ST[c.st] ? c.st : 'wait', note: '', custom: true, appName: a.name, color: a.c });
}
// Release dates live only in the free-text notes ("premieres Dec 8, then Tuesdays", "expected Jan 2027").
// whenOf() pulls out the first future date it can find: exact day, month, or just a year.
const nowPT = new Date(new Date().toLocaleString('en-US', { timeZone: 'America/Los_Angeles' }));
const TODAY = { y: nowPT.getFullYear(), m: nowPT.getMonth(), d: nowPT.getDate() };
const todayKey = TODAY.y * 10000 + TODAY.m * 100 + TODAY.d;
const MONTHS = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'];
const MSHORT = MONTHS.map(x => x[0].toUpperCase() + x.slice(1, 3));
const mIndex = t => MONTHS.findIndex(x => x.startsWith(t.toLowerCase().slice(0, 3)));
const inferYear = m => (m < TODAY.m - 2 ? TODAY.y + 1 : TODAY.y);
const PAST = /\b(aired|ended|released|debuted|finale aired|came out)\b/i;
function whenOf(note) {
  const n = String(note || '');
  const mon = '(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\\.?';
  let x = n.match(new RegExp('\\b' + mon + '\\s+(\\d{1,2})(?:st|nd|rd|th)?\\b(?:,?\\s+(\\d{4}))?', 'i'));
  if (x) { const m = mIndex(x[1]); const y = x[3] ? +x[3] : inferYear(m); return { prec: 'day', y, m, d: +x[2], key: y * 10000 + m * 100 + +x[2] }; }
  x = n.match(new RegExp('\\b' + mon + '\\s+(\\d{4})\\b', 'i'));
  if (x) { const m = mIndex(x[1]); return { prec: 'month', y: +x[2], m, key: +x[2] * 10000 + m * 100 + 32 }; }
  x = n.match(/\b(early|mid|late)?[\s-]*(january|february|march|april|june|july|august|september|october|november|december)\b/i);
  if (x) { const m = mIndex(x[2]); const y = inferYear(m); return { prec: 'month', y, m, key: y * 10000 + m * 100 + 32 }; }
  x = n.match(/\b(20\d\d)\b/);
  if (x) return { prec: 'year', y: +x[1], key: +x[1] * 10000 + 1132 };
  return null;
}
const whenLabel = w => !w ? 'Date TBA' : w.prec === 'day' ? MSHORT[w.m] + ' ' + w.d + (w.y !== TODAY.y ? ', ' + w.y : '')
  : w.prec === 'month' ? MSHORT[w.m] + (w.y !== TODAY.y ? ' ' + w.y : '') : String(w.y);
const whenGroup = w => !w ? 'No date yet' : w.prec === 'year' ? 'Sometime in ' + w.y
  : MONTHS[w.m][0].toUpperCase() + MONTHS[w.m].slice(1) + (w.y !== TODAY.y ? ' ' + w.y : '');
for (const sh of shows) {
  if (sh.status !== 'soon' && sh.status !== 'wait') continue;
  let wn = PAST.test(sh.note || '') ? null : whenOf(sh.note);
  // A premiere day that has arrived means it's watchable now, even before the nightly refresh says so.
  if (wn && wn.prec === 'day' && wn.key <= todayKey) {
    if (sh.status === 'soon' && todayKey - wn.key < 200) { sh.status = 'now'; sh.promoted = true; }
    wn = null;
  }
  if (wn && wn.prec !== 'day' && wn.key < todayKey) wn = null;
  if (wn && wn.prec === 'year' && wn.y <= TODAY.y) wn = null;
  sh.when = wn;
}

// Not out yet: a brand-new show (no score) that hasn't premiered. Nothing to watch until it does.
const notOut = s => (s.status === 'soon' || s.status === 'wait') && s.s == null;
// Coming up: has a confirmed premiere/return soon, or a date we could read.
const isComing = s => (s.status === 'soon' || s.status === 'wait') && (s.status === 'soon' || !!s.when);

const hex = c => { let h = String(c || '#888888').replace('#', ''); if (h.length === 3) h = h.split('').map(x => x + x).join(''); return /^[0-9a-fA-F]{6}$/.test(h) ? '0x' + h.toUpperCase() + 'FF' : '0x888888FF'; };
const okKid = s => showKids || !s.kid;
// Reality and anime are hidden unless the show is already on one of your lists.
const HIDE_GENRE = /reality|anime/i;
const okGenre = s => !HIDE_GENRE.test(s.g || '') || !!(w[s.id] || seen[s.id] || r[s.id]);
// The TV shows dates in plain words ("this Friday", "yesterday"), worked out on the TV against its own clock.
// So day-exact dates in notes go out as {YYYY-MM-DD} tokens; the TV swaps in the words.
const pad = n => String(n).padStart(2, '0');
const tokOf = (y, m, d) => '{' + y + '-' + pad(m + 1) + '-' + pad(d) + '}';
function tokenize(note) {
  const mon = '(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\\.?';
  let t = String(note || '').replace(new RegExp('\\b' + mon + '\\s+(\\d{1,2})(?:st|nd|rd|th)?\\b(?:,?\\s+(\\d{4}))?', 'gi'),
    (all, mo, d, y) => { const m = mIndex(mo); return tokOf(y ? +y : inferYear(m), m, +d); });
  t = t.replace(/\b(today|tonight|tomorrow|yesterday)\s*\((\{[\d-]+\})\)/gi, '$2');   // "out today (Dec 4)"
  t = t.replace(/;\s*next (\{[\d-]+\})/g, '; new episode $1');                          // "next next Friday" reads badly
  return t;
}
const todayIso = TODAY.y + '-' + pad(TODAY.m + 1) + '-' + pad(TODAY.d);
const item = (s, rank) => ({
  id: s.id, t: s.t, appName: s.appName, color: hex(s.color), channelId: CH[s.app] || '', contentId: contentIdOf(s), mediaType: 'series',
  note: s.note || '', genre: s.g || '', status: s.status, statusText: (s.status === 'soon' || s.status === 'wait') && s.when ? whenLabel(s.when) : ST[s.status], score: s.s == null ? '' : String(s.s),
  noteT: shiftDates(s.id, tokenize(s.note)), eps: episodesOf(shiftDates(s.id, tokenize(s.note)), todayIso, prevEps[s.id]),
  statusT: (s.status === 'soon' || s.status === 'wait') && s.when && s.when.prec === 'day' ? shiftDates(s.id, tokOf(s.when.y, s.when.m, s.when.d)) : '',
  poster: artOf(s.id, 0, 'w342') || s.poster || '', backdrop: artOf(s.id, 1, 'w1280') || s.backdrop || '',
  blurb: s.blurb || '', rank: rank ? String(rank) : '', liked: r[s.id] === 1, watching: !!w[s.id],
  coming: isComing(s), whenKey: s.when ? s.when.key : 99999999, whenGroup: (s.status === 'soon' || s.status === 'wait') ? whenGroup(s.when) : ''
});
const byScore = (a, b) => (b.s ?? 101) - (a.s ?? 101);

const BAR = 75;   // TMDB scores run a little lower than the critic blend
const qualifies = s => s.s == null || s.s >= BAR;
const vis = s => okKid(s) && okGenre(s) && r[s.id] !== -1 && !seen[s.id];
const fresh = s => (s.status === 'now' || s.status === 'soon') ? 0 : 1;

// Tonight: only shows you've marked Watching that you can watch now.
const mine = shows.filter(s => w[s.id] && (s.custom || (okKid(s) && r[s.id] !== -1)));
const sections = [];
const add = (key, title, list) => { if (list.length) sections.push({ key, title, items: list.map(s => item(s)) }); };
add('now', 'New episodes', mine.filter(s => s.status === 'now').sort(byScore));
add('done', 'Ready to binge', mine.filter(s => s.status === 'done').sort(byScore));

// Upcoming: your Watching shows that aren't out yet, plus every show with a premiere or return coming up,
// by release date, grouped by month.
const byWhen = (a, b) => (a.when ? a.when.key : 1e9) - (b.when ? b.when.key : 1e9) || (a.status === 'soon' ? 0 : 1) - (b.status === 'soon' ? 0 : 1) || byScore(a, b);
const upList = shows.filter(s => (s.status === 'soon' || s.status === 'wait') && (
  (w[s.id] && (s.custom || (okKid(s) && r[s.id] !== -1))) ||
  (!w[s.id] && !s.custom && okKid(s) && okGenre(s) && r[s.id] !== -1 && !seen[s.id] && isComing(s))));
const upcoming = [];
for (const s of upList.sort(byWhen)) {
  const g = whenGroup(s.when);
  let sec = upcoming[upcoming.length - 1];
  if (!sec || sec.title !== g) { sec = { key: 'up-' + slug(g), title: g, items: [] }; upcoming.push(sec); }
  sec.items.push(item(s));
}

// Unscored shows rank just under the bar, so scored, well-reviewed shows lead.
// Newer shows lean ahead of older ones: half a point a year since it first came out.
const rankScore = s => (s.s ?? (BAR - 3)) - Math.min(25, Math.max(0, TODAY.y - (yearOf[bare(s.id)] || TODAY.y))) * 0.5;

// Discover: everything you can start right now that clears the bar and isn't on your list. New and airing first, then highest rated.
const discover = shows.filter(s => !s.custom && !s.lib && qualifies(s) && !w[s.id] && vis(s) && !notOut(s))
  .sort((a, b) => fresh(a) - fresh(b) || rankScore(b) - rankScore(a));

// By app: each app's shows that clear the bar. New and airing first, then best first, ranked.
const appSections = [];
for (const [k, a] of Object.entries(cat.apps || {})) {
  const list = shows.filter(s => s.app === k && !s.custom && qualifies(s) && vis(s))
    .sort((x, y) => fresh(x) - fresh(y) || rankScore(y) - rankScore(x));
  let rk = 0;
  if (list.length) appSections.push({ key: 'app-' + k, title: a.name, items: list.map(s => item(s, s.s == null ? 0 : ++rk)) });
}
const views = {
  upcoming,
  discover: discover.length ? [{ key: 'discover', title: 'Worth starting', items: discover.map(s => item(s)) }] : [],
  apps: appSections
};

let updated = '';
const at = new Date(cat.at || cat.asOf || Date.now());
if (!isNaN(at)) updated = at.toLocaleString('en-US', { timeZone: 'America/Los_Angeles', weekday: 'short', hour: 'numeric', minute: '2-digit' });
process.stdout.write(JSON.stringify({ updated, generatedAt: new Date().toISOString(), sections, views }, null, 1) + '\n');
