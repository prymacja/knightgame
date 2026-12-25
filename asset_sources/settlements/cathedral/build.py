"""Editable 1:1 high-Gothic cathedral architecture. Blender 4.3+. Run:
blender -b -t 2 --python asset_sources/settlements/cathedral/build.py -- --render-dir /tmp/cathedral-preview
Only original geometry and materials, no image or external file dependency.
"""
from pathlib import Path
import bpy, math, mathutils, random, json, argparse, sys
from mathutils import Vector
from math import sin, cos, pi, sqrt, atan2

ROOT=Path(__file__).resolve().parent
P=argparse.ArgumentParser(); P.add_argument('--render-dir',type=Path); P.add_argument('--no-save',action='store_true'); args=P.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
# Several closely related cuts instead of unmotivated high-frequency hue noise.
PAL={
 'stone': ['736f61','797467','827c69','6e6c60','867d69','777361'],
 'dress': ['a29a85','918a78','b1a58d'],
 'brick': ['704639','87553f','98614a','69483c','754f43','8b5945'],
 'mortar':['666157'], 'timber':['47392a','5b4632','6d523a','554330'], 'woodend':['8c6a45','765739'],
 'plaster':['938773','b2a183','8c8770','a99c7f'], 'roof':['414a48','48514e','515953','444c49','59605a'],
 'tile':['6e4836','87543a','986645','754c3a','a0714d'], 'iron':['4e4b45','635f58'],
 'dark':['222822','30312a'], 'glass':['263431','34454a','4c493b','463439','53433a','43504b'], 'bell':['786b3f','85764b'],
 'soot':['3e3b32','35352e'], 'cross':['6e6347','827451'], 'soil':['524c40'], 'hearth':['ac6944','774431']}
MATS={}; MLIST=[]
def linear(v): return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4
def rgba(h): return (*[linear(int(h[i:i+2],16)/255) for i in (0,2,4)],1.)
for base,colors in PAL.items():
 for i,h in enumerate(colors):
  m=bpy.data.materials.new(f'Cathedral • {base} {i+1}'); c=rgba(h); m.diffuse_color=c; m.use_nodes=True
  bs=m.node_tree.nodes.get('Principled BSDF'); bs.inputs['Base Color'].default_value=c; bs.inputs['Roughness'].default_value=.88 if base not in ['glass','iron','bell'] else .53
  if base in ['bell','iron']:bs.inputs['Metallic'].default_value=.55
  if base in ['stone','dress','brick','plaster','timber','tile','roof']:
   # Low contrast physically scaled coarse mottling, stable on every face.
   nd=m.node_tree.nodes; lk=m.node_tree.links; co=nd.new('ShaderNodeTexCoord'); noise=nd.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=4.8 if base in ['stone','dress','brick','plaster'] else 8.;noise.inputs['Detail'].default_value=2.; noise.inputs['Roughness'].default_value=.7
   lk.new(co.outputs['Object'],noise.inputs['Vector']);r=nd.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.15; r.color_ramp.elements[0].color=(*[x*.64 for x in c[:3]],1);r.color_ramp.elements[1].position=.88;r.color_ramp.elements[1].color=(*[min(1,x*1.16+.006) for x in c[:3]],1)
   lk.new(noise.outputs['Fac'],r.inputs['Fac']); lk.new(r.outputs['Color'],bs.inputs['Base Color'])
  MATS[base,i]=len(MLIST);MLIST.append(m)

class MeshParts:
 def __init__(self,name,seed): self.name=name;self.r=random.Random(seed);self.parts={}
 def mat(self,base,i=None):return MATS[base,self.r.randrange(len(PAL[base])) if i is None else i%len(PAL[base])]
 def add(self,grp,verts,faces,mat):
  v,f,c=self.parts.setdefault(grp,([],[],[])); off=len(v);v.extend([tuple(x) for x in verts]); f.extend([tuple(off+j for j in q) for q in faces]); c.extend([mat]*len(faces))
 def box(self,grp,c,dim,mat,basis=None):
  x,y,z=Vector(c); dx,dy,dz=[u/2 for u in dim];
  verts=[Vector((a*dx,b*dy,d*dz)) for d in (-1,1) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]]
  if basis: verts=[basis[0]*p.x+basis[1]*p.y+basis[2]*p.z for p in verts]
  wrong=basis and basis[0].cross(basis[1]).dot(basis[2])<0
  faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
  self.add(grp,[p+Vector(c) for p in verts],[f[::-1] for f in faces] if wrong else faces,mat)
 def prism(self,grp,coords,n,d,mat):
  n=Vector(n); coords=[Vector(p) for p in coords]; normal=sum((coords[i].cross(coords[(i+1)%len(coords)]) for i in range(len(coords))),Vector((0,0,0)))
  if normal.dot(n)<0:coords.reverse()
  vs=[p-n*d/2 for p in coords]+[p+n*d/2 for p in coords]; k=len(coords)
  self.add(grp,vs,[tuple(range(k-1,-1,-1)),tuple(range(k,2*k))]+[(i,(i+1)%k,(i+1)%k+k,i+k) for i in range(k)],mat)
 def beam(self,grp,a,b,w,d,mat):
  a,b=Vector(a),Vector(b); axis=(b-a); u=axis.normalized();v=u.cross(Vector((0,0,1)))
  if v.length<.001:v=Vector((1,0,0))
  v.normalize();t=u.cross(v); self.box(grp,(a+b)/2,(w,d,axis.length),mat,(v,t,u))
 def round(self,grp,a,b,r1,r2,mat,n=12):
  a,b=Vector(a),Vector(b); u=(b-a).normalized();v=u.cross(Vector((0,0,1)))
  if v.length<.001:v=Vector((1,0,0))
  v.normalize();t=u.cross(v)
  verts=[p+rr*(v*cos(i*2*pi/n)+t*sin(i*2*pi/n)) for p,rr in [(a,r1),(b,r2)] for i in range(n)]
  self.add(grp,verts,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],mat)
 def finish(self):
  col=bpy.data.collections.new(self.name); col.asset_mark(); col.asset_data.description='Original 1:1 metre-scale Gothic architecture; local front -Y, Z up, ground at z=0.'; col.use_fake_user=True
  # Origin centered in the complete footprint, exact ground base retained.
  allv=[v for part in self.parts.values() for v in part[0]]; mins=[min(v[k] for v in allv) for k in range(3)]; maxs=[max(v[k] for v in allv) for k in range(3)]; off=Vector(((mins[0]+maxs[0])/2,(mins[1]+maxs[1])/2,mins[2]))
  for grp,(v,f,c) in self.parts.items():
   mesh=bpy.data.meshes.new(f'{self.name} | {grp}');mesh.from_pydata([Vector(p)-off for p in v],[],f);mesh.update(); obj=bpy.data.objects.new(grp,mesh);col.objects.link(obj)
   # Only used material slots, remains independently editable by material.
   unique=sorted(set(c)); remap={k:i for i,k in enumerate(unique)}
   for k in unique:mesh.materials.append(MLIST[k])
   for poly,k in zip(mesh.polygons,c):poly.material_index=remap[k]
  col['units']='1 m per Blender unit'; col['front']='-Y'; col['ground_z']=0.;col['dimensions_m']=[round(maxs[k]-mins[k],3) for k in range(3)]
  return col, col['dimensions_m'][:]

X=Vector((1,0,0));Y=Vector((0,1,0));Z=Vector((0,0,1));
def at(base,u,n,s,z,t=0):return Vector(base)+u*s+n*t+Z*z


# A fictional, smaller diocesan cathedral (about 46 m end-to-end), inspired
# by the early/mature Gothic French basilica with English provincial scale.
# All architectural geometry below is original, authored in real metres.
def arch(w,h,steps=16):
 r=w/2; rise=min(h*.44,r*1.52); spring=h-rise
 half=[]
 for i in range(steps+1):
  x=r*(1-i/steps); y=spring+rise*sqrt(max(0,1-((x+r)/w)**2))/sqrt(.75)
  half.append((x,y))
 return [(-r,0),(r,0)]+half+[(-x,y) for x,y in half[-2::-1]]

def circle(r,n=48):return [(r*cos(i*2*pi/n),r*sin(i*2*pi/n)) for i in range(n)]
def local(m,group,b,u,n,s,z,w,h,depth,t,mat):
 m.box(group,at(b,u,n,s,z,t),(w,depth,h),mat,(u,n,Z))
def poly(m,group,b,u,n,points,depth,t,mat):
 m.prism(group,[at(b,u,n,s,z,t) for s,z in points],n,depth,mat)
def line(m,group,b,u,n,a,c,t,w,depth,mat):
 p,q=at(b,u,n,*a,t),at(b,u,n,*c,t); axis=(q-p).normalized(); v=n.cross(axis)
 m.box(group,(p+q)/2,(w,depth,(q-p).length+.008),mat,(v,n,axis))
def ring(m,b,u,n,s,z,r,t,w,mat,group='Rose and foiled tracery',nseg=48):
 pts=circle(r,nseg)
 outer=circle(r+w/2,nseg);inner=circle(max(.01,r-w/2),nseg)
 for i in range(nseg):
  j=(i+1)%nseg
  poly(m,group,b,u,n,[(s+outer[i][0],z+outer[i][1]),(s+outer[j][0],z+outer[j][1]),(s+inner[j][0],z+inner[j][1]),(s+inner[i][0],z+inner[i][1])],w*.68,t,mat)

def profile_width(w,h,z):
 if z<0 or z>h:return 0.
 r=w/2;rise=min(h*.44,r*1.52); spring=h-rise
 if z<=spring:return r
 return max(0,w*sqrt(max(0,1-(.75*((z-spring)/rise)**2)))-r)

# openings are tuple (s, z bottom, width, height, shape, purpose, moulding)
def op(s,z,w,h,purpose='window',shape='pointed',trim=.16):return (s,z,w,h,shape,purpose,trim)
def wall(m,b,u,n,length,z0,h,ops=(),course=.44,depth=.68):
 # Actual coursed masonry with no wall core intersecting window/portal holes.
 # Break courses at every spring/base/top so aperture edges remain clean.
 zs={z0,z0+h};rows=max(1,round(h/course))
 zs.update(z0+j*h/rows for j in range(1,rows))
 for s,z,w,hh,k,_,t in ops:
  if z0<z<z0+h:zs.add(z)
  if z0<z+hh<z0+h:zs.add(z+hh)
 zz=sorted(zs)
 for j,(lo,hi) in enumerate(zip(zz,zz[1:])):
  if hi-lo<.005:continue
  holes=[]
  for s,z,w,hh,k,_,t in ops:
   if hi<=z+1e-6 or lo>=z+hh-1e-6:continue
   if k=='rose':
    cy=z+hh/2;r=w/2;dist=0 if lo<=cy<=hi else min(abs(lo-cy),abs(hi-cy))
    e=sqrt(max(0,r*r-dist*dist))
   elif k=='rect':e=w/2
   else:e=profile_width(w,hh,max(0,lo-z))
   holes.append((s-e,s+e))
  spans=[(-length/2,length/2)]
  for a,bb in holes:
   new=[]
   for l,r in spans:
    if bb<=l or a>=r:new.append((l,r));continue
    if a>l:new.append((l,min(r,a)))
    if bb<r:new.append((max(l,bb),r))
   spans=new
  for a,bb in spans:
   if bb-a<.02:continue
   local(m,'Structural limestone core',b,u,n,(a+bb)/2,(lo+hi)/2,bb-a,hi-lo,depth,-depth/2,m.mat('mortar'))
   s=a
   while s<bb-.02:
    wid=m.r.uniform(.62,1.14) * (.60 if s==a and j%2==0 else 1)
    end=min(bb,s+wid); dd=.022
    if end-s>.050:
     local(m,'Weathered ashlar courses',b,u,n,(s+end)/2,(lo+hi)/2,end-s-dd,max(.006,hi-lo-dd),.078+m.r.uniform(.005,.025),.018+m.r.uniform(-.008,.009),m.mat('stone'))
    s=end

def pointed_frame(m,b,u,n,s,z,w,h,purpose,t):
 prof=arch(w,h)
 # Recessed leaf, stone jambs return into the opening; visible dark inner shadows.
 panel_t=-.43
 c=[(s+x,z+y) for x,y in prof]
 mat=m.mat('glass',0) if purpose=='window' else m.mat('timber',0) if purpose=='door' else m.mat('dark',0)
 poly(m,'Recessed aperture panels',b,u,n,c,.10,panel_t,mat)
 if purpose=='door':
  for j in range(1,13):
   x=-w/2+j*w/13;top=h
   # inverted arch width by bisection; door planks stop exactly under arch.
   lo,hi=0,h
   for _ in range(16):
    mid=(lo+hi)/2
    if profile_width(w,h,mid)>=abs(x):lo=mid
    else:hi=mid
   local(m,'Door boards and straps',b,u,n,s+x,z+lo/2,.035,lo,.030,panel_t+.065,m.mat('woodend',1))
  for zt in (z+.5,z+1.5,z+min(2.6,h*.55)):
   local(m,'Door boards and straps',b,u,n,s,zt,w*.85,.09,.08,panel_t+.10,m.mat('iron',0))
  for sx in (-1,1):
   ring(m,b,u,n,s+sx*.17*w,z+1.03,.095,panel_t+.16,.035,m.mat('iron',1),'Door rings',10)
 elif purpose=='louvre':
  for i in range(10):
   zz=.20+(h-.35)*i/10; hw=profile_width(w,h,zz)*.92
   if hw>.06:local(m,'Oak bell louvres',b,u,n,s,z+zz,hw*2,.115,.18,panel_t+.13,m.mat('timber',i%4))
 else:
  # Lower window glazed lancets with individual colored panels and lead lattice.
  cols=3 if w>=2.3 else 2 if w>=1.35 else 1
  top=h*.66 if cols>=2 else h*.84
  margin=.115; ww=(w-2*margin)/cols
  rows=max(2,round(top/.48)); dh=top/rows
  for i in range(cols):
   for j in range(rows):
    x=s-w/2+margin+(i+.5)*ww;zz=z+(j+.5)*dh
    local(m,'Stained leaded glazing',b,u,n,x,zz,ww-.045,dh-.045,.035,panel_t+.064,m.mat('glass',m.r.choices(range(6),[5,5,2,1,1,3])[0]))
    line(m,'Glass lead cames',b,u,n,(x-ww*.45,zz-dh*.45),(x+ww*.45,zz+dh*.45),panel_t+.087,.025,.02,m.mat('dark',1))
  if cols>=2:
   for j in range(1,cols):
    x=s-w/2+margin+j*ww;local(m,'Tracery bars',b,u,n,x,z+top/2,.095,top,.16,panel_t+.14,m.mat('dress',0))
   for j in range(cols):
    x=s-w/2+margin+(j+.5)*ww; mini=arch(ww*.88,min(h*.31,ww*.95),10)
    points=[(x+a,z+top*.72+b) for a,b in mini]
    for a,bb in zip(points[1:],points[2:]+points[:1]):
     line(m,'Tracery bars',b,u,n,a,bb,panel_t+.15,.085,.12,m.mat('dress',0))
   r=min(w*.15,h*.105)
   cz=z+h*.83;ring(m,b,u,n,s,cz,r,panel_t+.16,.085,m.mat('dress',0),nseg=24)
   for i in range(4):
    aa=i*pi/2
    ring(m,b,u,n,s+cos(aa)*r*.58,cz+sin(aa)*r*.58,r*.43,panel_t+.15,.051,m.mat('dress',1),nseg=12)
  if w>1.3:local(m,'Window sill and drip',b,u,n,s,z-.07,w+t*2.7,.15,.38,.12,m.mat('dress',1))
 # Moulded arch with individual cut voussoirs. Width stages project progressively.
 # Outer band slightly overlaps the course-notch boundary; reveals are actual sloped surfaces.
 shells=[(0,-.10,.28),(.42,.055,.16),(1.05,.14,.12)]
 prev=c
 for idx,(fac,tt,dep) in enumerate(shells):
  rout=[(s+x*(w+2*t*(fac+.43))/w,z+y*(h+t*(fac+.43))/h) for x,y in prof]
  for i in range(1,len(c)):
   a,q=prev[i],prev[(i+1)%len(c)];r,p=rout[i],rout[(i+1)%len(c)]
   # Break the vertical jambs into believable stone courses.
   pieces=max(1,round(abs(q[1]-a[1])/.44)) if abs(q[0]-a[0])<.001 else 1
   for j in range(pieces):
    mu=lambda l,k,f:(l[0]+(k[0]-l[0])*f,l[1]+(k[1]-l[1])*f)
    f0=j/pieces;f1=(j+1)/pieces
    poly(m,'Cut portal and window mouldings',b,u,n,[mu(a,q,f0),mu(a,q,f1),mu(r,p,f1),mu(r,p,f0)],dep,tt,m.mat('dress',idx%3))
  prev=rout
 # Sloped reveal fills the vertical and top strip between outer shell and panel.
 for i in range(1,len(c)):
  a,q=c[i],c[(i+1)%len(c)]
  outer=[at(b,u,n,*v,-.16) for v in (a,q)]
  inner=[at(b,u,n,*v,panel_t+.03) for v in (q,a)]
  m.add('Stone aperture reveals',outer+inner,[(0,1,2,3)],m.mat('stone',0))

def rose_frame(m,b,u,n,s,z,w,h,t):
 r=w/2;cz=z+h/2; points=circle(r,64)
 # inset disc plus alternating stained-glass petals.
 poly(m,'Rose window recessed glass',b,u,n,[(s+x,cz+y) for x,y in points],.09,-.4,m.mat('glass',0))
 sectors=12
 for i in range(sectors):
  a=i*2*pi/sectors+.04;ee=(i+1)*2*pi/sectors-.04
  p=[(s+r*.24*cos(a),cz+r*.24*sin(a)),(s+r*.81*cos(a),cz+r*.81*sin(a)),(s+r*.84*cos((a+ee)/2),cz+r*.84*sin((a+ee)/2)),(s+r*.81*cos(ee),cz+r*.81*sin(ee)),(s+r*.24*cos(ee),cz+r*.24*sin(ee))]
  poly(m,'Rose pane fields',b,u,n,p,.025,-.34,m.mat('glass',[1,3,1,4,2,1][i%6]))
 ring(m,b,u,n,s,cz,r+t*.42,.10,t*1.15,m.mat('dress',0),nseg=64)
 ring(m,b,u,n,s,cz,r-.11,-.16,.13,m.mat('dress',1),nseg=64)
 ring(m,b,u,n,s,cz,r*.84,-.23,.080,m.mat('dress',0))
 ring(m,b,u,n,s,cz,r*.22,-.23,.10,m.mat('dress',0))
 for i in range(sectors):
  a=i*2*pi/sectors; a2=a+pi/sectors
  x,y=cos(a),sin(a);xx,yy=cos(a2),sin(a2)
  line(m,'Rose and foiled tracery',b,u,n,(s+r*.22*x,cz+r*.22*y),(s+r*.83*x,cz+r*.83*y),-.21,.10,.15,m.mat('dress',0))
  ring(m,b,u,n,s+r*.65*xx,cz+r*.65*yy,r*.132,-.22,.080,m.mat('dress',0),nseg=18)
 for j in range(6):
  a=j*pi/3;ring(m,b,u,n,s+r*.105*cos(a),cz+r*.105*sin(a),r*.105,-.2,.048,m.mat('dress',1),nseg=12)

def facade(m,b,u,n,len_,h,z0=0,ops=(),course=.45,depth=.68):
 wall(m,b,u,n,len_,z0,h,ops,course,depth)
 for s,z,w,hh,k,p,t in ops:
  if k=='rose':rose_frame(m,b,u,n,s,z,w,hh,t)
  else:pointed_frame(m,b,u,n,s,z,w,hh,p,t)

def stripe(m,b,u,n,l,z,h=.18,depth=.28,t=.08):
 local(m,'Projecting moulded string courses',b,u,n,0,z,l+.055,h,depth,t,m.mat('dress',1))
 # cap/sloping weathered edge
 local(m,'Projecting moulded string courses',b,u,n,0,z+h*.43,l+.09,.07,depth+.065,t+.025,m.mat('dress',0))
def cuboid_band(m,x,y,w,d,z,h=.22):
 for sy in (-1,1):stripe(m,(x,y+sy*d/2,0),X,sy*Y,w,z,h)
 for sx in (-1,1):stripe(m,(x+sx*w/2,y,0),Y,sx*X,d,z,h)
def plain_rect(m,x,y,w,d,z,h,ops=None,course=.45):
 ops=ops or {}
 for name,b,u,n,L in [('front',(x,y-d/2,0),X,-Y,w),('back',(x,y+d/2,0),X,Y,w),('left',(x-w/2,y,0),Y,-X,d),('right',(x+w/2,y,0),Y,X,d)]:
  facade(m,b,u,n,L,h,z,ops.get(name,[]),course)
def cross(m,x,y,z,h=1.0,mat='cross',width=None,axis=X):
 w=width or h*.52;r=.09*min(1.25,h)
 m.box('Ridgeline crosses',(x,y,z+h/2),(r,r,h),m.mat(mat,1))
 m.beam('Ridgeline crosses',Vector((x,y,z+h*.70))-axis*w/2,Vector((x,y,z+h*.70))+axis*w/2,r,r,m.mat(mat,0))
def taper(m,group,x,y,z0,z1,w0,d0,w1,d1,mat):
 verts=[(x+sx*w/2,y+sy*d/2,z) for z,w,d in [(z0,w0,d0),(z1,w1,d1)] for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 m.add(group,verts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)
def pinnacle(m,x,y,z,scale=1):
 # square dressed-stone shaft, quatre-gabled canopy and pointed octagonal finial.
 w=.62*scale; h=1.08*scale
 taper(m,'Pinnacle plinths',x,y,z,z+.16*scale,w*1.32,w*1.32,w,w,m.mat('dress',1))
 m.box('Pinnacle shafts',(x,y,z+.16*scale+h/2),(w,w,h),m.mat('dress',0))
 for sx in (-1,1):
  for sy in (-1,1):
   a=Vector((x+sx*w*.4,y+sy*w*.4,z+.18*scale)); c=a+Z*h
   m.round('Pinnacle shaft mouldings',a,c,.065*scale,.06*scale,m.mat('stone',0),8)
 m.box('Pinnacle abacus',(x,y,z+1.31*scale),(w*1.18,w*1.18,.15*scale),m.mat('dress',0))
 m.round('Pinnacle finials',(x,y,z+1.36*scale),(x,y,z+2.35*scale),w*.76,.025*scale,m.mat('dress',1),8)
 for j in range(3):
  zz=z+(1.46+j*.25)*scale;rr=w*.59*(1-j*.25)
  m.round('Pinnacle crockets',(x,y,zz-.025*scale),(x,y,zz+.05*scale),rr,rr*.79,m.mat('dress',0),8)
 m.round('Pinnacle finials',(x,y,z+2.32*scale),(x,y,z+2.49*scale),.065*scale,.018*scale,m.mat('cross',0),8)

def gable(m,b,u,n,w,eave,rise,material='stone'):
 poly(m,'Gable masonry',b,u,n,[(-w/2,eave),(w/2,eave),(0,eave+rise)],.55,-.25,m.mat(material,2))
 for sg in (-1,1):
  line(m,'Raking gable dress stones',b,u,n,(sg*w/2,eave+.09),(0,eave+rise+.09),.10,.19,.28,m.mat('dress',0))
  # Sparse moulded crockets on the raking edge, more on important gables.
  for i in range(1,7):
   f=i/7;x=sg*w/2*(1-f);zz=eave+rise*f
   m.round('Gable crockets',at(b,u,n,x,zz,.07),at(b,u,n,x,zz+.18,.07),.13,.061,m.mat('dress',1),6)

def roof_panel(m,o,across,along,length,span,trim_from=None,trim_to=None,mat='roof'):
 # across points from ridge down the slope. along is independent horizontal
 # strip axis (X or Y). trim functions optionally follow valley crossing.
 o,across,along=map(Vector,(o,across,along));axis=across.normalized();normal=along.cross(axis).normalized()
 if normal.z<0:normal=-normal
 def clip_dist(s):return trim_from(s) if trim_from else -span/2
 def end_dist(s):return trim_to(s) if trim_to else span/2
 # Continuous underlay with segmented surface where valley edge is sloping.
 nrows=max(2,round(length/.38));ds=length/nrows;nn=max(2,round(span/.43));dl=span/nn
 for i in range(nrows):
  a=i*ds;c=(i+1)*ds;mid=(a+c)/2;start=clip_dist(mid);end=end_dist(mid)
  if end-start<.015:continue
  v=[o+axis*a+along*clip_dist(a),o+axis*c+along*clip_dist(c),o+axis*c+along*end_dist(c),o+axis*a+along*end_dist(a)]
  m.prism('Slate roof underlay',v,normal,.11,m.mat(mat,0))
  for j in range(nn+2):
   lo=max(start,-span/2+(j-.48*(i%2))*dl);hi=min(end,-span/2+(j+.94-.48*(i%2))*dl)
   if hi-lo<.04:continue
   off=normal*(.076+m.r.uniform(-.005,.008));cpt=o+axis*mid+along*(lo+hi)/2+off
   m.box('Individually laid slate courses',cpt,(ds*1.035,hi-lo,.039),m.mat(mat),(axis,along,normal))
def nave_roof(m,y0,y1,half,eave,ridge):
 cy=(y0+y1)/2;d=y1-y0
 for sg in (-1,1):
  o=Vector((0,cy,ridge));across=Vector((sg*(half+.18),0,eave-ridge-.21))
  roof_panel(m,o,across,Y,across.length,d+.26)
 for i in range(round(d/.53)+1):
  s=y0+(i+.5)*d/(round(d/.53)+1)
  m.box('Main ridge cap',(0,s,ridge+.12),(.25,d/(round(d/.53)+1)-.012,.15),m.mat('roof',2))
def aisle_roof(m,side,y0,y1,half_in=4.5,half_out=8.35,eave=6.9,top=9.95):
 span=y1-y0;cy=(y0+y1)/2;across=Vector((side*(half_out-half_in+.15),0,eave-top-.1))
 o=Vector((side*half_in,cy,top));roof_panel(m,o,across,Y,across.length,span+.18)
 # return masonry wedges at end, no open roof underside.
 for y in [y0,y1]:
  normal=Y if y==y1 else -Y
  m.prism('Aisle lean-to masonry',[(side*half_in,y,eave),(side*half_out,y,eave),(side*half_in,y,top)],normal,.34,m.mat('stone',2))
def flying(m,base,radial,zouter=7.3,zinner=12.05,rout=9.03,rin=4.5):
 radial=Vector(radial);tangent=Z.cross(radial).normalized();base=Vector(base)
 # near-wall arch has a real opening, curved intrados and weathered stone voussoirs.
 def pt(i):
  f=i/14;r=rout+(rin-rout)*f;bottom=zouter+(zinner-zouter)*(.20*f+.80*sin(pi*f/2))
  top=max(bottom+.32,9.42+(12.73-9.42)*f)
  return base+radial*r+Z*bottom, base+radial*r+Z*top
 for i in range(14):
  l,u=pt(i);l2,u2=pt(i+1)
  m.prism('Flying buttress voussoirs',[l,l2,u2,u],tangent,.52,m.mat('stone',2 if i%2 else 1))
  m.beam('Flying buttress weather caps',u+Z*.025,u2+Z*.025,.64,.12,m.mat('dress',1))
def pier(m,x,y,rad,top=8.8):
 rad=Vector(rad); tangent=Z.cross(rad); center=Vector((x,y,0))
 # tapered free-standing pier has a stepped foot and a prominent pinnacle.
 for z0,z1,offset,dd,ww in [(0,.46,.12,1.52,1.14),(.46,2.1,.10,1.30,1.04),(2.1,5.9,0,1.05,.88),(5.9,top,-.04,.86,.75)]:
  cen=center+rad*offset+Z*(z0+z1)/2
  m.box('Flying buttress support piers',cen,(ww,dd,z1-z0),m.mat('stone',1),(tangent,rad,Z))
  # spaced ashlar seams along exposed outer face
  for i in range(round((z1-z0)/.48)):
   zz=z0+(i+.5)*(z1-z0)/max(1,round((z1-z0)/.48))
   m.box('Buttress support ashlar',center+rad*(offset+dd/2+.024)+Z*zz,(ww-.025,.06,(z1-z0)/max(1,round((z1-z0)/.48))-.026),m.mat('stone'),(tangent,rad,Z))
  m.box('Staged pier water tables',center+rad*offset+Z*z1,(ww+.15,dd+.15,.16),m.mat('dress',1),(tangent,rad,Z))
 b=(x+rad.x*.43,y+rad.y*.43,0)
 # Raised stone niche and small crocketed hood. Lower buttress remains robust.
 s=.0;z=top-2.45
 prof=arch(.40,1.66,10)
 poly(m,'Buttress niche dark recess',b,tangent,rad,[(a,z+c) for a,c in prof],.045,.025,m.mat('mortar'))
 for a,bb in zip(prof[1:],prof[2:]+prof[:1]):
  line(m,'Buttress niche mouldings',b,tangent,rad,(a[0],z+a[1]),(bb[0],z+bb[1]),.095,.095,.115,m.mat('dress',0))
 pp=at(b,tangent,rad,0,z+.20,.095);m.round('Buttress niche sculpture',pp,pp+Z*.83,.105,.075,m.mat('dress',1),8);m.round('Buttress niche sculpture',pp+Z*.76,pp+Z*1.04,.086,.061,m.mat('dress',0),8)
 pinnacle(m,x,y,top,.85)
 # a carved gargoyle at the upper drip eave
 p=center+Z*(top-.67)+rad*.55
 m.beam('Gargoyle spouts',p-rad*.14,p+rad*.40,.22,.21,m.mat('stone',0))
 m.round('Gargoyle heads',p+rad*.38,p+rad*.53,.15,.10,m.mat('dress',1),8)
def radial_window_wall(m,ycenter,r,low,high,n=6,small=False):
 for i in range(n):
  a=i*pi/n;bb=(i+1)*pi/n;pa=Vector((r*cos(a),ycenter+r*sin(a),0));pb=Vector((r*cos(bb),ycenter+r*sin(bb),0))
  mid=(pa+pb)/2;u=(pb-pa).normalized();normal=Vector((cos((a+bb)/2),sin((a+bb)/2),0))
  L=(pb-pa).length;win_w=min(L*.57,2.0 if small else 2.45)
  ops=[op(0,low+(.8 if small else 1.15),win_w,(high-low)*(.68 if small else .69),'window',trim=.18)]
  facade(m,mid,u,normal,L,high-low,low,ops,course=.43)
  stripe(m,mid,u,normal,L,high-.13,.17)
  if not small:stripe(m,mid,u,normal,L,low+.25,.23)
def apse_roof(m,ycenter,r_in,r_out,z_high,z_low,apse_upper=False,n=6):
 # polygonal radial roof sections, shingled in staggered trapezoids
 for i in range(n):
  a=i*pi/n;b=(i+1)*pi/n
  def p(t,f):
   r=r_in+(r_out-r_in)*f;z=z_high+(z_low-z_high)*f
   vv=(1-t)*Vector((cos(a),sin(a),0))+t*Vector((cos(b),sin(b),0))
   return Vector((0,ycenter,z))+vv*r
  vv=[p(0,0),p(1,0),p(1,1),p(0,1)]
  if r_in<.001:vv=[vv[0],vv[2],vv[3]]
  norm=(vv[1]-vv[0]).cross(vv[-1]-vv[0]).normalized()
  if norm.z<0:norm=-norm
  m.prism('Radial apse roof underlay',vv,norm,.13,m.mat('roof',0))
  slope=sqrt((r_out-r_in)**2+(z_high-z_low)**2);nr=max(5,round(slope/.38))
  for j in range(nr):
   f0=j/nr;f1=(j+1)/nr;rr=r_in+(r_out-r_in)*(j+.5)/nr;nn=max(1,round(rr*(b-a)/.42))
   for k in range(nn+1):
    t0=max(0,(k-.48*(j%2))/nn);t1=min(1,(k+.94-.48*(j%2))/nn)
    if t1<=t0:continue
    vertices=[p(t0,f0)+norm*.078,p(t1,f0)+norm*.078,p(t1,f1)+norm*.078,p(t0,f1)+norm*.078]
    if j==0 and r_in<.001:vertices=vertices[1:]
    m.prism('Radially laid apse slates',vertices,norm,.042,m.mat('roof'))
  # continuous slender radial lead hip
  m.beam('Apse lead hips',p(0,0)+Z*.09,p(0,1)+Z*.09,.12,.08,m.mat('roof',2))
 m.beam('Apse lead hips',p(1,0)+Z*.09,p(1,1)+Z*.09,.12,.08,m.mat('roof',2))

def cathedral():
 m=MeshParts('Cathedral_Gothic',62514)
 # Plan: westwork at -20.6, nave four bays, crossing and transept,
 # eastern choir and six-sided ambulatory/apse. Exterior elevations only.
 W=4.5; outer=8.35; ywest=-20.8; begin=-15.3; end=16; crossing=3.35; nave_eave=12.8; ridge=17.75
 # Ground plinths stop at real portal thresholds. Four bays nave and three choir.
 for sx in (-1,1):
  for y0,y1 in [(begin,-crossing),(crossing,end)]:
   mid=(y0+y1)/2; L=y1-y0;nb=3
   bays=[-L/2+(i+.5)*L/nb for i in range(nb)]
   ops=[op(v,1.58,min(2.36,L/nb*.61),4.45,trim=.21) for v in bays]
   facade(m,(sx*outer,mid,0),Y,sx*X,L,6.85,ops=ops,depth=.68)
   stripe(m,(sx*outer,mid,0),Y,sx*X,L,.32,.28);stripe(m,(sx*outer,mid,0),Y,sx*X,L,6.65,.28)
   # clerestory extends from the aisle roof line rather than a false solid wall below.
   upper=[op(v,9.98,min(2.54,L/nb*.63),2.52,trim=.18) for v in bays]
   facade(m,(sx*W,mid,0),Y,sx*X,L,nave_eave-9.60,9.60,upper,course=.43)
   stripe(m,(sx*W,mid,0),Y,sx*X,L,9.68,.17);stripe(m,(sx*W,mid,0),Y,sx*X,L,12.67,.24)
   aisle_roof(m,sx,y0,y1,W,outer,6.85,9.70)
   # Piers aligned with bay boundaries (not over the windows); real flyers bridge gap.
   for i in range(nb+1):
    y=y0+i*L/nb
    if y==begin or abs(abs(y)-crossing)<.03:continue
    pier(m,sx*9.02,y,sx*X,9.42);flying(m,(0,y,0),sx*X,7.18,12.02,9.02,W)
  # Small western side roofs and connecting walls between westwork and main nave.
  facade(m,(sx*W,(ywest+1.25+begin)/2,0),Y,sx*X,begin-ywest-1.25,nave_eave-9.6,9.6,[],.44)
 # Main ridge through crossing to end, west gable hidden partly between towers.
 nave_roof(m,ywest+1.25,end,W,nave_eave,ridge)
 # Westwork's middle bay is narrower than the nave where it nestles between
 # the towers. It has a real independent gable roof; the high nave roof and
 # clerestory stop behind the tower aperture planes and cannot occlude them.
 nave_roof(m,ywest+.08,ywest+1.45,3.04,15.10,17.92)
 # Choir polygonal termination. Ambulatory and high apse, genuine radial roof courses.
 radial_window_wall(m,end,outer,0,6.85,n=6)
 radial_window_wall(m,end,W,9.6,nave_eave,n=6,small=True)
 apse_roof(m,end,W,outer,9.72,6.85,n=6)
 apse_roof(m,end,0,W,ridge,nave_eave,n=6,apse_upper=True)
 for i in range(1,6):
  a=i*pi/6;rr=Vector((cos(a),sin(a),0));p=Vector((0,end,0))+rr*9.02
  pier(m,p.x,p.y,rr,9.42);flying(m,(0,end,0),rr,7.33,12.02,9.02,W)
 # Crossing transept with projecting arms and rose façade, perpendicular ridge.
 for sx in (-1,1):
  xx=sx*11.72; ca=(W+11.72)/2*sx;L=11.72-W;half=crossing
  for sy in (-1,1):
   b=(ca,sy*half,0);n=sy*Y;u=X
   facade(m,b,u,n,L,nave_eave,ops=[op(sx*1.83,1.95,2.16,8.65,trim=.26),op(-sx*1.81,10.06,1.65,2.42,trim=.18)],course=.46)
   stripe(m,b,u,n,L,.30,.24);stripe(m,b,u,n,L,nave_eave-.13,.24)
  b=(xx,0,0);u=Y;n=sx*X
  facade(m,b,u,n,2*half,nave_eave,ops=[op(0,.27,2.55,3.8,'door',trim=.36),op(0,6.3,4.2,4.2,shape='rose',trim=.31)],course=.44)
  gable(m,b,u,n,2*half,nave_eave,4.15)
  stripe(m,b,u,n,2*half,5.25,.25);stripe(m,b,u,n,2*half,nave_eave-.18,.28)
  # Distinct corner pilasters and finial clusters to support the high transept fronts.
  for sy in (-1,1):
   xpos=sx*11.80;ypos=sy*(half-.24)
   taper(m,'Transept angle buttresses',xpos,ypos,0,6,.86,1.08,.72,.83,m.mat('stone',1))
   taper(m,'Transept angle buttresses',xpos,ypos,6,12.1,.72,.83,.50,.61,m.mat('stone',2))
   m.box('Transept angle water tables',(xpos,ypos,6.05),(.99,1.17,.23),m.mat('dress',0))
   pinnacle(m,xpos,ypos,12.2,1.04)
  # Small stair treads ground level; not an inaccessible floating door.
  for i in range(3):local(m,'Transept entrance treads',b,u,n,0,.06+i*.065,3.45-i*.12,.12+.12*i,.76-i*.22,.30-i*.06,m.mat('dress',1))
  # Single arm roof intersects the central roof in a genuine valley. Clip
  # tile strips near the valley rather than laying a large overlapping plane.
  x_edge=11.88; transept_ridge=16.95
  along=sx*X; span=x_edge
  for sy in (-1,1):
   across=Vector((0,sy*(half+.18),nave_eave-transept_ridge-.23));length=across.length
   def trim(s):
    z=transept_ridge+across.z*(s/length)
    x=max(0,(ridge-z)/(ridge-nave_eave)*W)
    return x-span/2-.035
   roof_panel(m,Vector((sx*span/2,0,transept_ridge)),across,along,length,span,trim_from=trim)
  for i in range(15):
   x=1.0+(x_edge-1.0)*(i+.5)/15
   m.box('Transept ridge cap',(sx*x,0,transept_ridge+.12),((x_edge-1)/15-.012,.24,.14),m.mat('roof',2))
  cross(m,xx,0,transept_ridge+.2,.72,axis=Y)
 # Crossing roof flèche rises above the intersection, not competing with west towers.
 oct_r=.84
 m.round('Crossing lantern pedestal',(0,0,ridge-.48),(0,0,ridge+.42),oct_r*1.12,oct_r,m.mat('dress',0),8)
 m.round('Crossing octagonal belfry',(0,0,ridge+.4),(0,0,ridge+2.25),oct_r*.77,oct_r*.77,m.mat('timber',0),8)
 for i in range(8):
  a=i*pi/4;rr=Vector((cos(a),sin(a),0));t=Z.cross(rr)
  p=rr*.60
  m.box('Flèche dark louvres',p+Z*(ridge+1.25),(.38,.095,1.15),m.mat('dark'),(t,rr,Z))
  m.beam('Flèche ribs',p+Z*(ridge+.42),p+Z*(ridge+2.24),.095,.10,m.mat('dress',1))
 m.round('Flèche spire',(0,0,ridge+2.18),(0,0,ridge+5.9),oct_r,.021,m.mat('roof',0),8)
 for i in range(8):
  a=i*pi/4; rr=Vector((cos(a),sin(a),0)); m.beam('Spire metal seams',rr*oct_r+Z*(ridge+2.18),Z*(ridge+5.90),.036,.036,m.mat('iron',1))
 cross(m,0,0,ridge+5.90,.96,mat='iron')
 # Westwork: monumental tripartite façade. Two full stepped belfry towers
 # with true recessed sound openings, corner pilasters and pinnacled parapets.
 ty=(ywest+begin)/2;td=begin-ywest;cx=5.78;tw=5.62
 for sx in (-1,1):
  tx=sx*cx
  # base level. Side and rear receive their own windows.
  plain_rect(m,tx,ty,tw,td,0,7.25,{'front':[op(0,.35,2.14,3.95,'door',trim=.40)],'back':[op(0,3.2,1.34,2.8,trim=.19)],'left':[op(0,2.9,1.50,3.60,trim=.20)],'right':[op(0,2.9,1.50,3.60,trim=.20)]},course=.47)
  cuboid_band(m,tx,ty,tw,td,.32,.23);cuboid_band(m,tx,ty,tw,td,7.28,.33)
  # mid tower: paired lancets and blind narrow bays.
  w=5.28;d=td-.30
  sideops=[op(-1.06,9.15,1.35,4.8,trim=.20),op(1.06,9.15,1.35,4.8,trim=.20)]
  plain_rect(m,tx,ty,w,d,7.45,7.25,{f:sideops for f in ('front','back','left','right')},course=.46)
  cuboid_band(m,tx,ty,w,d,14.68,.31)
  # upper belfry: long paired sound openings, leaded timber louvres and tall jambs.
  w2=4.94;d2=td-.56
  bellops=[op(-1.08,16.0,1.57,6.9,'louvre',trim=.24),op(1.08,16.0,1.57,6.9,'louvre',trim=.24)]
  plain_rect(m,tx,ty,w2,d2,14.85,9.05,{f:bellops for f in ('front','back','left','right')},course=.46)
  # stage pilasters are vertically continuous and stepped. Slightly narrower
  # than the corner quoins, with projecting vertical mullions.
  for dx in (-1,1):
   for dy in (-1,1):
    x=tx+dx*(tw/2-.20);y=ty+dy*(td/2-.20)
    taper(m,'Westwork corner buttresses',x,y,0,7.2,.72,.72,.61,.61,m.mat('stone',1))
    taper(m,'Westwork corner buttresses',tx+dx*(w/2-.18),ty+dy*(d/2-.18),7.2,14.7,.58,.58,.46,.46,m.mat('stone',2))
    taper(m,'Westwork corner buttresses',tx+dx*(w2/2-.17),ty+dy*(d2/2-.17),14.7,23.9,.45,.45,.36,.36,m.mat('stone',1))
    # slender shafts capped with foliated capitals
    p=Vector((tx+dx*(w2/2-.13),ty+dy*(d2/2-.13),15.15));m.round('Belfry corner shafts',p,p+Z*8.15,.115,.115,m.mat('dress',0),8)
  # Four balustrades, each a low gothic arcaded gallery on a continuous string course.
  cuboid_band(m,tx,ty,w2+.09,d2+.09,23.86,.42)
  m.box('Tower lead flat roof',(tx,ty,24.00),(w2-.13,d2-.13,.20),m.mat('roof',1))
  for b,u,n,L in [((tx,ty-d2/2,0),X,-Y,w2),((tx,ty+d2/2,0),X,Y,w2),((tx-w2/2,ty,0),Y,-X,d2),((tx+w2/2,ty,0),Y,X,d2)]:
   stripe(m,b,u,n,L,24.10,.19,.28,.05);stripe(m,b,u,n,L,25.19,.20,.30,.06)
   for i in range(7):
    s=-L/2+(i+.5)*L/7;pitch=L/7
    local(m,'Open parapet piers',b,u,n,s-pitch/2,24.59,.18,.96,.25,.04,m.mat('dress',1))
    pts=arch(pitch*.72,.80,10)
    for a,c in zip(pts[1:],pts[2:]+pts[:1]):line(m,'Open parapet tracery',b,u,n,(s+a[0],24.14+a[1]),(s+c[0],24.14+c[1]),.04,.105,.18,m.mat('dress',0))
  for dx in (-1,1):
   for dy in (-1,1):pinnacle(m,tx+dx*(w2/2-.18),ty+dy*(d2/2-.18),25.18,1.25)
  # Side portal steps.
  b=(tx,ywest,0)
  for i in range(3):local(m,'West entrance treads',b,X,-Y,0,.06+i*.10,2.86-i*.1,.12+.20*i,1.19-i*.35,.46-i*.15,m.mat('dress',1))
 # Portal axis between the towers. Gable with large rose and a row of stone
 # saint niches above three portal heads. Sculptural figures use modest masses.
 center_w=2*(cx-tw/2)+.18; b=(0,ywest,0)
 facade(m,b,X,-Y,center_w,15.10,ops=[op(0,.44,3.42,5.8,'door',trim=.46),op(0,9.0,4.53,4.53,shape='rose',trim=.37)],course=.44)
 # Raised statue gallery over the main portal: narrow carved arcading,
 # bases and miniature stone figures in deep architectural niches.
 stripe(m,b,X,-Y,center_w,7.00,.21,.42,.18);stripe(m,b,X,-Y,center_w,8.73,.27,.39,.14)
 for i in range(7):
  s=-center_w/2+(i+.5)*center_w/7;pp=arch(.60,1.39,10)
  poly(m,'Saint gallery niche recess',b,X,-Y,[(s+x,7.16+z) for x,z in pp],.03,.099,m.mat('mortar'))
  for a,c in zip(pp[1:],pp[2:]+pp[:1]):line(m,'Carved Gothic gallery arches',b,X,-Y,(s+a[0],7.16+a[1]),(s+c[0],7.16+c[1]),.20,.105,.14,m.mat('dress',0))
  # Body drapery with base and shoulder volume, head, shallow aureole.
  p=at(b,X,-Y,s,7.28,.26);m.round('Stone devotional figures',p,p+Z*.57,.185,.135,m.mat('dress',1),8)
  m.round('Stone devotional figures',p+Z*.48,p+Z*.82,.135,.17,m.mat('dress',0),8)
  m.round('Stone devotional figures',p+Z*.82,p+Z*.94,.095,.073,m.mat('dress',0),8)
  m.round('Stone devotional figures',p+Z*.92,p+Z*1.16,.116,.087,m.mat('dress',0),12)
  for j in (-1,1):
   m.beam('Carved statue drapery',p+Vector((j*.10,-.04,.27)),p+Vector((j*.06,-.02,.76)),.028,.04,m.mat('stone',1))
 # Central gable roof line rises from façade into the nave.
 gable(m,b,X,-Y,center_w,15.10,2.85)
 stripe(m,b,X,-Y,center_w,14.95,.31,.38,.16);cross(m,0,ywest,18.05,1.15)
 for i in range(4):local(m,'Great west entrance treads',b,X,-Y,0,.055+i*.11,4.65-i*.12,.11+i*.22,1.60-i*.39,.64-i*.18,m.mat('dress',1))
 # Portal jamb colonettes with capitals; shallow sculpture panels in the upper
 # voussoirs articulate the monumental central doorway from every approach.
 for sign in (-1,1):
  for j in range(3):
   u=sign*(1.78+j*.16);p=at(b,X,-Y,u,.49,.20+j*.055);q=p+Z*3.43
   m.round('Great portal colonettes',p,q,.070,.062,m.mat('dress',j%3),12)
   m.round('Great portal capitals',q-Z*.08,q+Z*.10,.11,.15,m.mat('dress',0),8)
 # Central entrance oak lintel and carved tympanum relief, clearly separate from door.
 local(m,'Portal tympanum lintel',b,X,-Y,0,3.74,3.18,.18,.20,-.27,m.mat('dress',1))
 for j in range(3):
  u=(j-1)*.52;pp=at(b,X,-Y,u,3.91,-.17)
  m.round('Tympanum stone figures',pp,pp+Z*(.67 if j==1 else .53),.14,.11,m.mat('dress',1),8)
  m.round('Tympanum stone figures',pp+Z*(.53 if j!=1 else .67),pp+Z*(.69 if j!=1 else .84),.092,.075,m.mat('dress',0),8)
 # Side lower ward masonry at nave endpoints just where the aisle roofs meet
 # the west towers. Externally visible parts close volumes, no floating slates.
 return m

m=cathedral();col,dim=m.finish()
rec={'name':col.name,'collection':col.name,'dimensions_m':list(dim),'origin_m':[0,0,0],'instance_offset_m':[0,0,0],'front':'-Y','ground_z':0,'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects)}
# Review scene and human reference are not part of the bake collection.
r=MeshParts('QA Human 1m75',837)
r.box('Shoes',(-.08,-.06,.08),(.15,.26,.16),r.mat('dark'));r.box('Shoes',(.08,-.06,.08),(.15,.26,.16),r.mat('dark'))
for sx in (-1,1):
 r.round('Legs',(sx*.08,0,.09),(sx*.08,0,.81),.072,.075,r.mat('timber',0),8)
 r.round('Arms',(sx*.19,0,1.32),(sx*.26,0,.84),.06,.045,r.mat('plaster',1),8)
 r.round('Hands',(sx*.26,0,.84),(sx*.26,0,.75),.04,.04,r.mat('woodend',0),8)
r.round('Tunic',(0,0,.78),(0,0,1.36),.20,.225,r.mat('plaster',1),10)
r.round('Neck',(0,0,1.34),(0,0,1.49),.071,.070,r.mat('woodend',1),10)
r.round('Head',(0,0,1.46),(0,0,1.75),.105,.075,r.mat('woodend',0),12)
ref,rdim=r.finish();ref.asset_clear();ref.name='QA_Cathedral_Adult_1m75'
# Only source asset marked. All fixtures separate.
sc=bpy.data.scenes.new('Cathedral Exterior Source and Study');sc.collection.children.link(col)
sc.unit_settings.system='METRIC';sc.unit_settings.length_unit='METERS';sc.render.engine='CYCLES';sc.cycles.samples=16;sc.cycles.use_denoising=False
sc.render.resolution_x=1180;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG';sc.render.film_transparent=False
sc.world=bpy.data.worlds.new('Cathedral Study Overcast');sc.world.use_nodes=True;sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.24,.23,.21,1);sc.world.node_tree.nodes.get('Background').inputs[1].default_value=1.02
sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast';sc.view_settings.exposure=.25
def obj(name,data,loc=(0,0,0)):
 o=bpy.data.objects.new(name,data);sc.collection.objects.link(o);o.location=loc;return o
w,d,h=dim
for x,y in [(-2.2,-d/2-1.6),(3,-d/2-2.7),(w*.48,-3.0),(2,d*.48+1.5)]:
 o=obj('QA Adult — 1.75 metres',None,(x,y,0));o.instance_type='COLLECTION';o.instance_collection=ref
me=bpy.data.meshes.new('Neutral study plane');me.from_pydata([(-100,-100,-.04),(100,-100,-.04),(100,100,-.04),(-100,100,-.04)],[],[(0,1,2,3)]);me.materials.append(MLIST[MATS['soil',0]]);obj('QA Ground (not exported)',me)
ld=bpy.data.lights.new('Daylight sun','SUN');ld.energy=2.1;ld.angle=.18;sun=obj('Daylight sun',ld);sun.rotation_euler=(-Vector((.45,-1,1.6))).to_track_quat('-Z','Y').to_euler()
cd=bpy.data.cameras.new('Cathedral orthographic study');cd.type='ORTHO';cd.clip_end=500;cam=obj('Cathedral orthographic study',cd);sc.camera=cam
def aim(dr,target=None,scale=None):
 dr=Vector(dr);target=Vector((0,0,h*.39) if target is None else target)
 cam.location=target+dr.normalized()*110;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
 if scale is not None:cam.data.ortho_scale=scale;return
 q=cam.rotation_euler.to_quaternion();right=q@X;up=q@Y
 pts=[v.co for ob in col.objects for v in ob.data.vertices]
 pts += [Vector((x,y,z)) for x in (-2.2,3) for y in (-d/2-2.9,d/2+1.7) for z in (0,1.75)]
 ranges=[(min(p.dot(ax) for p in pts),max(p.dot(ax) for p in pts)) for ax in (right,up)]
 cam.location+=right*((ranges[0][0]+ranges[0][1])/2-target.dot(right))+up*((ranges[1][0]+ranges[1][1])/2-target.dot(up))
 cam.data.ortho_scale=max(ranges[0][1]-ranges[0][0],(ranges[1][1]-ranges[1][0])*sc.render.resolution_x/sc.render.resolution_y)*1.045
aim((.82,-1.25,.91))
bpy.context.window.scene=sc
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':
  a.spaces.active.region_3d.view_distance=72;a.spaces.active.region_3d.view_location=(0,0,h*.35);a.spaces.active.region_3d.view_rotation=mathutils.Euler((math.radians(58),0,math.radians(34)),'XYZ').to_quaternion()
if not args.no_save:
 manifest={'scale':'1 BU = 1 metre','z_up':True,'front':'-Y','human_reference_m':1.75,'models':[rec]}
 (ROOT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Gothic Cathedral.blend'),compress=True)
if args.render_dir:
 args.render_dir.mkdir(parents=True,exist_ok=True)
 for key,dr,target,scale in [('front',(.82,-1.25,.91),None,None),('east_apse',(-.92,1.3,.94),None,None),('west_facade',(0,-1,.16),(0,-d*.43,h*.49),36),('transept_detail',(1.0,-.28,.48),(w*.15,0,8.2),27)]:
  aim(dr,target,scale);sun.rotation_euler=(-Vector((dr[0]*.85,dr[1]*.70,1.6))).to_track_quat('-Z','Y').to_euler();sc.render.filepath=str(args.render_dir/(key+'.png'));bpy.ops.render.render(write_still=True)
print('Gothic cathedral source audit:',json.dumps(rec))
