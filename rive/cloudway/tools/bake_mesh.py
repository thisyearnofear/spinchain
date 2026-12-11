#!/usr/bin/env python3
"""Bake quantized GLB meshes/animations into the tiny binary pack Cloudway reads.

Format (little endian):
  magic CWM1, vertexCount u32, indexCount u32, frameCount u32, fps f32,
  globalScale f32, center xyz f32 x3, reserved u32 x3,
  indices u32[indexCount], normals f32[vertexCount*3],
  frames int16[frameCount*vertexCount*3]
Positions decode as q / 32767 * globalScale.
"""
import json, struct, sys, math, io
import numpy as np

COMP = {5120:('b',1,True),5121:('B',1,False),5122:('h',2,True),5123:('H',2,False),5125:('I',4,False),5126:('f',4,False)}
NCOMP = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}

def read_glb(path):
    data=open(path,'rb').read()
    assert data[:4]==b'glTF'
    jlen=struct.unpack_from('<I',data,12)[0]
    js=json.loads(data[20:20+jlen])
    off=20+jlen
    binchunk=b''
    while off < len(data):
        clen,typ=struct.unpack_from('<II',data,off)
        chunk=data[off+8:off+8+clen]
        if typ==0x004e4942: binchunk=chunk
        off += 8+clen
    return js,binchunk

def accessor(js,binchunk,idx):
    a=js['accessors'][idx]; bv=js['bufferViews'][a['bufferView']]
    fmt,size,_signed=COMP[a['componentType']]
    n=NCOMP[a['type']]; count=a['count']
    start=bv.get('byteOffset',0)+a.get('byteOffset',0)
    stride=bv.get('byteStride') or size*n
    out=np.zeros((count,n),dtype=np.float32)
    for i in range(count):
        vals=[]
        base=start+i*stride
        for j in range(n):
            v=struct.unpack_from('<'+fmt,binchunk,base+j*size)[0]
            ct=a['componentType']
            if a.get('normalized'):
                if ct==5120: v=max(v/127.0,-1.0)
                elif ct==5121: v=v/255.0
                elif ct==5122: v=max(v/32767.0,-1.0)
                elif ct==5123: v=v/65535.0
            vals.append(v)
        out[i]=vals
    return out

def quat_mat(q):
    x,y,z,w=[float(v) for v in q]
    xx,yy,zz=x*x,y*y,z*z; xy,xz,yz=x*y,x*z,y*z; wx,wy,wz=w*x,w*y,w*z
    return np.array([
        [1-2*(yy+zz),2*(xy-wz),2*(xz+wy),0],
        [2*(xy+wz),1-2*(xx+zz),2*(yz-wx),0],
        [2*(xz-wy),2*(yz+wx),1-2*(xx+yy),0],
        [0,0,0,1]],dtype=np.float32)

def trs(t,q,s):
    m=quat_mat(q)
    m[:,0]*=s[0]; m[:,1]*=s[1]; m[:,2]*=s[2]
    m[0,3]=t[0]; m[1,3]=t[1]; m[2,3]=t[2]
    return m


def normalize(v):
    n=float(np.linalg.norm(v))
    if n<1e-8: return v.astype(np.float32)
    return (v/n).astype(np.float32)

def rot_between(a,b):
    """Minimal rotation matrix carrying world direction a to b."""
    a=normalize(np.array(a,dtype=np.float32)); b=normalize(np.array(b,dtype=np.float32))
    c=float(np.dot(a,b))
    if c>0.999999: return np.eye(3,dtype=np.float32)
    v=np.cross(a,b)
    if c<-0.999999:
        # Degenerate opposite direction: choose any perpendicular axis.
        axis=np.array([1.0,0.0,0.0],dtype=np.float32)
        if abs(float(np.dot(axis,a)))>0.9: axis=np.array([0.0,0.0,1.0],dtype=np.float32)
        v=normalize(np.cross(a,axis))
        x,y,z=[float(x) for x in v]
        K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]],dtype=np.float32)
        return (np.eye(3,dtype=np.float32)+2.0*K@K).astype(np.float32)
    x,y,z=[float(x) for x in v]
    K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]],dtype=np.float32)
    return (np.eye(3,dtype=np.float32)+K+(K@K)/(1.0+c)).astype(np.float32)

def quat_from_mat(m):
    """Row-major rotation matrix to xyzw quaternion."""
    m=np.array(m,dtype=np.float32)
    tr=float(m[0,0]+m[1,1]+m[2,2])
    if tr>0:
        s=math.sqrt(tr+1.0)*2.0
        w=0.25*s; x=(m[2,1]-m[1,2])/s; y=(m[0,2]-m[2,0])/s; z=(m[1,0]-m[0,1])/s
    elif m[0,0]>m[1,1] and m[0,0]>m[2,2]:
        s=math.sqrt(max(1e-8,1.0+m[0,0]-m[1,1]-m[2,2]))*2.0
        w=(m[2,1]-m[1,2])/s; x=0.25*s; y=(m[0,1]+m[1,0])/s; z=(m[0,2]+m[2,0])/s
    elif m[1,1]>m[2,2]:
        s=math.sqrt(max(1e-8,1.0+m[1,1]-m[0,0]-m[2,2]))*2.0
        w=(m[0,2]-m[2,0])/s; x=(m[0,1]+m[1,0])/s; y=0.25*s; z=(m[1,2]+m[2,1])/s
    else:
        s=math.sqrt(max(1e-8,1.0+m[2,2]-m[0,0]-m[1,1]))*2.0
        w=(m[1,0]-m[0,1])/s; x=(m[0,2]+m[2,0])/s; y=(m[1,2]+m[2,1])/s; z=0.25*s
    q=np.array([x,y,z,w],dtype=np.float32)
    return q/max(1e-8,float(np.linalg.norm(q)))

def fk_worlds(local,jparent):
    worlds=[]
    for ji in range(len(local)):
        m=trs(*local[ji])
        p=jparent[ji]
        if p>=0: m=worlds[p]@m
        worlds.append(m)
    return worlds

def set_world_rotation(local,jparent,worlds,ji,rot):
    p=jparent[ji]
    parent_rot=np.eye(3,dtype=np.float32) if p<0 else worlds[p][:3,:3]
    lrot=parent_rot.T@rot
    t,q,sc=local[ji]
    local[ji]=(t,quat_from_mat(lrot),sc)

def solve_two_bone(local,jparent,upper,lower,end,target,bend_preference):
    """Aim a two-bone chain at target while preserving each bone's original twist.

    Bones in this Meshy/Mixamo-style skeleton point along local +Y. Rather than
    solving raw joint angles (which depend on non-intuitive bind axes), rotate
    the existing world-space bone directions minimally into the IK triangle.
    """
    yaxis=np.array([0.0,1.0,0.0],dtype=np.float32)
    worlds=fk_worlds(local,jparent)
    h=worlds[upper][:3,3].copy()
    l1=float(np.linalg.norm(local[lower][0]))
    l2=float(np.linalg.norm(local[end][0]))
    target=np.array(target,dtype=np.float32)
    vec=target-h; dist=max(1e-5,float(np.linalg.norm(vec)))
    reach=min(l1+l2*0.995,dist)
    reach=max(reach,abs(l1-l2)*1.005)
    u=(vec/dist).astype(np.float32)
    target=h+u*reach
    dist=reach
    pref=np.array(bend_preference,dtype=np.float32)
    bend=pref-u*float(np.dot(pref,u))
    if float(np.linalg.norm(bend))<1e-5:
        bend=np.array([1.0,0.0,0.0],dtype=np.float32)-u*u[0]
    bend=normalize(bend)
    along=(dist*dist+l1*l1-l2*l2)/(2.0*dist)
    height=math.sqrt(max(0.0,l1*l1-along*along))
    knee=h+u*along+bend*height
    desired1=normalize(knee-h)
    desired2=normalize(target-knee)

    r1=worlds[upper][:3,:3]
    r2=worlds[lower][:3,:3]
    current1=normalize(r1@yaxis)
    delta1=rot_between(current1,desired1)
    r1new=delta1@r1
    r2base=delta1@r2
    current2=normalize(r2base@yaxis)
    delta2=rot_between(current2,desired2)
    r2new=delta2@r2base
    set_world_rotation(local,jparent,worlds,upper,r1new)
    # Refresh enough hierarchy state for the child conversion. Parent rotations
    # above upper did not change, so using r1new directly is exact.
    t,q,sc=local[lower]
    local[lower]=(t,quat_from_mat(r1new.T@r2new),sc)
    return target,knee

def orient_end_bone(local,jparent,parent_joint,end_joint,desired_direction):
    worlds=fk_worlds(local,jparent)
    yaxis=np.array([0.0,1.0,0.0],dtype=np.float32)
    r=worlds[end_joint][:3,:3]
    cur=normalize(r@yaxis)
    delta=rot_between(cur,np.array(desired_direction,dtype=np.float32))
    rnew=delta@r
    pr=worlds[parent_joint][:3,:3]
    t,q,sc=local[end_joint]
    local[end_joint]=(t,quat_from_mat(pr.T@rnew),sc)

def apply_cycling_fit(local,jparent,ids,phase):
    """Fit the Meshy rider to the merged bike using procedural contact constraints.

    The source clip is a loose cycling pose, not a reliable pedal stroke. This
    pass owns saddle position, pedal circles, hoods, knee/elbow bend planes and
    foot direction, while retaining the source mesh's skin weights and upper-body
    secondary motion. Units are metres-ish: bike wheel axle height is 0.42.
    """
    hips=ids['Hips']
    # Seated position: behind the bottom bracket, with only a restrained pedal-
    # frequency bob. The web SpinChain rig deliberately damps Meshy's large
    # torso rock; fixed root translation gives us the same disciplined base.
    bob=math.sin(phase*2.0)*0.008
    hip_target=np.array([0.0+math.sin(phase)*0.010,0.805+bob,-0.180],dtype=np.float32)
    t,q,sc=local[hips]
    local[hips]=(hip_target,q,sc)

    # Merged-bike measurements inferred from the normalized mesh: wheel radius
    # .42, bottom bracket around y=-.125/z=.06 in bike-local coordinates, and
    # pedal half width close to the web rig's .16m convention.
    bb=np.array([0.0,0.295,0.060],dtype=np.float32)
    crank_radius=0.19
    pedal_half_width=0.165
    errors=[]
    # The merged bike's frozen crank starts rotated about 2.498 rad from
    # vertical. Offset the rider's pedal circles so frame zero exactly agrees
    # with that geometry; bake_bike then rotates the crank vertices by phase.
    crank_mesh_offset=2.498
    for side,prefix,offset in [
        (1.0,'Left',0.0),
        (-1.0,'Right',math.pi),
    ]:
        a=phase+offset+crank_mesh_offset
        pedal=np.array([
            side*pedal_half_width,
            bb[1]+math.cos(a)*crank_radius,
            bb[2]+math.sin(a)*crank_radius,
        ],dtype=np.float32)
        # Aim the ankle slightly above/behind the spindle so the forefoot rather
        # than the ankle joint is what visually sits on the pedal cage.
        ankle_target=pedal+np.array([0.0,0.092,-0.052],dtype=np.float32)
        target,knee=solve_two_bone(
            local,jparent,
            ids[prefix+'UpLeg'],ids[prefix+'Leg'],ids[prefix+'Foot'],
            ankle_target,
            np.array([side*0.08,-0.18,1.0],dtype=np.float32),
        )
        # Feet face forward with a slight downward toe and tiny outward flare.
        orient_end_bone(
            local,jparent,
            ids[prefix+'Leg'],ids[prefix+'Foot'],
            np.array([side*0.055,-0.34,0.94],dtype=np.float32),
        )
        errors.append(float(np.linalg.norm(ankle_target-target)))

    # Lift the head out of the capture's downward tuck. The head_end bone points
    # along local +Y; making that axis more vertical reads as eyes-up/forward at
    # gameplay distance without fighting the torso lean.
    orient_end_bone(
        local,jparent,
        ids['neck'],ids['Head'],
        np.array([0.0,0.92,0.38],dtype=np.float32),
    )

    # Hands belong on the hoods/bar shoulders, not floating in the original
    # capture volume. Elbows bend down/out like a relaxed road-cycling posture.
    for side,prefix in [(1.0,'Left'),(-1.0,'Right')]:
        hand_target=np.array([side*0.145,0.755,0.405],dtype=np.float32)
        target,knee=solve_two_bone(
            local,jparent,
            ids[prefix+'Arm'],ids[prefix+'ForeArm'],ids[prefix+'Hand'],
            hand_target,
            np.array([side*0.85,-0.55,0.08],dtype=np.float32),
        )
    return errors

def slerp(a,b,t):
    a=a.copy(); b=b.copy()
    dot=float(np.dot(a,b))
    if dot<0: b=-b; dot=-dot
    if dot>0.9995:
        out=a+(b-a)*t
    else:
        th=math.acos(max(-1,min(1,dot))); st=math.sin(th)
        out=(math.sin((1-t)*th)/st)*a+(math.sin(t*th)/st)*b
    return out/max(1e-8,float(np.linalg.norm(out)))

def sample_channel(times,vals,time,components,rotation=False):
    if len(times)==1: return vals[0].copy()
    time=max(float(times[0]),min(float(times[-1]),time))
    i=np.searchsorted(times,time,side='right')-1
    i=max(0,min(len(times)-2,i))
    t0,t1=float(times[i]),float(times[i+1])
    u=0 if t1<=t0 else (time-t0)/(t1-t0)
    a,b=vals[i],vals[i+1]
    if rotation: return slerp(a,b,u).astype(np.float32)
    return (a*(1-u)+b*u).astype(np.float32)

def sample_vertex_colors(js,binchunk,mesh,image_index):
    """Sample the GLB base-color texture once per vertex using TEXCOORD_0.

    Baking vertex colors avoids a runtime texture upload/bind entirely while
    preserving the real Meshy material separation. This is deliberately not a
    substitute for final textured rendering, but it is ideal GPU-food for the
    current fixed-asset prototype.
    """
    from PIL import Image
    uv=accessor(js,binchunk,mesh['attributes']['TEXCOORD_0'])[:,:2].astype(np.float32)
    info=js['images'][image_index]
    bv=js['bufferViews'][info['bufferView']]
    data=binchunk[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']]
    im=Image.open(io.BytesIO(data)).convert('RGB')
    arr=np.array(im,dtype=np.uint8)
    h,w=arr.shape[:2]
    uu=np.mod(uv[:,0],1.0); vv=np.mod(uv[:,1],1.0)
    x=np.clip((uu*(w-1)).astype(np.int32),0,w-1)
    y=np.clip((vv*(h-1)).astype(np.int32),0,h-1)
    return (arr[y,x].astype(np.float32)/255.0)

def bake_rider(src,outpath,frames=32):
    js,binchunk=read_glb(src)
    mesh=js['meshes'][0]['primitives'][0]
    pos=accessor(js,binchunk,mesh['attributes']['POSITION'])[:,:3].astype(np.float32)
    nrm=accessor(js,binchunk,mesh['attributes']['NORMAL'])[:,:3].astype(np.float32)
    joints=accessor(js,binchunk,mesh['attributes']['JOINTS_0']).astype(np.int32)
    weights=accessor(js,binchunk,mesh['attributes']['WEIGHTS_0']).astype(np.float32)
    indices=accessor(js,binchunk,mesh['indices']).astype(np.uint32).reshape(-1)
    # EXT_texture_webp makes texture index 0 point at image 1 in this export;
    # image 1 is the amber/blue/skin base-color atlas (image 0 is the normal map).
    colors=sample_vertex_colors(js,binchunk,mesh,1)
    skin=js['skins'][0]
    joint_nodes=skin['joints']
    ibm=accessor(js,binchunk,skin['inverseBindMatrices']).astype(np.float32)
    # Convert glTF column-major matrices to row-major numpy matrices.
    ibms=[]
    scalecorr=0.01 # these Mixamo-style exports carry centimetre joints; quantized vertices are metres-ish
    for j in range(len(joint_nodes)):
        m=ibm[j].reshape(4,4).T.copy()
        # Quantized Meshy exports store the metres->centimetres basis inside
        # the inverse bind matrices (columns around 87). Rive's runtime sample
        # normalises those large columns so the already-normalized vertex
        # coordinates stay in metres-ish units; copy that exact heuristic.
        for c in range(3):
            n=float(np.linalg.norm(m[:3,c]))
            if n>10:
                m[:3,c]/=n
        m[0,3]*=scalecorr; m[1,3]*=scalecorr; m[2,3]*=scalecorr
        ibms.append(m)
    nodes=js['nodes']
    parent={}
    for pi,n in enumerate(nodes):
        for c in n.get('children',[]): parent[c]=pi
    jparent=[]
    node_to_joint={n:i for i,n in enumerate(joint_nodes)}
    for n in joint_nodes:
        p=parent.get(n,-1)
        jparent.append(node_to_joint.get(p,-1))
    # Base local TRS, scaled like the runtime sample's centimetre correction.
    base=[]
    for n in joint_nodes:
        nd=nodes[n]
        t=np.array(nd.get('translation',[0,0,0]),dtype=np.float32)*scalecorr
        q=np.array(nd.get('rotation',[0,0,0,1]),dtype=np.float32)
        s=np.array(nd.get('scale',[1,1,1]),dtype=np.float32)
        base.append((t,q,s))
    anim=js['animations'][0]
    channels=[]
    duration=0
    for ch in anim['channels']:
        target=ch['target']
        if target.get('node') not in node_to_joint: continue
        sam=anim['samplers'][ch['sampler']]
        times=accessor(js,binchunk,sam['input']).reshape(-1).astype(np.float32)
        vals=accessor(js,binchunk,sam['output']).astype(np.float32)
        duration=max(duration,float(times[-1]))
        channels.append((node_to_joint[target['node']],target['path'],times,vals))
    allframes=[]
    all_fit_errors=[]
    for fi in range(frames):
        time=duration*fi/frames
        local=[]
        for t,q,s in base: local.append((t.copy(),q.copy(),s.copy()))
        for ji,path,times,vals in channels:
            rot=path=='rotation'
            v=sample_channel(times,vals,time,4 if rot else 3,rot)
            t,q,s=local[ji]
            if path=='translation': t=v[:3]*scalecorr
            elif path=='rotation': q=v[:4]
            elif path=='scale': s=v[:3]
            local[ji]=(t,q,s)
        names=[nodes[n].get('name') for n in joint_nodes]
        ids={name:ii for ii,name in enumerate(names)}
        # Four complete crank revolutions per baked loop. Since meshes are baked
        # frame-by-frame, this cost is entirely offline; runtime only interpolates.
        fit_errors=apply_cycling_fit(local,jparent,ids,math.pi*2.0*4.0*fi/frames)
        all_fit_errors.extend(fit_errors)
        worlds=fk_worlds(local,jparent)
        frame=np.zeros_like(pos)
        weightsum=weights.sum(axis=1,keepdims=True)
        weightsum[weightsum==0]=1
        for j in range(4):
            jj=joints[:,j]
            w=weights[:,j:j+1]
            acc=np.zeros_like(pos)
            # Small joint count: loop joints and transform affected vertices vectorized.
            for joint in np.unique(jj):
                if joint<0 or joint>=len(worlds): continue
                mask=(jj==joint) & (w.reshape(-1)>0)
                if not np.any(mask): continue
                skin=worlds[joint]@ibms[joint]
                p4=np.concatenate([pos[mask],np.ones((mask.sum(),1),dtype=np.float32)],axis=1)
                out=(skin@p4.T).T[:,:3]
                acc[mask]=out
            frame += acc*w
        allframes.append(frame.astype(np.float32))
    arr=np.stack(allframes,axis=0)
    f0=arr[0]
    center=(f0.min(0)+f0.max(0))*0.5
    arr=(arr-center).astype(np.float32)
    scale=float(np.max(np.abs(arr)))
    write_pack(outpath,pos,nrm,indices,arr,frames,(frames/(duration if duration else 1)),scale,np.zeros(3,dtype=np.float32),colors)
    print('baked rider',arr.shape,'duration',duration,'scale',scale,'mean IK target error',float(np.mean(all_fit_errors)) if all_fit_errors else 0,'out',outpath)

def bake_bike(src,outpath,crankout=None,frames=32):
    js,binchunk=read_glb(src)
    mesh=js['meshes'][0]['primitives'][0]
    pos=accessor(js,binchunk,mesh['attributes']['POSITION'])[:,:3].astype(np.float32)
    nrm=accessor(js,binchunk,mesh['attributes']['NORMAL'])[:,:3].astype(np.float32)
    indices=accessor(js,binchunk,mesh['indices']).astype(np.uint32).reshape(-1)
    colors=sample_vertex_colors(js,binchunk,mesh,0)
    # The mesh node carries a -90 degree Y rotation. Apply orientation but not
    # its arbitrary uniform quantization scale; runtime art direction owns size.
    node=js['nodes'][0]
    q=np.array(node.get('rotation',[0,0,0,1]),dtype=np.float32)
    r=quat_mat(q)[:3,:3]
    pos=(r@pos.T).T
    nrm=(r@nrm.T).T
    pos=pos-np.mean(pos,axis=0,keepdims=True)
    tris=indices.reshape(-1,3)

    # Split the mechanical crank/pedal triangles out of the merged bike mesh.
    # Keeping the whole 9.5k-vertex bicycle animated cost ~3.7MB and uploaded
    # mostly unchanged frame/spoke positions. The isolated crank is only a few
    # hundred vertices, so GPU-food animation is cheap enough for production.
    bb=np.array([0.0,-0.125,0.060],dtype=np.float32)
    relzy=np.sqrt((pos[:,1]-bb[1])**2+(pos[:,2]-bb[2])**2)
    crankmask=(
        (np.abs(pos[:,0])>0.035) &
        (pos[:,1]<0.12) & (pos[:,1]>-0.38) &
        (pos[:,2]>-0.25) & (pos[:,2]<0.35) &
        (relzy<0.24) &
        ~((pos[:,2]>0.22) & (pos[:,1]>-0.20))
    )
    dynhit=crankmask[tris].sum(axis=1)
    dyntrisel=dynhit>=2
    dyntris=tris[dyntrisel]
    statictris=tris[~dyntrisel].reshape(-1)
    center=(pos.min(0)+pos.max(0))*0.5

    staticarr=(pos.reshape(1,*pos.shape)-center).astype(np.float32)
    write_pack(outpath,pos,nrm,statictris,staticarr,1,1.0,float(np.max(np.abs(staticarr))),np.zeros(3,dtype=np.float32),colors)
    print('baked static bike',staticarr.shape,'tris',len(statictris)//3,'out',outpath)

    if crankout is None:
        return
    used=np.unique(dyntris.reshape(-1))
    remap=np.full(len(pos),-1,dtype=np.int32)
    remap[used]=np.arange(len(used),dtype=np.int32)
    didx=remap[dyntris.reshape(-1)].astype(np.uint32)
    dpos=pos[used].copy()
    dnrm=nrm[used].copy()
    allframes=[]
    duration=3.9666666984558105
    for fi in range(frames):
        phase=math.pi*2.0*4.0*fi/frames
        c=math.cos(phase); sn=math.sin(phase)
        fr=dpos.copy()
        dy=fr[:,1]-bb[1]
        dz=fr[:,2]-bb[2]
        fr[:,1]=bb[1]+dy*c-dz*sn
        fr[:,2]=bb[2]+dy*sn+dz*c
        allframes.append(fr)
    arr=np.stack(allframes,axis=0)
    arr=(arr-center).astype(np.float32)
    write_pack(crankout,dpos,dnrm,didx,arr,frames,(frames/duration),float(np.max(np.abs(arr))),np.zeros(3,dtype=np.float32),colors[used])
    print('baked crank',arr.shape,'tris',len(didx)//3,'verts',len(dpos),'out',crankout)

def write_pack(outpath,pos,nrm,indices,qframes,frames,fps,scale,center,colors=None):
    vc=len(pos); ic=len(indices)
    cx,cy,cz=[float(v) for v in center]
    header=struct.pack('<4sIIIfffffIII',b'CWM2',vc,ic,frames,fps,scale,cx,cy,cz,0,0,0)
    with open(outpath,'wb') as f:
        f.write(header)
        f.write(indices.astype('<u4').tobytes())
        f.write(nrm.astype('<f4').tobytes())
        f.write(qframes.astype('<f4').tobytes())
        if colors is not None:
            f.write(colors.astype('<f4').tobytes())

if __name__=='__main__':
    bake_rider(sys.argv[1],sys.argv[2])
    bake_bike(sys.argv[3],sys.argv[4])
