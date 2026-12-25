"""Original native quadruped meshes, 8-way 30-degree orthographic sprites.
Blender 5.3: blender -b --python asset_sources/canine/bake.py
Coordinates are native texels, front +Y, height +Z. One texel = 2 world units.
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json, sys
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'canine'; ART=ROOT/'abbey4'/'art'
BASE_CLIPS={'Idle':8,'Walk':12,'Strike':12,'Recoil':4,'Fall':8}
CLIPS={**BASE_CLIPS,'Bow':8,'Play':12,'StalkLeft':12,'StalkRight':12,'Leap':12}
BASE_COUNT=sum(BASE_CLIPS.values())
S=64; AX,AY=32,40
V=lambda a: np.array(a,dtype=float)
# Fur, cheek/underbelly, saddle, ruff, wet nose, eye, teeth, mouth.
COLORS={'wolf':[(110,109,91),(145,139,112),(75,76,67),(87,87,74),(37,35,31),(203,43,38),(185,170,134),(58,38,33)],
'wolf_brown':[(123,94,67),(156,132,94),(76,61,46),(99,74,53),(37,33,28),(203,43,38),(185,170,134),(58,38,33)],
'wolf_black':[(54,54,49),(84,80,66),(35,38,36),(47,47,41),(26,27,26),(221,48,40),(185,170,134),(47,35,30)],
'wolf_white':[(165,160,139),(192,184,158),(125,125,114),(156,151,134),(45,42,37),(198,41,37),(193,180,146),(63,41,34)],
'dog':[(118,113,96),(142,133,109),(92,91,78),(105,101,87),(43,38,32),(49,43,34),(181,168,132),(53,38,31)],
'dog_brown':[(132,87,52),(159,119,78),(99,62,40),(120,80,50),(40,34,28),(39,34,27),(181,168,132),(53,38,31)],
'dog_black':[(57,57,49),(81,77,64),(35,38,35),(53,53,46),(28,29,25),(184,151,80),(181,168,132),(43,35,30)],
'dog_white':[(172,168,144),(192,183,154),(135,132,116),(166,158,137),(42,39,34),(42,36,29),(191,179,142),(53,38,31)],
'dog_blond':[(167,132,81),(189,158,106),(127,99,62),(157,122,77),(47,39,31),(44,35,26),(189,171,134),(53,38,31)]}
MATERIALS=['fur','cheek','saddle','ruff','nose','eye','tooth','mouth']
# Registered material is matte fur, moist nose/eyes, bone tooth.
SPEC=np.asarray([[7,88,3],[6,91,3],[5,91,3],[6,87,3],[29,68,6],[24,54,7],[12,87,4],[12,91,4]],np.uint8)

def ellipsoid(center,scale,lat=7,n=12):
    center=V(center); scale=V(scale)
    verts=[center+scale*V((0,0,-1))]
    for j in range(1,lat):
        t=-pi/2+pi*j/lat
        for k in range(n):
            a=2*pi*k/n; verts.append(center+scale*V((cos(t)*cos(a),cos(t)*sin(a),sin(t))))
    verts.append(center+scale*V((0,0,1))); faces=[]
    for k in range(n): faces.append((0,1+(k+1)%n,1+k))
    for j in range(lat-2):
        a,b=1+j*n,1+(j+1)*n
        for k in range(n): faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
    top=len(verts)-1; start=top-n
    for k in range(n): faces.append((top,start+k,start+(k+1)%n))
    return np.array(verts),faces

def tube(a,b,r1,r2,n=8):
    a,b=V(a),V(b); axis=(b-a); axis/=max(1e-8,np.linalg.norm(axis))
    ref=V((0,0,1)) if abs(axis[2])<.9 else V((0,1,0)); u=np.cross(ref,axis); u/=max(1e-8,np.linalg.norm(u)); v=np.cross(axis,u)
    verts=[p+r*(cos(2*pi*k/n)*u+sin(2*pi*k/n)*v) for p,r in ((a,r1),(b,r2)) for k in range(n)]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for k in range(n): faces.append((k,(k+1)%n,(k+1)%n+n,k+n))
    return np.asarray(verts),faces

def spine(rings,n=12):
    # Each ring is (fore/aft, height, width-radius, height-radius).
    verts=[V((w*cos(2*pi*k/n),y,z+h*sin(2*pi*k/n))) for y,z,w,h in rings for k in range(n)]
    faces=[tuple(range(n-1,-1,-1)),tuple(range((len(rings)-1)*n,len(rings)*n))]
    for j in range(len(rings)-1):
        for k in range(n): faces.append((j*n+k,j*n+(k+1)%n,(j+1)*n+(k+1)%n,(j+1)*n+k))
    return np.asarray(verts),faces

def head_yaw(clip):
    # +X is anatomical left from local +Y forward: E becomes N.
    return -pi/2 if clip=='StalkLeft' else pi/2 if clip=='StalkRight' else 0.

def pose(clip,i,dog=False):
    scale=.76 if dog else 1.
    # Weight is carried over the tight, narrow forelegs: rear limbs are
    # naturally bent with an elevated hock; the paw is the ground anchor.
    parts={}; p=i/CLIPS[clip]; attack=0.; jaw=0.; recoil=0.
    if clip=='Strike':
        attack=[0,-.25,-.65,-1.,-.78,-.2,.95,1.,.72,.35,.10,0][i]
        jaw=[0,.03,.10,.27,.68,.95,1.,.22,.04,0,0,0][i]
    if clip=='Recoil':recoil=[.35,1.,.55,0][i]
    # Low forequarters, spring-loaded rear, and a raised tail communicate
    # either caution or play. Their gait is planted, not a rescaled idle.
    bow=.95+.05*cos(p*2*pi) if clip in ('Bow','Play') else 0.
    leap=clip=='Leap'
    air=[0,0,0,0,2.5,5.4,6.8,5.5,2.7,0,0,0][i] if leap else 0.
    crouch=[0,.18,.58,.82,.22,0,0,0,.05,.48,.21,0][i] if leap else 0.
    fore_raise=[0,0,0,0,.7,1.5,2.1,1.7,.8,0,0,0][i] if leap else 0.
    if leap:
        attack=[0,-.18,-.45,-.58,-.15,.42,.90,1.,.70,.25,.05,0][i]
        jaw=[0,.02,.08,.23,.55,.92,1.,.65,.10,0,0,0][i]
    if clip=='Bow':jaw=.11+.06*sin(p*2*pi)
    if clip=='Play':jaw=.17+.04*sin(p*2*pi)
    stride=clip in ('Walk','StalkLeft','StalkRight')
    bob=.28*sin(p*2*pi) if clip=='Idle' else .42*cos(p*4*pi) if stride else 0.
    lean=attack*1.6-recoil*1.6
    def torso_drop(y):
        return -bow*max(0.,min(1.,(y+7.)/13.))*8.6-crouch*3.3+fore_raise*max(0.,min(1.,(y+3.)/12.))
    def P(x,y,z):return V((x,y+lean,z+bob+torso_drop(y)+air))
    def add(n,mesh,m):parts[n]=(mesh[0],mesh[1],MATERIALS.index(m))
    def E(n,pos,s,m='fur',lat=6,seg=10):add(n,ellipsoid(pos,s,lat,seg),m)
    def T(n,a,b,r1,r2,m='fur',seg=8):add(n,tube(a,b,r1,r2,seg),m)
    def torso(n,r,m):add(n,spine([(y+lean,z+bob+torso_drop(y)+air,w,h*(1.-bow*.12*max(0.,min(1.,(y+7.)/13.)))) for y,z,w,h in r]),m)
    torso('body',[(-11,14,1.9,3.8),(-8.5,15,3.5,4.7),(-4.3,15.2,3.0,4.3),(1.2,14.8,4.2,5.4),(5.5,15.4,4.8,5.8),(9,16.3,3.2,4.6),(10.7,17,1.9,2.4)],'fur')
    torso('saddle',[(-10.5,17.0,1.5,1.45),(-7,18.3,2.3,1.75),(-3,18.1,2.3,1.35),(1,19.1,3.2,1.1),(5,20,3.05,1.1),(8.2,20.0,1.8,.90)],'saddle')
    E('belly',P(0,-.1,11.55),(3.1,6.1,2.0),'cheek')
    for side in (-1,1):
        lr='L' if side<0 else 'R'
        for front in (False,True):
            key=lr+('fore' if front else 'hind')
            cyc=(p+(0.5 if side>0 else 0.)+(0.24 if front else 0.))%1.
            # Slow lateral-sequence walk: 65% stance, 35% lifted return.
            excursion=3.9 if front else 4.5
            phase=(1.-cyc/.65) if cyc<.65 else (cyc-.65)/.35
            footlift=0. if cyc<.65 else 2.45*sin(pi*phase)
            forward=(phase*2.-1.)*excursion if stride else 0.
            lift=footlift if stride else 0.
            # During the bite the nearer paws advance, rear paws stay planted.
            push=max(0.,attack)*(3.1 if front else -.65)
            hip=P(side*(2.85 if front else 2.45),5.0 if front else -7.7,15.7 if front else 15.0)
            fore_reach=bow*7.7 if front else -bow*.65
            tuck=([0,0,0,0,1.6,3.8,4.2,2.8,1.7,0,0,0][i] if front else [0,0,0,0,1.1,2.4,3.0,2.5,1.55,0,0,0][i]) if leap else 0.
            leap_reach=([0,-.2,-.25,-.6,1.1,2.4,2.5,2.2,2.9,3.2,1.4,0][i] if front else [0,0,0,.5,-2.3,-1.8,-.4,.7,1.0,.2,0,0][i]) if leap else 0.
            foot=V((side*(2.45 if front else 2.3),(6.1 if front else -8.3)+forward+push+fore_reach+leap_reach,1.1+lift+air+tuck))
            if front:
                elbow=V((side*2.7,hip[1]-1.5+forward*.42,9.3+bob*.4))
                wrist=V((side*2.45,foot[1]-.65,3.05+lift*.75))
                if bow or leap:
                    # At a bow the humerus slopes down and forward; the
                    # lower limb and paw stay anchored in advance of it.
                    elbow=V((side*2.7,hip[1]-1.5+forward*.42+bow*4.4,9.3+bob*.4-bow*5.2-crouch*2.1+air+tuck*.42))
                    wrist[2]+=air+tuck*.8-bow*.85
                T(key+' upper',hip,elbow,2.2,1.28,'ruff' if not dog else 'fur')
                T(key+' lower',elbow,wrist,1.2,.78,'fur')
                T(key+' pastern',wrist,foot,.75,.73,'fur')
            else:
                knee=V((side*2.6,hip[1]+3.0+forward*.22,10.15+bob*.45))
                hock=V((side*2.45,foot[1]-2.9,5.7+lift*.55))
                if bow or leap:
                    knee[2]+=air+tuck*.60-crouch*2.1
                    hock[2]+=air+tuck*.75-crouch*.85
                T(key+' thigh',hip,knee,2.7,1.6,'fur')
                T(key+' shin',knee,hock,1.42,.84,'fur')
                T(key+' metatarsal',hock,foot,.78,.70,'fur')
            E(key+' paw',foot+V((0,.55,-.15)),(1.16,1.87,.95),'cheek' if not dog else 'fur',5,8)
    # Cervical mass contracts and pitches into the bite without dislocating.
    head=P(0,11.9+attack*2.1-recoil*.9,21.0-abs(attack)*1.1+recoil*.6)
    neck=P(0,7.3,17.8)
    if bow:
        head+=V((0,2.3*bow,-3.3*bow))
    yaw=head_yaw(clip)
    turn=np.asarray([[cos(yaw),-sin(yaw),0],[sin(yaw),cos(yaw),0],[0,0,1.]])
    if yaw:
        # The cervical chain bends toward a skull rotated about its own
        # joint, rather than revolving the whole torso or stretching muzzle.
        head+=V((2.3 if yaw<0 else -2.3,-1.7,-.7))
    T('neck',neck,head+turn@V((0,-1.2,-1.5)),4.25 if not dog else 3.4,3.1,'ruff' if not dog else 'fur',12)
    head_parts=set(parts)
    E('throat',head+V((0,-2.0,-2.8)),(3.1,4.0,3.6),'cheek')
    if not dog:
        for side in (-1,1):
            for i2 in range(3):
                a=neck+V((side*(2.2+.4*i2),-.4+i2*1.5,.9-i2*.55))
                b=a+V((side*(2.4-.25*i2),-2.9,-2.6-i2*.4))
                T('ruff tuft'+str(side)+str(i2),a,b,1.6,.15,'ruff',5)
    # Skull cheekbone planes, narrow tapering bridge and blunt nose.
    E('skull',head+V((0,.4,.15)),(3.1,3.30,2.9),'fur')
    E('occiput',head+V((0,-1.5,.35)),(3.1,2.35,2.5),'ruff' if not dog else 'fur')
    muzzle=head+V((0,4.25,-.85))
    T('muzzle bridge',head+V((0,1.7,-.35)),muzzle+V((0,1.55,-.45)),2.35,1.3,'fur',10)
    E('nose',muzzle+V((0,2.0,-.25)),(1.4,.75,.81),'nose',5,10)
    # Rotate lower jaw about its anatomical hinge rather than growing snout.
    hinge=head+V((0,.75,-1.55)); tip=hinge+V((0,5.45*cos(jaw*.67),-1.10-5.45*sin(jaw*.67)))
    T('lower jaw',hinge,tip,1.65,.85,'cheek',8)
    T('mouth line',hinge+V((0,.2,.05)),tip+V((0,.12,.67)),1.30,.65,'mouth',8)
    for side in (-1,1):
        a=head+V((side*(2.72 if dog else 2.65),2.25 if dog else 1.78,1.38 if dog else .65)); b=head+V((side*2.12,1.12,1.28))
        E('brow'+str(side),b,(.98,1.27,.64),'saddle' if not dog else 'fur',5,8)
        E('eye'+str(side),a,(.95,1.22,.93) if dog else (.76,1.05,.72),'eye',5,8)
        # Russet cheek patch follows the muzzle, not a flat floating decal.
        E('cheek'+str(side),head+V((side*2.05,.55,-1.1)),(1.1,2.15,1.12),'cheek',5,10)
        # Jagged ivory canines become apparent during the open-mouth contact.
        fang=head+V((side*.96,4.5,-1.9))
        T('fang'+str(side),fang,fang+V((0,.13,-.30-jaw*.95)),.36,.08,'tooth',5)
        root=head+V((side*1.87,-1.15,1.68))
        if dog:
            ear=root+V((side*1.2,-.8,-1.8)); T('ear'+str(side),root,ear,1.02,.58,'saddle',8)
        else:
            ear=root+V((side*.6,-.75,3.65)); T('ear'+str(side),root,ear,1.23,.12,'fur',6)
            T('ear dark'+str(side),root+V((side*.12,.34,.30)),ear+V((0,.07,-.70)),.72,.10,'saddle',5)
    if yaw:
        for name,(vv,f,m) in list(parts.items()):
            if name not in head_parts and not name.startswith('ruff tuft'):
                parts[name]=((vv-head)@turn.T+head,f,m)
    # Tail carries its weight along a tapered multi-segment curve; a dog
    # has a finer, slightly raised tail, the wolf a hanging bushy one.
    wag=(.9 if not dog else 2.6)*sin(2*pi*p)
    if leap and i in (0,11):wag=0.
    tail=[P(0,-10.0,17.1),P(wag*.32,-13.6,15.4 if not dog else 17.1),P(wag*.72,-17.5,12.2 if not dog else 18.),P(wag,-20.3,9.25 if not dog else 19.5)]
    if bow:
        # A truly elevated tail with a supple distal sweep. The warning
        # is still and upright; play repeatedly wags at the root and tip.
        wag=(5.4 if dog else 4.7)*sin(2*pi*p) if clip=='Play' else .5*sin(2*pi*p)
        tail=[P(0,-10.,17.1),P(wag*.20,-11.2,20.7),P(wag*.62,-12.1,24.5),P(wag,-12.6,28.0)]
    elif leap:
        # Keep the first and final frames grounded and exactly idle at
        # the same pivot; spring motion progressively lifts the tail.
        bend=min(1.,air/5.4+crouch*.4)
        sprung=[P(0,-10.,17.1),P(wag*.32,-13.6,16.3),P(wag*.72,-17.5,15.+fore_raise*.38),P(wag,-20.3,12.8+fore_raise*.55)]
        tail=[a+(b-a)*bend for a,b in zip(tail,sprung)]
    for j in range(3):
        widths=[1.55,1.7,1.18,.15] if not dog else [.95,.88,.78,.28]
        T('tail'+str(j),tail[j],tail[j+1],widths[j],widths[j+1],'saddle' if j==2 else 'fur',8)
    # Scale the short-haired dog geometry from the same joint solutions;
    # dog ears/ruff/tail and muzzle proportions differ structurally.
    if dog:
        for n,(vv,f,m) in list(parts.items()):parts[n]=(vv*scale,f,m)
    else:
        # Slightly broader chest, cheeks and stance for the mature wolf.
        for n,(vv,f,m) in list(parts.items()):parts[n]=(vv*V((1.13,1.,1.)),f,m)
    if clip=='Fall':
        t=i/(CLIPS[clip]-1); t=t*t*(3-2*t)
        R=np.array([[cos(t*pi*.49),0,sin(t*pi*.49)],[0,1,0],[-sin(t*pi*.49),0,cos(t*pi*.49)]])
        allv=np.concatenate([vv@R.T for vv,f,m in parts.values()]); lowest=allv[:,2].min()
        for n,(vv,f,m) in list(parts.items()):
            vv=vv@R.T;vv[:,2]-=lowest;parts[n]=(vv,f,m)
    return parts

def png(path,im):
    h,w=im.shape[:2]; ct=6 if im.shape[2]==4 else 2
    def chunk(t,data):return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    raw=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,ct,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))

def raster(parts,h,yaw=0.):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
    rot=np.asarray([[ct,-st,0],[st,ct,0],[0,0,1]])
    ids_out=np.full((S,S),-1,np.int16); shade_out=np.zeros((S,S),np.float32); Z=np.full((S,S),-1e9)
    light=V((-.43,-.26,.865)); light/=np.linalg.norm(light); view=V((0,.8660254,.5))
    for name,(verts,faces,mat) in parts.items():
        if mat==5:
            # Eyes are recessed on the anterolateral skull, not luminous
            # spheres visible through the back of the head.
            side=-1. if name.endswith("-1") else 1.
            eye_normal=V((side*.84,.55,.09))
            if yaw:eye_normal=V((cos(yaw)*eye_normal[0]-sin(yaw)*eye_normal[1],sin(yaw)*eye_normal[0]+cos(yaw)*eye_normal[1],eye_normal[2]))
            if (rot@eye_normal)@view<.18:continue
        v=verts@rot.T; xy=np.stack((AX+v[:,0],AY+.5*v[:,1]-.8660254*v[:,2]),axis=1); depth=.8660254*v[:,1]+.5*v[:,2]
        ids=np.asarray([(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)])
        p=xy[ids]; d=depth[ids]
        x0=max(0,int(np.floor(p[:,:,0].min())));x1=min(S,int(np.ceil(p[:,:,0].max()))+1);y0=max(0,int(np.floor(p[:,:,1].min())));y1=min(S,int(np.ceil(p[:,:,1].max()))+1)
        if x0>=x1 or y0>=y1:continue
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5);X=X[None,:,:];Y=Y[None,:,:]
        n=np.cross(v[ids[:,1]]-v[ids[:,0]],v[ids[:,2]]-v[ids[:,0]])
        n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8); n[n@view<0]*=-1
        shade=.48+np.maximum(0,n@light)*.75
        if mat==5:shade=np.maximum(.82,shade)
        px=p[:,:,0][:,:,None,None];py=p[:,:,1][:,:,None,None]
        den=(py[:,1]-py[:,2])*(px[:,0]-px[:,2])+(px[:,2]-px[:,1])*(py[:,0]-py[:,2]);valid=np.abs(den)>1e-8;den=np.where(valid,den,1.)
        a=((py[:,1]-py[:,2])*(X-px[:,2])+(px[:,2]-px[:,1])*(Y-py[:,2]))/den
        b=((py[:,2]-py[:,0])*(X-px[:,2])+(px[:,0]-px[:,2])*(Y-py[:,2]))/den;c=1-a-b
        zz=np.where(valid&(a>=-1e-5)&(b>=-1e-5)&(c>=-1e-5),a*d[:,0,None,None]+b*d[:,1,None,None]+c*d[:,2,None,None],-1e9)
        winner=np.argmax(zz,axis=0);best=np.max(zz,axis=0);z=Z[y0:y1,x0:x1]; keep=best>z;z[keep]=best[keep]
        ids_out[y0:y1,x0:x1][keep]=mat;shade_out[y0:y1,x0:x1][keep]=shade[winner[keep]]
    # Remove detached one- or two-texel raster slivers, preserving diagonal joins.
    opaque=ids_out>=0
    points=set(zip(*np.where(opaque))); comps=[]
    while points:
        q=[points.pop()]; comp=q[:]
        for y,x in q:
            for dy in (-1,0,1):
                for dx in (-1,0,1):
                    p=(y+dy,x+dx)
                    if p in points:points.remove(p);q.append(p);comp.append(p)
        comps.append(comp)
    for comp in comps:
        if len(comp)<3:
            for y,x in comp:ids_out[y,x]=-1
    return ids_out,shade_out

def material(mask):
    out=np.zeros((S,S,4),np.uint8); keep=mask>=0;out[keep,:3]=SPEC[mask[keep]];out[keep,3]=255
    return out

def color(mask,shade,pal):
    out=np.zeros((S,S,4),np.uint8);keep=mask>=0; y,x=np.where(keep)
    # Granular ordered reduction stays within coherent geometric planes.
    dither=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.-.5
    q=np.floor((shade[keep]+dither[y%4,x%4]*.10)*8.)/8.+.0625
    rgb=np.asarray(pal)[mask[keep]]*q[:,None];out[keep,:3]=np.clip(np.round(rgb/4.)*4.,8.,228.).astype(np.uint8);out[keep,3]=255
    return out

def voxel(parts):
    # Model +Y maps to facing east +X. The physical caster uses actual
    # orthographic camera units, with vertical elevation represented in Z.
    tris=[]
    for v,f,m in parts.values():
        a=np.asarray([(poly[0],poly[j],poly[j+1]) for poly in f for j in range(1,len(poly)-1)])
        v=np.stack((v[:,1]*2.,-v[:,0]*2.,v[:,2]*2.),axis=1)
        tris.append(v[a])
    points=np.concatenate(tris);steps=np.maximum(1,np.ceil(np.max(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2),axis=1)).astype(int))
    occupied=np.zeros((48,48,32),bool)
    for k in np.unique(steps):
        t=points[steps==k]; uv=np.asarray([(u/k,v/k) for u in range(k+1) for v in range(k+1-u)],np.float32)
        sample=t[:,0,None,:]+uv[None,:,0,None]*(t[:,1,None,:]-t[:,0,None,:])+uv[None,:,1,None]*(t[:,2,None,:]-t[:,0,None,:])
        ij=np.floor((sample+V((96,96,16)))/4).astype(int).reshape(-1,3); assert (ij>=0).all() and (ij[:,0:2]<48).all() and (ij[:,2]<32).all()
        occupied[ij[:,1],ij[:,0],ij[:,2]]=True
    q=np.argwhere(occupied); low=q.min(axis=0); high=q.max(axis=0)+1
    bounds=[int(low[1]*4-96),int(low[0]*4-96),int(low[2]*4-16),int(high[1]*4-96),int(high[0]*4-96),int(high[2]*4-16)]
    return np.packbits(occupied,axis=2,bitorder='little'),bounds

def make_blend(allposes,family):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for m in list(bpy.data.materials):bpy.data.materials.remove(m)
    mats=[]
    for name,rgb in zip(MATERIALS,COLORS[family]):
        m=bpy.data.materials.new(name);m.diffuse_color=tuple(c/255 for c in rgb)+(1,);m.use_nodes=True
        bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=m.diffuse_color;bs.inputs['Roughness'].default_value=.84 if name!='nose' else .58
        mats.append(m)
    objects={}
    for name,(v,f,m) in allposes[0][2].items():
        mesh=bpy.data.meshes.new(name);mesh.from_pydata((v*.04).tolist(),[],f);mesh.update()
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);obj.data.materials.append(mats[m]);obj.shape_key_add(name='Basis');objects[name]=obj
    for index,(clip,i,parts) in enumerate(allposes):
        if index==0:continue
        for name,(v,f,m) in parts.items():
            key=objects[name].shape_key_add(name=f'{clip}.{i:02d}')
            for vert,new in zip(key.data,v*.04):vert.co=new
            for time,value in ((index,0.),(index+1,1.),(index+2,0.)):
                key.value=value;key.keyframe_insert(data_path='value',frame=time)
    scene=bpy.context.scene;scene.frame_start=1;scene.frame_end=len(allposes);scene.render.fps=12
    offset=1
    for clip,count in CLIPS.items():scene.timeline_markers.new(clip,frame=offset);offset+=count
    scene.frame_set(1)
    from mathutils import Vector
    bpy.ops.object.camera_add(location=(2.7,3.1,2.25)); cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.5))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=2.8;scene.camera=cam
    bpy.ops.object.light_add(type='AREA',location=(-2,-1,3));light=bpy.context.object;light.data.energy=170;light.data.size=2.;light.rotation_euler=(Vector((0,0,.4))-light.location).to_track_quat('-Z','Y').to_euler();scene.world.color=(.12,.12,.12)
    bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(family.title()+'.blend')),compress=True)

def main():
    audit={};total=sum(CLIPS.values());cols=16;rows=math.ceil(total*8/cols)
    cells=[];anchors=[];clipmeta=[];offset=0
    for c,count in CLIPS.items():clipmeta.append(f'"{c}": Vector2i({offset}, {count})');offset+=count
    for i in range(total*8):
        y,x=divmod(i,cols);cells.append(f'Rect2i({x*S}, {y*S}, {S}, {S})');anchors.extend((str(AX),str(AY)))
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(clipmeta)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    families=('wolf','dog') if '--family' not in sys.argv else (sys.argv[sys.argv.index('--family')+1],)
    if len(families)==1 and (SRC/'audit.json').exists():audit=json.loads((SRC/'audit.json').read_text())
    for family in families:
        variants=[name for name in COLORS if name.startswith(family)]
        poses=[(clip,i,pose(clip,i,family=='dog')) for clip,count in CLIPS.items() for i in range(count)]
        atlases={n:np.zeros((rows*S,cols*S,4),np.uint8) for n in variants}; spec=np.zeros_like(atlases[family]); tags=np.zeros_like(spec); tiles=[];bounds=[]; headspan=[]
        for j,(clip,i,parts) in enumerate(poses):
            tile,bb=voxel(parts);tiles.append(tile.tobytes());bounds.append(bb)
            for h in range(8):
                mask,shade=raster(parts,h,head_yaw(clip)); occupied=mask>=0; yy,xx=np.where(occupied)
                assert len(xx)>0 and min(xx.min(),yy.min(),S-1-xx.max(),S-1-yy.max())>=1,(family,clip,i,h)
                y,x=divmod(j*8+h,cols);y*=S;x*=S;spec[y:y+S,x:x+S]=material(mask)
                block=tags[y:y+S,x:x+S]; keep=mask>=0;block[keep,0]=1;block[mask==5,0]=2;block[mask==6,0]=3;block[keep,3]=255
                for name in variants:atlases[name][y:y+S,x:x+S]=color(mask,shade,COLORS[name])
                if clip=='Idle' and i==0:headspan.append([int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            if j%8==0:print(family,clip,i,flush=True)
        for name in variants:
            assert np.array_equal(atlases[name][:,:,3],spec[:,:,3]);png(ART/(name+'_turn.png'),atlases[name]);png(ART/(name+'_turn_spec.png'),spec);png(ART/(name+'_turn_palette.png'),tags);(ART/(name+'_turn.tres')).write_text(meta)
        # Final native contact and palette sheets. No resampling in assets.
        picks=[0,8,11,14,17,21,24,26,29,36,43,44,48,52,55,58,61,64,70,76,82,88,91,94,97,99]
        sheet=np.zeros((len(picks)*S,8*S,4),np.uint8)
        for r,j in enumerate(picks):
            for h in range(8):
                y,x=divmod(j*8+h,cols);sheet[r*S:(r+1)*S,h*S:(h+1)*S]=atlases[family][y*S:(y+1)*S,x*S:(x+1)*S]
        png(SRC/(family+'-turnaround.png'),np.repeat(np.repeat(sheet,2,axis=0),2,axis=1))
        swatch=np.zeros((len(variants)*S,4*S,4),np.uint8)
        for r,name in enumerate(variants):
            for k,h in enumerate([0,1,2,7]):swatch[r*S:(r+1)*S,k*S:(k+1)*S]=atlases[name][:S,h*S:(h+1)*S]
        png(SRC/(family+'-palette.png'),np.repeat(np.repeat(swatch,3,axis=0),3,axis=1))
        for suffix, start,end in [('shadow',0,BASE_COUNT),('actions-shadow',BASE_COUNT,total)]:
            (SRC/(family+'-'+suffix+'.bin')).write_bytes(b''.join(tiles[start:end]))
            (SRC/(family+'-'+suffix+'.json')).write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bounds[start:end]},separators=(',',':'))+'\n')
        audit[family]={'variants':variants,'clips':CLIPS,'poses':total,'cells':total*8,'cell':[S,S],'anchor':[AX,AY],'idle_bounds':headspan,'alpha_match':True,'padding':'>=1 pixel','shadow_tiles':len(tiles)}
        if '--preview-only' not in sys.argv:make_blend(poses,family)
    (SRC/'audit.json').write_text(json.dumps(audit,indent=2)+'\n')
if __name__=="__main__":main()
