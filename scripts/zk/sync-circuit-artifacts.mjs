/**
 * Copies the tracked Noir circuit artefact into public/ so the browser prover
 * can fetch it from /circuits/effort_threshold/target/effort_threshold.json.
 *
 * The canonical artefact lives in circuits/effort_threshold/artifacts/
 * (tracked in git); public/circuits/ is generated and gitignored. Only the
 * compiled circuit JSON is served — the verification key and its hash stay in
 * artifacts/vk/ because no browser code fetches them.
 *
 * Runs before dev/build (and on postinstall) so a fresh checkout has the file.
 */
import { copyFileSync, existsSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "../..");
const src = join(
  root,
  "circuits/effort_threshold/artifacts/effort_threshold.json",
);
const destDir = join(root, "public/circuits/effort_threshold/target");
const dest = join(destDir, "effort_threshold.json");

if (!existsSync(src)) {
  console.error(`zk: missing tracked circuit artefact at ${src}`);
  process.exit(1);
}

mkdirSync(destDir, { recursive: true });
copyFileSync(src, dest);
console.log(
  "zk: synced tracked circuit artefact → public/circuits/effort_threshold/target/effort_threshold.json",
);
