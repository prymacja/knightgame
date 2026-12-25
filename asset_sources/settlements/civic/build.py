"""Editable 1:1 late-medieval civic architecture kit. Blender 4.3+. Run:
blender -b -t 2 --python asset_sources/settlements/civic/build.py -- --render-dir /tmp/civic-preview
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
 'stone': ['5b584a','676354','797360','605e51','8a8068','535449'],
 'dress': ['938773','7e7666','a3977d'],
 'brick': ['704639','87553f','98614a','69483c','754f43','8b5945'],
 'mortar':['47463f'], 'timber':['47392a','5b4632','6d523a','554330'], 'woodend':['8c6a45','765739'],
 'plaster':['938773','b2a183','8c8770','a99c7f'], 'roof':['4b5048','59615a','67685a','424b46','6d7261'],
 'tile':['6e4836','87543a','986645','754c3a','a0714d'], 'iron':['4e4b45','635f58'],
 'dark':['222822','30312a'], 'glass':['2f4040','3c4941','544d38'], 'bell':['786b3f','85764b'],
 'soot':['3e3b32','35352e'], 'cross':['6e6347','827451'], 'soil':['524c40'], 'hearth':['ac6944','774431']}
MATS={}; MLIST=[]
def linear(v): return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4
def rgba(h): return (*[linear(int(h[i:i+2],16)/255) for i in (0,2,4)],1.)
for base,colors in PAL.items():
 for i,h in enumerate(colors):
  m=bpy.data.materials.new(f'Civic • {base} {i+1}'); c=rgba(h); m.diffuse_color=c; m.use_nodes=True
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
  self.add(grp,[p+Vector(c) for p in verts],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)
 def prism(self,grp,coords,n,d,mat):
  n=Vector(n); vs=[Vector(p)-n*d/2 for p in coords]+[Vector(p)+n*d/2 for p in coords]; k=len(coords)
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
  col=bpy.data.collections.new(self.name); col.asset_mark(); col.asset_data.description='Original 1:1 metre-scale building; local front -Y, Z up, ground at z=0.'; col.use_fake_user=True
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

def arch_profile(w,h,pointed=True,steps=12):
 # shape with flat vertical jambs through lower half, then pointed/round top.
 r=w/2; rise=min(h*.42,r*1.25) if pointed else min(h*.45,r); spring=h-rise
 pts=[(-r,0),(r,0),(r,spring)]
 if pointed:
  # two circular arcs, each from its opposite jamb to pointed apex.
  arcR=sqrt((w)**2+0.) # equilateral rise normalized vertically
  for i in range(1,steps//2+1):
   q=i/(steps//2); x=r*(1-q); z=spring+rise*sqrt(max(0,1-((x+r)/w)**2))/(sqrt(.75));pts.append((x,z))
  for i in range(1,steps//2+1):
   q=i/(steps//2);x=-r*q;z=spring+rise*sqrt(max(0,1-((r-x)/w)**2))/(sqrt(.75));pts.append((x,z))
 else:
  for i in range(1,steps+1):
   a=i*pi/steps;pts.append((r*cos(a),spring+rise*sin(a)))
 return pts

def split_intervals(a,b,holes):
 spans=[(a,b)]
 for lo,hi in holes:
  nxt=[]
  for x,y in spans:
   if hi<=x or lo>=y:nxt.append((x,y));continue
   if lo>x:nxt.append((x,min(y,lo)))
   if hi<y:nxt.append((max(x,hi),y))
  spans=nxt
 return spans

def opening_extent(op,z0,z1):
 s,b,w,h,kind=op; top=b+h
 if z1<=b or z0>=top:return None
 if kind=='rect':return s-w/2,s+w/2
 # Conservative use widest part through the current masonry course; trim
 # by shaped voussoirs afterwards. Dark recess remains between stone returns.
 prof=arch_profile(w,h,kind!='round'); sy=max(0,z0-b)
 if sy<=prof[2][1]:return s-w/2,s+w/2
 # right branch, from spring to center apex
 branch=prof[2:2+6+1] if kind!='round' else prof[2:2+6+1]
 extent=0
 for (x1,y1),(x2,y2) in zip(branch,branch[1:]):
  if y1<=sy<=y2:extent=x1+(x2-x1)*(sy-y1)/max(.0001,y2-y1);break
 return s-extent,s+extent

def wall(m,base,u,n,length,z0,h,material='stone',opening=(),depth=.34,course=.30):
 # Structural masonry and explicit courses. Window/arch voids run through the
 # whole core (not a painted black hole); dark glazed/window leaves at inboard side.
 rows=max(2,round(h/course));rh=h/rows
 for j in range(rows):
  low=z0+j*rh;high=low+rh
  holes=[x for op in opening if (x:=opening_extent(op,low,high)) is not None]
  for a,b in split_intervals(-length/2,length/2,holes):
   if b-a<.025:continue
   m.box('Structural wall cores',at(base,u,n,(a+b)/2,(low+high)/2,-depth/2),(b-a,depth,rh),m.mat('mortar'),(u,n,Z))
   k=a
   while k<b-.015:
    wid=m.r.uniform(.38,.72) if material=='stone' else m.r.uniform(.26,.39)
    if j%2==0 and k==a:wid*=.66
    end=min(b,k+wid); gap=.018 if material=='stone' else .012
    if end-k>.055:
     jitter=m.r.uniform(-.011,.012); m.box('Weathered laid courses',at(base,u,n,(k+end)/2,(low+high)/2,.023+jitter),(end-k-gap,.065+m.r.uniform(.005,.027),rh-gap),m.mat(material),(u,n,Z))
    k=end

def frame_shape(m,base,u,n,s,z,w,h,kind='pointed',purpose='window',trim=.13,material='dress'):
 prof=arch_profile(w,h,kind!='round') if kind!='rect' else [(-w/2,0),(w/2,0),(w/2,h),(-w/2,h)]
 if purpose!='open':
  mat=m.mat('glass',0) if purpose=='window' else m.mat('dark' if purpose=='louvre' else 'timber',0)
  m.prism('Set-back aperture panels',[at(base,u,n,s+a,z+b,-.24) for a,b in prof],n,.05,mat)
  if purpose=='door':
   for j in range(1,7):
    t=-w/2+w*j/7
    # vertical plank seams stop under arch.
    max_h=h*(1-.33*(abs(t)/(w/2))**1.5)
    m.box('Door planks and forged straps',at(base,u,n,s+t,z+max_h/2,-.20),(.025,.025,max_h-.07),m.mat('woodend',1),(u,n,Z))
   for zz in [z+.35,z+min(1.45,h*.68)]:m.box('Door planks and forged straps',at(base,u,n,s,zz,-.17),(w*.84,.055,.095),m.mat('iron',0),(u,n,Z))
   m.round('Door ring iron',at(base,u,n,s+w*.28,z+1.,-.12),at(base,u,n,s+w*.28,z+1.,-.05),.06,.06,m.mat('iron'),8)
  elif purpose=='window':
   # Thin stone mullion between recessed leaded panes; cross rails at realistic heights.
   if w>.63:
    m.box('Window mullions',at(base,u,n,s,z+h*.43,-.14),(.09,.13,h*.81),m.mat('dress',1),(u,n,Z))
   if h>1.3:m.box('Window mullions',at(base,u,n,s,z+h*.42,-.13),(w*.91,.12,.07),m.mat('dress',0),(u,n,Z))
  elif purpose=='louvre':
   for zz in [z+h*.12,z+h*.28,z+h*.44,z+h*.60]:m.box('Louvred bell apertures',at(base,u,n,s,zz,-.13),(w*.92,.14,.075),m.mat('timber'),(u,n,Z))
 # arch/dress stones made of short independent trapezoids; not painted seams.
 if kind=='rect':outer=[(-w/2-trim,0),(w/2+trim,0),(w/2+trim,h+trim),(-w/2-trim,h+trim)]
 else:outer=[(a*(w+2*trim)/w,b*(h+trim)/h) for a,b in prof]
 for i in range(1,len(prof)-1):
  a,b=prof[i],prof[i+1];c,d=outer[i+1],outer[i]
  if a[0]==b[0]:
   count=max(1,round(abs(b[1]-a[1])/.27))
   for j in range(count):
    t1=j/count+.006;t2=(j+1)/count-.006; mix=lambda p,q,t:(p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t)
    m.prism('Cut jambs and voussoirs',[at(base,u,n,s+p[0],z+p[1],.062) for p in [mix(a,b,t1),mix(a,b,t2),mix(d,c,t2),mix(d,c,t1)]],n,.18,m.mat(material))
  else:m.prism('Cut jambs and voussoirs',[at(base,u,n,s+p[0],z+p[1],.062) for p in [a,b,c,d]],n,.18,m.mat(material))
 # missing closing left jamb between final point and ground
 a=prof[-1];b=prof[0];c=outer[0];d=outer[-1]
 count=max(1,round(abs(b[1]-a[1])/.27))
 for j in range(count):
  t1=j/count+.006;t2=(j+1)/count-.006;mix=lambda p,q,t:(p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t)
  m.prism('Cut jambs and voussoirs',[at(base,u,n,s+p[0],z+p[1],.062) for p in [mix(a,b,t1),mix(a,b,t2),mix(d,c,t2),mix(d,c,t1)]],n,.18,m.mat(material))
 if purpose=='window' or purpose=='louvre':m.box('Stone sill drips',at(base,u,n,s,z-.055,.095),(w+trim*2.7,.32,.115),m.mat(material,1),(u,n,Z))

def facade(m,base,u,n,length,h,z0=0,openings=(),material='stone',course=.30,depth=.34):
 wall(m,base,u,n,length,z0,h,material,[o[:5] for o in openings],depth,course)
 for o in openings:frame_shape(m,base,u,n,*o[:4],o[4],o[5],trim=o[6] if len(o)>6 else .14)

def rectangle(m,x,y,w,d,h,z0=0,openings=None,material='stone',course=.30):
 openings=openings or {}
 for f,base,u,n,L in [('front',(x,y-d/2,0),X,-Y,w),('rear',(x,y+d/2,0),X,Y,w),('left',(x-w/2,y,0),Y,-X,d),('right',(x+w/2,y,0),Y,X,d)]:facade(m,base,u,n,L,h,z0,openings.get(f,()),material,course)

def band(m,x,y,w,d,z,h=.14,material='dress'):
 m.box('Projecting string/plinth courses',(x,y-d/2,z),(w+.11,.20,h),m.mat(material));m.box('Projecting string/plinth courses',(x,y+d/2,z),(w+.11,.20,h),m.mat(material))
 for sign in (-1,1):m.box('Projecting string/plinth courses',(x+sign*w/2,y,z),(.20,d+.07,h),m.mat(material))

def foot(m,x,y,w,d):
 # shallow stone skirt, leave thresholds accessible rather than slab collision.
 band(m,x,y,w,d,.12,.24,'dress')

def roof(m,x,y,w,d,eave,rise,material='roof',gable_material='stone',over=.23):
 # Standard roof ridge along Y. Gable end infill all four corners.
 for sign in (-1,1):
  yy=y+sign*d/2
  m.prism('Gable masonry',[(x-w/2,yy,eave),(x+w/2,yy,eave),(x,yy,eave+rise)],Y,.32,m.mat(gable_material))
  # restrained raking coping/timber protects edge.
  for side in (-1,1):m.beam('Raking gable coping',(x+side*w/2,yy,eave+.025),(x,yy,eave+rise+.025),.14,.14,m.mat('timber',0))
 hw=w/2+over; low=eave-rise*over/(w/2); high=eave+rise+.09
 for side in (-1,1):
  slope=Vector((side*hw,0,low-high)); along=slope.normalized(); out=Y.cross(along)
  if out.z<0:out=-out
  m.box('Continuous roof shell',Vector((x,y,high))+slope/2,(slope.length,d+2*over,.13),m.mat(material,0),(along,Y,out))
  rows=max(4,round(slope.length/.27)); pitch=slope.length/rows; nY=max(4,round((d+2*over)/.30)); pitchY=(d+2*over)/nY
  for row in range(rows):
   # Courses and overlapping tiles with genuine lap relief, staggered joints.
   xx=(row+.52)*pitch
   for j in range(nY+1):
    lo=-d/2-over+(j-.48*(row%2))*pitchY; hi=lo+pitchY*.94;lo=max(lo,-d/2-over);hi=min(hi,d/2+over)
    if hi-lo<.08:continue
    c=Vector((x,y+(lo+hi)/2,high))+along*xx+out*(.08+m.r.uniform(-.006,.011)); m.box('Laid overlapping roof courses',c,(pitch*1.075,hi-lo,.055),m.mat(material),(along,Y,out))
 # End-to-end ridge caps with a subtle angle ridge and individual segments.
 for j in range(max(1,math.ceil((d+2*over)/.4))):
  L=d+2*over; nn=math.ceil(L/.4); yy=y-L/2+(j+.5)*L/nn
  m.box('Ridge and eaves', (x,yy,high+.11),(.22,L/nn-.012,.15),m.mat(material,1))

def stepped_buttress(m,x,y,side,h):
 # outward projection limited to foot; stepped shoulder and drip cap.
 for z,hh,p in [(.22,.44,.60),(.44+(h-.68)/2,h-.68,.43),(h-.12,.24,.31)]:
  m.box('Staged buttresses',(x+side*p/2,y,z), (p,.47,hh),m.mat('stone',2))
 m.box('Buttress drip caps',(x+side*.30,y,.46),(.65,.55,.13),m.mat('dress',1))
 m.box('Buttress drip caps',(x+side*.16,y,h+.01),(.40,.54,.12),m.mat('dress',0))

def cross(m,x,y,z,height=.7,material='cross',width=None):
 t=max(.045,height*.115); width=width or height*.5
 m.box('Cross and devotional emblems',(x,y,z+height/2),(t,t,height),m.mat(material,0));m.box('Cross and devotional emblems',(x,y,z+height*.68),(width,t,t),m.mat(material,0))

def battlements(m,x,y,w,d,z,material='stone',n=5):
 band(m,x,y,w,d,z-.06,.24,'dress')
 for sign in (-1,1):
  for i in range(n):
   xx=x-w/2+(i+.5)*w/n
   m.box('Parapet merlons',(xx,y+sign*d/2,z+.32),(w/n*.62,.34,.64),m.mat(material,2));m.box('Merlon coping',(xx,y+sign*d/2,z+.66),(w/n*.68,.40,.09),m.mat('dress',1))
  # omit corner overlap on adjacent return.
  for i in range(1,n-1):
   yy=y-d/2+(i+.5)*d/n
   m.box('Parapet merlons',(x+sign*w/2,yy,z+.32),(.34,d/n*.62,.64),m.mat(material,2));m.box('Merlon coping',(x+sign*w/2,yy,z+.66),(.40,d/n*.68,.09),m.mat('dress',1))

def parish():
 m=MeshParts('Civic - Parish Church',111)
 # west bell tower, long nave and narrower, lower east chancel.
 rectangle(m,0,.0,5.2,7.3,3.8,openings={side:[(v,1.3,.80,1.95,'pointed','window',.13) for v in (-2.35,0,2.35)] for side in ('left','right')})
 foot(m,0,0,5.2,7.3);band(m,0,0,5.2,7.3,3.70,.17);roof(m,0,0,5.2,7.3,3.8,2.15,'roof')
 rectangle(m,0,4.80,3.5,2.9,3.18,openings={'rear':[(0,.55,1.40,2.18,'pointed','window',.17)],'left':[(0,1.00,.57,1.55,'pointed','window',.12)],'right':[(0,1.00,.57,1.55,'pointed','window',.12)]})
 foot(m,0,4.8,3.5,2.9);roof(m,0,4.8,3.5,2.9,3.18,1.68,'roof')
 for s in (-1,1):
  for y in (-3.15,-1.2,1.25,3.15):stepped_buttress(m,s*2.6,y,s,2.85)
 # castle-scale towers avoided; 8.5 m parish belfry has separate moulded stories.
 o={f:[(0,6.1,1.02,1.56,'pointed','louvre',.14)] for f in ('front','rear','left','right')};o['front'] +=[(0,.12,1.15,2.28,'pointed','door',.20),(0,3.20,.60,1.33,'pointed','window',.13)]
 rectangle(m,0,-4.55,3.3,3.5,8.,openings=o);foot(m,0,-4.55,3.3,3.5)
 for z in [2.77,5.72,7.94]:band(m,0,-4.55,3.30,3.50,z,.16)
 for s in (-1,1):
  for y in [-5.98,-3.15]:stepped_buttress(m,s*1.65,y,s,3.15)
 m.box('Belfry flat roof',(0,-4.55,7.97),(3.10,3.30,.16),m.mat('roof',0));battlements(m,0,-4.55,3.30,3.50,8.05,n=5)
 # Threshold and steps confined to front entrance.
 for i in range(2):m.box('Entrance threshold',(0,-6.40-i*.18,.12-i*.045),(1.62+i*.14,.38,.24-i*.09),m.mat('dress',2))
 cross(m,0,6.22,4.92,.52);return m

def chapel():
 m=MeshParts('Civic - Wayside Chapel',222)
 o={'front':[(0,.11,1.00,2.05,'round','door',.16)],'rear':[(0,1.10,.64,1.30,'pointed','window',.12)],'left':[(0.65,1.18,.54,1.14,'round','window',.11)],'right':[(-.6,1.18,.54,1.14,'round','window',.11),(1.15,1.18,.48,.96,'round','window',.10)]}
 rectangle(m,0,0,3.2,4.9,2.57,openings=o,course=.27);foot(m,0,0,3.2,4.9);roof(m,0,0,3.2,4.9,2.57,1.72,'tile',over=.19)
 # small true open, stone bellcote at west gable, not a fully solid tower.
 base=(0,-2.46,0);facade(m,base,X,-Y,1.15,1.38,4.01,[(0,4.11,.54,1.02,'round','open',.11)],course=.22,depth=.35)
 # Bell suspended within the opening, axle and clapper.
 m.beam('Bellcote oak axle',(-.4,-2.54,4.97),(.4,-2.54,4.97),.09,.09,m.mat('timber',0))
 m.round('Bell', (0,-2.55,4.59),(0,-2.55,4.88),.17,.085,m.mat('bell'),12);m.round('Bell lip',(0,-2.55,4.56),(0,-2.55,4.61),.20,.16,m.mat('bell'),12);m.round('Bell clapper',(0,-2.55,4.51),(0,-2.55,4.61),.03,.026,m.mat('iron'),8)
 m.prism('Bellcote gabled coping',[(-.67,-2.48,5.35),(.67,-2.48,5.35),(0,-2.48,5.70)],Y,.51,m.mat('dress'));cross(m,0,-2.48,5.7,.50)
 m.box('Threshold',(0,-2.58,.075),(1.42,.51,.15),m.mat('dress'));return m

def hall():
 m=MeshParts('Civic - Guild Market Hall',333)
 w,d=6.7,8.5;h=2.78
 # Open undercroft for stalls and traffic. Discrete stone columns and
 # segmental arches with no central collision wall.
 for base,u,n,L,N in [((0,-d/2,0),X,-Y,w,3),((0,d/2,0),X,Y,w,3),((-w/2,0,0),Y,-X,d,4),((w/2,0,0),Y,X,d,4)]:
  pitch=L/N
  for i in range(N+1):
   t=-L/2+i*pitch
   # corner columns are shared geometrically (slightly inset relative face).
   m.box('Undercroft columns',at(base,u,n,t,.15,-.09),(.57,.60,.30),m.mat('dress',1),(u,n,Z));m.box('Undercroft columns',at(base,u,n,t,1.13,-.09),(.40,.50,1.76),m.mat('dress',2),(u,n,Z));m.box('Undercroft capitals',at(base,u,n,t,2.08,-.09),(.57,.61,.18),m.mat('dress',0),(u,n,Z))
   for zz in [.62,1.10,1.61]:m.box('Column joint courses',at(base,u,n,t,zz,-.09),(.415,.515,.025),m.mat('stone',1),(u,n,Z))
  for i in range(N):
   t=-L/2+(i+.5)*pitch;aw=pitch-.42
   # continuous narrow brick field above arch, shaped open silhouette.
   prof=arch_profile(aw,2.56,'pointed'=='pointed');op=(t,0,aw,2.56,'pointed')
   # masonry only above 1.99m, columns below; close arch decorative ring.
   # a lintel strip from arch apex to upper floor, with shaped spandrels.
   for j in range(3):
    zl=1.98+j*(h-1.98)/3;zh=zl+(h-1.98)/3
    ext=opening_extent(op,zl,zh)
    for a,b in split_intervals(t-pitch/2,t+pitch/2,[ext] if ext else []):
     if b-a>.02:m.box('Brick arch spandrels',at(base,u,n,(a+b)/2,(zl+zh)/2,-.09),(b-a,.48,zh-zl-.012),m.mat('brick'),(u,n,Z))
   # true jambs extend under columns horizontally but no opaque gate leaf.
   frame_shape(m,base,u,n,t,0,aw,2.56,'pointed','open',.125,'dress')
 m.box('Raised guild upper floor',(0,0,2.80),(w+.12,d+.12,.23),m.mat('timber',0));band(m,0,0,w,d,2.83,.18)
 op={side:[(t,3.33,1.02,1.65,'pointed','window',.16) for t in [-2.7,0,2.7]] for side in ['left','right']};op['right']=[(-2.70,2.94,1.10,2.04,'pointed','door',.15),(0,3.33,1.02,1.65,'pointed','window',.16),(2.7,3.33,1.02,1.65,'pointed','window',.16)]
 op['front']=[(0,3.30,2.02,1.80,'pointed','window',.16)];op['rear']=[(-1.45,3.35,.96,1.55,'pointed','window'),(1.45,3.35,.96,1.55,'pointed','window')]
 rectangle(m,0,0,w,d,2.75,2.90,op,'brick',.23);band(m,0,0,w,d,5.58,.18);roof(m,0,0,w,d,5.65,2.65,'tile','brick',.20)
 # Stepped brick gables as hallmark of town mercantile Gothic, below ridge.
 for sy in (-1,1):
  yy=sy*(d/2+.065)
  for s in (-1,1):
   for i in range(6):
    xx=s*(w/2-(i+.55)*w/12);zz=5.66+(i+.35)*2.65/6
    m.box('Stepped gable parapet',(xx,yy,zz),(.61,.43,.45),m.mat('brick',2));m.box('Stepped gable coping',(xx,yy,zz+.25),(.66,.49,.11),m.mat('dress',1))
  # small blind oculus with quatrefoil cross and cut ring.
  p=(0,yy,0);z=6.45
  m.round('Gable oculus',(0,yy,z),(0,yy+sy*.06,z),.38,.38,m.mat('dress',1),16);m.round('Gable oculus',(0,yy+sy*.07,z),(0,yy+sy*.10,z),.29,.29,m.mat('dark'),16)
  m.box('Gable oculus',(0,yy+sy*.13,z),(.08,.07,.53),m.mat('dress',0));m.box('Gable oculus',(0,yy+sy*.13,z),(.53,.07,.08),m.mat('dress',0))
 # external timber staircase along right wall, entry at upper floor, no floating stair.
 x=w/2+.78; ytop=-2.7;lowy=ytop+3.45;N=15
 for i in range(N):
  zz=2.90*(i+1)/N;yy=lowy-(i+.5)*3.45/N
  m.box('External hall stair treads',(x,yy,zz-.055),(1.15,.265,.11),m.mat('timber'))
 for s in (-1,1):
  xx=x+s*.48;m.beam('Hall stair stringers',(xx,lowy,.08),(xx,ytop,2.82),.14,.22,m.mat('timber',0));m.beam('Hall stair handrails',(xx,lowy,.90),(xx,ytop,3.8),.085,.11,m.mat('woodend',1))
  for i in range(0,N+1,3):yy=lowy-i*3.45/N;zz=2.9*i/N;m.box('Hall stair rail posts',(xx,yy,zz+.47),(.10,.10,.95),m.mat('timber',1))
 m.box('Upper door landing',(x,ytop-.15,2.85),(1.50,1.05,.14),m.mat('timber',1));m.beam('Landing diagonal support',(w/2-.03,ytop-.26,1.91),(x+.50,ytop-.26,2.78),.15,.17,m.mat('timber',0))
 return m

def gate():
 m=MeshParts('Civic - Town Gatehouse',444)
 # Gate tunnel: true 2.90 m width, 3.65 m head opening, minimum
 # 2.45 m rider clearance across the central ~2.6 m of the passage.
 # No floor plane or hidden solid box crosses the arch.
 d=4.2;gw=3.0;towerw=3.35;tw=3.72
 for sx in (-1,1):
  x=sx*(gw/2+towerw/2);o={f:[(0,4.5,.28,1.56,'pointed','window',.09)] for f in ('front','rear','left','right')};o['front'] +=[(0,1.35,.24,1.05,'rect','window',.07)]
  rectangle(m,x,0,towerw,tw,6.45,openings=o,course=.30);foot(m,x,0,towerw,tw);band(m,x,0,towerw,tw,3.8,.14);band(m,x,0,towerw,tw,6.36,.18)
  m.box('Tower roof walk',(x,0,6.40),(towerw-.24,tw-.24,.16),m.mat('stone',0));battlements(m,x,0,towerw,tw,6.5,n=5)
 # open passage through central bridge. Exact front/rear arch voids; use
 # wide masonry pillars attached to flanking towers, and upper walk.
 for sy in (-1,1):
  base=(0,sy*d/2,0);facade(m,base,X,Y*sy,gw+.65,5.75,0,[(0,0,2.88,3.65,'pointed','open',.23),(0,4.05,.34,1.2,'pointed','window',.09)],depth=.55)
 m.box('Gate passage ceiling',(0,0,3.81),(3.10,d,.26),m.mat('mortar'))
 for sx in (-1,1):m.box('Inner tunnel returns',(sx*1.52,0,1.90),(.25,d,3.8),m.mat('stone',0))
 # visible timber gate leaves are swung against outer face / side jambs, leaving opening.
 for sx in (-1,1):
  x=sx*1.40; yy=-1.52
  for i in range(7):m.box('Open oak gate leaves',(x,yy+(i+.5)*.23,1.21),(.13,.229,2.42),m.mat('timber'))
  for zz in [.35,1.12,2.03]:m.box('Gate ironwork',(x-sx*.03,yy+.80,zz),(.15,1.55,.09),m.mat('iron',0))
  m.beam('Gate braces',(x,yy+.03,.3),(x,yy+1.57,2.18),.10,.14,m.mat('woodend',1))
 m.box('Central upper walk',(0,0,5.71),(3.34,d-.15,.19),m.mat('stone',1));battlements(m,0,0,3.36,d,5.8,n=5)
 # short continuation walls either side demonstrate modular city wall fit.
 for sx in (-1,1):
  xx=sx*(gw/2+towerw+.88)
  for sy in (-1,1):facade(m,(xx,sy*.5,0),X,Y*sy,1.76,3.8,material='stone')
  m.box('Rampart walkway',(xx,0,3.82),(1.78,1.14,.20),m.mat('dress',1));
  for sy in (-1,1):
   for i in range(2):m.box('Curtain merlons',(xx+(i-.5)*.85,sy*.53,4.15),(.55,.35,.60),m.mat('stone',2))
 return m

def forge():
 m=MeshParts('Civic - Open Front Smithy',555)
 w,d,h=4.8,5.1,2.75
 # Stone fireproof rear wall; substantial rubble sleeper under timber
 # sides, open working bay with view to hearth, anvil and supplies.
 facade(m,(0,d/2,0),X,Y,w,h,openings=[(-1.3,1.45,.52,.62,'rect','window',.085)])
 facade(m,(-w/2,0,0),Y,-X,d,h,openings=[(1.0,1.35,.67,.85,'rect','window',.085)])
 facade(m,(w/2,.72,0),Y,X,d-1.44,h,material='stone',openings=[(0,1.42,.62,.75,'rect','window',.085)])
 # lower right wooden infill panel and open half entrance.
 for j in range(6):
  m.box('Weathered side plank screen',(w/2,-1.85+j*.24,1.05),(.12,.225,2.1),m.mat('timber'))
 # heavy mortised beam structure at open front; lean hood/awning.
 for x in [-2.4,.15,2.4]:
  m.box('Oak frame posts',(x,-d/2,.14),(.35,.34,.28),m.mat('dress',1));m.box('Oak frame posts',(x,-d/2,1.46),(.23,.23,2.66),m.mat('timber',0))
  if x!=.15:m.beam('Oak knee braces',(x,-d/2,1.84),(x+(-1 if x>0 else 1)*.86,-d/2,2.64),.16,.19,m.mat('woodend',1))
 m.box('Oak header',(0,-d/2,2.66),(w+.18,.28,.31),m.mat('timber',0)); roof(m,0,0,w,d,2.75,1.83,'tile','plaster',.30)
 # projecting covered workspace, deep enough for smith; pitched in Y.
 y0=-d/2;y1=y0-1.16;h0=2.57;h1=2.14
 for x in [-2.25,2.25]:
  m.box('Lean-to canopy supports',(x,y1,1.078),(.16,.18,2.16),m.mat('timber',1));m.beam('Lean-to support braces',(x,y1,1.55),(x,y0,2.52),.12,.13,m.mat('timber',0))
 slope=Vector((0,y1-y0,h1-h0));along=slope.normalized();normal=along.cross(X)
 for j in range(4):
  for i in range(15):m.box('Awning overlapping tiles',Vector((-w/2+(i+.5)*w/15,y0,h0))+along*((j+.5)*slope.length/4)+normal*.045,(w/15-.017,slope.length/4*1.09,.075),m.mat('tile'),(X,along,normal))
 # integral masonry hearth and actual chimney stack with capped hole.
 hx,hy=-1.45,1.32
 for i in range(3):m.box('Forge stone hearth',(hx,hy,.14+i*.25),(1.65,.99,.24),m.mat('stone',i))
 m.box('Fire iron grate',(hx,hy,.78),(1.21,.66,.08),m.mat('iron',1))
 for i in range(11):
  rr=.09+m.r.uniform(0,.045);m.round('Banked coals',(hx+m.r.uniform(-.45,.45),hy+m.r.uniform(-.25,.25),.80),(hx+m.r.uniform(-.45,.45),hy+m.r.uniform(-.25,.25),.88),rr,rr*.6,m.mat('soot'),6)
 # square tapered hood prism and slag stained brick chimney; front opening left exposed.
 m.prism('Forge smoke hood',[(hx-.91,hy-.46,1.70),(hx+.91,hy-.46,1.70),(hx+.40,hy-.46,2.66),(hx-.40,hy-.46,2.66)],Y,.95,m.mat('soot',0));
 rectangle(m,hx,hy,.78,.72,3.17,2.60,material='brick',course=.19)
 for sx in (-1,1):m.box('Chimney rim',(hx+sx*.37,hy,5.80),(.18,.93,.16),m.mat('dress',1))
 for sy in (-1,1):m.box('Chimney rim',(hx,hy+sy*.35,5.80),(.88,.18,.16),m.mat('dress',1))
 # visible anvil, proper horn and tapered waist on a chopping block.
 ax,ay=.9,-1.15;m.round('Anvil block',(ax,ay,0),(ax,ay,.68),.34,.32,m.mat('woodend',0),10)
 m.box('Anvil foot',(ax,ay,.73),(.49,.39,.11),m.mat('iron',0));m.box('Anvil waist',(ax,ay,.85),(.36,.20,.18),m.mat('iron',0));m.box('Anvil face',(ax,ay,1.00),(.68,.27,.12),m.mat('iron',1));m.round('Anvil horn',(ax-.25,ay,1.00),(ax-.64,ay,1.02),.14,.016,m.mat('iron',0),8)
 # workbench and hoop-held water tub within the shaded bay.
 for x in [.65,1.85]:m.box('Smith bench legs',(x,1.46,.52),(.11,.12,1.04),m.mat('timber'))
 m.box('Smith workbench',(1.25,1.46,1.06),(1.50,.66,.12),m.mat('woodend',1));
 tx,ty=1.5,.1
 for i in range(14):
  t=(i+.5)*2*pi/14;n=Vector((cos(t),sin(t),0));tangent=Vector((-sin(t),cos(t),0));m.box('Water quench tub',(tx+.31*n.x,ty+.31*n.y,.31),(.143,.063,.62),m.mat('timber'),(tangent,n,Z))
 for zz in [.16,.49]:
  for i in range(14):
   a=i*2*pi/14;b=(i+1)*2*pi/14;m.beam('Tub forged hoops',(tx+.35*cos(a),ty+.35*sin(a),zz),(tx+.35*cos(b),ty+.35*sin(b),zz),.04,.04,m.mat('iron',0))
 m.round('Tub water surface',(tx,ty,.49),(tx,ty,.51),.285,.285,m.mat('glass',0),14)
 # modest projecting blacksmith pictorial sign, no modern lettering.
 m.beam('Trade sign arm',(2.4,-d/2,2.44),(2.4,-d/2-.65,2.44),.10,.10,m.mat('timber',0)); m.box('Trade sign',(2.4,-d/2-.63,2.13),(.10,.43,.45),m.mat('timber',1));m.box('Trade sign',(2.33,-d/2-.63,2.18),(.05,.29,.082),m.mat('iron',1));m.box('Trade sign',(2.33,-d/2-.63,2.04),(.05,.15,.13),m.mat('iron',1))
 return m

def hospital():
 m=MeshParts('Civic - Almshouse and Infirmary',666)
 # Long low charitable range under one roof, central recessed pointed
 # portal, repeated modest rectangular ward windows, no modern signage.
 w,d,h=10.4,5.1,2.93
 openings={'front':[(-3.85,.12,.87,1.95,'round','door',.12),(0,.12,1.20,2.35,'pointed','door',.19),(3.85,.12,.87,1.95,'round','door',.12),(-2.20,1.24,.72,1.03,'rect','window',.1),(2.20,1.24,.72,1.03,'rect','window',.10)],'rear':[(v,1.02,.68,1.23,'pointed','window',.12) for v in [-4,-2,0,2,4]],'left':[(0,.96,.78,1.48,'pointed','window',.13)],'right':[(0,1.04,1.10,1.65,'pointed','window',.15)]}
 rectangle(m,0,0,w,d,h,openings=openings,course=.30);foot(m,0,0,w,d);band(m,0,0,w,d,2.85,.16)
 # ridge runs along the long frontage, not common gable-to-street silhouette.
 # Build the roof as a separate local part then rotate all its vertices.
 sub=MeshParts('Roof temporary',667); roof(sub,0,0,d,w,h,2.05,'roof','stone',.30)
 for grp,(v,f,c) in sub.parts.items():
  o=m.parts.setdefault(grp,([],[],[])); off=len(o[0]);o[0].extend([(-p[1],p[0],p[2]) for p in v]);o[1].extend([tuple(q+off for q in face) for face in f]);o[2].extend(c)
 # doorway's shallow gabled porch with stone side benches and carved cross.
 porch_w=2.18; cy=-d/2-.76
 for sx in (-1,1):
  xx=sx*porch_w/2;facade(m,(xx,cy,0),Y,X*sx,1.55,2.5,depth=.24,course=.26)
  m.box('Hospital porch bench',(sx*.74,cy,.48),(.34,1.23,.12),m.mat('dress',1));m.box('Hospital bench support',(sx*.81,cy,.22),(.25,.89,.45),m.mat('stone',1))
 # Front doorway genuinely open, flanked by masonry posts.
 facade(m,(0,cy-.77,0),X,-Y,porch_w,2.5,openings=[(0,.03,1.40,2.30,'pointed','open',.16)],depth=.26,course=.26)
 roof(m,0,cy,porch_w,1.72,2.5,1.03,'tile','stone',.17);cross(m,0,cy-.90,3.6,.6)
 # left and right porch steps; small planked shutters in side wards.
 for x in [-3.85,0,3.85]:m.box('Ward thresholds',(x,-d/2-.14 if x else cy-.87,.08),(1.08 if x else 1.65,.40,.16),m.mat('dress'))
 # side chapel fenestration, shallow attached buttress and relief devotional cross.
 for y in [-1.75,1.75]:stepped_buttress(m,w/2,y,1,2.32)
 m.box('Hospital gable devotional cross',(w/2+.065,0,3.66),(.09,.13,.73),m.mat('dress',0));m.box('Hospital gable devotional cross',(w/2+.065,0,3.82),(.09,.46,.12),m.mat('dress',0))
 for x,y in [(-3.2,.9),(3.6,.9)]:
  rectangle(m,x,y,.69,.66,1.98,3.80,material='stone',course=.24)
  for sx in (-1,1):m.box('Chimney rim',(x+sx*.31,y,5.85),(.15,.83,.14),m.mat('dress',1))
  for sy in (-1,1):m.box('Chimney rim',(x,y+sy*.30,5.85),(.82,.15,.14),m.mat('dress',1))
 return m

# Per-asset source scenes retain all mesh parts at the same local datum.
# Gallery contains collection instances; it is not the geometry to bake.
MODELS=[parish(),hall(),gate(),chapel(),forge(),hospital()]
COLS=[]; RECORDS=[]
for m in MODELS:
 m.name=m.name.replace('Civic - ','Civic_').replace(' ','_');col,dim=m.finish();COLS.append(col);RECORDS.append({'name':m.name,'collection':col.name,'dimensions_m':list(dim),'origin_m':[0,0,0],'instance_offset_m':[0,0,0],'front':'-Y','ground_z':0,'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects)})

# Human figure is a distinct QA-only collection; no art in its mesh is
# baked into a building. Height exactly 1.75 m, neutral reference stance.
r=MeshParts('QA Human 1m75',1234)
r.round('Leg',(0,-.08,.03),(-.08,0,.81),.072,.075,r.mat('timber',0),8);r.round('Leg',(.12,-.08,.03),(.08,0,.81),.072,.075,r.mat('timber',0),8)
r.box('Shoes',(-.08,-.06,.09),(.15,.28,.18),r.mat('dark'));r.box('Shoes',(.08,-.06,.09),(.15,.28,.18),r.mat('dark'))
r.round('Tunic', (0,0,.75),(0,0,1.36),.20,.225,r.mat('plaster',1),10);r.round('Neck',(0,0,1.35),(0,0,1.47),.071,.070,r.mat('woodend'),10);r.round('Head',(0,0,1.43),(0,0,1.74),.105,.085,r.mat('woodend',0),12)
for sx in (-1,1):r.round('Arms',(sx*.22,0,1.31),(sx*.28,-.015,.83),.06,.044,r.mat('plaster',1),8);r.round('Hands',(sx*.28,-.015,.83),(sx*.28,-.015,.75),.042,.043,r.mat('woodend'),8)
ref,rdim=r.finish();ref.asset_clear();ref.name='QA_Human_1m75';ref['dimensions_m']=[round(rdim[0],3),round(rdim[1],3),1.75];
# Correct final height, group assets preserve measured height; reference is separate.
scale=1.75/rdim[2]
for obj in ref.objects:
 for v in obj.data.vertices:v.co.z*=scale

# Shared QA-only camera lights. Orthographic, uniformly meter-aware.
def scene_setup(scene):
 scene.unit_settings.system='METRIC';scene.unit_settings.length_unit='METERS';scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_x=560;scene.render.resolution_y=480;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
 scene.world=bpy.data.worlds.new(scene.name+' QA World');scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.24,.225,.194,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.50
 scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast'

def qa_obj(scene,name,data,loc=(0,0,0)):
 obj=bpy.data.objects.new(name,data);scene.collection.objects.link(obj);obj.location=loc;return obj

def instance(scene,col,location):
 o=qa_obj(scene,col.name+' Instance',None,location);o.instance_type='COLLECTION';o.instance_collection=col;o.empty_display_type='PLAIN_AXES';return o

def stage_for(col,rec):
 sc=bpy.data.scenes.new(col.name+' Source');scene_setup(sc);sc.collection.children.link(col);w,d,h=rec['dimensions_m'];
 # human just outside main threshold and to its left, scaled correctly for all views.
 instance(sc,ref,(-w*.32,-d/2-1.05,0));
 # plane only in QA scene, not source collection. Huge neutral ground for orthographic silhouettes.
 me=bpy.data.meshes.new('QA Ground mesh');s=max(w,d,h)*4;me.from_pydata([(-s,-s,-.025),(s,-s,-.025),(s,s,-.025),(-s,s,-.025)],[],[(0,1,2,3)]);me.materials.append(MLIST[MATS['soil',0]]);qa_obj(sc,'QA Ground',me)
 for nam,pos,energy,size in [('Key',(-w*.65,-d*.75,max(h,4)*2.1),1800,8),('Rim',(w*.8,d*.7,max(h,4)*1.5),1200,6)]:
  ld=bpy.data.lights.new(nam,'AREA');ld.energy=energy*max(1,h/4);ld.shape='DISK';ld.size=max(size,h);lo=qa_obj(sc,nam,ld,pos);lo.rotation_euler=(Vector((0,0,h*.4))-lo.location).to_track_quat('-Z','Y').to_euler()
 cd=bpy.data.cameras.new('QA orthographic camera');cd.type='ORTHO';cam=qa_obj(sc,'QA orthographic camera',cd);sc.camera=cam;return sc

def aim(scene,rec,rear=False):
 w,d,h=rec['dimensions_m']; cam=scene.camera;center=Vector((0,-.4,h*.43));dr=Vector((1.05,-1.60,1.20) if not rear else (-1.20,1.65,1.10));cam.location=center+dr*max(w,d,h)*2;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler()
 # project all ground bbox corners and figure into camera axes, fit margin.
 q=cam.rotation_euler.to_quaternion();right=q@X;up=q@Y;pts=[Vector((x,y,z)) for x in (-w/2,w/2) for y in (-d/2-1.6,d/2) for z in (0,h)];ranges=[]
 for ax in [right,up]:
  vals=[p.dot(ax) for p in pts];ranges.append((min(vals),max(vals)))
 dx=(ranges[0][0]+ranges[0][1])/2-center.dot(right);dy=(ranges[1][0]+ranges[1][1])/2-center.dot(up);cam.location+=right*dx+up*dy
 cam.data.ortho_scale=max(ranges[0][1]-ranges[0][0],(ranges[1][1]-ranges[1][0])*scene.render.resolution_x/scene.render.resolution_y)*1.10

SCENES=[stage_for(c,r) for c,r in zip(COLS,RECORDS)]
gal=bpy.data.scenes.new('Civic Kit Overview');scene_setup(gal)
for i,c in enumerate(COLS):
 row,column=divmod(i,3);xx=(column-1)*15.;yy=row*17.;instance(gal,c,(xx,yy,0));w,d,h=RECORDS[i]['dimensions_m'];instance(gal,ref,(xx-w*.31,yy-d/2-1.2,0))
# Default asset scene has proper camera; overview gallery is for editing.
for sc,rec in zip(SCENES,RECORDS):aim(sc,rec)
bpy.context.window.scene=gal
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':
  a.spaces.active.region_3d.view_distance=43;a.spaces.active.region_3d.view_location=(0,8,2.6);a.spaces.active.region_3d.view_rotation=mathutils.Euler((math.radians(54),0,math.radians(34)),'XYZ').to_quaternion();a.spaces.active.shading.type='MATERIAL'
if not args.no_save:
 manifest={'scale':'1 BU = 1 metre','z_up':True,'front':'-Y','human_reference_m':1.75,'models':RECORDS}
 (ROOT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Civic Buildings.blend'),compress=True)
if args.render_dir:
 args.render_dir.mkdir(parents=True,exist_ok=True)
 for i,(sc,rec) in enumerate(zip(SCENES,RECORDS)):
  bpy.context.window.scene=sc
  for rear in [False,True]:
   aim(sc,rec,rear);sc.render.filepath=str(args.render_dir/f'{i:02d}-{("rear" if rear else "front")}.png');bpy.ops.render.render(write_still=True)
print('Civic source model audit:',json.dumps(RECORDS))
