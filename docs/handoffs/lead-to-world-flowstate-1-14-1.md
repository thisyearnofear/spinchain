# Lead → World: Flowstate on CLI 1.14.1 (six BlobAsset reads)

Date: 2026-12-11
From: Lead (step 0)
To: World
Project: `rive/flowstate/` (the 1.9.2 build World ports into `rive/dawnchorus/world/`)

## What fails

`rive rive/flowstate --verify` on 1.14.1 stops at six errors, all in
`world3d.as`:

```
world3d:124:28  [as] E3001: cannot implicitly convert BlobAsset to ArrayBuffer
world3d:128:21  E3001: cannot implicitly convert BlobAsset to ArrayBuffer
world3d:129:48  E3001: cannot implicitly convert BlobAsset to ArrayBuffer
world3d:130:47  E3001: cannot implicitly convert BlobAsset to ArrayBuffer
world3d:131:47  E3001: cannot implicitly convert BlobAsset to ArrayBuffer
world3d:132:40  E3001: cannot implicitly convert BlobAsset to ArrayBuffer
```

The machine is now on 1.14.1 (announced in
`lead-to-all-cli-1-14-1-and-scaffold.md`), so this blocks anything World runs
against Flowstate until it is fixed.

## Why

`context.blob(name)` returns `BlobAsset` in 1.14.1, not an `ArrayBuffer`; the
implicit conversion was removed. `BlobAsset` has `byteLength`, `toArrayBuffer()`
and `readInto(srcOffset, out, dstOffset, count)`. See `rive docs
animascript/api/blob_asset`.

## The fix

`MeshPack.load` reads the header and then keeps the bytes:

- `bytes.byteLength` is fine on `BlobAsset`.
- `Buffer.readu32/readf32`, `this.blob = bytes` and `this.uniforms` need the
  `ArrayBuffer`, so take one copy after the length check:

```as
let blob = context.blob(blobName);
if (blob == null || blob.byteLength < 48) { ... }
let bytes = blob.toArrayBuffer();
if (Buffer.readu32(bytes, 0) != 0x324d5743) { ... }
this.blob = bytes;
```

Prefer `readInto` for the 48-byte header when the pack is large and only the
header is read before upload; the whole pack is copied once either way.

## Done when

- `rive rive/flowstate --verify` is clean on 1.14.1 (0 errors, 0 warnings).
- The ported copy under `rive/dawnchorus/world/` builds with the same change
  and a `--screenshot` of route 1 still matches the 1.9.2 frame.
- Evidence in `rive/dawnchorus/build/world/`, path in the next handoff.
