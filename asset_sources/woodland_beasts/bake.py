"""Original low-poly bear and boar anatomy with geometric native raster.
Blender 5.3: blender -b --python asset_sources/woodland_beasts/bake.py
The editable model, sprite normals/finish, and shape-driven voxel poses share geometry.
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'woodland_beasts'; ART=ROOT/'abbey4'/'art'
SRC.mkdir(exist_ok=True)
V=lambda a: np.array(a,dtype=float)
def ellipsoid(center,scale,lat=7,n=12):
    center=V(center); scale=V(scale)
    verts=[center+scale*V((0,0,-1))]
    for j in range(1,lat):
        t=-pi/2+pi*j/lat
        for k in range(n):
            a=2*pi*k/n
            verts.append(center+scale*V((cos(t)*cos(a),cos(t)*sin(a),sin(t))))
    verts.append(center+scale*V((0,0,1))); faces=[]
    for k in range(n): faces.append((0,1+(k+1)%n,1+k))
    for j in range(lat-2):
        a,b=1+j*n,1+(j+1)*n
        for k in range(n): faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
    top=len(verts)-1; start=top-n
    for k in range(n): faces.append((top,start+k,start+(k+1)%n))
    return np.array(verts),faces
def tube(a,b,r1,r2,n=8):
    a,b=V(a),V(b); axis=(b-a); axis/=np.linalg.norm(axis)
    ref=V((0,0,1)) if abs(axis[2])<.9 else V((0,1,0))
    u=np.cross(ref,axis); u/=np.linalg.norm(u); v=np.cross(axis,u)
    # overlap the caps into neighboring anatomy; no floating limbs
    rings=[a,b]; verts=[]
    for p,r in zip(rings,[r1,r2]):
        for k in range(n):
            ang=2*pi*k/n
            verts.append(p+r*(cos(ang)*u+sin(ang)*v))
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for k in range(n): faces.append((k,(k+1)%n,(k+1)%n+n,k+n))
    return np.array(verts),faces


def swept_tube(points,radii,n=10):
    """Continuous curved tube: rings follow the local tangent without seams."""
    pts=np.asarray(points,dtype=float); verts=[]
    for j,(p,r) in enumerate(zip(pts,radii)):
        axis=pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]
        axis/=np.linalg.norm(axis)
        # Tusks ascend steeply, so use the fore/aft axis as reference.
        u=np.cross(V((0,1,0)),axis); u/=np.linalg.norm(u)
        v=np.cross(axis,u)
        for k in range(n):
            angle=2*pi*k/n
            verts.append(p+r*(cos(angle)*u+sin(angle)*v))
    faces=[tuple(range(n-1,-1,-1))]
    for j in range(len(pts)-1):
        a,b=j*n,(j+1)*n
        for k in range(n):faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
    faces.append(tuple(range((len(pts)-1)*n,len(pts)*n)))
    return np.array(verts),faces


# All dimensions in native texels. 1 model texel = 2 world units.
CLIPS={'Idle':8,'Walk':12,'Strike':12,'Recoil':6,'Fall':10}
S=80; AX,AY=40,55
MATS={
 'bear':(95,76,53),'ruff':(92,75,53),'bear_leg':(81,63,43),'bear_face':(103,83,56),
 'bear_muzzle':(127,105,78),'ear':(50,39,30),'nose':(40,34,32),
 'boar':(88,80,61),'boar_leg':(70,63,47),'boar_head':(90,78,59),'boar_mane':(64,58,43),
 'boar_snout':(92,75,60),'hoof':(43,38,34),'eye':(56,34,24),'tusk':(161,143,107),
 'jaw':(47,32,28),'claw':(82,72,57)}
def rig(kind,clip,i):
    bear=kind=='bear'; t=i/CLIPS[clip]; cyc=t*2*pi
    b=0.; reach=0.; lean=0.; bite=0.; fall=0.; shift=0.
    rear=0.; rear_shift=0.; lift=0.
    p=sin(cyc)
    if clip=='Idle': b=.22*p
    if clip=='Walk': b=.55*cos(2*cyc)
    if clip=='Strike':
        # Wind back, gather legs and lower head. Full forward contact frame 6;
        # recovery folds back into the exact neutral pose.
        reach=[0,-.8,-1.7,-2.4,-2.7,.1,4.2,3.8,2.1,1.1,.4,0][i]
        lean=[0,.2,.6,1.5,2.2,1.3,-1.4,-1.1,-.5,.1,.1,0][i]
        bite=[0,.1,.3,.5,.75,1,1,.6,.35,.2,.1,0][i]
        shift=reach*.35
        if bear:
            # Rear onto the planted hind paws; alternate right then left
            # descending swipes with independently flexed forelimbs.  The
            # first/second contact poses are 5 / 9, then four-foot rest.
            rear=math.radians([0,8,27,54,76,62,70,76,72,61,29,0][i])
            rear_shift=[0,-.8,0,1.3,1.8,4.4,2.7,1.8,2.4,4.5,2.0,0][i]
            lift=[0,-.4,.15,1.3,2.1,1.65,1.8,2.1,2.0,1.65,.8,0][i]
            reach=lean=shift=0.
            bite=[0,.03,.15,.45,.65,.90,.45,.35,.72,.90,.25,0][i]
    elif clip=='Recoil':
        reach=[0,-1.8,-3.3,-2.1,-.7,0][i]
        lean=[0,-1.3,-2.3,-1.3,-.4,0][i]
        shift=reach*.25
    elif clip=='Fall': fall=[0,.08,.23,.43,.65,.82,.96,1,1,1][i]
    parts={}
    def add(name,mesh,mat): parts[name]=(mesh[0],mesh[1],mat)
    def E(name,xyz,scale,mat,lat=7,n=12,ruff=0):
        v,f=ellipsoid(xyz,scale,lat,n)
        if ruff:
            # fixed vertex-local ruffle, not random frame grain.
            c=V(xyz); k=np.arange(len(v))
            v=c+(v-c)*(1+ruff*np.sin(k[:,None]*2.399963+np.array([.5,1.8,2.7])))
        add(name,(v,f),mat)
    def T(name,a,b,r1,r2,mat,n=8): add(name,tube(a,b,r1,r2,n),mat)
    def P(x,y,z): return V((x,y+shift,z+b))
    def pitch(a):
        c,s=cos(a),sin(a)
        return np.array([[1.,0.,0.],[0.,c,-s],[0.,s,c]])
    # Rear the body about its hips, not the sprite center. Retain the
    # established body width and resting silhouette at both clip ends.
    pelvis=V((0,-10,14.5)); body_pitch=pitch(rear)
    balance=V((0,rear_shift,lift))
    def rear_body(v): return (v-pelvis)@body_pitch.T+pelvis+balance
    def rear_part(name):
        v,f,m=parts[name]; parts[name]=(rear_body(v),f,m)
    if bear:
        # Long low-loaded chest and compact rump; plantigrade feet with heel.
        E('Barrel',P(0,-2,16.0),(8.5,12.4,7.6),'bear',10,20,.037)
        E('Broad rump',P(0,-10,15.2),(7.7,7.8,7.3),'bear',9,16,.036)
        E('Shoulder ridge',P(0,7,17.1-lean*.55),(9.7,8.2,9.3),'ruff',10,20,.045)
        E('Chest',P(0,8,13.8-lean*.45),(8.0,6.4,6.5),'bear',8,16,.028)
        E('Neck',P(0,13.2+reach*.46,19.4-lean),(6.5,6.0,6.2),'ruff',8,16,.040)
        head=P(0,18+reach,20.0-lean)
        E('Head',head,(6.3,5.35,5.6),'bear_face',8,16,.025)
        E('Muzzle',head+V((0,4.0,-1.4)),(4.15,3.05,2.95),'bear_muzzle')
        E('Nose',head+V((0,6.45,-.76)),(2.6,1.0,1.48),'nose')
        E('Lower jaw',head+V((0,4.15,-3.0-2.4*bite)),(3.35,3.0,1.4),'bear_muzzle')
        E('Mouth',head+V((0,4.9,-3.0-1.1*bite)),(3.15,2.15,.54+1.55*bite),'jaw')
        E('Tail',P(0,-17.5,14),(1.6,1.9,1.7),'bear')
        for s in (-1,1):
            E('Ear '+str(s),head+V((s*4.8,-.9,4.95)),(2.65,1.85,2.75),'bear_face')
            E('Ear cup '+str(s),head+V((s*4.8,.60,5.30)),(1.6,.65,1.60),'ear')
            E('Small eye '+str(s),head+V((s*4.3,3.45,.75)),(.85,.76,.72),'eye',5,9)
            # Muzzle and forehead remain broad, not a dog-like long head.
            E('Brow '+str(s),head+V((s*4.15,2.85,1.75)),(1.60,1.4,.9),'bear_face',5,10)
        if rear:
            trunk=['Barrel','Broad rump','Shoulder ridge','Chest','Neck','Tail']
            for name in trunk:rear_part(name)
            # The neck lifts, the animal still looks down toward its quarry.
            # A counter-rotation of the compact head avoids a skyward snout.
            new_head=rear_body(head)
            head_pitch=pitch(rear*.16-(.19 if i in (5,9) else 0.))
            for name in list(parts):
                if name in trunk:continue
                v,f,m=parts[name]
                parts[name]=((v-head)@head_pitch.T+new_head,f,m)
    else:
        # Boar high, bristly shoulder wedges down into narrower hindquarters.
        E('Flank',P(0,-1,10.8),(6.7,12.5,7.3),'boar',9,18,.035)
        E('Hindquarter',P(0,-10,10),(5.5,6.4,6.15),'boar',8,14,.034)
        E('Heavy shoulder',P(0,6,12.4-lean*.5),(7.5,7.4,8.1),'boar',9,18,.04)
        E('Neck',P(0,11+reach*.5,11-lean),(5.8,6.7,5.8),'boar_head',8,14,.025)
        head=P(0,15+reach,10.5-lean)
        E('Wedge head',head,(4.6,6.0,4.6),'boar_head',8,14,.025)
        E('Sloping snout',head+V((0,4.8,-1.65)),(2.95,5.0,2.40),'boar_snout',7,12)
        E('Nasal disc',head+V((0,8.9,-2.15)),(2.5,1.1,1.8),'nose')
        E('Lower jaw',head+V((0,3.7,-3.2-.65*bite)),(3.0,4.1,1.3),'boar_head')
        E('Bristled ridge',P(0,2,18.3-lean*.45),(2.3,10.5,2.8),'boar_mane',7,14,.075)
        # Discrete swept-back bristle clumps, connected to the ridge.
        for j in range(7):
            y=-6+j*2.15
            z=19.3+1.1*cos((j-3)*.40)-lean*.45
            T('Bristle '+str(j),P(0,y,z-.8),P(0,y-.95,z+1.9),.80,.05,'boar_mane',5)
        tail=P(0,-15.0,12.8)
        m=tail+V((0,-3.4,1.0)); e=m+V((0,-1.3,-2.0))
        T('Tail root',tail,m,.55,.42,'boar_head',7)
        T('Tail tip',m,e,.45,.25,'boar_mane',7)
        for s in (-1,1):
            # A triangular upright ear plate formed by tapering a short oval.
            a=head+V((s*3.2,-1.2,3.25)); e=head+V((s*5.2,-2.15,8.2))
            T('Pointed ear '+str(s),a,e,1.65,.18,'boar_head',8)
            T('Ear hollow '+str(s),a+V((0,.8,.2)),e-V((0,-.5,1.1)),.86,.10,'ear',8)
            E('Small eye '+str(s),head+V((s*3.8,2.2,.95)),(.70,.72,.61),'eye',5,9)
            # Lower canine emerges from the mandible, sweeps outward under
            # the snout and curves conspicuously back upward, not downward.
            # Entire closed tube follows the same animated jaw/head, so the
            # crook remains connected and readable in diagonal projections.
            jaw_drop=.65*bite
            tusk_points=[head+V((s*x,y,z-jaw_drop)) for x,y,z in [
                (2.65,4.8,-3.0),(3.90,6.0,-3.05),(5.0,7.15,-2.60),
                (5.60,8.0,-1.3),(5.75,8.48,.45),(5.65,8.34,2.15),
                (5.34,7.75,3.55)]]
            add('Upturned tusk '+str(s),swept_tube(tusk_points,
                [1.16,1.10,1.0,.90,.76,.58,.11]),'tusk')
    # Opposite footfalls: left hind -> left front -> right hind -> right front.
    # Feet sweep backward through a grounded stance, swing forward raised.
    for fore in (False,True):
        for s in (-1,1):
            key=('Fore' if fore else 'Hind')+str(s)
            x=(6.1 if bear else 4.3)*s
            y=(9.0 if fore else -10.) if bear else (7.2 if fore else -9.0)
            zh=(16 if fore else 14.5) if bear else (12.2 if fore else 10.1)
            phase=(t+(0 if s==1 else .5)+(.25 if fore else 0))%1.
            travel=(5.0 if bear else 4.)
            dz=0.; dy=0.
            if clip=='Walk':
                if phase<.64:dy=travel*(1-2*phase/.64)
                else:
                    w=(phase-.64)/.36
                    dy=travel*(-1+2*w)
                    dz=(2.0 if bear else 1.65)*sin(pi*w)
            if clip=='Strike':
                if fore: dy=reach*.76; dz=max(0.,-lean)*.45
                else: dy=-max(0.,lean)*.35
            if clip=='Recoil' and fore: dy=reach*.7
            hip=P(x,y,zh-(lean*.5 if fore else 0))
            foot=V((x,y+dy+shift,(1.05 if bear else .86)+dz))
            knee=(hip+foot)*.5+V((s*.25,1.8 if not fore else -1.05,1.0))
            hock=knee*.3+foot*.7+V((0,-.7 if not fore else .35,.2))
            paw_pitch=0.
            if rear:
                hip=rear_body(hip)
                if fore:
                    # Angles are articulated in the ground frame: half-
                    # retracted paws gather beneath the head, then swing
                    # forward and down across the body separately.
                    gest=[(0,0,0,0),(.1,2,-13,0),(.3,5,-11,.14),
                          (1.2,8,-8,.45),(5.5,5,3.8,.42),
                          (-2.0,15,-9,-.64),(1.6,6,-6,.12),
                          (2.6,6,-4,.66),(1.5,8,-5,.40),
                          (1.0,6,-7,.14),(0.,5,-12,-.07),(0,0,0,0)]
                    # Opposing left paw loads as the right hits, then
                    # sweeps through the opposite stroke. X is anatomical
                    # outside width relative to the owning shoulder.
                    left=[(0,0,0,0),(.1,2,-13,0),(.3,5,-11,.14),
                          (1.5,8,-8,.43),(1.0,7,-6,.26),
                          (2.9,6,-4,.72),(3.3,5,-1,.54),
                          (5.5,5,3.8,.42),(3.1,10,1.3,.23),
                          (-2.0,15,-9,-.64),(0.,5,-12,-.07),(0,0,0,0)]
                    off,yoff,zoff,paw_pitch=(gest if s==1 else left)[i]
                    foot=hip+V((s*off,yoff,zoff))
                    # Preserve the limb's native physical extent.  Two
                    # approximately equal segments and a flexed elbow;
                    # the paw retains its own pitch, not the trunk's.
                    axis=foot-hip; dist=np.linalg.norm(axis)
                    foot=hip+axis*min(1.,16.2/max(.001,dist))
                    axis=foot-hip;dist=np.linalg.norm(axis);unit=axis/dist
                    bend=V((s*.44,-1.,-.7));bend-=unit*np.dot(bend,unit)
                    bend/=np.linalg.norm(bend)
                    knee=(hip+foot)*.5+bend*math.sqrt(max(0.,8.35**2-(dist*.5)**2))
                    hock=knee*.27+foot*.73
                else:
                    # Heavy planted hind pair supports the full raised
                    # silhouette.  Slight forward weight transfer is
                    # mirrored for both feet; never raise the feet in z.
                    foot=V((x,y+min(2.,rear_shift*.45),1.05))
                    knee=(hip+foot)*.5+V((s*.4,2.5,1.0))
                    hock=knee*.3+foot*.7+V((0,-.7,.2))
            thick=(4.0 if bear else 2.45) if fore else (3.75 if bear else 2.7)
            E(key+' joint',hip,(thick,thick*1.1,thick*1.35),'bear_leg' if bear else 'boar_leg')
            mat='bear_leg' if bear else 'boar_leg'
            T(key+' upper',hip,knee,thick*.92,thick*.71,mat)
            E(key+' knee',knee,(thick*.72,thick*.78,thick*.76),mat,6,10)
            T(key+' lower',knee,hock,thick*(.80 if bear else .78),thick*(.76 if bear else .48),mat)
            T(key+' ankle',hock,foot,thick*(.76 if bear else .48),thick*(.69 if bear else .49),mat)
            if bear:
                E(key+' wide paw',foot+V((0,.65,.10)),(3.0,3.45,1.26),mat,6,12)
                for k in (-1,0,1):
                    T(key+' nail '+str(k),foot+V((k*1.2,3.25,.25)),foot+V((k*1.22,4.55,-.25)),.46,.12,'claw',6)
                if paw_pitch:
                    for part in [key+' wide paw']+[key+' nail '+str(k) for k in (-1,0,1)]:
                        v,f,m=parts[part]
                        parts[part]=((v-foot)@pitch(paw_pitch).T+foot,f,m)
            else:
                for k in (-1,1):
                    E(key+' cloven '+str(k),foot+V((k*.57,.30,0)),(.64,1.15,.88),'hoof',6,10)
    if fall:
        # Distinct weighted deaths: bear's front elbow buckles, head hangs,
        # body heaves once; boar ploughs muzzle forward then rear gives way.
        front_factor=([0,.12,.58,.87,1.,.88,1.,1.,1.,1.] if bear
                      else [0,.45,.90,1.,1.,.96,1.,1.,1.,1.])[i]
        rear_factor=([0,0,.12,.40,.77,.89,1.,1.,1.,1.] if bear
                     else [0,.04,.20,.63,.94,1.,1.,1.,1.,1.])[i]
        slump=[0,0,.11,.25,.52,.67,.86,1.,1.,1.][i]
        # Chest and abdomen meet the ground before the relaxed flank.
        fd=(13.0 if bear else 8.3)*front_factor
        hd=(10.0 if bear else 7.1)*rear_factor
        body_roll=(.62 if bear else .48)*slump
        head_pitch=(-.57 if bear else -.60)*front_factor
        head_names=('Head','Muzzle','Nose','Lower jaw','Mouth','Ear ','Small eye','Brow ','Wedge head','Sloping snout','Nasal disc','Pointed ear','Upturned tusk','Neck')
        def trunk(v):
            u=np.clip((v[:,1]+10.)/18.,0.,1.)
            q=v.copy()
            q[:,2]-=(hd+(fd-hd)*u)*np.clip(v[:,2]/(14. if bear else 10.),0.,1.)
            # A settled broad flank, with unequal weight on shoulders/hips.
            q[:,0]+=slump*(2.5 if bear else 1.8)
            q[:,0]+=(v[:,2]-(16. if bear else 11.))*body_roll
            q[:,2]-=v[:,0]*body_roll
            q[:,1]+=front_factor*(1.9 if bear else 1.0)*u - (0.0 if bear else 4.5*front_factor)
            return q
        for name,(v,f,m) in list(parts.items()):
            v=v.copy()
            if name.startswith(('Fore','Hind')):
                fore=name.startswith('Fore');sign=-1 if name.split(' ')[0].endswith('-1') else 1
                zh=16. if bear and fore else 14.5 if bear else 12.2 if fore else 10.1
                u=np.clip(v[:,2]/zh,0.,1.)
                hip=trunk(v)
                # Feet remain grounded while the joints descend around the
                # planted feet; then each limb releases in a different beat.
                rel=([0,0,.12,.58,.84,.92,1,1,1,1] if sign>0 else [0,0,.0,.20,.57,.79,.92,1,1,1])[i]
                kick=([0,0,0,.4,1.4,-.8,.65,0,0,0][i] if bear else [0,0,.7,-.9,.45,0,0,0,0,0][i])
                foot=v.copy()
                foot[:,0]+=sign*rel*((5.9 if bear else 4.0) if sign>0 else (3.2 if bear else 2.3))
                foot[:,1]+=rel*((5.0 if bear else 5.2) if fore else (-7.0 if bear else -4.4))
                foot[:,1]+=kick*(1 if fore else -1)*sign - (0.0 if bear else 4.5*front_factor)
                foot[:,2]+=rel*(1.4 if sign<0 else 0.0)+max(0,kick)*.7
                # Smooth articulated chain rather than rotating the paw
                # with the barrel; mid-leg bows away from the torso.
                v=foot*(1-u[:,None])+hip*u[:,None]
                v[:,0]+=sign*np.sin(pi*u)*rel*(2.8 if bear else 1.9)
                v[:,1]+=np.sin(pi*u)*rel*(-2.6 if fore else 3.2)
            else:
                q=trunk(v)
                if name.startswith(head_names):
                    root=V((0.,13.2,19.4)) if bear else V((0.,11.,11.))
                    bend=pitch(head_pitch)
                    h=(v-root)@bend.T+root
                    # Head slides relative to mass, keeping facial details
                    # together as chin / snout makes its own contact.
                    w=np.clip((v[:,1]-root[1]+1.)/5.,0.,1.) if name=='Neck' else np.ones(len(v))
                    q=trunk(v+(h-v)*w[:,None])
                    q[:,2]+=front_factor*(.8 if bear else 2.1)*w
                    q[:,0]+=slump*(3.7 if bear else 1.8)*w
                v=q
            if m=='eye' and i>=6:m='nose'
            parts[name]=(v,f,m)
        floor=min(v[:,2].min() for v,_,_ in parts.values())
        for v,_,_ in parts.values():v[:,2]=np.maximum(v[:,2],0.)
    return parts

def geo(parts):
    # Canonical east-facing real meshes expressed in world units.
    pts=[]
    for verts,faces,mat in parts.values():
        v=verts[:,[1,0,2]].copy()*2.;v[:,1]*=-1
        ids=[(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)]
        pts.extend(v[np.array(ids)])
    return np.asarray(pts,np.float32)
def voxel(tris):
    # Identical bit encoding and conservative surface sampling to original enemy shadows.
    edges=np.max(np.linalg.norm(tris-np.roll(tris,1,axis=1),axis=2),axis=1)
    steps=np.maximum(1,np.ceil(edges).astype(int));occupied=np.zeros((48,48,32),bool)
    for k in np.unique(steps):
        p=tris[steps==k]
        uv=np.array([(u/k,v/k) for u in range(k+1) for v in range(k+1-u)],np.float32)
        sample=p[:,0,None,:]+uv[None,:,0,None]*(p[:,1,None,:]-p[:,0,None,:])+uv[None,:,1,None]*(p[:,2,None,:]-p[:,0,None,:])
        ij=np.floor((sample+np.array([96,96,16]))/4).astype(int).reshape(-1,3)
        assert np.all(ij>=0) and np.all(ij<np.array([48,48,32]))
        occupied[ij[:,1],ij[:,0],ij[:,2]]=True
    q=np.argwhere(occupied); low=q.min(axis=0);high=q.max(axis=0)+1
    bounds=[int(low[1]*4-96),int(low[0]*4-96),int(low[2]*4-16),int(high[1]*4-96),int(high[0]*4-96),int(high[2]*4-16)]
    return np.packbits(occupied,axis=2,bitorder='little'),bounds

def png(path,im):
    h,w=im.shape[:2]; ct=6 if im.shape[2]==4 else 2
    def chunk(t,data): return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    data=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,ct,0,0,0))+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b''))
def authored_png(path):
    # The original native bake writes straight unfiltered RGBA rows.
    # Preserve the accepted rest-pose pigment exactly across platforms:
    # NumPy floating tie-breaks in face shading can differ by one pixel.
    data=pathlib.Path(path).read_bytes(); pos=8; chunks=[]
    while pos<len(data):
        n=struct.unpack_from('>I',data,pos)[0]; typ=data[pos+4:pos+8]; chunk=data[pos+8:pos+8+n];pos+=n+12
        if typ==b'IHDR':
            width,height,depth,kind,_,_,_=struct.unpack('>IIBBBBB',chunk)
            assert depth==8 and kind==6
        elif typ==b'IDAT':chunks.append(chunk)
    rows=np.frombuffer(zlib.decompress(b''.join(chunks)),np.uint8).reshape(height,width*4+1)
    assert np.all(rows[:,0]==0)
    return rows[:,1:].reshape(height,width,4)

def raster(parts,h,material_registration=None):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
    rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
    out=np.zeros((S,S,4),dtype=np.uint8); spec=out.copy(); palette=out.copy()
    Z=np.full((S,S),-1e9); light=V((-.42,-.30,.855)); light/=np.linalg.norm(light)
    for name,(verts,faces,mat) in parts.items():
        v=verts@rot.T
        # Camera elevation 30 degrees. This is the game's 2:1 floor
        # plane projection. Ground-plane origin remains the fixed anchor.
        xy=np.stack((AX+v[:,0],AY+v[:,1]-v[:,2]),axis=1)
        depth=v[:,1]+v[:,2]
        # Vectorize face rasterization over the tiny bounding rectangle
        # of each mesh part, not over the entire 48x48 cell per triangle.
        ids=np.asarray([(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)])
        p=xy[ids]; d=depth[ids]
        x0=max(0,int(np.floor(p[:,:,0].min()))); x1=min(S,int(np.ceil(p[:,:,0].max()))+1)
        y0=max(0,int(np.floor(p[:,:,1].min()))); y1=min(S,int(np.ceil(p[:,:,1].max()))+1)
        if x0>=x1 or y0>=y1: continue
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5)
        X=X[None,:,:];Y=Y[None,:,:]
        n=np.cross(v[ids[:,1]]-v[ids[:,0]],v[ids[:,2]]-v[ids[:,0]])
        n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8)
        view=V((0,.7071068,.7071068)); face_visible=n@view>0; n[n@view<0]*=-1
        # Ivory remains a warm subdued material, but the narrow shaded hook
        # must not disappear against the adjacent brown snout.
        lo, span=(.70,.70) if mat=='tusk' else (.57,.83)
        shade=lo+np.maximum(0,n@light)*span + .035*np.sin(np.arange(len(ids))*2.39996)
        pal=np.array(MATS[mat]); rgb=np.tile(pal,(len(ids),1)) if mat=='eye' else np.clip(np.round(pal[None,:]*shade[:,None]/6)*6,12,190)
        px=p[:,:,0][:,:,None,None];py=p[:,:,1][:,:,None,None]
        den=(py[:,1]-py[:,2])*(px[:,0]-px[:,2])+(px[:,2]-px[:,1])*(py[:,0]-py[:,2])
        valid=np.abs(den)>1e-8
        if mat=='eye': valid &= face_visible[:,None,None]
        den=np.where(valid,den,1.)
        a=((py[:,1]-py[:,2])*(X-px[:,2])+(px[:,2]-px[:,1])*(Y-py[:,2]))/den
        b=((py[:,2]-py[:,0])*(X-px[:,2])+(px[:,0]-px[:,2])*(Y-py[:,2]))/den
        c=1-a-b;zz=a*d[:,0,None,None]+b*d[:,1,None,None]+c*d[:,2,None,None]
        zz=np.where(valid&(a>=-1e-5)&(b>=-1e-5)&(c>=-1e-5),zz,-1e9)
        winners=np.argmax(zz,axis=0);best=np.max(zz,axis=0)
        z=Z[y0:y1,x0:x1]; keep=best>z
        z[keep]=best[keep]
        slab=out[y0:y1,x0:x1]; slab[keep,:3]=rgb[winners[keep]];slab[keep,3]=255
        default_spec=[16,78,11,255] if mat in ('nose','hoof','tusk') else [6,43,11,255]
        default_id=2 if mat=='eye' else 3 if mat in ('tusk','claw','hoof') else 1
        finish,group=(material_registration or {}).get(mat,(default_spec,default_id))
        spec[y0:y1,x0:x1][keep]=finish
        palette[y0:y1,x0:x1][keep]=[group,0,0,255]
    # Remove subtexel isolated fragments only, not the connected silhouette.
    # This makes occasional near-edge claw tips robust at a native pixel.
    occupied=out[:,:,3]>0
    yy,xx=np.where(occupied)
    if not len(xx): raise RuntimeError("empty")
    todo=[(int(yy[len(yy)//2]),int(xx[len(xx)//2]))]; seen=set()
    # Find all connected components; keep the body's largest.
    left=set(zip(yy.tolist(),xx.tolist())); components=[]
    while left:
        todo=[left.pop()]; component=set(todo)
        while todo:
            y,x=todo.pop()
            for dy in [-1,0,1]:
                for dx in [-1,0,1]:
                    p=(y+dy,x+dx)
                    if p in left: left.remove(p);component.add(p);todo.append(p)
        components.append(component)
    main=max(components,key=len)
    for component in components:
        if component is main: continue
        for y,x in component: out[y,x]=0; spec[y,x]=0;palette[y,x]=0
    return out,spec,palette


def make_blend(allposes,kind):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials): bpy.data.materials.remove(mat)
    materials={}
    for name,rgb in MATS.items():
        m=bpy.data.materials.new(name); m.diffuse_color=tuple(c/255 for c in rgb)+(1,)
        m.use_nodes=True; bs=m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=m.diffuse_color
        bs.inputs['Roughness'].default_value=.82
        if name=='eye':
            m.use_backface_culling=True
            bs.inputs['Emission Color'].default_value=m.diffuse_color
            bs.inputs['Emission Strength'].default_value=.4
        materials[name]=m
    objects={}
    for name,(verts,faces,mat) in allposes[0][2].items():
        mesh=bpy.data.meshes.new(name); mesh.from_pydata((verts*.05).tolist(),[],faces); mesh.update()
        obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
        obj.data.materials.append(materials[mat]); obj.shape_key_add(name='Basis')
        objects[name]=obj
    for index,(clip,frame,parts) in enumerate(allposes):
        if index==0: continue
        for name,(verts,faces,mat) in parts.items():
            obj=objects[name]; key=obj.shape_key_add(name=f'{clip}.{frame:02d}')
            for v,new in zip(key.data,verts*.05): v.co=new
            for time,value in [(index,0.),(index+1,1.),(index+2,0.)]:
                key.value=value;key.keyframe_insert(data_path='value',frame=time)
    scene=bpy.context.scene
    scene.frame_start=1; scene.frame_end=len(allposes); scene.render.fps=10
    offset=1
    for clip,frames in CLIPS.items():
        scene.timeline_markers.new(clip,frame=offset); offset+=frames
    scene.frame_set(1)
    # Simple studio camera and lights, not baked or scaled into native art.
    bpy.ops.object.camera_add(location=(4.8,5.4,4.5))
    camera=bpy.context.object; from mathutils import Vector
    camera.rotation_euler=(Vector((0,0,.52))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO'; camera.data.ortho_scale=3.5; scene.camera=camera
    bpy.ops.object.light_add(type='AREA',location=(-2,-1,3))
    light=bpy.context.object;light.data.energy=170;light.data.shape='DISK';light.data.size=2.2
    light.rotation_euler=(Vector((0,0,.5))-light.location).to_track_quat('-Z','Y').to_euler()
    scene.world.color=(.12,.12,.12)
    scene.render.resolution_x=512;scene.render.resolution_y=512;scene.render.resolution_percentage=100
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(kind.title()+'.blend')),compress=True)



def main():
    global S,AX,AY
    import sys
    species=('bear',) if '--bear-only' in sys.argv else ('boar',) if '--boar-only' in sys.argv else ('bear','boar')
    old_bear=None
    if '--bear-rest-pigment' in sys.argv:
        old_bear=authored_png(sys.argv[sys.argv.index('--bear-rest-pigment')+1])
        assert old_bear.shape==(1920,1280,4)
    for kind in species:
        # The reared bear needs extra transparent headroom. The integer
        # translated foot anchor keeps every previously authored pixel at
        # its identical world coordinate; one texel still covers 2 world units.
        S,AX,AY=(96,48,70) if kind=='bear' else (80,40,55)
        allposes=[(clip,i,rig(kind,clip,i)) for clip,count in CLIPS.items() for i in range(count)]
        make_blend(allposes,kind)
        count=len(allposes)*8; cols=16;rows=math.ceil(count/cols)
        atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
        cells=[]; anchors=[]; clipmeta=[]; bounds=[]; tiles=[]; voxelbounds=[]
        images=[]; idx=0;offset=0
        for clip,num in CLIPS.items(): clipmeta.append(f'"{clip}": Vector2i({offset}, {num})');offset+=num
        for clip,frame,parts in allposes:
            tri=geo(parts);tile,bb=voxel(tri);tiles.append(tile.tobytes());voxelbounds.append(bb)

            for h in range(8):
                c,m,p=raster(parts,h);x=(idx%cols)*S;y=(idx//cols)*S
                if kind=='bear' and old_bear is not None and (clip!='Strike' or frame in (0,11)):
                    old_idx=h if clip=='Strike' else idx
                    ox,oy=old_idx%16*80,old_idx//16*80
                    previous=old_bear[oy:oy+80,ox:ox+80]
                    assert np.array_equal(c[15:95,8:88,3],previous[:,:,3])
                    c[15:95,8:88]=previous
                atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
                cells.append(f'Rect2i({x}, {y}, {S}, {S})');anchors.extend([str(AX),str(AY)])
                yy,xx=np.where(c[:,:,3]>0);bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
                assert xx.min()>0 and yy.min()>0 and xx.max()<S-1 and yy.max()<S-1,(kind,clip,frame,h,xx.min(),yy.min(),xx.max(),yy.max())
                assert np.array_equal(c[:,:,3],m[:,:,3])
                images.append(c);idx+=1
        png(ART/f'{kind}_turn.png',atlas);png(ART/f'{kind}_turn_spec.png',spec);png(ART/f'{kind}_turn_palette.png',palette)
        metadata='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {\n'+',\n'.join(clipmeta)+'\n}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
        (ART/f'{kind}_turn.tres').write_text(metadata,encoding='utf-8')
        (SRC/f'{kind}-shadow.bin').write_bytes(b''.join(tiles))
        (SRC/f'{kind}-shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':voxelbounds},indent=2))
        bg=np.array([86,78,66],np.uint8)
        # Tightly cropped, same native scale for bear and boar. Heading columns.
        preview=np.zeros((len(allposes)*S,8*S,3),np.uint8);preview[:]=bg
        for j,c in enumerate(images):
            x=j%8*S;y=j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
        png(SRC/f'{kind}-all-poses.png',preview)
        preview=np.zeros((5*2*S,12*S,3),np.uint8);preview[:]=bg
        offset=0
        for j,(clip,num) in enumerate(CLIPS.items()):
            for k,h in enumerate([0,5]):
                for f in range(num):
                    c=images[(offset+f)*8+h]; x=f*S;y=(j*2+k)*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
            offset+=num
        png(SRC/f'{kind}-motion.png',preview)
        png(SRC/f'{kind}-turnaround.png',np.repeat(np.repeat(np.concatenate([np.where(c[:,:,3:]>0,c[:,:,:3],bg) for c in images[:8]],axis=1),3,axis=0),3,axis=1))
        (SRC/f'{kind}-audit.json').write_text(json.dumps({'cells':count,'pivot':[AX,AY],'clips':CLIPS,'bounds':bounds,'contact_frame':5 if kind=='bear' else 6,**({'second_contact_frame':9} if kind=='bear' else {})},indent=2))
        print(kind,'frames',count,'Idle bounds',bounds[:8],flush=True)
if __name__=="__main__":main()
