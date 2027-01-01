#!/bin/bash
# Compile Noir effort_threshold circuit and update the tracked artefacts.
# Requires: nargo installed (https://noir-lang.org/docs/getting_started/installation/)
#
# Usage: ./circuits/compile.sh
#
# Writes the compiled circuit (+ vk/ if already generated) to
# circuits/effort_threshold/artifacts/ — the tracked source of truth — and
# refreshes the generated public/ copy the browser fetches. The public copy is
# gitignored; see circuits/effort_threshold/artifacts/README.md.

set -e

CIRCUIT_DIR="circuits/effort_threshold"

echo "Compiling Noir circuit: effort_threshold..."
cd "$CIRCUIT_DIR"
nargo compile

echo "Copying compiled circuit to artifacts/..."
mkdir -p artifacts
cp target/effort_threshold.json artifacts/effort_threshold.json
if [ -d target/vk ]; then
  mkdir -p artifacts/vk
  cp target/vk/* artifacts/vk/
fi

echo "Syncing generated copy to public/..."
node ../../scripts/zk/sync-circuit-artifacts.mjs

echo "Done. Tracked artefacts in circuits/effort_threshold/artifacts/; public copy synced."
