#!/bin/bash
# Saves the TMDB "API Read Access Token" to feed/.tmdb-token (git-ignored) so tmdb-merge.js can be tested here.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
read -r -s -p "Paste the TMDB API Read Access Token (the long one): " TOK; echo
[ -n "$TOK" ] || { echo "Nothing pasted."; exit 1; }
printf '%s' "$TOK" > "$ROOT/feed/.tmdb-token"; chmod 600 "$ROOT/feed/.tmdb-token"; unset TOK
echo "Saved. Checking it with TMDB..."
code=$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $(cat "$ROOT/feed/.tmdb-token")" https://api.themoviedb.org/3/authentication)
[ "$code" = 200 ] && echo "TMDB accepted the token." || echo "TMDB answered $code - the token may be wrong."
