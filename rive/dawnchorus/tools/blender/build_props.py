"""Reproducible headless Blender generator for Dawn Chorus instanced biome prop kits.

Run inside Daytona (or any machine with Blender 3.4+):
    blender -b --factory-startup --python tools/blender/build_props.py -- --out world

Outputs compact CWM2 packs (magic 0x324d5743, world-axis Y-up, Z-forward,
vertex colors) designed for GPU instancing via VertexStepMode.instance in
rive/dawnchorus/world/sky3d.as. Target budget: < 150 KB per prop mesh.

CWM2 binary layout (little-endian):
    u32 magic = 0x324d5743 ("CWM2")
    u32 vertexCount
    u32 indexCount
    u32 frameCount (= 1)
    f32 fps (= 1.0)
    28B reserved zero padding  (total header = 48B)
    u32[indexCount] indices
    f32[vertexCount * 3] normals
    f32[vertexCount * 3] positions
    f32[vertexCount * 3] colors (linear RGB)
"""

import argparse
import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def add_box(bm, center, size, color, color_layer, bevel=0.0):
    mat = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = res["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    edges = list({e for f in faces for e in f.edges})
    if bevel > 0.0:
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
        faces = [f for f in (set(faces) | set(bev.get("faces", []))) if f.is_valid]
    rgba = (color[0], color[1], color[2], 1.0)
    for f in faces:
        if not f.is_valid:
            continue
        f.smooth = False
        for loop in f.loops:
            loop[color_layer] = rgba


def add_cylinder(bm, center, radius_bottom, radius_top, height, segments, color, color_layer, smooth=True, axis="Z"):
    if axis == "Z":
        rot = Matrix.Identity(4)
    elif axis == "Y":
        rot = Matrix.Rotation(math.pi * 0.5, 4, "X")
    else:
        rot = Matrix.Rotation(math.pi * 0.5, 4, "Y")
    mat = Matrix.Translation(center) @ rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=True,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=height,
        matrix=mat,
    )
    verts = res["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    rgba = (color[0], color[1], color[2], 1.0)
    for f in faces:
        f.smooth = smooth
        for loop in f.loops:
            loop[color_layer] = rgba


def add_arch_ring(bm, inner_r, outer_r, depth, segments, color, color_layer, z_offset=0.0):
    """Half-circle arch lying in Blender X-Z plane (extruded along Blender Y)."""
    rgba = (color[0], color[1], color[2], 1.0)
    half_d = depth * 0.5
    rings = []
    for i in range(segments + 1):
        t = (i / segments) * math.pi
        cx, cz = math.cos(t), math.sin(t)
        v_in_f = bm.verts.new((inner_r * cx, -half_d, z_offset + inner_r * cz))
        v_out_f = bm.verts.new((outer_r * cx, -half_d, z_offset + outer_r * cz))
        v_out_b = bm.verts.new((outer_r * cx, half_d, z_offset + outer_r * cz))
        v_in_b = bm.verts.new((inner_r * cx, half_d, z_offset + inner_r * cz))
        rings.append((v_in_f, v_out_f, v_out_b, v_in_b))

    created = []
    for i in range(segments):
        a = rings[i]
        b = rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            f = bm.faces.new((a[k], a[kn], b[kn], b[k]))
            f.smooth = (k in (0, 2))
            created.append(f)
    # Cap both feet
    created.append(bm.faces.new((rings[0][0], rings[0][3], rings[0][2], rings[0][1])))
    created.append(bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3])))

    for f in created:
        for loop in f.loops:
            loop[color_layer] = rgba


def export_cwm2(bm, out_path):
    """Exports bmesh (Blender Z-up) to CWM2 (engine Y-up: x, z, -y) with split hard/UV/color verts."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)

    color_layer = bm.loops.layers.color.active
    positions = []
    normals = []
    colors = []
    indices = []

    vert_map = {}

    def bl_to_eng(v):
        return (v.x, v.z, -v.y)

    bm.normal_update()
    for f in bm.faces:
        fn = f.normal
        tri = []
        for loop in f.loops:
            v = loop.vert
            n = v.normal if f.smooth else fn
            c = loop[color_layer] if color_layer else (1.0, 1.0, 1.0, 1.0)
            p_eng = bl_to_eng(v.co)
            n_eng = bl_to_eng(n)
            nl = math.sqrt(n_eng[0] ** 2 + n_eng[1] ** 2 + n_eng[2] ** 2) or 1.0
            n_eng = (n_eng[0] / nl, n_eng[1] / nl, n_eng[2] / nl)
            rgb = (float(c[0]), float(c[1]), float(c[2]))
            key = (
                round(p_eng[0], 4), round(p_eng[1], 4), round(p_eng[2], 4),
                round(n_eng[0], 3), round(n_eng[1], 3), round(n_eng[2], 3),
                round(rgb[0], 3), round(rgb[1], 3), round(rgb[2], 3),
            )
            idx = vert_map.get(key)
            if idx is None:
                idx = len(positions) // 3
                vert_map[key] = idx
                positions.extend(p_eng)
                normals.extend(n_eng)
                colors.extend(rgb)
            tri.append(idx)
        indices.extend(tri)

    vc = len(positions) // 3
    ic = len(indices)
    header = struct.pack("<IIIIff24s", 0x324D5743, vc, ic, 1, 1.0, 1.0, b"\x00" * 24)
    body = (
        struct.pack(f"<{ic}I", *indices)
        + struct.pack(f"<{vc * 3}f", *normals)
        + struct.pack(f"<{vc * 3}f", *positions)
        + struct.pack(f"<{vc * 3}f", *colors)
    )
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(header)
        fh.write(body)
    total = len(header) + len(body)
    print(f"{os.path.basename(out_path)}: {vc} verts, {ic // 3} tris, {total} bytes ({total / 1024:.1f} KB)")
    if total > 150 * 1024:
        raise RuntimeError(f"{out_path} exceeded 150 KB instanced prop budget: {total} bytes")


def build_neon_tower(out_path):
    """Tron / Neon City monolith: stepped chamfered body, glowing cyan/amber trims, crown & spire."""
    clear_scene()
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")

    hull = (0.012, 0.020, 0.048)
    hull_top = (0.022, 0.036, 0.082)
    cyan = (0.08, 0.96, 1.0)
    amber = (1.0, 0.64, 0.14)

    # Stepped plinth + main shaft + upper tier
    add_box(bm, (0, 0, 0.35), (1.35, 1.35, 0.70), hull, cl, bevel=0.05)
    add_box(bm, (0, 0, 2.25), (1.05, 1.05, 3.20), hull, cl, bevel=0.06)
    add_box(bm, (0, 0, 4.35), (0.76, 0.76, 1.15), hull_top, cl, bevel=0.05)

    # Recessed glowing horizontal bands
    for z, w, col in ((0.72, 1.12, cyan), (1.85, 1.09, cyan), (3.00, 1.09, amber), (3.85, 0.82, cyan), (4.88, 0.80, amber)):
        add_box(bm, (0, 0, z), (w, w, 0.09), col, cl)

    # Vertical corner neon pilasters
    for sx in (-0.51, 0.51):
        for sy in (-0.51, 0.51):
            add_box(bm, (sx, sy, 2.25), (0.055, 0.055, 3.10), cyan, cl)

    # Rooftop spire + halo ring
    add_cylinder(bm, (0, 0, 5.60), 0.09, 0.015, 1.50, 8, hull_top, cl)
    add_cylinder(bm, (0, 0, 6.32), 0.055, 0.055, 0.10, 8, amber, cl)

    export_cwm2(bm, out_path)
    bm.free()


def build_cloud_arch(out_path):
    """Cloud Kingdom aqueduct/bell arch: paired stone piers, gold imposts, sweeping arch, hanging brass bell."""
    clear_scene()
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")

    stone = (0.28, 0.31, 0.43)
    stone_warm = (0.50, 0.45, 0.44)
    gold = (1.0, 0.72, 0.22)
    navy = (0.07, 0.10, 0.20)

    # Left & right stepped piers
    for sx in (-1.45, 1.45):
        add_box(bm, (sx, 0, 0.30), (0.88, 0.90, 0.60), navy, cl, bevel=0.05)
        add_box(bm, (sx, 0, 1.48), (0.62, 0.62, 2.02), stone, cl, bevel=0.04)
        add_box(bm, (sx, 0, 2.52), (0.78, 0.78, 0.22), gold, cl, bevel=0.03)
        # Tapered lantern finial perched directly on pier shoulders
        add_cylinder(bm, (sx, 0, 2.94), 0.14, 0.05, 0.42, 6, gold, cl)

    # Thick sweeping arch ring + sculpted stepped keystone + bell (no awkward tangent crossbar)
    add_arch_ring(bm, 1.12, 1.78, 0.60, 18, stone_warm, cl, z_offset=2.55)
    add_box(bm, (0, 0, 4.16), (0.56, 0.70, 0.62), gold, cl, bevel=0.04)
    add_box(bm, (0, 0, 4.54), (0.84, 0.76, 0.18), navy, cl, bevel=0.03)
    add_cylinder(bm, (0, 0, 4.92), 0.15, 0.04, 0.60, 8, gold, cl)

    # Hanging brass bell
    add_cylinder(bm, (0, 0, 3.60), 0.04, 0.04, 0.56, 6, navy, cl)
    add_cylinder(bm, (0, 0, 3.16), 0.36, 0.15, 0.46, 12, gold, cl)
    add_cylinder(bm, (0, 0, 2.86), 0.10, 0.10, 0.14, 8, stone_warm, cl)

    export_cwm2(bm, out_path)
    bm.free()


def build_garden_arch(out_path):
    """Garden viaduct pier + mossy parapet arch (compact instanced alternative to baked foliage blobs)."""
    clear_scene()
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")

    sandstone = (0.34, 0.29, 0.25)
    moss = (0.055, 0.26, 0.16)
    terracotta = (0.72, 0.26, 0.16)
    gold = (1.0, 0.76, 0.28)

    for sx in (-1.35, 1.35):
        add_box(bm, (sx, 0, 0.30), (0.86, 0.92, 0.60), sandstone, cl, bevel=0.04)
        add_box(bm, (sx, 0, 1.48), (0.66, 0.74, 1.82), sandstone, cl, bevel=0.03)
        # Moss cap wrapping mid-pier + terracotta lantern directly on shoulder
        add_box(bm, (sx, 0, 2.40), (0.80, 0.84, 0.22), moss, cl, bevel=0.04)
        add_box(bm, (sx, 0, 2.74), (0.30, 0.30, 0.44), terracotta, cl, bevel=0.03)
        add_box(bm, (sx, 0, 3.04), (0.18, 0.18, 0.20), gold, cl, bevel=0.02)

    add_arch_ring(bm, 1.05, 1.66, 0.76, 18, sandstone, cl, z_offset=2.32)
    # Mossy crown keystone (no floating flat crossbar)
    add_box(bm, (0, 0, 3.86), (0.58, 0.86, 0.46), moss, cl, bevel=0.04)
    add_box(bm, (0, 0, 4.22), (0.36, 0.36, 0.40), terracotta, cl, bevel=0.03)
    add_box(bm, (0, 0, 4.50), (0.20, 0.20, 0.20), gold, cl, bevel=0.02)

    export_cwm2(bm, out_path)
    bm.free()


def build_neon_gate(out_path):
    """Sweeping overhead Tron/Neon light-ribbon gate: angled dark pillars, glowing cyan inner arc, amber outer rail."""
    clear_scene()
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")

    hull = (0.012, 0.018, 0.046)
    cyan = (0.08, 0.96, 1.0)
    amber = (1.0, 0.64, 0.14)

    # Tall tapered portal legs flanking the road (keep inner span clear ±2.6 local)
    for sx in (-2.95, 2.95):
        add_box(bm, (sx, 0, 1.85), (0.56, 0.56, 3.70), hull, cl, bevel=0.05)
        add_box(bm, (sx * 0.90, 0, 1.85), (0.10, 0.60, 3.55), cyan, cl)
        add_box(bm, (sx * 1.09, 0, 1.85), (0.09, 0.42, 3.10), amber, cl)
        # Foot plinth
        add_box(bm, (sx, 0, 0.25), (0.86, 0.92, 0.50), hull, cl, bevel=0.04)

    # Sweeping overhead gantry arc
    add_arch_ring(bm, 2.55, 3.18, 0.52, 18, hull, cl, z_offset=3.45)
    add_arch_ring(bm, 2.48, 2.58, 0.58, 18, cyan, cl, z_offset=3.45)
    add_arch_ring(bm, 3.16, 3.26, 0.38, 18, amber, cl, z_offset=3.45)

    # Crown beacon
    add_box(bm, (0, 0, 6.72), (0.58, 0.58, 0.22), amber, cl, bevel=0.03)

    export_cwm2(bm, out_path)
    bm.free()


def build_sky_whale(out_path):
    """Sculpted organic sky whale (bass musician): nose faces +X in engine space,
    smooth lofted body, pleated cream belly, swept pectoral fins, dorsal ridge,
    forked tail flukes, and warm gold glowing eyes.
    """
    clear_scene()
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")

    indigo = (0.045, 0.075, 0.20)
    indigo_deep = (0.022, 0.036, 0.115)
    cream = (0.96, 0.68, 0.42)
    gold = (1.0, 0.84, 0.32)
    fin_tint = (0.08, 0.13, 0.30)

    # Body loft along Blender X (-2.8 tail -> +2.1 blunt friendly brow)
    # Profile tuple: (x, half_width_y, top_z, bottom_z)
    profile = [
        (-2.85, 0.06, 0.10, -0.06),
        (-2.45, 0.14, 0.18, -0.14),
        (-1.95, 0.26, 0.30, -0.24),
        (-1.35, 0.44, 0.46, -0.36),
        (-0.65, 0.66, 0.62, -0.52),
        (0.10, 0.82, 0.76, -0.66),
        (0.82, 0.86, 0.84, -0.70),
        (1.42, 0.78, 0.80, -0.62),
        (1.86, 0.56, 0.60, -0.44),
        (2.12, 0.28, 0.34, -0.22),
        (2.22, 0.06, 0.08, -0.06),
    ]
    seg_ring = 20
    rings = []
    for (x, hy, tz, bz) in profile:
        cy = 0.0
        cz = (tz + bz) * 0.5
        hz = (tz - bz) * 0.5
        ring = []
        for j in range(seg_ring):
            a = (j / seg_ring) * math.pi * 2.0
            ca = math.cos(a)
            sa = math.sin(a)
            # Slightly fuller dorsal brow, softly pleated belly below
            pleat = 0.0
            if sa < -0.15 and -0.9 < x < 1.6:
                pleat = -0.032 * abs(math.sin(ca * 7.0)) * abs(sa)
            y = cy + hy * ca
            z = cz + hz * sa + pleat
            ring.append((bm.verts.new((x, y, z)), sa, x))
        rings.append(ring)

    def paint_body(sa, x):
        # Smooth cream belly under the chin/chest tapering back
        belly_cut = -0.06 - 0.25 * max(0.0, (-x) / 2.2)
        if sa < belly_cut and x > -1.7:
            t = min(1.0, (belly_cut - sa) * 2.2)
            return (
                indigo[0] + (cream[0] - indigo[0]) * t,
                indigo[1] + (cream[1] - indigo[1]) * t,
                indigo[2] + (cream[2] - indigo[2]) * t,
                1.0,
            )
        if sa > 0.35:
            t = min(1.0, (sa - 0.35) * 1.4)
            return (
                indigo[0] * (1.0 - t) + indigo_deep[0] * t,
                indigo[1] * (1.0 - t) + indigo_deep[1] * t,
                indigo[2] * (1.0 - t) + indigo_deep[2] * t,
                1.0,
            )
        return (indigo[0], indigo[1], indigo[2], 1.0)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(seg_ring):
            jn = (j + 1) % seg_ring
            f = bm.faces.new((r0[j][0], r1[j][0], r1[jn][0], r0[jn][0]))
            f.smooth = True
            for loop in f.loops:
                # Match loop vertex to its ring sample
                found = None
                for pair in (r0[j], r1[j], r1[jn], r0[jn]):
                    if pair[0] == loop.vert:
                        found = pair
                        break
                loop[color_layer] = paint_body(found[1], found[2])

    # Cap tail & nose tips
    tail_c = bm.verts.new((-2.94, 0.0, 0.02))
    nose_c = bm.verts.new((2.28, 0.0, 0.01))
    for j in range(seg_ring):
        jn = (j + 1) % seg_ring
        f_t = bm.faces.new((tail_c, rings[0][jn][0], rings[0][j][0]))
        f_t.smooth = True
        for lp in f_t.loops:
            lp[color_layer] = (indigo_deep[0], indigo_deep[1], indigo_deep[2], 1.0)
        f_n = bm.faces.new((nose_c, rings[-1][j][0], rings[-1][jn][0]))
        f_n.smooth = True
        for lp in f_n.loops:
            lp[color_layer] = (indigo[0], indigo[1], indigo[2], 1.0)

    # Swept curved pectoral fins (left & right)
    def add_fin(side):
        stations = [
            (0.65, side * 0.64, -0.34, 0.42, 0.09),
            (0.28, side * 1.12, -0.58, 0.34, 0.065),
            (-0.18, side * 1.56, -0.78, 0.24, 0.045),
            (-0.62, side * 1.88, -0.90, 0.11, 0.028),
        ]
        frings = []
        for (cx, cy, cz, chord, thick) in stations:
            pts = [
                (cx + chord, cy, cz),
                (cx, cy, cz + thick),
                (cx - chord, cy, cz - thick * 0.1),
                (cx, cy, cz - thick),
            ]
            frings.append([bm.verts.new(p) for p in pts])
        for i in range(len(frings) - 1):
            a, b = frings[i], frings[i + 1]
            for j in range(4):
                jn = (j + 1) % 4
                f = bm.faces.new((a[j], b[j], b[jn], a[jn]))
                f.smooth = True
                col = cream if j in (2, 3) else fin_tint
                for lp in f.loops:
                    lp[color_layer] = (col[0], col[1], col[2], 1.0)
        ft = bm.faces.new(tuple(frings[-1]))
        ft.smooth = True
        for lp in ft.loops:
            lp[color_layer] = (fin_tint[0], fin_tint[1], fin_tint[2], 1.0)

    add_fin(1.0)
    add_fin(-1.0)

    # Forked sculpted tail flukes
    def add_fluke(side):
        stations = [
            (-2.68, side * 0.05, 0.04, 0.29, 0.105),
            (-2.90, side * 0.42, 0.15, 0.44, 0.090),
            (-3.18, side * 0.86, 0.34, 0.38, 0.068),
            (-3.52, side * 1.26, 0.58, 0.20, 0.044),
        ]
        frings = []
        for (cx, cy, cz, chord, thick) in stations:
            pts = [
                (cx + chord, cy, cz),
                (cx, cy, cz + thick),
                (cx - chord, cy, cz),
                (cx, cy, cz - thick),
            ]
            frings.append([bm.verts.new(p) for p in pts])
        for i in range(len(frings) - 1):
            a, b = frings[i], frings[i + 1]
            for j in range(4):
                jn = (j + 1) % 4
                f = bm.faces.new((a[j], b[j], b[jn], a[jn]))
                f.smooth = True
                # The broadside camera mostly sees the fluke underside; give
                # those lower strips the same warm pleated cream as the belly
                # so the fork reads as a whale tail instead of a dark wire.
                col = cream if j in (2, 3) else fin_tint
                if j == 3:
                    col = (cream[0] * 0.72, cream[1] * 0.56, cream[2] * 0.48)
                for lp in f.loops:
                    lp[color_layer] = (col[0], col[1], col[2], 1.0)
        ft = bm.faces.new(tuple(frings[-1]))
        ft.smooth = True
        for lp in ft.loops:
            lp[color_layer] = (gold[0] * 0.72, gold[1] * 0.72, gold[2] * 0.72, 1.0)

    add_fluke(1.0)
    add_fluke(-1.0)

    # Graceful dorsal ridge fin
    dorsal = [
        ((-0.45, -0.09, 0.54), (-0.45, 0.09, 0.54), (-1.15, 0.06, 0.38), (-1.15, -0.06, 0.38)),
        ((-0.68, -0.035, 0.90), (-0.68, 0.035, 0.90), (-1.12, 0.02, 0.72), (-1.12, -0.02, 0.72)),
    ]
    d0 = [bm.verts.new(p) for p in dorsal[0]]
    d1 = [bm.verts.new(p) for p in dorsal[1]]
    for j in range(4):
        jn = (j + 1) % 4
        f = bm.faces.new((d0[j], d1[j], d1[jn], d0[jn]))
        f.smooth = True
        for lp in f.loops:
            lp[color_layer] = (fin_tint[0], fin_tint[1], fin_tint[2], 1.0)
    fcap = bm.faces.new(tuple(d1))
    fcap.smooth = True
    for lp in fcap.loops:
        lp[color_layer] = (gold[0] * 0.65, gold[1] * 0.65, gold[2] * 0.65, 1.0)

    # Expressive warm glowing eyes (proud of the head loft so clearly visible from side/3/4)
    for sy in (-0.79, 0.79):
        mat = Matrix.Translation((1.28, sy, 0.10))
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.115, matrix=mat)
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True
                for lp in f.loops:
                    lp[color_layer] = (gold[0], gold[1], gold[2], 1.0)

    export_cwm2(bm, out_path)
    bm.free()


def build_garden_tree(out_path):
    """Sculpted curving Garden/Greenwood canopy tree with layered emerald/teal foliage
    clusters and warm sunlit crown tips — compact instanced alternative to baked blobs.
    """
    clear_scene()
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")

    bark = (0.14, 0.095, 0.085)
    canopy_deep = (0.032, 0.165, 0.145)
    canopy_mid = (0.065, 0.305, 0.225)
    canopy_lit = (0.28, 0.56, 0.32)
    blossom = (1.0, 0.72, 0.32)

    # Gently curved multi-segment trunk leaning slightly inward toward the path
    add_cylinder(bm, (0.0, 0.0, 1.05), 0.30, 0.20, 2.20, 8, bark, cl)
    add_cylinder(bm, (0.18, 0.04, 2.75), 0.20, 0.13, 1.50, 8, bark, cl)
    # Branch forks supporting upper canopy puffs
    add_cylinder(bm, (-0.36, 0.10, 3.45), 0.11, 0.06, 1.20, 6, bark, cl)
    add_cylinder(bm, (0.52, -0.06, 3.55), 0.11, 0.06, 1.15, 6, bark, cl)

    def add_puff(center, rx, ry, rz, color):
        mat = Matrix.Translation(center) @ Matrix.Diagonal((rx, ry, rz, 1.0))
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0, matrix=mat)
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = False
                for lp in f.loops:
                    lp[cl] = (color[0], color[1], color[2], 1.0)

    # Layered gouache-like faceted canopy silhouette (deep shadow base -> sunlit crown)
    add_puff((0.18, 0.0, 3.95), 1.48, 1.22, 0.88, canopy_deep)
    add_puff((-0.72, 0.18, 4.10), 1.02, 0.90, 0.72, canopy_mid)
    add_puff((0.88, -0.14, 4.25), 0.98, 0.88, 0.68, canopy_mid)
    add_puff((0.22, 0.12, 4.78), 1.12, 0.95, 0.66, canopy_lit)
    # Warm golden blossom accents catching the low sun
    add_puff((-0.48, -0.42, 3.68), 0.30, 0.28, 0.24, blossom)
    add_puff((0.76, -0.35, 3.95), 0.26, 0.24, 0.22, blossom)
    add_puff((0.16, -0.52, 4.65), 0.28, 0.26, 0.22, blossom)

    export_cwm2(bm, out_path)
    bm.free()


def main():
    argv = sys.argv
    out_dir = "world"
    if "--" in argv:
        parser = argparse.ArgumentParser()
        parser.add_argument("--out", default="world")
        args = parser.parse_args(argv[argv.index("--") + 1 :])
        out_dir = args.out

    build_neon_tower(os.path.join(out_dir, "neon-tower.cwm"))
    build_neon_gate(os.path.join(out_dir, "neon-gate.cwm"))
    build_cloud_arch(os.path.join(out_dir, "cloud-arch.cwm"))
    build_garden_arch(os.path.join(out_dir, "garden-arch.cwm"))
    build_garden_tree(os.path.join(out_dir, "garden-tree.cwm"))
    build_sky_whale(os.path.join(out_dir, "whale.cwm"))


if __name__ == "__main__":
    main()
