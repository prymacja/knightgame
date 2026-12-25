"""Original, editable late-medieval riding horse, native Abbey4 art.
Rebuild using Blender 5.3: blender -b --python asset_sources/horse/bake.py
Forward +Y; model unit = native texel. Art: 8 headings, 4 idle and 12 gallop
frames. 30 degree orthographic projection and identical pigment/finish maps.
Used for visual study: Royal Armouries saddle object 524 and UMN Veterinary
Anatomy transverse gallop. No reference pixels are included.
"""
import math, pathlib, struct, zlib, json
import bpy
import numpy as np
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'horse'; ART=ROOT/'abbey4'/'art'
W,H=88,76; AX,AY=44,54
CLIPS={'Idle':4,'Run':12}
# Subdued weathered bay, near-black mane and restrained iron/leather contrast.
MATS={
 'coat':((125,89,61),(9,69,11)), 'flank':((113,79,51),(8,64,11)),
 'leg':((87,62,43),(8,61,11)), 'darkleg':((54,43,35),(6,58,8)),
 'muzzle':((75,62,51),(7,68,10)), 'hoof':((47,42,38),(11,83,10)),
 'mane':((43,36,29),(6,57,6)), 'mane_lit':((57,44,31),(6,65,6)),
 'ear':((85,53,40),(6,58,9)), 'eye':((28,24,20),(11,65,12)),
 'eye_glint':((133,112,81),(12,115,15)),
 'strap':((48,35,27),(10,93,13)), 'saddle':((84,54,35),(14,100,14)),
 'seat':((64,45,32),(11,92,12)), 'pad':((102,58,47),(4,53,8)),
 'hem':((120,89,57),(5,63,12)), 'iron':((119,118,101),(65,180,25)),
 'iron_dark':((76,76,65),(56,163,23)), 'brass':((148,117,64),(51,153,95)),
}
V=lambda a: np.array(a,dtype=float)

def ellipsoid(center,scale,lat=7,n=12):
 c=V(center); s=V(scale); verts=[c+s*V((0,0,-1))]
 for j in range(1,lat):
  t=-pi/2+pi*j/lat
  for k in range(n):
   a=2*pi*k/n; verts.append(c+s*V((cos(t)*cos(a),cos(t)*sin(a),sin(t))))
 verts.append(c+s*V((0,0,1))); faces=[]
 for k in range(n): faces.append((0,1+(k+1)%n,1+k))
 for j in range(lat-2):
  a,b=1+j*n,1+(j+1)*n
  for k in range(n): faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
 top=len(verts)-1; start=top-n
 for k in range(n): faces.append((top,start+k,start+(k+1)%n))
 return np.array(verts),faces

def tube(a,b,r1,r2,n=8,oval=1.):
 a,b=V(a),V(b); axis=b-a; axis/=max(np.linalg.norm(axis),1e-8)
 ref=V((0,0,1)) if abs(axis[2])<.9 else V((0,1,0))
 u=np.cross(ref,axis); u/=max(np.linalg.norm(u),1e-8); v=np.cross(axis,u)
 verts=[p+r*(cos(k*2*pi/n)*u+sin(k*2*pi/n)*v*oval) for p,r in [(a,r1),(b,r2)] for k in range(n)]
 faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
 faces += [(k,(k+1)%n,(k+1)%n+n,k+n) for k in range(n)]
 return np.array(verts),faces

def y_loft(rings,n=12):
 # Rings running along the horse's length, with exact transverse/vertical radii.
 verts=[]
 for x,y,z,rx,rz in rings:
  for k in range(n):
   a=2*pi*k/n; verts.append((x+rx*cos(a),y,z+rz*sin(a)))
 faces=[tuple(range(n-1,-1,-1))]
 for j in range(len(rings)-1):
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;faces.append((a,b,b+n,a+n))
 faces.append(tuple(range(len(verts)-n,len(verts))))
 return np.asarray(verts),faces

def oriented_loft(rings,n=10):
 # Elliptical sections perpendicular to a curved axis in the YZ plane.
 verts=[]
 for i,(p,rx,rz) in enumerate(rings):
  p=V(p); prev=V(rings[max(0,i-1)][0]); nxt=V(rings[min(len(rings)-1,i+1)][0]); a=nxt-prev
  a/=max(np.linalg.norm(a),1e-8); u=V((1,0,0)); v=np.cross(a,u);v/=max(np.linalg.norm(v),1e-8)
  for j in range(n):
   t=2*pi*j/n;verts.append(p+rx*cos(t)*u+rz*sin(t)*v)
 faces=[tuple(range(n-1,-1,-1))]
 for k in range(len(rings)-1):
  for i in range(n):
   a=k*n+i;b=k*n+(i+1)%n;faces.append((a,b,b+n,a+n))
 faces.append(tuple(range(len(verts)-n,len(verts))))
 return np.asarray(verts),faces

def loop_ring(center,r1,r2,normal=(1,0,0),tube_radius=.35,n=12):
 c=V(center); nrm=V(normal); nrm/=np.linalg.norm(nrm)
 u=np.cross(V((0,0,1)),nrm);u/=np.linalg.norm(u); v=np.cross(nrm,u)
 vs=[]; fs=[]
 for i in range(n):
  a=2*pi*i/n; p=c+r1*cos(a)*u+r2*sin(a)*v
  tangent=-r1*sin(a)*u+r2*cos(a)*v; tangent/=np.linalg.norm(tangent)
  radial=np.cross(tangent,nrm)
  for j in range(6):
   t=2*pi*j/6;vs.append(p+tube_radius*(cos(t)*nrm+sin(t)*radial))
  for j in range(6):fs.append((i*6+j,i*6+(j+1)%6,((i+1)%n)*6+(j+1)%6,((i+1)%n)*6+j))
 return np.array(vs),fs

def ik(root,foot,l1,l2,bend):
 # True planar joint lengths, constrained reachable hoof target.
 root,foot=V(root),V(foot); v=foot-root; v[0]=0
 length=max(np.linalg.norm(v),1e-7); axis=v/length
 dist=np.clip(length,abs(l1-l2)+.04,l1+l2-.03)
 a=(l1*l1-l2*l2+dist*dist)/(2*dist); h=math.sqrt(max(0,l1*l1-a*a))
 perp=V((0,-axis[2],axis[1])); knee=root+axis*a+perp*h*bend
 tip=root+axis*dist; tip[0]=foot[0]
 return knee,tip

def stride(t,delay,run,fore):
 if not run:return (0.,0.,0.)
 phase=(t-delay)%1.
 # Non-lead hind, lead hind, non-lead fore, lead fore, suspension.
 stance=.33 if fore else .35
 reach=6.9 if fore else 7.6
 if phase<stance:
  frac=phase/stance
  return (reach*(1-2*frac),0.,frac)
 frac=(phase-stance)/(1-stance)
 # Recovery progresses backwards-to-forwards with the fetlock folding up.
 step=reach*(-cos(pi*frac))
 lift=7.1*sin(pi*frac)**1.45 if fore else 5.8*sin(pi*frac)**1.45
 return (step,lift,frac)

def pose(clip,frame):
 run=clip=='Run'; t=frame/CLIPS[clip]; p=t*2*pi
 # Small suspension and beat-specific body pitch. The feet still plant
 # against the same ground anchor; no wholesale sprite translation.
 bob=(.35+.55*sin(p+1.1)+1.2*max(0.,cos(p+.52))**8) if run else .20*cos(p)
 pitch=.08*sin(p+1.) if run else 0.
 lift=lambda y,z: z+bob+pitch*y
 moves={}; foreground=set()
 def add(name,mesh,mat,front=False):
  moves[name]=(mesh[0],mesh[1],mat)
  if front:foreground.add(name)
 def ell(name,c,s,mat='coat',lat=7,n=12,front=False):add(name,ellipsoid(c,s,lat,n),mat,front)
 def limb(name,a,b,r1,r2,mat='coat',n=8,oval=1.,front=False):add(name,tube(a,b,r1,r2,n,oval),mat,front)
 def chain(name,points,widths,mat,front=False):
  for i in range(len(points)-1): limb(name+str(i),points[i],points[i+1],widths[i],widths[i+1],mat,6,1.,front)
 # Barrel is one continuous changing section, not intersecting stacked balls.
 # Chest at y+10, barrel at y-1, haunch at y-13, withers z~27.
 rings=[(0,-16,lift(-16,21),2.1,3.8),(0,-13,lift(-13,20.5),4.8,6.1),
 (0,-8,lift(-8,20.1),5.6,6.7),(0,-1,lift(-1,20.1),6.1,6.8),
 (0,5,lift(5,20.6),5.5,6.8),(0,10,lift(10,21),4.6,6.6),
 (0,13,lift(13,21.5),2.65,4.7)]
 add('Barrel',y_loft(rings,14),'coat')
 # Broader chest and sculpted shoulder/haunch joins. Compact working horse.
 for s in [-1,1]:
  ell(f'Shoulder{s}',(s*2.9,9.2,lift(9.2,19.7)),(2.7,4.9,6.25),'coat')
  ell(f'Haunch{s}',(s*3,-11,lift(-11,20.3)),(2.65,5.1,6.1),'flank')
 # Neck curves up and forward; during gallop the poll drops and extends.
 head_sway=(-.85*sin(p+.7) if run else .22*sin(p))
 extension=1.6 if run else 0.
 crest=V((0,15.2+extension*.5,lift(15.2,31.0)+head_sway))
 poll=V((0,20.5+extension,lift(20.5,34.0)+head_sway-.9*run))
 # Curved neck and throat; thin crest above bulky lower attachment.
 neck_sections=[(V((0,9.3,lift(9.3,23.5))),3.7,5.2),(V((0,12.9,lift(12.9,27))),3.2,4.7),
 (crest,2.4,3.6),(poll+V((0,-1.7,-1.2)),1.85,2.2)]
 add('Neck',oriented_loft(neck_sections,12),'coat',True)
 # Long equine head: rounded poll, cheek/jaw, long tapered nasal bridge,
 # flat blunt muzzle with marked bit. Eye is on each SIDE of the skull.
 skull=poll+V((0,1.0,-.8)); jaw=poll+V((0,2.1,-3.3)); muzzle=poll+V((0,8.4,-7.0))
 add('Head',oriented_loft([(poll+V((0,-1.25,.25)),1.65,1.95),(skull,2.65,3.08),
 (jaw,2.35,2.65),(poll+V((0,5.65,-5.45)),1.55,1.76),(muzzle,1.62,1.28)],12),'coat',True)
 ell('Soft muzzle',muzzle+V((0,.3,-.25)),(1.72,1.52,1.14),'muzzle',6,10,True)
 for s in [-1,1]:
  eye=poll+V((s*2.25,1.9,-1.1)); ell(f'Eye{s}',eye,(.55,.65,.42),'eye',5,9,True)
  ell(f'Eye light{s}',eye+V((s*.34,-.08,.14)),(.13,.21,.17),'eye_glint',4,7,True)
  ell(f'Nostril{s}',muzzle+V((s*1.28,.8,-.19)),(.35,.47,.29),'eye',5,8,True)
  # Upright tapered ears, gentle tuft at poll (not horns).
  base=poll+V((s*1.23,-.5,1.4)); tip=base+V((s*.8,-.2,3.6+.2*sin(p+s)))
  add(f'Ear{s}',oriented_loft([(base,.73,.68),(base+(tip-base)*.6,.64,.53),(tip,.17,.13)],8),'coat',True)
  limb(f'Ear inner{s}',base+V((s*.05,.43,.48)),tip+V((0,.12,-.55)),.3,.12,'ear',6,1.,True)
 # Mane clings down the rear crest with tapering connected clumps.
 mane_points=[poll+V((0,-1.22,1.25)),poll+V((0,-2.4,-.9)),crest+V((0,-2.6,.75)),V((0,11.3,lift(11.3,31.4))),V((0,8.2,lift(8.2,28.2)))]
 chain('Mane ridge',mane_points,[.92,1.2,1.45,1.25,.48],'mane',True)
 for k in range(8):
  a=k/7.; at=mane_points[0]*(1-a)+mane_points[-1]*a
  # Follow the neck, slight wind-directed tips, stay attached.
  at[1]-=.75*sin(pi*a); at[2]+=.75*sin(pi*a)
  side=1 if k%2 else -1
  end=at+V((side*(.8+1.05*sin(pi*a)),-1.3-.9*run,-2.25))
  limb(f'Mane strand{k}',at,end,.8,.24,'mane_lit' if k%3==0 else 'mane',7,1.,True)
 limb('Forelock',poll+V((0,.1,1.4)),poll+V((-.2,2.5,-1.4)),1.0,.38,'mane',7,1.,True)
 # Four ground-registered legs (fore carpus bends forward, hind hock back).
 for s in [-1,1]:
  suffix=str(s)
  y,z=9.4,lift(9.4,19.0)
  root=V((s*3.5,y,z)); step,up,q=stride(t,.36 if s==-1 else .50,run,True)
  if not run:step=s*1.35
  hoof=V((s*3.5,y+step,1.0+up+(.65*max(0,bob) if up>0 else 0)))
  knee,ankle=ik(root,hoof,9.55,9.4,1)
  # On stance, preserve true planted hoof height; modest bend solves reach.
  limb('Fore upper'+suffix,root,knee,1.95,1.1,'coat',10)
  ell('Fore carpus'+suffix,knee,(1.18,1.3,1.3),'leg',5,9)
  limb('Fore cannon'+suffix,knee,ankle,1.03,.72,'darkleg',8)
  ell('Fore fetlock'+suffix,ankle,(.85,.85,.85),'darkleg',5,8)
  foot=ankle+V((0,.42,-.22)); ell('Fore hoof'+suffix,foot,(1.09,1.58,.87),'hoof',5,9)
  # Strong rump and forward stifle; gaskin slopes backwards to hock.
  hip=V((s*3.85,-10.9,lift(-10.9,21.1))); step,up,q=stride(t,0. if s==-1 else .14,run,False)
  if not run:step=-s*1.5
  stifle=hip+V((0,3.9+step*.28,-7.5))
  hoof=V((s*3.85,-10.7+step,1.0+up+(.65*max(0,bob) if up>0 else 0)))
  hock,ankle=ik(stifle,hoof,6.4,8.8,-1)
  limb('Hind thigh'+suffix,hip,stifle,2.5,1.65,'flank',10)
  ell('Hind stifle'+suffix,stifle,(1.45,1.4,1.5),'coat',5,9)
  limb('Hind gaskin'+suffix,stifle,hock,1.65,1.04,'leg',9)
  ell('Hind hock'+suffix,hock,(1.05,1.,1.2),'darkleg',5,9)
  limb('Hind cannon'+suffix,hock,ankle,1.,.72,'darkleg',8)
  ell('Hind fetlock'+suffix,ankle,(.85,.83,.83),'darkleg',5,8)
  ell('Hind hoof'+suffix,ankle+V((0,.42,-.22)),(1.08,1.52,.87),'hoof',5,9)
 # Tail dock at rump, flowing hair taper; asymmetric sway, stays connected.
 dock=V((0,-15.2,lift(-15.2,24.2)))
 tail=[dock,dock+V((.15,-3.,-1.6)),dock+V((.8*sin(p),-5.3-2.7*run,-6.2+1.7*run)),
 dock+V((1.1*sin(p-.5),-6.8-4.1*run,-12.1+3.1*run)),dock+V((1.6*sin(p-.7),-6.9-5.2*run,-15.5+4.0*run))]
 chain('Tail',tail,[1.3,1.8,1.65,1.03,.25],'mane')
 for k in [-1,1]:
  pts=[tail[1]+V((k*.45,.0,0)),tail[2]+V((k*.85,-.35,.8)),tail[3]+V((k*.85,-.35,.4)),tail[4]+V((k*.85,-.65,-.35))]
  chain('Tail lock'+str(k),pts,[.7,.9,.66,.2],'mane_lit' if k==-1 else 'mane')
 # Bridle wraps poll, cheeks and nose with matching bit rings and reins.
 for s in [-1,1]:
  suffix=str(s); bit=muzzle+V((s*1.53,-.85,.23)); brow=poll+V((s*1.84,.2,1.5))
  cheek=poll+V((s*2.42,2.9,-2.0))
  chain('Cheek leather'+suffix,[brow,cheek,bit],[.3,.36,.33],'strap',True)
  add('Bit ring'+suffix,loop_ring(bit,.73,.72,(s,0,0),.24,10),'iron',True)
  ell('Brow rivet'+suffix,brow,(.38,.36,.33),'brass',4,8,True)
  # A visible sagging rein from bit to withers and saddle horn. A dual
  # wielding rider can still control both reins resting along the neck.
  rein=[bit, V((s*2.9,19.3+extension,lift(19.3,28.6)+head_sway*.6)),V((s*3.0,12.,lift(12.,27.5))),V((s*2.3,4.8,lift(4.8,29.3)))]
  chain('Rein'+suffix,rein,[.23,.27,.25,.24],'strap',True)
 # Narrow browband and noseband across the head.
 chain('Brow band',[poll+V((-2.0,.15,1.45)),poll+V((-1.1,.85,2.2)),poll+V((0,1.0,2.38)),poll+V((1.1,.85,2.2)),poll+V((2.,.15,1.45))],[.32]*5,'strap',True)
 chain('Nose band',[muzzle+V((-1.62,-1.2,.35)),muzzle+V((-.9,-.95,1.1)),muzzle+V((0,-.95,1.35)),muzzle+V((.9,-.95,1.1)),muzzle+V((1.62,-1.2,.35))],[.34]*5,'strap',True)
 # Work saddle with subdued madder pad, leather seat and raised front bow
 # and cantle. No horse armor is included in this pass.
 seat_z=lift(0,27.7)
 # Pad sheets shaped to the barrel, extending on either flank.
 for s in [-1,1]:
  v=np.asarray([(s*2.4,-7,seat_z-.5),(s*2.4,5.7,seat_z-.5),(s*5.45,5.6,seat_z-3.1),
      (s*5.9,5.0,seat_z-7.7),(s*6.2,-4.7,seat_z-8.6),(s*5.55,-6.7,seat_z-4.1)])
  add(f'Saddle pad{s}',(v,[(0,1,2,5),(2,3,4,5)]),'pad')
  chain(f'Pad hem{s}',[v[2],v[3],v[4],v[5]],[.27]*4,'hem')
  ell('Saddle skirt'+str(s),(s*4.85,-.3,seat_z-2.8),(1.36,5.4,3.25),'saddle',6,11)
  # Stirrup leather is on the outer flank, extending down past the pad;
  # iron loop has an open center capable of taking the rider's boot.
  top=V((s*4.25,0,seat_z-1.0)); mid=V((s*6.45,1.2,seat_z-5.)); stir=V((s*6.55,2.0,seat_z-11.2))
  chain('Stirrup strap'+str(s),[top,mid,stir+V((0,0,2.15))],[.43,.39,.33],'strap')
  add('Stirrup iron'+str(s),loop_ring(stir,1.7,2.13,(s,0,0),.34,12),'iron')
  limb('Stirrup tread'+str(s),stir+V((0,-1.25,-1.88)),stir+V((0,1.7,-1.88)),.36,.36,'iron_dark',7)
  # Girth follows barrel cross-section around belly; discreet buckle.
  p1=V((s*4.35,3.2,seat_z-1.9)); p2=V((s*5.85,3.1,seat_z-6.5));p3=V((s*4.6,3.1,seat_z-10.9));p4=V((0,3.1,seat_z-13.4))
  chain('Girth'+str(s),[p1,p2,p3,p4],[.63]*4,'strap')
  ell('Girth buckle'+str(s),p2+V((s*.25,0,0)),(.37,.78,.62),'brass',4,8)
 ell('Seat',(0,-.8,seat_z-.1),(3.3,5.7,1.25),'seat',6,12)
 ell('Front bow',(0,4.3,seat_z+1.55),(3.5,1.5,2.65),'saddle',6,11)
 ell('Cantle',(0,-5.35,seat_z+1.10),(3.5,1.4,1.95),'saddle',6,11)
 chain('Bow edge',[V((-2.8,4.72,seat_z+1.1)),V((-1.56,4.72,seat_z+3.12)),V((0,4.73,seat_z+3.9)),V((1.56,4.72,seat_z+3.12)),V((2.8,4.72,seat_z+1.1))],[.28]*5,'hem')
 # Rider hips sit at real saddle seat, not on the front bow. The modular
 # rider authored local hip sits 16 native texels above his nominal feet.
 rider=V((0,-.6,seat_z+1.0))
 for name,(verts,faces,mat) in moves.items():verts[:,0]*=1.075
 return moves,foreground,rider

def png(path,im):
 h,w=im.shape[:2]; ct=6 if im.shape[2]==4 else 2
 def chunk(t,data):return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
 data=b''.join(b'\0'+row.tobytes() for row in im)
 path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,ct,0,0,0))+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b''))

def raster(parts,front_names,rider,h,foreground_headings=(1,2,3)):
 theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
 rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
 out=np.zeros((H,W,4),dtype=np.uint8); spec=out.copy(); front=np.zeros((H,W),dtype=bool)
 zbuffer=np.full((H,W),-1e9); light=V((-.53,-.25,.81)); light/=np.linalg.norm(light)
 for name,(verts,faces,mat) in parts.items():
  v=verts@rot.T
  xy=np.stack((AX+v[:,0],AY+.5*v[:,1]-.8660254*v[:,2]),axis=1); depth=.8660254*v[:,1]+.5*v[:,2]
  ids=np.asarray([(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)])
  p=xy[ids]; d=depth[ids]
  x0=max(0,int(np.floor(p[:,:,0].min())));x1=min(W,int(np.ceil(p[:,:,0].max()))+1)
  y0=max(0,int(np.floor(p[:,:,1].min())));y1=min(H,int(np.ceil(p[:,:,1].max()))+1)
  if x0>=x1 or y0>=y1:continue
  X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5); X=X[None,:,:];Y=Y[None,:,:]
  n=np.cross(v[ids[:,1]]-v[ids[:,0]],v[ids[:,2]]-v[ids[:,0]])
  n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8)
  view=V((0,.8660254,.5)); n[n@view<0]*=-1
  # Broad stepped illumination and subtle screen-anchored Bayer grain.
  shade=.58+np.maximum(0,n@light)*.83
  pal=np.array(MATS[mat][0]); base=np.clip(np.round(pal[None,:]*shade[:,None]/5)*5,12,190)
  px=p[:,:,0][:,:,None,None];py=p[:,:,1][:,:,None,None]
  den=(py[:,1]-py[:,2])*(px[:,0]-px[:,2])+(px[:,2]-px[:,1])*(py[:,0]-py[:,2]);valid=np.abs(den)>1e-8;den=np.where(valid,den,1.)
  a=((py[:,1]-py[:,2])*(X-px[:,2])+(px[:,2]-px[:,1])*(Y-py[:,2]))/den
  b=((py[:,2]-py[:,0])*(X-px[:,2])+(px[:,0]-px[:,2])*(Y-py[:,2]))/den
  c=1-a-b;zz=a*d[:,0,None,None]+b*d[:,1,None,None]+c*d[:,2,None,None]
  zz=np.where(valid&(a>=-1e-5)&(b>=-1e-5)&(c>=-1e-5),zz,-1e9)
  winners=np.argmax(zz,axis=0);best=np.max(zz,axis=0)
  z=zbuffer[y0:y1,x0:x1]; keep=best>z; z[keep]=best[keep]
  slab=out[y0:y1,x0:x1]; rgb=base[winners[keep]]
  # Coarser dither on organic surfaces, low contrast rather than speckled halo.
  if mat in ['coat','flank','leg','darkleg','mane','mane_lit','pad','saddle']:
   xx,yy=np.meshgrid(np.arange(x0,x1),np.arange(y0,y1));grain=((xx*7+yy*13+(xx*yy)%5)%19)
   delta=np.where(grain[keep]==0,-7,np.where(grain[keep]<3,4,0))
   rgb=np.clip(rgb+delta[:,None],0,255)
  slab[keep,:3]=rgb;slab[keep,3]=255
  spec[y0:y1,x0:x1][keep]=list(MATS[mat][1])+[255]
  front[y0:y1,x0:x1][keep]=(h in foreground_headings and name in front_names)
 # Remove only detached native fragments; hoof/ears remain linked to body.
 occupied=out[:,:,3]>0; yy,xx=np.where(occupied); left=set(zip(yy.tolist(),xx.tolist())); groups=[]
 while left:
  todo=[left.pop()]; component=set(todo)
  while todo:
   y,x=todo.pop()
   for dy in [-1,0,1]:
    for dx in [-1,0,1]:
     q=(y+dy,x+dx)
     if q in left:left.remove(q);component.add(q);todo.append(q)
  groups.append(component)
 main=max(groups,key=len)
 for group in groups:
  if group is main:continue
  for y,x in group:out[y,x]=0;spec[y,x]=0;front[y,x]=False
 fore=out.copy(); fore[~front]=0; fore_spec=spec.copy(); fore_spec[~front]=0
 r=rider@rot.T; seat=(int(round(r[0])),int(round(.5*r[1]-.8660254*r[2]+16.)))
 feet=[]
 for side in (-1,1):
  center=np.mean(parts['Stirrup iron'+str(side)][0],axis=0)@rot.T
  feet.extend((int(round(center[0]-seat[0])),int(round(.5*center[1]-.8660254*center[2]-seat[1]))))
 return out,spec,fore,fore_spec,seat,feet

def make_blend(poses,filename="Horse.blend",clips=CLIPS):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 materials={}
 for name,(rgb,spec) in MATS.items():
  m=bpy.data.materials.new(name);m.diffuse_color=tuple(c/255 for c in rgb)+(1,);m.use_nodes=True
  bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=m.diffuse_color;bs.inputs['Roughness'].default_value=.82
  materials[name]=m
 objects={}
 for name,(verts,faces,mat) in poses[0][2].items():
  mesh=bpy.data.meshes.new(name);mesh.from_pydata((verts*.045).tolist(),[],faces);mesh.update()
  obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);obj.data.materials.append(materials[mat]);obj.shape_key_add(name='Basis');objects[name]=obj
 for frame,(clip,i,parts,fore,rider) in enumerate(poses):
  if frame==0:continue
  for name,(verts,faces,mat) in parts.items():
   obj=objects[name];key=obj.shape_key_add(name=f'{clip}.{i:02d}')
   for v,new in zip(key.data,verts*.045):v.co=new
   for time,value in [(frame,0.),(frame+1,1.),(frame+2,0.)]:key.value=value;key.keyframe_insert(data_path='value',frame=time)
 scene=bpy.context.scene;scene.frame_start=1;scene.frame_end=len(poses);scene.render.fps=12
 ofs=1
 for clip,n in clips.items():scene.timeline_markers.new(clip,frame=ofs);ofs+=n
 scene.frame_set(1)
 from mathutils import Vector
 bpy.ops.object.camera_add(location=(4.5,3.8,3.2));camera=bpy.context.object;camera.rotation_euler=(Vector((0,0,.8))-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.type='ORTHO';camera.data.ortho_scale=3.55;scene.camera=camera
 bpy.ops.object.light_add(type='AREA',location=(-2,-2,4));lamp=bpy.context.object;lamp.data.energy=220;lamp.data.shape='DISK';lamp.data.size=2.7;lamp.rotation_euler=(Vector((0,0,.7))-lamp.location).to_track_quat('-Z','Y').to_euler()
 scene.render.resolution_x=512;scene.render.resolution_y=512;scene.render.resolution_percentage=100
 bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=str(SRC/filename),compress=True)

def main():
 poses=[]
 for clip,count in CLIPS.items():
  for f in range(count):
   pieces,front,rider=pose(clip,f);poses.append((clip,f,pieces,front,rider))
 make_blend(poses)
 rows=len(poses); cols=8; sheets=[np.zeros((rows*H,cols*W,4),dtype=np.uint8) for _ in range(4)]; seats=[];stirrups=[];bounds=[];frames=[]
 for j,(clip,f,parts,front,rider) in enumerate(poses):
  for h in range(8):
   images=raster(parts,front,rider,h); seats.extend(map(str,images[-2])); stirrups.extend(map(str,images[-1])); c=images[0]; yy,xx=np.where(c[:,:,3]>0)
   assert xx.min()>0 and yy.min()>0 and xx.max()<W-1 and yy.max()<H-1,(clip,f,h,xx.min(),yy.min(),xx.max(),yy.max())
   assert np.array_equal(c[:,:,3],images[1][:,:,3]);assert np.array_equal(images[2][:,:,3],images[3][:,:,3]);assert np.all(images[2][:,:,3]<=c[:,:,3]);
   bounds.append([clip,f,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]);
   for index in range(4):sheets[index][j*H:(j+1)*H,h*W:(h+1)*W]=images[index]
   frames.append(c)
 for name,im in zip(['horse_turn.png','horse_turn_spec.png','horse_turn_fore.png','horse_turn_fore_spec.png'],sheets):png(ART/name,im)
 meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/pitch = 2\nmetadata/cell = Vector2i(%d, %d)\nmetadata/anchor = Vector2i(%d, %d)\nmetadata/idle_frames = 4\nmetadata/run_frames = 12\nmetadata/rider_offsets = PackedVector2Array(%s)\n'%(W,H,AX,AY,', '.join(seats))
 meta+='metadata/stirrup_offsets = PackedVector2Array(%s)\n'%(', '.join(stirrups))
 (ART/'horse_turn.tres').write_text(meta,encoding='utf8')
 bg=np.array([77,73,53],dtype=np.uint8); contact=np.tile(bg,(H*4, W*8,1))
 # 8 headings across, selected native pose rows: idle plus three gallop poses.
 for row,j in enumerate([0,5,8,12]):
  for h in range(8):
   c=frames[j*8+h]; cell=contact[row*H:(row+1)*H,h*W:(h+1)*W];mask=c[:,:,3]!=0;cell[mask]=c[:,:,:3][mask]
 png(SRC/'horse-native-poses.png',np.repeat(np.repeat(contact,3,axis=0),3,axis=1))
 (SRC/'audit.json').write_text(json.dumps({'cells':len(frames),'canvas':[W,H],'anchor':[AX,AY],'clips':CLIPS,'bounds':bounds},indent=2))
 print('Horse baked',len(frames),'native frames',sheets[0].shape,'rider',seats[:16])
if __name__ == '__main__':
 main()
