# effort_threshold — tracked circuit artefacts

These are **release artefacts**, not source. The source is
[`../src/main.nr`](../src/main.nr) with [`../Nargo.toml`](../Nargo.toml).

| File | What it is |
|---|---|
| `effort_threshold.json` | Compiled circuit (`nargo compile`) the browser prover fetches. Its bytecode, ABI and hash are what the app actually executes. |
| `vk/vk` | UltraHonk verification key (`bb write_vk`, EVM target). Used to generate `contracts/evm/src-honk/HonkVerifier.sol`. |
| `vk/vk_hash` | 32-byte keccak hash of that key. When hex-encoded it equals the `VK_HASH` constant in `contracts/evm/src-honk/HonkVerifier.sol` (checked by `scripts/zk/generate-effort-proof-fixture.mjs` via `EXPECTED_VK_HASH`). |

Why they are here and not in `public/`: `public/circuits/effort_threshold/target/`
used to be tracked and deployed as-is, which mixed source-of-truth with the
served web root and left the compiled output stale whenever the circuit
changed. Now:

- this directory is the **tracked source of truth**;
- `public/circuits/effort_threshold/target/effort_threshold.json` is a
  **generated copy**, created by `scripts/zk/sync-circuit-artifacts.mjs`
  (`pnpm zk:sync`, also run on `postinstall`, `dev` and `build`) and
  gitignored. Only the circuit JSON is served — `vk/` is not.
- `artifacts/vk/` is matched against `HonkVerifier.sol` by
  `scripts/zk/generate-effort-proof-fixture.mjs` (`EXPECTED_VK_HASH`).

## Toolchain

Built with **nargo 1.0.0-beta.22** (`noirc 1.0.0-beta.22+c57152f9`). `Nargo.toml`
cannot pin it exactly: nargo rejects pre-release versions in
`compiler_version` ("Requirements may only refer to full releases"), so it
stays `>=0.33.0` and the reproducible pin lives in
`.github/workflows/zk-verifier.yml` (`NOIR_VERSION: 1.0.0-beta.22`) and here.
The package has no dependencies, so nargo writes no `Nargo.lock`.

## Regenerating

```bash
# from the repo root, with nargo 1.0.0-beta.22 on PATH
./circuits/compile.sh   # compiles, copies the JSON here, syncs public/
```

Only when the circuit source changed, regenerate the key too (in
`circuits/effort_threshold/`, with `BB` pointing at `@aztec/bb.js`'s node bin):

```bash
node "$BB" write_vk -b target/effort_threshold.json -o target/vk -t evm
cp target/vk/vk target/vk/vk_hash artifacts/vk/
```

Then update `VK_HASH` in `contracts/evm/src-honk/HonkVerifier.sol` and
redeploy the verifier — a new circuit JSON paired with an old verifier is
rejected on-chain.

Reproducibility: a fresh `nargo compile` of `src/main.nr` at 1.0.0-beta.22
produces identical `bytecode`, `abi`, `hash` and `debug_symbols`; only the
build-machine path recorded in `file_map[].path` differs. The CI workflow
checks those fields, not the raw file bytes.

## Scope

This is the legacy prototype circuit: its public return is only
`threshold_met`, `seconds_above`, `effort_score`, and class/rider/threshold/
min-duration travel as unproven metadata; it does not bind provenance or a
replay nullifier. Per `plans/wedge-contract-research.md` §5.1, ZK is an
optional future privacy layer over issuer-bound commitments and this circuit
must be redesigned before it is treated as more than that. Do not add new
consumers; do not move these files back into `public/`.
