#!/usr/bin/env python3
"""Bake a modular floating cloud-citadel mesh for Flowstate's Cloudway world.

CWM2 static pack with an appended RGB vertex-color stream. Geometry is
authored directly in world axes because shader mode 6 uses the gameplay-object
instancing path rather than the GLB axis swizzle.
"""
import math
import struct

positions=[]
normals=[]
colors=[]
indices=[]

def add_tri(a,b,c,color,n=None):
    if n is None:
        u=[b[i]-a[i] for i in range(3)]
        v=[c[i]-a[i] for i in range(3)]
        n=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
        l=math.sqrt(sum(x*x for x in n)) or 1.0
        n=tuple(x/l for x in n)
    base=len(positions)//3
    for p in (a,b,c):
        positions.extend(p); normals.extend(n); colors.extend(color)
    indices.extend((base,base+1,base+2))

def add_quad(a,b,c,d,color,n=None):
    # Split as a rigid quad; duplicate vertices keep the citadel crisply faceted.
    add_tri(a,b,c,color,n)
    add_tri(a,c,d,color,n)

def cylinder(cx,y0,z0,radius,height,sides,color,cap=True):
    y1=y0+height
    for i in range(sides):
        a0=math.pi*2*i/sides; a1=math.pi*2*(i+1)/sides
        x0=cx+math.cos(a0)*radius; zz0=z0+math.sin(a0)*radius
        x1=cx+math.cos(a1)*radius; zz1=z0+math.sin(a1)*radius
        add_quad((x0,y0,zz0),(x1,y0,zz1),(x1,y1,zz1),(x0,y1,zz1),color)
        if cap:
            add_tri((cx,y1,z0),(x0,y1,zz0),(x1,y1,zz1),color,(0,1,0))
            add_tri((cx,y0,z0),(x1,y0,zz1),(x0,y0,zz0),color,(0,-1,0))

def cone(cx,y0,z0,radius,height,sides,color,tip_up=True):
    ytip=y0+height if tip_up else y0-height
    for i in range(sides):
        a0=math.pi*2*i/sides; a1=math.pi*2*(i+1)/sides
        x0=cx+math.cos(a0)*radius; zz0=z0+math.sin(a0)*radius
        x1=cx+math.cos(a1)*radius; zz1=z0+math.sin(a1)*radius
        tip=(cx,ytip,z0)
        if tip_up:
            add_tri((x0,y0,zz0),(x1,y0,zz1),tip,color)
            add_tri((cx,y0,z0),(x1,y0,zz1),(x0,y0,zz0),color,(0,-1,0))
        else:
            add_tri((x1,y0,zz1),(x0,y0,zz0),tip,color)
            add_tri((cx,y0,z0),(x0,y0,zz0),(x1,y0,zz1),color,(0,1,0))

def box(cx,cy,cz,sx,sy,sz,color):
    x0=cx-sx/2; x1=cx+sx/2; y0=cy-sy/2; y1=cy+sy/2; z0=cz-sz/2; z1=cz+sz/2
    add_quad((x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),color,(0,0,-1))
    add_quad((x1,y0,z1),(x0,y0,z1),(x0,y1,z1),(x1,y1,z1),color,(0,0,1))
    add_quad((x0,y0,z1),(x0,y0,z0),(x0,y1,z0),(x0,y1,z1),color,(-1,0,0))
    add_quad((x1,y0,z0),(x1,y0,z1),(x1,y1,z1),(x1,y1,z0),color,(1,0,0))
    add_quad((x0,y1,z0),(x1,y1,z0),(x1,y1,z1),(x0,y1,z1),color,(0,1,0))
    add_quad((x0,y0,z1),(x1,y0,z1),(x1,y0,z0),(x0,y0,z0),color,(0,-1,0))

def dome(cx,y0,z0,radius,sides,rings,color):
    # Faceted hemisphere from base ring y0 to crown y0+radius.
    for j in range(rings):
        t0=(math.pi/2)*j/rings; t1=(math.pi/2)*(j+1)/rings
        r0=math.cos(t0)*radius; r1=math.cos(t1)*radius
        yy0=y0+math.sin(t0)*radius; yy1=y0+math.sin(t1)*radius
        for i in range(sides):
            a0=math.pi*2*i/sides; a1=math.pi*2*(i+1)/sides
            p00=(cx+math.cos(a0)*r0,yy0,z0+math.sin(a0)*r0)
            p01=(cx+math.cos(a1)*r0,yy0,z0+math.sin(a1)*r0)
            p10=(cx+math.cos(a0)*r1,yy1,z0+math.sin(a0)*r1)
            p11=(cx+math.cos(a1)*r1,yy1,z0+math.sin(a1)*r1)
            add_quad(p00,p01,p11,p10,color)

def window(cx,cy,cz,w,h,color):
    # Camera-facing gold inset on the negative-z facade.
    x0=cx-w/2; x1=cx+w/2; y0=cy-h/2; y1=cy+h/2
    add_quad((x0,y0,cz),(x1,y0,cz),(x1,y1,cz),(x0,y1,cz),color,(0,0,-1))

def bake(path):
    stone=(0.54,0.64,0.84)
    stone_hi=(0.72,0.79,0.94)
    shadow=(0.22,0.25,0.43)
    roof=(0.74,0.32,0.31)
    gold=(1.0,0.58,0.16)
    mint=(0.32,0.90,0.76)

    # Floating rock keel and cloud-stone platform.
    cone(0,0.0,0,1.65,1.30,9,shadow,tip_up=False)
    cylinder(0,-0.08,0,1.62,0.30,12,stone)
    dome(0,0.20,0,1.28,12,3,stone_hi)

    # Central keep.
    cylinder(0,0.40,0,0.48,2.05,10,stone)
    cylinder(0,2.42,0,0.62,0.20,10,stone_hi)
    cone(0,2.60,0,0.58,1.05,10,roof)
    cone(0,3.62,0,0.12,0.52,8,mint)

    # Side minarets, offset in depth so the silhouette is not a flat sprite.
    for x,z,h in ((-1.02,-0.10,1.62),(1.02,0.08,1.82),(-0.46,0.62,1.35),(0.50,0.66,1.48)):
        cylinder(x,0.28,z,0.28,h,8,stone)
        cone(x,0.28+h,z,0.34,0.72,8,roof)
        cone(x,0.28+h+0.70,z,0.07,0.34,7,mint)
        window(x,0.86,z-0.285,0.10,0.22,gold)
        window(x,1.28,z-0.285,0.09,0.18,gold)

    # Bridges and layered balconies make the structure read as inhabited
    # architecture rather than a cluster of primitive towers.
    box(0,1.06,-0.02,2.05,0.16,0.28,stone_hi)
    box(0,1.58,0.30,1.45,0.13,0.24,stone)
    cylinder(0,0.94,0,0.72,0.12,12,mint)
    cylinder(0,1.88,0,0.56,0.10,12,stone_hi)

    # Tiny façade windows feed the selective gold/mint bloom chain at dawn.
    for y in (0.82,1.22,1.62,2.02):
        window(0,y,-0.485,0.105,0.20,gold)
    for x in (-0.28,0.28):
        window(x,1.43,-0.485,0.085,0.16,gold)

    # Crenellated crown blocks.
    for i in range(8):
        a=math.pi*2*i/8
        x=math.cos(a)*0.57; z=math.sin(a)*0.57
        box(x,2.72,z,0.16,0.18,0.16,stone_hi)

    vc=len(positions)//3
    header=struct.pack('<4sIIIfffffIII',b'CWM2',vc,len(indices),1,1.0,1.0,0,0,0,0,0,0)
    with open(path,'wb') as f:
        f.write(header)
        f.write(struct.pack('<%dI'%len(indices),*indices))
        f.write(struct.pack('<%df'%len(normals),*normals))
        f.write(struct.pack('<%df'%len(positions),*positions))
        f.write(struct.pack('<%df'%len(colors),*colors))
    print('baked',path,vc,'verts',len(indices)//3,'tris')

if __name__=='__main__':
    bake('citadel.cwm')
