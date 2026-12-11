#!/usr/bin/env python3
"""Bake low-poly gameplay-marker meshes for Flowstate's Cloudway renderer.

The packs use the same CWM2 static layout as the cloud/road meshes. Object
vertices are authored directly in world-style coordinates (x lateral, y up,
z depth); shader modes 4 and 5 deliberately bypass the GLB axis swizzle.
"""
import math
import struct


def write_pack(path, positions, normals, indices):
    vc = len(positions) // 3
    header = struct.pack('<4sIIIfffffIII', b'CWM2', vc, len(indices), 1, 1.0, 1.0, 0, 0, 0, 0, 0, 0)
    with open(path, 'wb') as f:
        f.write(header)
        f.write(struct.pack('<%dI' % len(indices), *indices))
        f.write(struct.pack('<%df' % len(normals), *normals))
        f.write(struct.pack('<%df' % len(positions), *positions))
    print('baked', path, vc, 'verts', len(indices)//3, 'tris')


def normalize(v):
    l = math.sqrt(sum(x*x for x in v)) or 1.0
    return tuple(x/l for x in v)


def bake_crystal(path):
    # Faceted elongated octahedron. Duplicate vertices per face so the crystal
    # has crisp authored facets rather than smooth blob normals.
    top = (0, 0.58, 0)
    bottom = (0, -0.58, 0)
    ring = []
    for i in range(4):
        a = math.pi * 0.5 * i + math.pi * 0.25
        ring.append((math.cos(a) * 0.27, 0, math.sin(a) * 0.27))
    positions = []
    normals = []
    indices = []

    def face(a, b, c):
        ux, uy, uz = [b[i]-a[i] for i in range(3)]
        vx, vy, vz = [c[i]-a[i] for i in range(3)]
        n = normalize((uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx))
        base = len(positions)//3
        positions.extend(a + b + c)
        normals.extend(n + n + n)
        indices.extend((base, base+1, base+2))

    for i in range(4):
        face(top, ring[i], ring[(i+1) % 4])
        face(bottom, ring[(i+1) % 4], ring[i])
    write_pack(path, positions, normals, indices)


def centerline():
    pts = []
    # Left upright.
    for i in range(7):
        u = i / 6
        pts.append((-1.18, u * 0.92, 0.0))
    # Semicircular crown, starting at the left shoulder.
    for i in range(1, 17):
        u = i / 16
        a = math.pi - u * math.pi
        pts.append((math.cos(a) * 1.18, 0.92 + math.sin(a) * 1.18, 0.0))
    # Right upright.
    for i in range(1, 7):
        u = i / 6
        pts.append((1.18, 0.92 * (1-u), 0.0))
    return pts


def bake_gate(path):
    # Rounded octagonal tube following a squared-cloud-arch centerline. The
    # shape is deliberately low poly but continuous, so dawn light and rim
    # shading make it read as sculpted rather than line art.
    pts = centerline()
    sides = 8
    radius = 0.105
    positions = []
    normals = []
    indices = []
    rings = []
    for i, p in enumerate(pts):
        if i == 0:
            tx = pts[1][0] - p[0]; ty = pts[1][1] - p[1]
        elif i == len(pts)-1:
            tx = p[0] - pts[i-1][0]; ty = p[1] - pts[i-1][1]
        else:
            tx = pts[i+1][0] - pts[i-1][0]; ty = pts[i+1][1] - pts[i-1][1]
        l = math.sqrt(tx*tx + ty*ty) or 1.0
        tx /= l; ty /= l
        # Centerlines lie in xy. One tube axis is the in-plane normal, the
        # other is depth; this gives the arch real thickness from the chase view.
        nx, ny = -ty, tx
        ring = []
        for s in range(sides):
            a = math.pi * 2 * s / sides
            ca = math.cos(a); sa = math.sin(a)
            ox = nx * ca * radius
            oy = ny * ca * radius
            oz = sa * radius
            positions.extend((p[0] + ox, p[1] + oy, p[2] + oz))
            n = normalize((ox, oy, oz))
            normals.extend(n)
            ring.append(len(positions)//3 - 1)
        rings.append(ring)
    for i in range(len(rings)-1):
        for s in range(sides):
            a = rings[i][s]
            b = rings[i][(s+1) % sides]
            c = rings[i+1][s]
            d = rings[i+1][(s+1) % sides]
            indices.extend((a, b, c, b, d, c))
    # Simple cap fans close the two ends.
    for end, reverse in ((0, False), (len(rings)-1, True)):
        ci = len(positions)//3
        p = pts[end]
        positions.extend(p)
        normals.extend((-1 if reverse else 1, 0, 0))
        ring = rings[end]
        for s in range(sides):
            if reverse:
                indices.extend((ci, ring[s], ring[(s+1) % sides]))
            else:
                indices.extend((ci, ring[(s+1) % sides], ring[s]))
    write_pack(path, positions, normals, indices)


if __name__ == '__main__':
    bake_crystal('wisp.cwm')
    bake_gate('gate.cwm')
