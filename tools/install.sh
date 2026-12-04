#!/bin/bash
# Package roku/ and sideload it to a Roku in developer mode.
# Usage: tools/install.sh <roku-ip>      (asks for the developer password)
set -euo pipefail
IP="${1:?usage: tools/install.sh <roku-ip>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="$ROOT/tonight-lineup-roku.zip"
rm -f "$ZIP"
(cd "$ROOT/roku" && zip -qr "$ZIP" . -x '.*' -x '*/.*')
read -r -s -p "Roku developer password for $IP: " PW; echo
OUT=$(curl -sS --digest -u "rokudev:$PW" -F "mysubmit=Install" -F "archive=@$ZIP" "http://$IP/plugin_install")
unset PW
MSG=$(printf '%s' "$OUT" | grep -oE "Install (Success|Failure)[^<\"]*|Identical to previous version[^<\"]*|Unauthorized" | head -1)
echo "${MSG:-$(printf '%s' "$OUT" | head -c 400)}"
