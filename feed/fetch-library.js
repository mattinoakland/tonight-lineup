// The library: well-reviewed shows on the 8 apps that aren't airing now, so the guide isn't only what's on this month.
// Usage: node feed/fetch-library.js [--monthly]      writes feed/library.json and adds to feed/links.json
// --monthly: does nothing unless the last update (feed/library-date.txt) was 28 or more days ago. The nightly task uses it.
// Source: JustWatch's public catalog, every show on each app's plain subscription. No key needed.
// A show gets in with enough IMDb votes and a blended score (IMDb and Rotten Tomatoes critics) of at least BAR.
// All of them are kept, in rank order. build-feed.js shows the top ones per app that you haven't added, seen or passed on,
// so the next ones move up as you clear them. The catalog's own entry wins when a show is in both.
// library.json: one row a show: [app, title, score, genre, blurb, kids, seasons, poster, backdrop, first year]
const fs = require('fs'), path = require('path');
if ((process.env.HTTPS_PROXY || process.env.https_proxy) && !process.env.NODE_USE_ENV_PROXY) {
  const r = require('child_process').spawnSync(process.execPath, process.argv.slice(1), { stdio: 'inherit', env: { ...process.env, NODE_USE_ENV_PROXY: '1', NODE_NO_WARNINGS: '1' } });
  process.exit(r.status == null ? 1 : r.status);
}
const BAR = 78, MIN_VOTES = 4000;
// In order: a show on several apps goes to the first.
const PACKS = [['hbomax', ['mxx']], ['apple', ['atp']], ['netflix', ['nfx', 'nfa']], ['disney', ['dnp']], ['hulu', ['hlu']], ['peacock', ['pct', 'pcp']], ['paramount', ['ppp', 'ppe']], ['prime', ['amp']]];
const ENGLISH = new Set(['US', 'GB', 'CA', 'AU', 'IE', 'NZ']);
const KID_RATINGS = new Set(['TV-Y', 'TV-Y7', 'TV-Y7-FV', 'TV-G']);
const slug = s => String(s).toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const file = n => path.join(__dirname, n);
const readJson = (p, d) => { try { return JSON.parse(fs.readFileSync(p, 'utf8')); } catch (e) { return d; } };
const QUERY = `query($p: [String!], $after: String) { popularTitles(country: US, first: 100, after: $after, sortBy: POPULAR, filter: { packages: $p, objectTypes: [SHOW], monetizationTypes: [FLATRATE, FREE, ADS] }) {
  pageInfo { endCursor hasNextPage }
  edges { node { ... on Show { totalSeasonCount }
    content(country: US, language: "en") { title originalReleaseYear shortDescription ageCertification posterUrl backdrops { backdropUrl } genres { shortName translation(language: "en") } productionCountries scoring { imdbScore imdbVotes tomatoMeter } }
    offers(country: US, platform: WEB, filter: { packages: $p }) { package { shortName } standardWebURL deeplinkURL(platform: ROKU_OS) } } } } }`;
async function page(p, after) {
  for (let i = 0; i < 5; i++) {
    const res = await fetch('https://apis.justwatch.com/graphql', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ query: QUERY, variables: { p, after } }) });
    if (res.status === 429 || res.status >= 500) { await new Promise(r => setTimeout(r, 3000 * (i + 1))); continue; }
    const j = await res.json();
    if (j.errors) throw new Error('JustWatch: ' + j.errors[0].message);
    return j.data.popularTitles;
  }
  throw new Error('JustWatch busy');
}
const img = (u, size) => u ? 'https://images.justwatch.com' + u.replace('{profile}', size).replace('{format}', 'jpg') : '';
const blurbOf = o => {
  const s = String(o || '').replace(/\s+/g, ' ').trim(), first = (s.match(/^.*?[.!?](\s|$)/) || [s])[0].trim();
  return first.length > 150 ? first.slice(0, 147).replace(/\s+\S*$/, '') + '…' : first;
};
(async () => {
  if (process.argv.includes('--monthly')) {
    let last = 0;
    try { last = Date.parse(fs.readFileSync(file('library-date.txt'), 'utf8').trim()) || 0; } catch (e) {}
    const age = Math.floor((Date.now() - last) / 864e5);
    if (age < 28) { console.error(JSON.stringify({ library: 'up to date', daysOld: age })); return; }
  }
  const old = new Set(readJson(file('library.json'), []).map(r => r[0] + ':' + slug(r[1])));
  const taken = new Set(), rows = [], links = readJson(file('links.json'), {}), stats = {};
  // Look the apps up side by side, then sort out shared shows in order.
  const found = await Promise.all(PACKS.map(async ([app, p]) => {
    const good = []; let after = '', seen = 0;
    for (let n = 0; n < 40; n++) {
      const r = await page(p, after);
      for (const { node } of r.edges) {
        seen++;
        const c = node.content, sc = c.scoring || {}, g = (c.genres || []).map(x => x.shortName);
        if (!c.title || !sc.imdbScore || (sc.imdbVotes || 0) < MIN_VOTES) continue;
        // No reality or anime, like the rest of the guide; foreign-language only when widely watched.
        if (g.includes('rly') || (g.includes('ani') && (c.productionCountries || []).includes('JP'))) continue;
        if (!(c.productionCountries || []).some(x => ENGLISH.has(x)) && sc.imdbVotes < 50000) continue;
        const score = Math.round(sc.tomatoMeter ? (sc.imdbScore * 10 + sc.tomatoMeter) / 2 : sc.imdbScore * 10);
        if (score < BAR) continue;
        good.push({ node, c, g, score, votes: sc.imdbVotes });
      }
      if (!r.pageInfo.hasNextPage || !r.edges.length) break;
      after = r.pageInfo.endCursor;
    }
    return { app, good, seen };
  }));
  for (const { app, good, seen } of found) {
    // Best first, leaning toward widely rated and newer shows.
    const rank = x => x.score + Math.log10(x.votes) * 3 - Math.min(25, Math.max(0, new Date().getFullYear() - x.c.originalReleaseYear)) * 0.5;
    good.sort((a, b) => rank(b) - rank(a));
    let kept = 0;
    for (const { node, c, g, score } of good) {
      const key = slug(c.title);
      if (taken.has(key)) continue;
      taken.add(key); kept++;
      const kid = KID_RATINGS.has(c.ageCertification) || (g.includes('ani') && g.includes('fml'));
      const genre = c.genres.filter(x => x.shortName !== 'fml').slice(0, 2).map(x => x.translation).join(', ') || 'Series';
      rows.push([app, c.title, score, genre, blurbOf(c.shortDescription), kid ? 1 : 0, node.totalSeasonCount || 1, img(c.posterUrl, 's332'), img((c.backdrops[0] || {}).backdropUrl, 's1440'), c.originalReleaseYear]);
      const id = app + ':' + key, o = node.offers[0];
      if (o && !(links[id] && links[id].w)) links[id] = { w: o.standardWebURL || '', r: o.deeplinkURL || '' };
    }
    stats[app] = { onApp: seen, good: good.length, kept };
  }
  // A bad night at the source shouldn't empty the guide.
  if (rows.length < Math.max(100, old.size * 0.7)) throw new Error('Only ' + rows.length + ' shows found (had ' + old.size + '); keeping the old library');
  fs.writeFileSync(file('library.json'), '[\n' + rows.map(r => JSON.stringify(r)).join(',\n') + '\n]\n');
  const sorted = Object.fromEntries(Object.keys(links).sort().map(k => [k, links[k]]));
  fs.writeFileSync(file('links.json'), JSON.stringify(sorted).replace(/\},"/g, '},\n"') + '\n');
  fs.writeFileSync(file('library-date.txt'), new Date().toISOString().slice(0, 10) + '\n');
  const now = new Set(rows.map(r => r[0] + ':' + slug(r[1])));
  console.error(JSON.stringify({ library: 'updated', shows: rows.length, added: [...now].filter(x => !old.has(x)).length, gone: [...old].filter(x => !now.has(x)).length, apps: stats }));
})().catch(e => { console.error(e.message); process.exit(1); });
