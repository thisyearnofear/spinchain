"""Reproducible headless Blender generator for Dawn Chorus stylized Keeper Cyclist.

Replaces the 2.86 MB raw Meshy rider.cwm with a clean, low-poly, stylized
character locked directly in Sunweaver bike space (engine Y-up, Z-forward):
  - Bottom bracket: (0, -0.098, +0.086)
  - Pedal orbit radius: 0.203 (8-frame full revolution matching crank.cwm)
  - Saddle contact: (0, +0.415, -0.155)
  - Handlebar grips: (±0.15, +0.48, +0.54)

Exports CWM2 (magic 0x324d5743) with 8 interpolated pedal frames.
Target budget: < 300 KB (roughly 10x smaller than the raw Meshy mesh).

Run inside Daytona (Blender 3.4+):
    blender -b --factory-startup --python tools/blender/build_keeper.py -- --out world/keeper.cwm
"""

import argparse
import math
import os
import struct
import sys

import bpy
from mathutils import Vector

# Palette (linear RGB — matches Tideglass / Sunweaver & directions.jpg)
NAVY = (0.042, 0.068, 0.195)
NAVY_LIGHT = (0.085, 0.125, 0.295)
INDIGO_TIGHT = (0.032, 0.046, 0.125)
SAFFRON = (1.0, 0.66, 0.10)
CREAM = (1.0, 0.93, 0.70)
GOLD = (1.0, 0.76, 0.26)
TEAL = (0.10, 0.62, 0.68)
SKIN = (0.80, 0.42, 0.24)
BOOT = (0.10, 0.12, 0.19)
BOOT_SOLE = (0.95, 0.76, 0.34)
GLOVE = (0.96, 0.48, 0.12)
VISOR = (0.05, 0.12, 0.22)
HAIR = (0.06, 0.04, 0.05)

# Bike anchor constants (from tools/bake-cycle.mjs + crank.cwm measurement)
BB = Vector((0.0, -0.098, 0.086))
PEDAL_R = 0.203
PEDAL_X = 0.165
SADDLE = Vector((0.0, 0.435, -0.155))
GRIP_L = Vector((-0.150, 0.485, 0.535))
GRIP_R = Vector((0.150, 0.485, 0.535))

# Limb lengths (tuned for graceful cyclist bend — never hyper-extends)
THIGH = 0.415
SHIN = 0.405
UPPER_ARM = 0.295
FORE_ARM = 0.285


def solve_2bone_ik(root, target, l1, l2, bend_dir):
    """Analytical 2-bone IK returning joint (knee/elbow) position."""
    delta = target - root
    d = delta.length
    d_clamped = max(abs(l1 - l2) + 0.005, min(l1 + l2 - 0.005, d))
    dir_n = delta.normalized() if d > 1e-6 else Vector((0.0, -1.0, 0.0))
    cos_a = (l1 * l1 + d_clamped * d_clamped - l2 * l2) / (2.0 * l1 * d_clamped)
    cos_a = max(-1.0, min(1.0, cos_a))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    # Orthogonalize bend_dir against dir_n
    b = bend_dir - dir_n * bend_dir.dot(dir_n)
    if b.length < 1e-6:
        b = Vector((0.0, 0.0, 1.0))
    else:
        b.normalize()
    return root + dir_n * (l1 * cos_a) + b * (l1 * sin_a)


def add_tube(verts_out, tris_out, cols_out, p0, p1, r0, r1, sides, color, cap_start=False, cap_end=False):
    """Appends a tapered smooth cylinder between p0 and p1 in engine space."""
    axis = p1 - p0
    if axis.length < 1e-6:
        return
    z = axis.normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(z.x) < 0.85 else Vector((0.0, 1.0, 0.0))
    x = ref.cross(z).normalized()
    y = z.cross(x).normalized()

    base = len(verts_out)
    for end_idx, (p, r) in enumerate(((p0, r0), (p1, r1))):
        for j in range(sides):
            a = (j / sides) * math.pi * 2.0
            n = x * math.cos(a) + y * math.sin(a)
            verts_out.append(p + n * r)
            cols_out.append(color)

    for j in range(sides):
        jn = (j + 1) % sides
        a, b = base + j, base + jn
        c, d = base + sides + jn, base + sides + j
        tris_out.append((a, b, c))
        tris_out.append((a, c, d))

    if cap_start:
        ci = len(verts_out)
        verts_out.append(p0)
        cols_out.append(color)
        for j in range(sides):
            jn = (j + 1) % sides
            tris_out.append((ci, base + jn, base + j))
    if cap_end:
        ci = len(verts_out)
        verts_out.append(p1)
        cols_out.append(color)
        for j in range(sides):
            jn = (j + 1) % sides
            tris_out.append((ci, base + sides + j, base + sides + jn))


def add_ellipsoid(verts_out, tris_out, cols_out, center, radii, u_seg, v_seg, color_fn, tilt_x=0.0):
    """Appends a smooth UV ellipsoid with per-vertex color_fn(local_norm_dir)."""
    cx, sx = math.cos(tilt_x), math.sin(tilt_x)
    base = len(verts_out)
    for iv in range(v_seg + 1):
        v = iv / v_seg
        phi = (v - 0.5) * math.pi
        cp, sp = math.cos(phi), math.sin(phi)
        for iu in range(u_seg):
            th = (iu / u_seg) * math.pi * 2.0
            ct, st = math.cos(th), math.sin(th)
            ld = Vector((cp * st, sp, cp * ct))
            p = Vector((ld.x * radii.x, ld.y * radii.y, ld.z * radii.z))
            # Rotate around X for forward helmet/torso tilt
            pr = Vector((p.x, p.y * cx - p.z * sx, p.y * sx + p.z * cx))
            verts_out.append(center + pr)
            cols_out.append(color_fn(ld))

    for iv in range(v_seg):
        for iu in range(u_seg):
            iun = (iu + 1) % u_seg
            a = base + iv * u_seg + iu
            b = base + iv * u_seg + iun
            c = base + (iv + 1) * u_seg + iun
            d = base + (iv + 1) * u_seg + iu
            tris_out.append((a, c, b))
            tris_out.append((a, d, c))


def add_brim(verts_out, tris_out, cols_out, head_c, head_r, tilt_x=0.22):
    """Stylish peaked cycling cap/helmet visor protruding forward."""
    cx, sx = math.cos(tilt_x), math.sin(tilt_x)
    segs = 8
    base = len(verts_out)
    for ring_idx, (ext, y_off, r_scale, col) in enumerate((
        (0.00, 0.015, 0.96, SAFFRON),
        (0.095, -0.008, 1.02, CREAM),
    )):
        for i in range(segs + 1):
            a = (i / segs - 0.5) * 1.45
            lx = math.sin(a) * head_r.x * r_scale
            ly = y_off
            lz = math.cos(a) * head_r.z * r_scale + ext * math.cos(a * 0.7)
            pr = Vector((lx, ly * cx - lz * sx, ly * sx + lz * cx))
            verts_out.append(head_c + pr)
            cols_out.append(col)
    for i in range(segs):
        a = base + i
        b = base + i + 1
        c = base + (segs + 1) + i + 1
        d = base + (segs + 1) + i
        tris_out.append((a, b, c))
        tris_out.append((a, c, d))
        tris_out.append((a, c, b))
        tris_out.append((a, d, c))


def build_frame(frame_idx, frame_count):
    """Constructs one pedal frame of the keeper cyclist with locked topology."""
    verts = []
    tris = []
    cols = []

    # Exact crank.cwm pedal orbit (theta = pi/4 + f * pi/4 matches frames 0..7)
    th_r = math.pi * 0.25 + (frame_idx / frame_count) * math.pi * 2.0
    th_l = th_r + math.pi

    pedal_r = Vector((PEDAL_X, BB.y - PEDAL_R * math.sin(th_r), BB.z + PEDAL_R * math.cos(th_r)))
    pedal_l = Vector((-PEDAL_X, BB.y - PEDAL_R * math.sin(th_l), BB.z + PEDAL_R * math.cos(th_l)))

    # Subtle rhythmic hip rock & torso bob locked to the pedal stroke
    hip_bob = 0.014 * math.sin(th_r * 2.0)
    hip_rock = 0.018 * math.cos(th_r)
    pelvis = SADDLE + Vector((0.0, 0.055 + hip_bob, 0.015))
    hip_l = pelvis + Vector((-0.095, -0.02 + hip_rock * 0.5, 0.02))
    hip_r = pelvis + Vector((0.095, -0.02 - hip_rock * 0.5, 0.02))

    # Athletic forward-leaning torso
    chest = pelvis + Vector((0.0, 0.34 + hip_bob * 0.4, 0.25))
    shoulder_l = chest + Vector((-0.145, 0.03, 0.02))
    shoulder_r = chest + Vector((0.145, 0.03, 0.02))
    neck = chest + Vector((0.0, 0.115, 0.065))
    head = neck + Vector((0.0, 0.125, 0.055))

    # --- Pelvis & stylized navy wind-jacket torso with gold chevron ---
    def torso_color(ld):
        # Gold chevron across upper back & cream shoulder seam
        if ld.z < -0.18 and abs(ld.y - (0.34 - abs(ld.x) * 0.65)) < 0.15:
            return GOLD
        if ld.z < 0.0 and ld.y > 0.62:
            return CREAM
        if ld.y > 0.05:
            return NAVY
        return INDIGO_TIGHT

    add_ellipsoid(verts, tris, cols, pelvis + Vector((0.0, 0.01, -0.01)), Vector((0.135, 0.095, 0.12)), 10, 6, lambda ld: INDIGO_TIGHT, tilt_x=0.35)
    add_tube(verts, tris, cols, pelvis + Vector((0.0, 0.05, 0.01)), chest + Vector((0.0, -0.02, 0.01)), 0.128, 0.148, 12, NAVY, cap_start=True, cap_end=True)
    # Upper-back chevron accent band tucked cleanly along the back plane
    add_tube(verts, tris, cols, shoulder_l + Vector((0.025, -0.055, -0.095)), chest + Vector((0.0, -0.155, -0.115)), 0.022, 0.026, 6, GOLD, cap_start=True, cap_end=True)
    add_tube(verts, tris, cols, shoulder_r + Vector((-0.025, -0.055, -0.095)), chest + Vector((0.0, -0.155, -0.115)), 0.022, 0.026, 6, GOLD, cap_start=True, cap_end=True)
    # Chest shell
    add_ellipsoid(verts, tris, cols, chest + Vector((0.0, 0.0, 0.0)), Vector((0.165, 0.11, 0.115)), 10, 6, torso_color, tilt_x=0.62)

    # --- Teal scarf collar (connects visually to cloak/pennant) ---
    add_tube(verts, tris, cols, neck + Vector((0.0, -0.035, -0.02)), neck + Vector((0.0, 0.035, 0.02)), 0.078, 0.072, 10, TEAL, cap_start=True, cap_end=True)

    # --- Head + expressive warm face + cyan/dark visor + saffron helmet ---
    def head_color(ld):
        if ld.y > 0.12 or ld.z < -0.35:
            return HAIR
        return SKIN

    add_ellipsoid(verts, tris, cols, head, Vector((0.108, 0.120, 0.118)), 12, 8, head_color, tilt_x=0.20)

    def helmet_color(ld):
        if abs(ld.x) < 0.17 and ld.y > -0.15:
            return CREAM
        if ld.y < 0.05 and ld.z > 0.25:
            return VISOR
        return SAFFRON

    # Slightly larger stylized aero helmet sitting snugly on head
    helmet_c = head + Vector((0.0, 0.035, -0.015))
    helmet_r = Vector((0.128, 0.112, 0.148))
    add_ellipsoid(verts, tris, cols, helmet_c, helmet_r, 12, 8, helmet_color, tilt_x=0.24)
    add_brim(verts, tris, cols, helmet_c, helmet_r, tilt_x=0.22)

    # --- Legs with exact 2-bone IK locked to crank.cwm pedals ---
    for side_sign, hip, pedal in ((-1.0, hip_l, pedal_l), (1.0, hip_r, pedal_r)):
        ankle = pedal + Vector((0.0, 0.048, -0.032))
        bend = Vector((side_sign * 0.12, 0.15, 1.0))
        knee = solve_2bone_ik(hip, ankle, THIGH, SHIN, bend)
        add_tube(verts, tris, cols, hip, knee, 0.072, 0.054, 8, INDIGO_TIGHT, cap_start=True, cap_end=True)
        add_ellipsoid(verts, tris, cols, knee, Vector((0.052, 0.052, 0.052)), 8, 5, lambda ld: NAVY_LIGHT)
        add_tube(verts, tris, cols, knee, ankle, 0.050, 0.034, 8, INDIGO_TIGHT, cap_start=True, cap_end=True)
        # Sculpted cycling boot planted flat on pedal
        heel = ankle + Vector((0.0, -0.025, -0.052))
        toe = ankle + Vector((0.0, -0.025, 0.118))
        add_tube(verts, tris, cols, heel, toe, 0.036, 0.028, 7, BOOT, cap_start=True, cap_end=True)
        add_tube(verts, tris, cols, heel + Vector((0.0, -0.024, 0.01)), toe + Vector((0.0, -0.020, -0.01)), 0.022, 0.018, 6, BOOT_SOLE, cap_start=True, cap_end=True)

    # --- Arms locked to red handlebar grips ---
    for side_sign, shoulder, grip in ((-1.0, shoulder_l, GRIP_L), (1.0, shoulder_r, GRIP_R)):
        bend = Vector((side_sign * 0.35, -0.75, -0.45))
        elbow = solve_2bone_ik(shoulder, grip, UPPER_ARM, FORE_ARM, bend)
        add_tube(verts, tris, cols, shoulder, elbow, 0.056, 0.044, 8, NAVY, cap_start=True, cap_end=True)
        add_ellipsoid(verts, tris, cols, shoulder, Vector((0.058, 0.058, 0.058)), 8, 5, lambda ld: NAVY)
        add_tube(verts, tris, cols, elbow, grip, 0.042, 0.032, 8, NAVY_LIGHT, cap_start=True, cap_end=True)
        # Warm saffron/orange riding glove on grip
        add_ellipsoid(verts, tris, cols, grip, Vector((0.040, 0.036, 0.044)), 8, 5, lambda ld: GLOVE)

    return verts, tris, cols


def compute_smooth_normals(verts, tris):
    ns = [Vector((0.0, 0.0, 0.0)) for _ in verts]
    for (a, b, c) in tris:
        e1 = verts[b] - verts[a]
        e2 = verts[c] - verts[a]
        fn = e1.cross(e2)
        ns[a] += fn
        ns[b] += fn
        ns[c] += fn
    out = []
    for n in ns:
        if n.length < 1e-8:
            out.append(Vector((0.0, 1.0, 0.0)))
        else:
            out.append(n.normalized())
    return out


def export_keeper(out_path, frame_count=8):
    # Ensure clean Blender startup (no unused scene overhead)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    frames_verts = []
    tris0 = None
    cols0 = None
    for f in range(frame_count):
        v, t, c = build_frame(f, frame_count)
        frames_verts.append(v)
        if tris0 is None:
            tris0 = t
            cols0 = c
        elif len(v) != len(frames_verts[0]) or len(t) != len(tris0):
            raise RuntimeError("Topology mismatch across pedal frames")

    vc = len(frames_verts[0])
    ic = len(tris0) * 3
    normals0 = compute_smooth_normals(frames_verts[0], tris0)
    fps = 8.067226

    # CWM2 layout: 48B header, u32 indices, f32x3 normals, frameCount * f32x3 positions, f32x3 colors
    header = struct.pack("<IIIIff24s", 0x324D5743, vc, ic, frame_count, fps, 1.0, b"\x00" * 24)
    idx_bytes = struct.pack(f"<{ic}I", *[idx for tri in tris0 for idx in tri])
    nrm_bytes = struct.pack(f"<{vc * 3}f", *[coord for n in normals0 for coord in (n.x, n.y, n.z)])
    pos_chunks = []
    for fv in frames_verts:
        pos_chunks.append(struct.pack(f"<{vc * 3}f", *[coord for p in fv for coord in (p.x, p.y, p.z)]))
    col_bytes = struct.pack(f"<{vc * 3}f", *[ch for c in cols0 for ch in (c[0], c[1], c[2])])

    data = header + idx_bytes + nrm_bytes + b"".join(pos_chunks) + col_bytes
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(data)
    print(f"{os.path.basename(out_path)}: {vc} verts, {ic // 3} tris, {frame_count} frames, {len(data)} bytes ({len(data)/1024:.1f} KB)")
    if len(data) > 450 * 1024:
        raise RuntimeError(f"keeper exceeded 450 KB budget: {len(data)} bytes")


def main():
    argv = sys.argv
    out_path = "world/keeper.cwm"
    if "--" in argv:
        parser = argparse.ArgumentParser()
        parser.add_argument("--out", default="world/keeper.cwm")
        args = parser.parse_args(argv[argv.index("--") + 1 :])
        out_path = args.out
    export_keeper(out_path, frame_count=8)


if __name__ == "__main__":
    main()
