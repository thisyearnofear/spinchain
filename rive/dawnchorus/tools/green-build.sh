#!/usr/bin/env bash
# Dev E green-build gate for Dawn Chorus.
# Run from anywhere: tools/green-build.sh
# Fails on the first non-zero exit. Append a timestamped line to the ritual log
# only when this script passes.
set -euo pipefail
cd "$(dirname "$0")/.."
RIVE_BIN="${RIVE_BIN:-rive}"
echo "== Dawn Chorus green build $(date -u +%Y-%m-%dT%H:%M:%SZ) =="
echo "-- verify"
"$RIVE_BIN" . --verify
echo "-- tool tests"
node --test tools/*.test.mjs
echo "GREEN: verify and tool tests passed"
