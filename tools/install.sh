#!/bin/bash
# Package roku/ and sideload it to a Roku in developer mode.
# Usage: tools/install.sh <roku-ip>      (asks for the developer password)
# First run also asks for the GitHub token the TV uses to send marks; it is saved to
# roku/secrets.json, which is git-ignored and only ever goes into the zip for the TV.
set -euo pipefail
IP="${1:?usage: tools/install.sh <roku-ip>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="$ROOT/tonight-lineup-roku.zip"
SECRETS="$ROOT/roku/secrets.json"

if [ ! -s "$SECRETS" ]; then
  echo "To mark shows from the TV, paste the GitHub token for the Tonight's Lineup repo."
  read -r -s -p "GitHub token (or press Return to skip for now): " TOK; echo
  if [ -n "$TOK" ]; then
    printf '{"githubToken":"%s"}\n' "$TOK" > "$SECRETS"
    chmod 600 "$SECRETS"
    echo "Saved to roku/secrets.json (not tracked by git)."
  fi
  unset TOK
fi

rm -f "$ZIP"
(cd "$ROOT/roku" && zip -qr "$ZIP" . -x '.*' -x '*/.*')
read -r -s -p "Roku developer password for $IP: " PW; echo
OUT=$(curl -sS --digest -u "rokudev:$PW" -F "mysubmit=Install" -F "archive=@$ZIP" "http://$IP/plugin_install")
unset PW
MSG=$(printf '%s' "$OUT" | grep -oE "Install (Success|Failure)[^<\"]*|Identical to previous version[^<\"]*|Unauthorized" | head -1)
echo "${MSG:-$(printf '%s' "$OUT" | head -c 400)}"
rm -f "$ZIP"   # it holds the token; rebuilt on every install
