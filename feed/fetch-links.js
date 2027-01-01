// Finds where each show streams, from JustWatch's public catalog, and keeps it in feed/links.json.
// Usage: node feed/fetch-links.js <catalog.json or feed.json> [feed/links.json]
// Only shows not yet in links.json are looked up. build-feed.js turns these into Roku deep links.
// links.json: { "<show id>": { "w": "<the app's web URL for it>", "r": "<JustWatch's Roku launch path>", "s": "<app's own series id, where needed>" } }
//   s (Hulu): JustWatch links an episode; the series id comes from that episode's hulu.com page.
//             A show JustWatch doesn't have on that app is stored as {} so it isn't retried every run.
const fs = require('fs'), path = require('path');
if ((process.env.HTTPS_PROXY || process.env.https_proxy) && !process.env.NODE_USE_ENV_PROXY) {
  const r = require('child_process').spawnSync(process.execPath, process.argv.slice(1), { stdio: 'inherit', env: { ...process.env, NODE_USE_ENV_PROXY: '1', NODE_NO_WARNINGS: '1' } });
  process.exit(r.status == null ? 1 : r.status);
}
const [srcPath, outArg] = process.argv.slice(2);
const outPath = outArg || path.join(__dirname, 'links.json');
const src = JSON.parse(fs.readFileSync(srcPath, 'utf8'));
let links = {};
try { links = JSON.parse(fs.readFileSync(outPath, 'utf8')); } catch (e) {}
const slug = s => String(s).toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

// JustWatch's package names for each app (the plain subscription, not add-on channels inside other apps).
const PKG = {
  netflix: /^Netflix( Standard with Ads)?$/, apple: /^Apple TV(\+)?$/, hulu: /^Hulu$/, disney: /^Disney Plus$/,
  prime: /^Amazon Prime Video$/, peacock: /^Peacock Premium/, paramount: /^Paramount (Plus|\+)/, hbomax: /^(HBO )?Max$/,
};

const shows = new Map();
if (src.apps) {
  for (const [k, a] of Object.entries(src.apps)) for (const row of a.shows || []) {
    const id = k + ':' + slug(row[0]);
    shows.set(id, { id, app: k, t: row[0] });
  }
} else {
  const lists = [src.sections || [], ...Object.values(src.views || {})];
  for (const secs of lists) for (const sec of secs) for (const it of sec.items || []) {
    if (it.id && !shows.has(it.id)) shows.set(it.id, { id: it.id, app: it.id.split(':')[0], t: it.t });
  }
}

const QUERY = `query($q: String!) { popularTitles(country: US, first: 5, filter: { searchQuery: $q, objectTypes: [SHOW] }) {
  edges { node { content(country: US, language: "en") { title }
    offers(country: US, platform: WEB, filter: { monetizationTypes: [FLATRATE, FREE, ADS] }) {
      package { clearName } standardWebURL deeplinkURL(platform: ROKU_OS) } } } } }`;

async function search(q) {
  for (let i = 0; i < 4; i++) {
    const res = await fetch('https://apis.justwatch.com/graphql', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ query: QUERY, variables: { q } }) });
    if (res.status === 429 || res.status >= 500) { await new Promise(r => setTimeout(r, 2000 * (i + 1))); continue; }
    if (!res.ok) throw new Error('JustWatch ' + res.status);
    const j = await res.json();
    if (j.errors) throw new Error('JustWatch: ' + j.errors[0].message);
    return ((j.data || {}).popularTitles || {}).edges || [];
  }
  throw new Error('JustWatch busy');
}

// Hulu: the series id from an episode's public page (hulu.com/series/<name>-<uuid>), preferring the one named like the show.
async function huluSeries(watchUrl, title) {
  const res = await fetch(watchUrl, { headers: { 'user-agent': 'Mozilla/5.0', accept: 'text/html' } });
  if (!res.ok) throw new Error('Hulu ' + res.status);
  const html = await res.text();
  const ids = [...html.matchAll(/hulu\.com\/series\/([a-z0-9-]+?)-([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/g)];
  const want = slug(title);
  const hit = ids.find(m => m[1] === want) || ids.find(m => m[1].startsWith(want)) || ids[0];
  return hit ? hit[2] : '';
}

(async () => {
  const todo = [...shows.values()].filter(s => !links[s.id] && PKG[s.app]);
  let found = 0, missed = 0, i = 0;
  await Promise.all(Array.from({ length: 4 }, async () => {
    while (i < todo.length) {
      const s = todo[i++];
      try {
        const nodes = (await search(s.t)).map(e => e.node);
        // Same title first; among those, the one this app carries.
        const same = nodes.filter(n => slug((n.content || {}).title) === slug(s.t));
        let offer = null;
        for (const n of [...same, ...nodes.slice(0, 1)]) {
          offer = (n.offers || []).find(o => PKG[s.app].test(o.package.clearName));
          if (offer) break;
        }
        if (offer) { links[s.id] = { w: offer.standardWebURL || '', r: offer.deeplinkURL || '' }; found++; }
        else { links[s.id] = {}; missed++; }
      } catch (e) { console.error(s.t + ': ' + e.message); }
    }
  }));
  // Hulu series ids for shows that have an episode link but no series id yet.
  const hulu = Object.keys(links).filter(id => id.startsWith('hulu:') && links[id].w && /hulu\.com\/watch\//.test(links[id].w) && links[id].s === undefined);
  let h = 0;
  await Promise.all(Array.from({ length: 5 }, async () => {
    while (h < hulu.length) {
      const id = hulu[h++];
      try { links[id].s = await huluSeries(links[id].w, (shows.get(id) || { t: id.split(':')[1] }).t); }
      catch (e) { console.error(id + ': ' + e.message); }
    }
  }));
  const sorted = Object.fromEntries(Object.keys(links).sort().map(k => [k, links[k]]));
  fs.writeFileSync(outPath, JSON.stringify(sorted, null, 0).replace(/\},"/g, '},\n"') + '\n');
  console.error(JSON.stringify({ shows: shows.size, lookedUp: todo.length, found, missed }));
})().catch(e => { console.error(e.message); process.exit(1); });
