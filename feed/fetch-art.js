// Finds poster and backdrop art on TMDB for every show in the lineup and keeps it in feed/art.json.
// Usage: [TMDB_TOKEN=<API Read Access Token>] node feed/fetch-art.js <catalog.json or feed.json> [feed/art.json]
// Only shows without art are looked up, so after the first run it makes a handful of requests a night.
// art.json: { "<show id>": ["/poster.jpg", "/backdrop.jpg"] }; a show TMDB doesn't know is stored as [] so it isn't retried every run.
const fs = require('fs'), path = require('path');
if ((process.env.HTTPS_PROXY || process.env.https_proxy) && !process.env.NODE_USE_ENV_PROXY) {
  const r = require('child_process').spawnSync(process.execPath, process.argv.slice(1), { stdio: 'inherit', env: { ...process.env, NODE_USE_ENV_PROXY: '1', NODE_NO_WARNINGS: '1' } });
  process.exit(r.status == null ? 1 : r.status);
}
const [srcPath, artArg] = process.argv.slice(2);
const artPath = artArg || path.join(__dirname, 'art.json');
const src = JSON.parse(fs.readFileSync(srcPath, 'utf8'));
let art = {};
try { art = JSON.parse(fs.readFileSync(artPath, 'utf8')); } catch (e) {}
const TOKEN = process.env.TMDB_TOKEN || '';
const slug = s => String(s).toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

// Shows to look up: { id, t, airing }.
const shows = new Map();
if (src.apps) {
  for (const [k, a] of Object.entries(src.apps)) for (const row of a.shows || []) {
    const id = k + ':' + slug(row[0]);
    shows.set(id, { id, t: row[0], airing: row[3] === 'now' || row[3] === 'soon' });
  }
} else {
  const lists = [src.sections || [], ...Object.values(src.views || {})];
  for (const secs of lists) for (const sec of secs) for (const it of sec.items || []) {
    if (it.id && !shows.has(it.id)) shows.set(it.id, { id: it.id, t: it.t, airing: it.status === 'now' || it.status === 'soon' });
  }
}

async function api(p, params) {
  const u = new URL('https://api.themoviedb.org/3' + p);
  for (const [k, v] of Object.entries(params)) u.searchParams.set(k, v);
  for (let i = 0; i < 4; i++) {
    const res = await fetch(u, { headers: TOKEN ? { Authorization: 'Bearer ' + TOKEN, accept: 'application/json' } : { accept: 'application/json' } });
    if (res.status === 429) { await new Promise(r => setTimeout(r, 1500 * (i + 1))); continue; }
    if (!res.ok) throw new Error(`TMDB ${res.status} on ${p}`);
    return res.json();
  }
  throw new Error('TMDB rate limit');
}

// Best match: same title (or original title); for a show that's airing, the newest such series, else the most popular.
function pick(results, s) {
  const want = slug(s.t);
  const same = results.filter(r => slug(r.name) === want || slug(r.original_name) === want);
  let list = same.length ? same : results.slice(0, 1);
  if (same.length > 1 && s.airing) list = [...same].sort((a, b) => String(b.first_air_date || '').localeCompare(String(a.first_air_date || '')));
  return list.find(r => r.poster_path) || list[0];
}

(async () => {
  const todo = [...shows.values()].filter(s => !art[s.id]);
  let found = 0, missed = 0, i = 0;
  await Promise.all(Array.from({ length: 6 }, async () => {
    while (i < todo.length) {
      const s = todo[i++];
      try {
        const r = await api('/search/tv', { query: s.t, include_adult: 'false', language: 'en-US' });
        const hit = pick(r.results || [], s);
        if (hit && (hit.poster_path || hit.backdrop_path)) { art[s.id] = [hit.poster_path || '', hit.backdrop_path || '']; found++; }
        else { art[s.id] = []; missed++; }
      } catch (e) { console.error(s.t + ': ' + e.message); }
    }
  }));
  const sorted = Object.fromEntries(Object.keys(art).sort().map(k => [k, art[k]]));
  fs.writeFileSync(artPath, JSON.stringify(sorted, null, 0).replace(/\],"/g, '],\n"') + '\n');
  console.error(JSON.stringify({ shows: shows.size, lookedUp: todo.length, found, missed }));
})().catch(e => { console.error(e.message); process.exit(1); });
