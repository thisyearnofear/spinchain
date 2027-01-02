#!/usr/bin/env python3
"""Bake a camera-relative rounded cloud ribbon mesh in CWM2 format.

The mesh is authored in world/projection coordinates: x lateral, y vertical
around the deck surface, z distance ahead of the camera. The shader adds the
analytic road center and deck height so travel remains continuous without
rewriting vertices at runtime.
"""
import struct, math

# 12-point rounded rectangle-ish cross-section, scaled from the production
# cloud ribbon but narrowed for the chase-camera composition.
PROFILE = [
    (-1.35, 0.0),
    (-0.09, 0.0),
    ( 0.09, 0.0),
    ( 1.35, 0.0),
    ( 1.45,-0.03),
    ( 1.50,-0.12),
    ( 1.50,-0.32),
    ( 1.45,-0.39),
    ( 1.35,-0.42),
    (-1.35,-0.42),
    (-1.45,-0.39),
    (-1.50,-0.32),
    (-1.50,-0.12),
    (-1.45,-0.03),
]
SEGMENTS = 300
Z0 = 0.25
Z1 = 225.0

def normals_for_profile():
    n=len(PROFILE)
    out=[]
    for i,(x,y) in enumerate(PROFILE):
        x0,y0=PROFILE[(i-1)%n]; x1,y1=PROFILE[(i+1)%n]
        # Tangent around the cross-section; outward normal in xy.
        tx=x1-x0; ty=y1-y0
        nx=ty; ny=-tx
        # Top should face upward; flip sign if the winding guessed wrong.
        if y >= -0.01 and ny < 0: nx,ny=-nx,-ny
        if y < -0.01 and ny > 0 and abs(x)<1.2: nx,ny=-nx,-ny
        l=math.sqrt(nx*nx+ny*ny) or 1
        out.append((nx/l,ny/l,0.0))
    return out

def bake(path):
    n=len(PROFILE); rows=SEGMENTS+1; vc=rows*n
    positions=[]; normals=normals_for_profile()
    for i in range(rows):
        z=Z0+(Z1-Z0)*i/SEGMENTS
        for x,y in PROFILE:
            positions.extend((x,y,z))
    norms=[]
    for i in range(rows):
        for nm in normals: norms.extend(nm)
    idx=[]
    for i in range(SEGMENTS):
        for j in range(n):
            a=i*n+j; b=i*n+(j+1)%n; c=(i+1)*n+j; d=(i+1)*n+(j+1)%n
            idx.extend((a,b,c,b,d,c))
    header=struct.pack('<4sIIIfffffIII',b'CWM2',vc,len(idx),1,1.0,1.0,0,0,0,0,0,0)
    with open(path,'wb') as f:
        f.write(header)
        f.write(struct.pack('<%dI'%len(idx),*idx))
        f.write(struct.pack('<%df'%len(norms),*norms))
        f.write(struct.pack('<%df'%len(positions),*positions))
    print('baked road',vc,'verts',len(idx)//3,'tris',path)

if __name__=='__main__':
    bake('road.cwm')
