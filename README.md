# Tonight's Lineup

Personal TV guide. The web page lives on claude.ai; this repo holds:

- `roku/`: a private Roku app (sideloaded in developer mode) that shows the lineup and opens each show's app.
- `feed/build-feed.js`: turns the page's catalog + watch state into `feed.json`.
- `feed.json`: what the Roku app reads (rewritten by scheduled syncs, hourly 8 AM–11 PM PT plus nightly).
- `feed/fetch-library.js`: finds well-reviewed shows that aren't airing now (`feed/library.json`), so the guide isn't only current shows. The nightly task updates it every 28 days.
- `tools/test-app.js`: checks the Roku app's list logic without a TV (`node tools/test-app.js`).
- `feed/episodes.js`: reads episode numbers and dates from each show's note; remembers the last one from the committed `feed.json`.
- `feed/release-days.json`: shows whose app releases on a different day than TMDB lists (e.g. Dexter: Fridays, not Sundays).
- `feed/deeplinks.json`: optional map of show id -> streaming-service content id, to open a show directly.

Package the Roku app: `cd roku && zip -r ../tonight-lineup-roku.zip . -x '.*'`
