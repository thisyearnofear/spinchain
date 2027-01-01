# Dawn Chorus — Headless Blender Pipeline (Daytona)

Reproducible Python generators that export compact **CWM2** binary mesh packs
for GPU instancing (`VertexStepMode.instance`) in `rive/dawnchorus/world/sky3d.as`.

All heavy Blender bakes run remotely inside the Daytona sandbox
**`dawn-chorus-lead`** (`sbx_E7hZtGdMscELSZWHakA185-us-east-iad-2`):

```bash
blender -b --factory-startup --python tools/blender/build_props.py -- --out world
```

## Current generators

- `build_props.py` — initial biome prop kits (target **< 150 KB** each):
  - `neon-tower.cwm` (**Tron / Neon City**)
  - `cloud-arch.cwm` (**Cloud Kingdom**)
  - `garden-arch.cwm` (**Garden** — compact instanced alternative to `rive/garden-prototype`'s 16.6 MB baked foliage blobs)

## Coordinate & format contract

- Blender is **Z-up**; `export_cwm2` converts to engine **Y-up** `(x, z, -y)` to match `world/mesh.wgsl` world-axis modes (`mode 4`–`6`).
- Winding normals are recalculated and triangulated automatically; vertex colors carry linear RGB paint.
- The script fails immediately if any prop mesh exceeds **150 KB**.
- Next step (P2): add `build_hero.py` for the stylized keeper cyclist, instrument bike, and articulated sky whale (replacing the 2.9 MB raw Meshy `rider.cwm` and capsule shader whale).
