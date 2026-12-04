#!/bin/bash
# Grab a screenshot of the sideloaded app from a Roku in developer mode.
# Usage: tools/screenshot.sh <roku-ip> [out.jpg]     (asks for the developer password)
set -euo pipefail
IP="${1:?usage: tools/screenshot.sh <roku-ip> [out.jpg]}"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)/screenshot.jpg}"
read -r -s -p "Roku developer password for $IP: " PW; echo
curl -sS --digest -u "rokudev:$PW" -F "mysubmit=Screenshot" "http://$IP/plugin_inspect" -o /dev/null
curl -sS --digest -u "rokudev:$PW" "http://$IP/pkgs/dev.jpg" -o "$OUT"
unset PW
file "$OUT"
