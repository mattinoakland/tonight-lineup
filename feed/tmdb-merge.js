// Adds every series currently airing on the 8 apps to the catalog, using TMDB (themoviedb.org).
// Usage: [TMDB_TOKEN=<API Read Access Token>] node feed/tmdb-merge.js catalog.json state.json > new-catalog.json
//        (TMDB_API_KEY=<v3 key> works too.) A summary goes to stderr.
// "Airing" = an episode aired in the last 10 days or one is scheduled in the next 30 (US streaming, flatrate).
// Existing shows keep their title, score and blurb; their status and note are updated from TMDB's episode dates.
// New shows are added with TMDB's score (when it has enough votes) and overview. Nothing is removed.
const fs = require('fs');
// Node's fetch ignores HTTPS_PROXY unless NODE_USE_ENV_PROXY is set; cloud sessions need the proxy. Re-run with it.
if ((process.env.HTTPS_PROXY || process.env.https_proxy) && !process.env.NODE_USE_ENV_PROXY) {
  const r = require('child_process').spawnSync(process.execPath, process.argv.slice(1), { stdio: 'inherit', env: { ...process.env, NODE_USE_ENV_PROXY: '1', NODE_NO_WARNINGS: '1' } });
  process.exit(r.status == null ? 1 : r.status);
}
const [catPath, statePath] = process.argv.slice(2);
const cat = JSON.parse(fs.readFileSync(catPath, 'utf8'));
const st = statePath ? (JSON.parse(fs.readFileSync(statePath, 'utf8') || '{}') || {}) : {};
const TOKEN = process.env.TMDB_TOKEN || '', KEY = process.env.TMDB_API_KEY || '';
// With neither set, requests go out bare: in the cloud environment a network secret adds the token on the way.
if (!TOKEN && !KEY) console.error('No TMDB_TOKEN set; relying on the network proxy to add it');

// Provider names as TMDB lists them for the US. Matched against /watch/providers/tv at run time.
const APPS = {
  netflix: /^Netflix$/i, hbomax: /^(HBO )?Max$/i, apple: /^Apple TV\+?$/i, hulu: /^Hulu$/i,
  disney: /^Disney Plus$/i, prime: /^Amazon Prime Video$/i, peacock: /^Peacock Premium$/i,
  paramount: /^Paramount\+?( Plus)?$|^Paramount Plus Premium$/i,
};
const SKIP_GENRES = new Set([10763, 10766, 10767]);   // News, Soap, Talk
const KIDS = new Set([10762]);                          // Kids
const MAX_PAGES = 8;                                     // 20 shows a page, per app
const KID_RATINGS = new Set(['TV-Y', 'TV-Y7', 'TV-Y7-FV', 'TV-G']);
// Which app a show belongs to when it streams on several: the one tied to its original network.
const NETWORK_APP = [
  [/^Netflix$/, 'netflix'], [/^Apple TV/, 'apple'], [/^(Prime Video|Amazon)/, 'prime'], [/^(HBO|Max|TBS|TNT|Discovery|TLC|Food Network|HGTV|CNN|Cinemax|Adult Swim|Cartoon Network)/, 'hbomax'],
  [/^(ABC|FX|FXX|Freeform|Hulu)/, 'hulu'], [/^(Disney|National Geographic)/, 'disney'], [/^(NBC|Bravo|USA Network|Syfy|E!|Peacock|Oxygen)/, 'peacock'],
  [/^(CBS|Showtime|Paramount|Nickelodeon|MTV|Comedy Central|BET|Smithsonian)/, 'paramount'],
];

const slug = s => String(s).toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const ptDate = d => new Date(d).toLocaleDateString('en-CA', { timeZone: 'America/Los_Angeles' });
const TODAY = ptDate(Date.now());
const addDays = (iso, n) => { const d = new Date(iso + 'T12:00:00Z'); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); };
const days = (a, b) => Math.round((new Date(a + 'T12:00:00Z') - new Date(b + 'T12:00:00Z')) / 864e5);
const md = iso => { const [y, m, d] = iso.split('-').map(Number); return MON[m - 1] + ' ' + d + (y !== Number(TODAY.slice(0, 4)) ? ', ' + y : ''); };

async function api(path, params = {}) {
  const u = new URL('https://api.themoviedb.org/3' + path);
  for (const [k, v] of Object.entries(params)) u.searchParams.set(k, v);
  if (!TOKEN && KEY) u.searchParams.set('api_key', KEY);
  for (let attempt = 0; attempt < 4; attempt++) {
    const res = await fetch(u, { headers: TOKEN ? { Authorization: 'Bearer ' + TOKEN, accept: 'application/json' } : { accept: 'application/json' } });
    if (res.status === 429) { await new Promise(r => setTimeout(r, 1500 * (attempt + 1))); continue; }
    if (!res.ok) throw new Error(`TMDB ${res.status} on ${path}: ${(await res.text()).slice(0, 200)}`);
    return res.json();
  }
  throw new Error('TMDB rate limit on ' + path);
}

async function pool(items, n, fn) {
  const out = []; let i = 0;
  await Promise.all(Array.from({ length: n }, async () => { while (i < items.length) { const k = i++; out[k] = await fn(items[k]); } }));
  return out;
}

function statusOf(tv) {
  const last = tv.last_episode_to_air, next = tv.next_episode_to_air;
  const lastD = last && last.air_date, nextD = next && next.air_date;
  const ep = e => `S${e.season_number}E${e.episode_number}`;
  if (lastD && lastD <= TODAY && days(TODAY, lastD) <= 7) {
    const tail = nextD ? `; next ${md(nextD)}` : (tv.status === 'Ended' || tv.status === 'Canceled' ? '; series finale' : '; season finale');
    return ['now', `${ep(last)} out ${md(lastD)}${tail}`];
  }
  if (nextD && days(nextD, TODAY) <= 30) {
    if (next.episode_number > 1 && lastD && days(TODAY, lastD) <= 21) return ['now', `New eps weekly; ${ep(next)} out ${md(nextD)}`];
    if (next.episode_number === 1) return ['soon', `S${next.season_number} premieres ${md(nextD)}`];
    return ['soon', `${ep(next)} out ${md(nextD)}`];
  }
  if (tv.status === 'Ended' || tv.status === 'Canceled') return ['done', `Complete, ${tv.number_of_seasons} season${tv.number_of_seasons === 1 ? '' : 's'}`];
  if (nextD) return ['wait', `Next episode ${md(nextD)}`];
  return ['wait', 'Next season TBA'];
}

const blurbOf = o => {
  const s = String(o || '').replace(/\s+/g, ' ').trim();
  if (!s) return '';
  const first = (s.match(/^.*?[.!?](\s|$)/) || [s])[0].trim();
  return first.length > 150 ? first.slice(0, 147).replace(/\s+\S*$/, '') + '…' : first;
};

(async () => {
  const provs = (await api('/watch/providers/tv', { watch_region: 'US' })).results || [];
  const ids = {};
  for (const [app, re] of Object.entries(APPS)) ids[app] = provs.filter(p => re.test(p.provider_name)).map(p => p.provider_id);
  const missing = Object.keys(APPS).filter(a => !ids[a].length);
  if (missing.length) console.error('No TMDB provider matched for: ' + missing.join(', '));

  // Every series with an episode in the window, per app. A show on several apps goes to the first.
  const found = new Map();
  for (const app of Object.keys(APPS)) {
    if (!ids[app].length) continue;
    for (let page = 1; page <= MAX_PAGES; page++) {
      const r = await api('/discover/tv', {
        watch_region: 'US', with_watch_providers: ids[app].join('|'), with_watch_monetization_types: 'flatrate',
        'air_date.gte': addDays(TODAY, -10), 'air_date.lte': addDays(TODAY, 30), sort_by: 'popularity.desc', page,
      });
      for (const t of r.results || []) { if (!found.has(t.id)) found.set(t.id, []); found.get(t.id).push(app); }
      if (page >= (r.total_pages || 1)) break;
    }
  }

  const details = await pool([...found.keys()], 8, id => api('/tv/' + id, { append_to_response: 'content_ratings' }).catch(e => { console.error(e.message); return null; }));

  // Index the catalog by slug so existing shows are updated, not duplicated.
  const where = new Map();
  for (const [app, a] of Object.entries(cat.apps)) a.shows.forEach((row, i) => where.set(slug(row[0]), { app, i }));
  const added = [], updated = [], removed = [], drop = new Set(), skipped = { daily: 0, foreign: 0, obscure: 0, unwanted: 0 };
  const mine = new Set(Object.keys({ ...(st.w || {}), ...(st.s || {}), ...(st.r || {}) }).map(id => id.split(':').slice(1).join(':')));
  for (const tv of details) {
    if (!tv) continue;
    const g = (tv.genres || []).map(x => x.id);
    if (g.some(x => SKIP_GENRES.has(x))) continue;
    const lastEp = tv.last_episode_to_air || {}, nextEp = tv.next_episode_to_air || {};
    const daily = Math.max(lastEp.episode_number || 0, nextEp.episode_number || 0) > 30;   // talk, game, wrestling, telenovelas
    const isNew = tv.first_air_date && days(TODAY, tv.first_air_date) <= 180;
    const known = where.has(slug(tv.name));
    // No reality or anime: skip new ones; drop ones already listed unless they're on the user's lists.
    const unwanted = g.includes(10764) || (g.includes(16) && (tv.original_language === 'ja' || (tv.origin_country || []).includes('JP')));
    if (unwanted) {
      const hitU = where.get(slug(tv.name));
      if (hitU && !mine.has(slug(tv.name))) { drop.add(hitU.app + '|' + hitU.i); removed.push(tv.name); }
      skipped.unwanted++; continue;
    }
    if (!known && daily) { skipped.daily++; continue; }
    if (!known && tv.original_language !== 'en' && (tv.vote_count || 0) < 300) { skipped.foreign++; continue; }
    if (!known && (tv.vote_count || 0) < 20 && !isNew) { skipped.obscure++; continue; }
    const [status, note] = statusOf(tv);
    if (status === 'wait' || status === 'done') continue;   // the window caught an old air date; not airing
    const title = tv.name, hit = where.get(slug(title));
    if (hit) {
      const row = cat.apps[hit.app].shows[hit.i];
      if (row[3] !== status || row[4] !== note) { row[3] = status; row[4] = note; updated.push(title); }
      continue;
    }
    const apps = found.get(tv.id), nets = (tv.networks || []).map(n => n.name);
    const byNet = NETWORK_APP.find(([re, a]) => apps.includes(a) && nets.some(n => re.test(n)));
    const app = byNet ? byNet[1] : apps[0];
    const score = tv.vote_count >= 50 ? Math.round(tv.vote_average * 10) : null;
    const usRating = ((tv.content_ratings || {}).results || []).find(x => x.iso_3166_1 === 'US');
    const genre = (tv.genres || []).filter(x => !KIDS.has(x.id)).slice(0, 2).map(x => x.name.replace(' & ', '/')).join(', ') || 'Series';
    const row = [title, score, genre, status, note, blurbOf(tv.overview) || 'New series.'];
    if (g.some(x => KIDS.has(x)) || (g.includes(16) && g.includes(10751)) || (usRating && KID_RATINGS.has(usRating.rating))) row.push(1);
    cat.apps[app].shows.push(row);
    where.set(slug(title), { app, i: cat.apps[app].shows.length - 1 });
    added.push(`${title} (${app})`);
  }
  // Library shows you've added (fetch-library.js) join the catalog, so the page has them and their seasons get followed.
  let library = [];
  try { library = JSON.parse(fs.readFileSync(require('path').join(__dirname, 'library.json'), 'utf8')); } catch (e) {}
  for (const [app, t, score, genre, blurb, kid, seasons] of library) {
    if (!(st.w || {})[app + ':' + slug(t)] || where.has(slug(t)) || !cat.apps[app]) continue;
    const row = [t, score, genre, 'done', `${seasons} season${seasons === 1 ? '' : 's'}`, blurb];
    if (kid) row.push(1);
    cat.apps[app].shows.push(row);
    added.push(`${t} (${app}, from the library)`);
  }
  for (const [app, a] of Object.entries(cat.apps)) a.shows = a.shows.filter((row, i) => !drop.has(app + '|' + i));
  process.stdout.write(JSON.stringify(cat));
  console.error(JSON.stringify({ airing: found.size, skipped, removed, added: added.length, updated: updated.length, addedList: added, updatedList: updated }));
})().catch(e => { console.error(e.message); process.exit(1); });
