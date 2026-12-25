"""Editable 1:1 late-medieval stone architecture kit. Blender 4.3+. Run:
blender -b -t 2 --python asset_sources/settlements/stone_architecture/build.py -- --render-dir /tmp/stone-preview
Only original geometry and materials, no image or external file dependency.
"""
from pathlib import Path
import bpy, math, mathutils, random, json, argparse, sys
from mathutils import Vector
from math import sin, cos, pi, sqrt, atan2

ROOT=Path(__file__).resolve().parent
P=argparse.ArgumentParser(); P.add_argument('--render-dir',type=Path); P.add_argument('--no-save',action='store_true'); P.add_argument('--only',default=''); args=P.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
# Several closely related cuts instead of unmotivated high-frequency hue noise.
PAL={
 'stone': ['685f50','74695a','7e7460','696253','867865','615d50','777264'],
 'dress': ['908370','807661','a49577'],
 'brick': ['704639','87553f','98614a','69483c','754f43','8b5945'],
 'mortar':['514e43'], 'timber':['47392a','5b4632','6d523a','554330'], 'woodend':['8c6a45','765739'],
 'plaster':['938773','b2a183','8c8770','a99c7f'], 'roof':['51564c','585d52','626457','484d46','606459'],
 'tile':['734a39','81523d','8b5a43','79503c','86573f'], 'iron':['4e4b45','635f58'],
 'dark':['222822','30312a'], 'glass':['2f4040','3c4941','544d38'], 'bell':['786b3f','85764b'],
 'soot':['3e3b32','35352e'], 'cross':['6e6347','827451'], 'soil':['524c40'], 'hearth':['ac6944','774431']}
MATS={}; MLIST=[]
def linear(v): return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4
def rgba(h): return (*[linear(int(h[i:i+2],16)/255) for i in (0,2,4)],1.)
for base,colors in PAL.items():
 for i,h in enumerate(colors):
  m=bpy.data.materials.new(f'Stone • {base} {i+1}'); c=rgba(h); m.diffuse_color=c; m.use_nodes=True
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
    wid=m.r.uniform(.29,.83) if material=='stone' else m.r.uniform(.26,.39)
    if j%2==0 and k==a:wid*=.66
    end=min(b,k+wid); gap=.022 if material=='stone' else .012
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
  m.prism('Gable masonry',[(x-w/2,yy,eave),(x+w/2,yy,eave),(x,yy,eave+rise)],Y,.32,m.mat('mortar'))
  # Each visible gable course follows the true sloped silhouette rather
  # than ending as a flat-painted triangular wall. Clip each rectangle
  # to the two raking planes; no overlapping tier slabs or black seams.
  rows=max(3,round(rise/.27)); pitch=rise/rows; slope=(w/2)/rise
  def clip(poly,sgn):
   q=[]
   for a,b in zip(poly,poly[1:]+poly[:1]):
    da=w/2-(sgn*a[0]+slope*a[1]); db=w/2-(sgn*b[0]+slope*b[1])
    if da>=0:q.append(a)
    if (da>=0)!=(db>=0):
     t=da/(da-db);q.append((a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1])))
   return q
  for j in range(rows):
   z0=j*pitch+.012;z1=(j+1)*pitch-.012;xx=-w/2
   while xx<w/2-.02:
    length=m.r.uniform(.34,.76)*(0.65 if j%2==0 and xx==-w/2 else 1);hi=min(w/2,xx+length)
    if hi-xx>.055:
     poly=clip(clip([(xx+.012,z0),(hi-.012,z0),(hi-.012,z1),(xx+.012,z1)],1),-1)
     if len(poly)>2:
      m.prism('Cut gable stone courses',[(x+a,yy+sign*.177,eave+b) for a,b in poly],Y,.034,m.mat(gable_material))
    xx=hi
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

# Geometry helpers above are adapted from the sibling civic library, with this
# kit's palette and scale. The models below are independently authored.
def quoins(m,x,y,w,d,h,z0=0):
    """Irregularly lapped cut blocks protecting the dressed corners."""
    rows=max(2,round(h/.30)); pitch=h/rows
    for j in range(rows):
        z=z0+(j+.5)*pitch
        for sx in (-1,1):
            for sy in (-1,1):
                X0=x+sx*w/2;Y0=y+sy*d/2
                a,b=(.46,.27) if (j+int(sx*sy>0))%2 else (.27,.46)
                # Front and side sill faces are coplanar to the rough courses,
                # except a modest dressing projection.
                m.box('Dressed corner quoins',(X0-sx*a/2,Y0+sy*.063,z),(a+.014,.16,pitch-.022),m.mat('dress'))
                m.box('Dressed corner quoins',(X0+sx*.063,Y0-sy*b/2,z),(.16,b+.014,pitch-.022),m.mat('dress'))

def roof_hip(m,x,y,w,d,eave,rise,material='roof',over=.20):
    hw=w/2+over; hd=d/2+over
    ridge=Vector((x,y,eave+rise))
    ends=[Vector((x+sx*hw,y+sy*hd,eave)) for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    for i,a in enumerate(ends):
        b=ends[(i+1)%4]
        ex=(b-a).normalized(); up=(ridge-(a+b)/2).normalized(); n=ex.cross(up)
        if n.z<0:n=-n
        m.prism('Hipped roof substrate',[a,b,ridge],n,.12,m.mat(material,0))
        length=(ridge-(a+b)/2).length
        rows=max(4,math.ceil(length/.25))
        for j in range(rows):
            t0=j/rows;t1=min(1.,(j+1.10)/rows)
            nseg=max(1,math.ceil((b-a).length*(1-t0)/.30))
            for k in range(nseg):
                f0=k/nseg+.02/nseg;f1=(k+1)/nseg-.02/nseg
                p0=a.lerp(b,f0).lerp(ridge,t0);p1=a.lerp(b,f1).lerp(ridge,t0)
                p2=a.lerp(b,f1).lerp(ridge,t1);p3=a.lerp(b,f0).lerp(ridge,t1)
                m.prism('Hand-cut overlapping slates',[p+n*.08 for p in ((p0,p1,p2) if t1==1. else (p0,p1,p2,p3))],n,.055,m.mat(material))
    for corner in ends:m.beam('Lead hip flashing',corner+Vector((0,0,.08)),ridge+Vector((0,0,.10)),.13,.13,m.mat('roof',0))

def radial_wedge(m,group,c,ri,ro,a,b,z0,z1,mat,segments=2):
    """Solid annular sector with genuinely curved exterior and open interior."""
    cx,cy=c
    angles=[a+(b-a)*i/segments for i in range(segments+1)]
    outer=[(cx+ro*cos(q),cy+ro*sin(q)) for q in angles]
    inner=[(cx+ri*cos(q),cy+ri*sin(q)) for q in reversed(angles)]
    ring=outer+inner; N=len(ring)
    verts=[(*p,z) for z in (z0,z1) for p in ring]
    m.add(group,verts,[tuple(range(N-1,-1,-1)),tuple(range(N,2*N))]+[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N)],mat)

def arc_diff(a,b):return abs(atan2(sin(a-b),cos(a-b)))

def circular_wall(m,c,r,h,z0=0,arc=(0,2*pi),depth=.62,slits=(),material='stone',course=.31):
    # True openings. Every slit is centered at its angular azimuth; the
    # staggered rows cut angular intervals before stone and core construction.
    a,b=arc; rows=max(2,round(h/course));rh=h/rows
    for j in range(rows):
        z=z0+j*rh; zz=z+rh
        holes=[]
        for ang,zs,sw,sh in slits:
            if z>=zs+sh or zz<=zs:continue
            for turn in [-2*pi,0,2*pi]:
                k=ang+turn
                # narrow slits as a linear width expressed in radians
                half=sw/(2*r)
                if k+half>a and k-half<b:holes.append((max(a,k-half),min(b,k+half)))
        for A,B in split_intervals(a,b,holes):
            if B-A<.003:continue
            # Core follows curvature and is distinct from exterior facing
            # stones; behind joints it reads as the darker mortar line.
            n=max(1,math.ceil((B-A)*r/.30))
            radial_wedge(m,'Radial structural masonry',c,r-depth,r,A,B,z,zz,m.mat('mortar'),n)
            t=A
            while t<B-.008:
                width=m.r.uniform(.36,.73)/r
                if j%2==0 and t==A:width*=.57
                end=min(B,t+width); gap=.012/r
                if end-t>gap*2:
                    radial_wedge(m,'Weathered radial facing stones',c,r-.06,r+.045+m.r.uniform(-.012,.025),t+gap,end-gap,z+.009,zz-.009,m.mat(material),max(1,math.ceil((end-t)*r/.19)))
                t=end

def ring_band(m,c,r,ri,z,height=.16,M='dress',arc=(0,2*pi)):
    a,b=arc;n=max(1,math.ceil((b-a)*r/.55))
    for j in range(n):
        t=a+(b-a)*j/n;tt=a+(b-a)*(j+1)/n
        radial_wedge(m,'Projecting moulded ring courses',c,ri,r,t+.003,tt-.003,z-height/2,z+height/2,m.mat(M),max(1,math.ceil((tt-t)*r/.17)))

def curved_arch(m,c,r,ang,z,w,h,purpose='window',trim=.12):
    # Local tangent spans the opening; dark recess remains under true cut
    # angular slit. Narrow apertures do not protrude from curved body.
    n=Vector((cos(ang),sin(ang),0)); u=Vector((-sin(ang),cos(ang),0)); base=Vector((*c,0))+n*r
    frame_shape(m,base,u,n,0,z,w,h,'round',purpose,trim)
    if purpose=='window':
        # Recessed broad panel side edges behind outer relief.
        m.box('Window recess backing',base-n*.29+Z*(z+h/2),(w+.11,.07,h+.07),m.mat('dark'),(u,n,Z))

def simple_portal(m,base,u,n,z,w,h,kind='round',purpose='door'):
    # Two distinct rings and bead moulding for old Romanesque entry.
    frame_shape(m,base,u,n,0,z,w,h,kind,purpose,.22)
    prof=arch_profile(w+.34,h+.18,kind!='round')
    outer=[(a*(w+.70)/(w+.34),b*(h+.16+.18)/(h+.18)) for a,b in prof]
    for i in range(1,len(prof)-1):
        a,b=prof[i],prof[i+1];c,d=outer[i+1],outer[i]
        m.prism('Outer moulded archivolt',[at(base,u,n,p[0],z+p[1],.12) for p in (a,b,c,d)],n,.18,m.mat('dress'))
    a,b=prof[-1],prof[0];c,d=outer[0],outer[-1]
    m.prism('Outer moulded archivolt',[at(base,u,n,p[0],z+p[1],.12) for p in (a,b,c,d)],n,.18,m.mat('dress'))
    for s in (-1,1):
        p=Vector(base)+u*s*(w/2+.24)+n*.16
        m.round('Portal engaged shafts',p+Z*(z+.05),p+Z*(z+h*.58),.075,.075,m.mat('dress'),8)
        m.box('Portal cushion capitals',p+Z*(z+h*.58),(.22,.23,.17),m.mat('dress'),(u,n,Z))

def cross_local(m,x,y,z,height=.7):
    cross(m,x,y,z,height,'cross')

def round_tower():
    m=MeshParts('Stone_Round_Wall_Tower',201)
    R=2.28; H=8.50
    # Footing and tapered lower batter, staged band, round coursing and
    # genuinely recessed defensible openings.
    ring_band(m,(0,0),R+.18,R-.64,.14,.28,'stone')
    circular_wall(m,(0,0),R,8.35,z0=.28,slits=[(-pi/2,.28,1.0,2.1),(0,3.8,.29,1.30),(pi,3.75,.28,1.25),(pi/2,5.1,.37,1.2),(-pi/2,6.1,.30,1.30)])
    for a,z,w,h,p in [(-pi/2,.28,1.,2.1,'door'),(0,3.8,.29,1.30,'window'),(pi,3.75,.28,1.25,'window'),(pi/2,5.1,.37,1.2,'window'),(-pi/2,6.1,.30,1.30,'window')]:
        curved_arch(m,(0,0),R,a,z,w,h,p,.14 if p=='door' else .08)
    ring_band(m,(0,0),R+.12,R-.62,3.12,.15)
    # Corbels under a projecting upper walk and solid waist-high parapet.
    for i in range(20):
        a=(i+.5)*2*pi/20;n=Vector((cos(a),sin(a),0));u=Vector((-sin(a),cos(a),0))
        for k in range(3):
            m.box('Corbelled parapet shoulders',n*(R+.03+k*.07)+Z*(7.94+k*.13),(.23,.24+k*.12,.16),m.mat('dress'),(u,n,Z))
    ring_band(m,(0,0),R+.31,R-.63,8.44,.26)
    m.round('Stone upper roof walk',(0,0,8.44),(0,0,8.60),R-.08,R-.08,m.mat('stone',0),48)
    circular_wall(m,(0,0),R+.25,.63,8.58,depth=.46,course=.30)
    for i in range(12):
        a=(i+.11)*2*pi/12;b=(i+.73)*2*pi/12
        radial_wedge(m,'Battlement merlons',(0,0),R-.20,R+.29,a,b,9.20,9.88,m.mat('stone',2),4)
        radial_wedge(m,'Dressed merlon coping',(0,0),R-.24,R+.34,a-.007,b+.007,9.87,10.00,m.mat('dress',1),4)
    for j in range(7):
        m.box('Oak roof stair hatch',(0,-.60+j*.14,8.63),(1.02,.135,.08),m.mat('timber'))
    for x in [-.42,.42]:
        m.box('Stair hatch straps',(x,-.18,8.68),(.07,1.01,.035),m.mat('iron',0))
    return m

def square_watch():
    m=MeshParts('Stone_Square_Watch_Tower',202)
    w,d,H=4.35,4.52,10.67
    o={f:[(-.74,4.1,.26,1.35,'rect','window',.075),(.78,7.1,.36,1.35,'pointed','window',.10)] for f in ('front','rear','left','right')}
    o['front']+=[(0,.15,1.05,2.42,'round','door',.19)]
    o['rear']=[(.3,1.70,.30,1.22,'rect','window'),(-.75,5.0,.37,1.25,'rect','window'),(.75,7.1,.32,1.32,'pointed','window')]
    rectangle(m,0,0,w,d,H,openings=o,course=.34)
    quoins(m,0,0,w,d,H)
    foot(m,0,0,w,d)
    for z in [3.15,6.40,10.20]:band(m,0,0,w,d,z,.15,'dress')
    # A stone corbelled parapet projects all around, without a sloping roof.
    for s in (-1,1):
        for j in range(8):
            t=(-.5+(j+.5)/8)*w
            for k in range(2):
                m.box('Upper stone corbels',(t,s*(d/2+.04+k*.085),9.98+.15*k),(.24,.25+.16*k,.18),m.mat('dress'))
                m.box('Upper stone corbels',(s*(w/2+.04+k*.085),t,9.98+.15*k),(.25+.16*k,.24,.18),m.mat('dress'))
    m.box('Stone tower roof walk',(0,0,10.57),(w+.18,d+.18,.20),m.mat('stone',0))
    pw,pd=w+.30,d+.30
    band(m,0,0,pw,pd,10.53,.20,'dress')
    # Non-overlapping parapet blocks: the tall crenels sit directly atop
    # their solid continuous waist-high base, rather than sharing a face
    # with it. Full corner piers are intentionally joined at their caps.
    basez=10.67; foot_h=.40; foot_top=basez+foot_h
    for sy in (-1,1):
        m.box('Solid stepped parapet base',(0,sy*pd/2,basez+foot_h/2),(pw+.34,.34,foot_h),m.mat('stone',1))
    for sx in (-1,1):
        m.box('Solid stepped parapet base',(sx*pw/2,0,basez+foot_h/2),(.34,pd-.34,foot_h),m.mat('stone',1))
    mh=.59
    for sx in (-1,1):
        for sy in (-1,1):
            m.box('Corner merlons',(sx*pw/2,sy*pd/2,foot_top+mh/2),(.36,.36,mh),m.mat('stone',2))
            m.box('Merlon stone coping',(sx*pw/2,sy*pd/2,foot_top+mh+.055),(.40,.40,.11),m.mat('dress',1))
    for sy in (-1,1):
        for i in range(1,6):
            xx=-pw/2+i*pw/6
            m.box('Crenellated merlons',(xx,sy*pd/2,foot_top+mh/2),(pw/6*.59,.34,mh),m.mat('stone',2))
            m.box('Merlon stone coping',(xx,sy*pd/2,foot_top+mh+.055),(pw/6*.66,.40,.11),m.mat('dress',1))
    for sx in (-1,1):
        for i in range(1,6):
            yy=-pd/2+i*pd/6
            m.box('Crenellated merlons',(sx*pw/2,yy,foot_top+mh/2),(.34,pd/6*.59,mh),m.mat('stone',2))
            m.box('Merlon stone coping',(sx*pw/2,yy,foot_top+mh+.055),(.40,pd/6*.66,.11),m.mat('dress',1))
    # Oak hatch and raised access step.
    m.box('Threshold',(0,-d/2-.17,.073),(1.43,.44,.146),m.mat('dress'))
    m.box('Roof access hatch',(0,-.25,10.70),(1.2,1.0,.14),m.mat('timber',0))
    return m

def curtain_segment(m,length=8.,centre=(0,0),front=(0,-1),parapet_start=True,parapet_end=True):
    n=Vector((*front,0));u=Vector((-n.y,n.x,0));base=Vector((*centre,0))
    # Exact module length along tangent; 1.24 m wall core thickness,
    # narrow continuous protected wall walk behind solid exterior parapet.
    # Half-depth cores from each side meet without coplanar exterior faces.
    for side in (-1,1):
        pos=base+n*(side*.57); wall(m,pos,u,n*side,length,0,4.05,depth=.57,course=.32)
    # Projecting foot and dressed walk stones. End faces are open connections.
    m.box('Foundation skirt',base+Z*.13,(length,1.33,.26),m.mat('dress',1),(u,n,Z))
    m.box('Continuous rampart walk',base+Z*4.05,(length,1.39,.16),m.mat('dress',0),(u,n,Z))
    # Rear parapet continuous and lower; external merlons rise with copings.
    m.box('Rear wall walk parapet',base-n*.48+Z*4.35,(length,.25,.49),m.mat('stone',1),(u,n,Z))
    m.box('Rear parapet coping',base-n*.48+Z*4.62,(length,.32,.11),m.mat('dress',0),(u,n,Z))
    m.box('Front parapet base',base+n*.49+Z*4.28,(length,.31,.36),m.mat('stone',1),(u,n,Z))
    count=round(length/.94)
    for i in range(count):
        t=-length/2+(i+.5)*length/count
        if not parapet_start and i==0:continue
        if not parapet_end and i==count-1:continue
        p=base+u*t+n*.49
        m.box('Outer crenellated merlons',p+Z*4.78,(length/count*.61,.35,.76),m.mat('stone',2),(u,n,Z))
        m.box('Outer merlon coping',p+Z*5.20,(length/count*.66,.43,.105),m.mat('dress'),(u,n,Z))

def straight_wall():
    m=MeshParts('Stone_Curtain_Straight',203)
    curtain_segment(m)
    return m

def short_wall():
    m=MeshParts('Stone_Curtain_Short',210)
    curtain_segment(m,4.)
    return m

def corner_wall():
    m=MeshParts('Stone_Curtain_Corner',204)
    # L-shape joins an east/west span to a north/south one. At intersection
    # both arms stop short of the tiny square corner pier, not co-planar overlap.
    # Exterior south and east faces meet at the outside corner.
    curtain_segment(m,3.43,(-2.39,0),(0,-1),parapet_end=False)
    curtain_segment(m,3.43,(0,2.39),(1,0),parapet_start=False)
    w=d=1.35
    rectangle(m,0,0,w,d,4.05,course=.31)
    m.box('Corner wall walk',(0,0,4.05),(1.37,1.37,.16),m.mat('dress',0))
    m.box('Corner pier parapet',(0,0,4.45),(1.25,1.25,.78),m.mat('stone',2))
    m.box('Corner pier coping',(0,0,4.89),(1.35,1.35,.13),m.mat('dress',0))
    return m

def postern_gate():
    m=MeshParts('Stone_Postern_Gate',205)
    w,d=6.10,3.12; clear=2.36; archh=3.19
    # Through passage with open gates swept against side walls.
    # Two side piers carry the upper guard chamber.
    pier=(w-clear)/2
    for s in (-1,1):
        x=s*(clear/2+pier/2)
        op={'front':[(0,1.27,.25,1.25,'rect','window',.08)],'rear':[(0,1.28,.25,1.15,'rect','window',.09)]}
        rectangle(m,x,0,pier,d,5.10,openings=op,course=.31)
        quoins(m,x,0,pier,d,5.10)
    # Only center span masonry, arch hole and guard room windows.
    for s in (-1,1):
        base=(0,s*d/2,0)
        facade(m,base,X,Y*s,clear+.08,5.10,0,[(0,0,clear-0.05,archh,'round','open',.21),(0,3.63,.65,1.08,'round','window',.11)],depth=.47)
    m.box('Arched passage ceiling',(0,0,3.30),(clear+.03,d-.04,.20),m.mat('stone',0))
    # The arch interior remains genuinely open. A few dark wall return
    # courses emphasize thickness but leave clearance for mounted travel.
    for s in (-1,1):
        m.box('Inner gateway rebates',(s*(clear/2-.025),0,1.23),(.10,d,2.46),m.mat('dress',1))
        for j in range(7):
            m.box('Swung oak passage leaves',(s*(clear/2-.095),-.80+j*.18,1.40),(.115,.176,2.58),m.mat('timber'))
        for z in (.52,1.48,2.38):m.box('Forged gate straps',(s*(clear/2-.165),-.25,z),(.038,1.30,.09),m.mat('iron'))
    # Upper room roof, continuous over portal and piers, orientation ridge X.
    # Use helper with transform of only newly-added roof geometry.
    old={g:len(v[0]) for g,v in m.parts.items()}
    roof(m,0,0,d,w,5.10,1.95,'roof','stone',.16)
    for g,(v,f,c) in m.parts.items():
        first=old.get(g,0)
        v[first:]=[(-y,x,z) for x,y,z in v[first:]]
    band(m,0,0,w,d,5.05,.17)
    m.box('Exterior stone threshold',(0,-d/2-.12,.026),(clear,.29,.052),m.mat('dress',1))
    return m

def stone_merchant():
    m=MeshParts('Stone_Merchant_House',206)
    w,d=5.28,7.30; e=6.72;rise=2.84
    # Two-storey stone chamber with large street-facing shop aperture, plain
    # stone side elevations where burgage neighbors may abut, and undercroft.
    o={'front':[(-.98,.20,1.50,2.27,'round','door',.17),(1.03,.86,1.46,1.49,'round','open',.14),(-1.22,3.72,1.04,1.84,'pointed','window',.15),(1.21,3.72,1.03,1.84,'pointed','window',.15)],
       'rear':[(-1.30,.24,1.02,2.12,'round','door',.16),(.93,1.33,.82,.96,'rect','window',.1),(-1.06,3.68,1.02,1.81,'pointed','window'),(1.05,3.68,1.02,1.81,'pointed','window')],
       'left':[(-1.78,1.48,.46,.74,'rect','window',.10),(1.87,3.74,.94,1.57,'pointed','window',.13)],
       'right':[(-1.8,1.48,.50,.82,'rect','window',.10),(1.85,3.75,.97,1.56,'pointed','window',.13)]}
    rectangle(m,0,0,w,d,e,openings=o,course=.28)
    quoins(m,0,0,w,d,e)
    foot(m,0,0,w,d);band(m,0,0,w,d,3.17,.145);band(m,0,0,w,d,6.63,.16)
    roof(m,0,0,w,d,e,rise,'tile','stone',.21)
    # Timber shuttered merchant's counter set at realistic 0.90 m height.
    sy=-d/2
    m.box('Oak shop counter',(1.03,sy-.16,.90),(1.63,.66,.15),m.mat('woodend',0))
    m.box('Counter interior patch',(1.03,sy+.40,1.68),(1.50,.10,1.48),m.mat('dark',0))
    for s in (-1,1):
        x=1.03+s*.75
        # Hinged upright folded shutters and small timber latch straps.
        for j in range(4):m.box('Open shop shutters',(x,sy-.13-j*.11,1.63),(.10,.10,1.40),m.mat('timber'))
        for z in [1.13,2.03]:m.box('Shop shutter strap hinge',(x+s*.015,sy-.29,z),(.13,.41,.075),m.mat('iron'))
    m.box('Door threshold',(-.98,sy-.17,.094),(1.77,.45,.188),m.mat('dress'))
    # Carved gable attic openings; placed on gable masonry surface, not
    # independent opaque plane. Pillared aperture is deliberately shallow.
    for s in (-1,1):
        y=s*(d/2+.19)
        n=Y*s
        # Stone trim and recessed dark slit over structural gable.
        frame_shape(m,(0,y,0),X,n,0,7.15,.66,1.17,'pointed','window',.13)
        m.prism('Attic shadow inset',[at((0,y,0),X,n,a,7.15+b,.015) for a,b in arch_profile(.62,1.10,True)],n,.04,m.mat('dark'))
        m.beam('Gable raking copings',(-w/2,y,e+.01),(0,y,e+rise+.01),.16,.22,m.mat('dress'));m.beam('Gable raking copings',(w/2,y,e+.01),(0,y,e+rise+.01),.16,.22,m.mat('dress'))
    # Limestone and brick chimney with open top.
    rectangle(m,-w/2+.48,1.89,.81,.76,2.12,e-.28,material='brick',course=.19)
    for sx in (-1,1):m.box('Chimney rim',(-w/2+.48+sx*.36,1.89,e+1.91),(.18,.90,.19),m.mat('dress',0))
    for sy1 in (-1,1):m.box('Chimney rim',(-w/2+.48,1.89+sy1*.36,e+1.91),(.91,.18,.19),m.mat('dress',0))
    return m

def storehouse():
    m=MeshParts('Stone_Granary_Storehouse',207)
    w,d,h=5.76,8.9,4.65
    o={'front':[(0,0.,2.00,2.22,'round','door',.18),(0,2.77,1.34,1.37,'rect','door',.15)],
       'rear':[(0,.16,1.06,2.08,'round','door',.12),(-1.50,3.02,.39,1.08,'rect','window',.09),(1.50,3.02,.39,1.08,'rect','window',.09)],
       'left':[(-3.10,1.38,.32,.83,'rect','window',.075),(.10,1.40,.33,.79,'rect','window',.075),(2.87,1.38,.32,.85,'rect','window',.075),(-2.8,3.47,.40,.73,'rect','window',.07),(2.78,3.52,.40,.73,'rect','window',.07)],
       'right':[(-2.8,.20,1.57,2.17,'round','door',.16),(.40,1.28,.38,.84,'rect','window',.08),(3.10,1.29,.33,.83,'rect','window',.08),(-.2,3.47,.38,.78,'rect','window',.075),(2.9,3.48,.38,.78,'rect','window',.075)]}
    rectangle(m,0,0,w,d,h,openings=o,course=.32)
    quoins(m,0,0,w,d,h);foot(m,0,0,w,d);band(m,0,0,w,d,2.56,.12)
    roof(m,0,0,w,d,h,2.45,'roof','stone',.24)
    # Real external loading hoist with joined bracket and hanging ring, only
    # protrusion at upper loading hatch. Door threshold broad enough for cart.
    sy=-d/2
    m.box('Loading sill',(0,sy-.12,2.74),(1.60,.48,.16),m.mat('dress',1))
    m.beam('Oak hoist projecting head',(0,sy+.14,4.82),(0,sy-1.10,4.82),.24,.25,m.mat('timber',0))
    m.beam('Hoist diagonal brace',(0,sy+.05,4.14),(0,sy-.91,4.73),.16,.17,m.mat('woodend',1))
    m.round('Hoist pulley axle',(-.16,sy-.93,4.77),(.16,sy-.93,4.77),.13,.13,m.mat('woodend'),12)
    m.beam('Suspended hemp rope',(0,sy-.94,4.77),(0,sy-.94,3.47),.034,.034,m.mat('woodend',0))
    # Ship-style hand-forged hook geometry rather than a random pixel.
    for j in range(8):
        a=j*pi/8;b=(j+1)*pi/8
        m.beam('Hoist hook',(.0+.095*cos(a),sy-.94,3.43-.095*sin(a)),(.0+.095*cos(b),sy-.94,3.43-.095*sin(b)),.045,.045,m.mat('iron'))
    m.box('Broad wagon threshold',(0,sy-.16,.08),(2.40,.58,.16),m.mat('dress'))
    return m

def roman_church():
    m=MeshParts('Stone_Romanesque_Church',208)
    # Older Norman/Romanesque nave, rounded apse, thick wall and lower
    # round-headed windows; separate character from later Gothic cathedral.
    w,d,h=6.35,8.20,5.04
    o={s:[(t,2.56,.77,1.68,'round','window',.15) for t in (-2.70,0,2.70)] for s in ('left','right')}
    rectangle(m,0,.0,w,d,h,openings=o,course=.30)
    quoins(m,0,0,w,d,h);foot(m,0,0,w,d)
    roof(m,0,0,w,d,h,2.48,'roof','stone',.20)
    # Blind pilaster strips and dressed corbel table support the eaves.
    for sx in (-1,1):
        for y in (-3.82,-1.62,1.63,3.80):stepped_buttress(m,sx*w/2,y,sx,4.12)
        for j in range(21):
            y=-3.85+j*.385
            m.box('Eaves corbel table',(sx*(w/2+.055),y,4.81),(.25,.20,.27),m.mat('dress'))
    band(m,0,0,w,d,4.91,.16)
    # West tower against nave with a round portal, staged square belfry,
    # Romanesque coupled round apertures and low pyramidal slate cap.
    tw,td=3.67,3.78;ty=-4.95; th=8.15
    op={f:[(-.64,6.30,.66,1.43,'round','louvre',.14),(.64,6.30,.66,1.43,'round','louvre',.14)] for f in ('front','rear','left','right')}
    op['front']+=[(0,.15,1.36,2.41,'round','door',.17),(0,3.67,.67,1.31,'round','window',.11)]
    rectangle(m,0,ty,tw,td,th,openings=op,course=.30)
    quoins(m,0,ty,tw,td,th);foot(m,0,ty,tw,td)
    simple_portal(m,(0,ty-td/2,0),X,-Y,.15,1.34,2.41)
    for zz in [3.21,6.0,8.08]:band(m,0,ty,tw,td,zz,.17)
    roof_hip(m,0,ty,tw,td,th,1.78,'roof',.17)
    cross_local(m,0,ty,9.94,.60)
    # Narrow chancel with semicircular apse, true radial cut stones and a
    # lower conical half roof distinct from the main nave.
    cw,cd,ch=4.32,2.10,3.78;cy=5.00
    oo={s:[(0,1.63,.54,1.29,'round','window',.10)] for s in ('left','right')}
    rectangle(m,0,cy,cw,cd,ch,openings=oo,course=.28)
    foot(m,0,cy,cw,cd);roof(m,0,cy,cw,cd,ch,1.72,'roof','stone',.13)
    R=cw/2; ay=cy+cd/2
    az=[.22*pi,.50*pi,.78*pi]
    circular_wall(m,(0,ay),R,ch,z0=0,arc=(0,pi),slits=[(a,1.63,.59,1.37) for a in az],course=.27)
    for a in az:curved_arch(m,(0,ay),R,a,1.63,.59,1.37,'window',.12)
    ring_band(m,(0,ay),R+.11,R-.55,.13,.25,'dress',(0,pi))
    ring_band(m,(0,ay),R+.12,R-.45,3.68,.17,'dress',(0,pi))
    # Conical half roof using staggered wedge slate courses tapering to ridge.
    e=ch;rise=1.72; rr=R+.17
    for j in range(11):
        t0=j/11;t1=min(1,(j+1.10)/11); r0=rr*(1-t0);r1=rr*(1-t1);z0=e+rise*t0;z1=e+rise*t1
        n=max(2,math.ceil(pi*r0/.27))
        for k in range(n):
            a=pi*(k+.015)/n;b=pi*(k+.985)/n
            p=[(r0*cos(a),ay+r0*sin(a),z0),(r0*cos(b),ay+r0*sin(b),z0),(r1*cos(b),ay+r1*sin(b),z1),(r1*cos(a),ay+r1*sin(a),z1)]
            norm=(Vector(p[1])-Vector(p[0])).cross(Vector(p[3])-Vector(p[0])).normalized()
            if norm.z<0:norm=-norm
            m.prism('Apsidal slate courses',[Vector(v)+norm*.045 for v in (p[:3] if r1==0 else p)],norm,.085,m.mat('roof'))
    m.box('West threshold step',(0,ty-td/2-.24,.11),(1.91,.55,.22),m.mat('dress',1))
    return m

def bell_tower():
    m=MeshParts('Stone_Bell_Tower',209)
    w,d=3.80,3.80; H=8.76
    op={f:[(0,6.73,1.55,1.72,'pointed','open',.18)] for f in ('front','rear','left','right')}
    op['front'] +=[(0,.15,1.02,2.28,'pointed','door',.15),(0,3.83,.54,1.42,'pointed','window',.10)]
    for s in ('rear','left','right'):op[s] +=[(0,3.18,.32,1.25,'rect','window',.09)]
    rectangle(m,0,0,w,d,H,openings=op,course=.30)
    quoins(m,0,0,w,d,H)
    foot(m,0,0,w,d)
    for z in [3.03,6.30,8.68]:band(m,0,0,w,d,z,.16)
    # Open belfry with visible timber frame and suspended cast-metal bell.
    m.box('Belfry floor',(0,0,6.63),(w-.38,d-.38,.20),m.mat('timber',1))
    for sx in (-1,1):
        m.box('Oak bell frame',(sx*.83,0,7.45),(.16,.18,1.64),m.mat('timber',0))
        m.beam('Belfry diagonal braces',(sx*.83,-.64,6.81),(sx*.83,.57,8.19),.14,.14,m.mat('timber'))
    m.beam('Bell yoke',(-.94,0,8.02),(.94,0,8.02),.20,.24,m.mat('woodend',0))
    m.round('Bronze bell crown',(0,0,7.72),(0,0,8.01),.29,.16,m.mat('bell',1),20)
    m.round('Bronze bell skirt',(0,0,7.11),(0,0,7.74),.61,.29,m.mat('bell',0),20)
    m.round('Bell lip',(0,0,7.06),(0,0,7.15),.66,.61,m.mat('bell',1),20)
    m.round('Bell clapper',(0,0,6.93),(0,0,7.15),.06,.08,m.mat('iron',0),12)
    roof_hip(m,0,0,w,d,H,2.78,'roof',.20)
    cross_local(m,0,0,11.50,.65)
    return m

def create_scene(name):
    sc=bpy.data.scenes.new(name);sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
    return sc

def point_at(o,p):
    o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()

def stage(sc,center,size,az=-pi/4,el=math.radians(30)):
    # Actual source review renders only. Materials are not altered for baking.
    w=bpy.data.worlds.new(sc.name+' • soft sky');w.use_nodes=True; bg=w.node_tree.nodes.get('Background');bg.inputs[0].default_value=(.29,.30,.29,1);bg.inputs[1].default_value=.65;sc.world=w
    cam=bpy.data.cameras.new(sc.name+' camera');cam.type='ORTHO';c=bpy.data.objects.new(cam.name,cam);sc.collection.objects.link(c)
    ref=Vector(center);c.location=ref+Vector((sin(az)*cos(el),-cos(az)*cos(el),sin(el)))*max(20,size*2);point_at(c,ref);cam.ortho_scale=size;sc.camera=c
    for name,power,sz,xyz in [('Key',3200*max(1,(size/14)**2),max(5,size*.55),(-.45,-.75,1.10)),('Fill',1250*max(1,(size/14)**2),max(4,size*.60),(.52,.75,.75))]:
        dat=bpy.data.lights.new(sc.name+' '+name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=sz;o=bpy.data.objects.new(dat.name,dat);sc.collection.objects.link(o);o.location=ref+Vector(xyz)*max(8,size*.85);point_at(o,ref)
    sc.render.engine='CYCLES';sc.cycles.samples=10;sc.cycles.use_denoising=False;sc.render.resolution_x=720;sc.render.resolution_y=720;sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG';sc.render.film_transparent=False;sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'

def plane(sc,size=30,c=(0,0,-.025)):
    mesh=bpy.data.meshes.new(sc.name+' ground');L=size/2;mesh.from_pydata([(-L,-L,0),(L,-L,0),(L,L,0),(-L,L,0)],[],[(0,1,2,3)]);mesh.update();o=bpy.data.objects.new('Neutral review ground',mesh);sc.collection.objects.link(o);o.location=c
    ma=bpy.data.materials.get('Review ground') or bpy.data.materials.new('Review ground');ma.diffuse_color=(.17,.16,.13,1);ma.use_nodes=True;ma.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.17,.16,.13,1);mesh.materials.append(ma)

def metric_witness(sc,x,y):
    # A neutral human at 1.75 m; separate from source asset, never bakes.
    m=MeshParts('Scale witness',99)
    mat=m.mat('woodend',1)
    m.round('Head',(0,0,1.48),(0,0,1.75),.096,.081,mat,12)
    m.round('Body',(0,0,.83),(0,0,1.49),.17,.16,mat,12)
    for s in (-1,1):
        m.beam('Legs',(s*.078,0,.83),(s*.085,0,.12),.12,.13,mat)
        m.box('Shoes',(s*.085,-.055,.065),(.14,.28,.13),mat)
        m.beam('Arms',(s*.175,0,1.39),(s*.235,-.035,.85),.10,.10,mat)
    for grp,(v,f,c) in m.parts.items():
        mesh=bpy.data.meshes.new('Scale '+grp);mesh.from_pydata(v,[],f);mesh.update();mesh.materials.append(MLIST[mat]);o=bpy.data.objects.new('Scale '+grp,mesh);sc.collection.objects.link(o);o.location=(x,y,0)

def instantiate(sc,col,name,pos):
    o=bpy.data.objects.new(name,None);o.instance_type='COLLECTION';o.instance_collection=col;o.location=pos;sc.collection.objects.link(o);return o

def bounds(col):
    allv=[]
    for o in col.all_objects:
        if o.type=='MESH':
            allv += [o.matrix_world@Vector(v) for v in o.bound_box]
    return [[round(min(v[i] for v in allv),6) for i in range(3)], [round(max(v[i] for v in allv),6) for i in range(3)]]

builders=[round_tower,square_watch,straight_wall,short_wall,corner_wall,postern_gate,stone_merchant,storehouse,roman_church,bell_tower]
desc=[
 ('Round mural tower','A tapered round stone city-defense tower with recessed apertures, corbelled roof walk and radial battlements.'),
 ('Square watch tower','A tall square, quoined watch tower with staged masonry and open roof parapet.'),
 ('Straight curtain wall','Nominal 8 m masonry curtain segment with asymmetric crenels and low inner parapet.'),
 ('Short curtain wall','Exact 4 m matching curtain section for gate and tower joins.'),
 ('L curtain corner','Right-angle connection with a solid corner pier and continuous wall walk.'),
 ('Postern gate','Compact roofed stone gatehouse with a genuinely open arched passage and swung gates.'),
 ('Stone merchant house','Narrow stone shop-house, vaulted-undercroft vocabulary, shuttered counter and two upper pointed windows.'),
 ('Stone storehouse','Rubble warehouse inspired by medieval port granaries, with large doors, ventilation and a loading hoist.'),
 ('Romanesque parish church','Older rounded-arched church with nave, square pyramid-roofed belfry and semicircular chancel apse.'),
 ('Town bell tower','Freestanding high civic belfry with an open bell stage and steep slate hip roof.')
]
manifest={'units':'metres','front':'-Y','up':'+Z','pivot':'local origin centered in complete bounds, ground Z=0','models':[]}
scenes=[]
for b,(title,description) in zip(builders,desc):
    if args.only and args.only not in b.__name__:continue
    m=b();col,d=m.finish();col.asset_data.description=description
    lo,hi=bounds(col)
    sc=create_scene(title+' — Source');sc.collection.children.link(col)
    metric_witness(sc,lo[0]-.85,lo[1]-.25);plane(sc,max(20,max(d)*2.0))
    stage(sc,(0,0,d[2]*.43),max(d)*1.48+1.0,math.radians(-38))
    # Geometry is original local, all dimensions reflect actual mesh extents.
    row={'asset_collection':col.name,'name':col.name,'collection':col.name,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],'description':description,'local_min_m':lo,'local_max_m':hi,'dimensions_m':[round(hi[i]-lo[i],6) for i in range(3)],'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects if o.type=='MESH'),'faces':sum(len(o.data.polygons) for o in col.objects if o.type=='MESH'),'materials':sorted({mat.name for o in col.objects if o.type=='MESH' for mat in o.data.materials})}
    if col.name in ('Stone_Curtain_Straight','Stone_Curtain_Short'):
        half=4 if col.name.endswith('Straight') else 2
        row['join_centres_m']=[[-half,0,0],[half,0,0]];row['walk_top_z_m']=4.13
    if col.name=='Stone_Curtain_Corner':
        # Nominal uncentered joins are (-4.105,0),(0,4.105).
        # MeshParts centering is tracked by raw bounds for exact actual joins.
        raw=[v for part in m.parts.values() for v in part[0]]
        cx=(min(v[0] for v in raw)+max(v[0] for v in raw))/2;cy=(min(v[1] for v in raw)+max(v[1] for v in raw))/2
        row['join_centres_m']=[[-4.105-cx,-cy,0],[-cx,4.105-cy,0]];row['walk_top_z_m']=4.13
    if col.name=='Stone_Postern_Gate':row['clear_passage_m']=[1.80,2.52]
    manifest['models'].append(row);scenes.append((sc,col,d))
    print('MODEL',col.name,d,'objects',row['objects'],'vertices',row['vertices'],flush=True)
gallery=create_scene('Stone Architecture — Overview')
n=len(scenes);step=15.;nx=4
for i,(_sc,col,dim) in enumerate(scenes):
    x=(i%nx-(nx-1)/2)*step;y=(i//nx-(math.ceil(n/nx)-1)/2)*step
    instantiate(gallery,col,col.name,(x,y,0))
    metric_witness(gallery,x-dim[0]/2-.8,y-dim[1]/2-.2)
plane(gallery,80)
stage(gallery,(0,0,4),67,math.radians(-30),math.radians(35))
gallery.render.resolution_x=1450;gallery.render.resolution_y=1400
bpy.context.window.scene=gallery
if not args.no_save:
    # Remove factory scene only after linking gallery as active.
    for s in list(bpy.data.scenes):
        if s not in [gallery,*[a[0] for a in scenes]]:bpy.data.scenes.remove(s)
    (ROOT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Stone Architecture.blend'),compress=True)
if args.render_dir:
    args.render_dir.mkdir(parents=True,exist_ok=True)
    for sc,col,d in scenes:
        for label,az in [('front',math.radians(-38)),('rear',math.radians(142))]:
            ref=Vector((0,0,d[2]*.43));s=max(d)*1.48+1.0;el=math.radians(30)
            sc.camera.location=ref+Vector((sin(az)*cos(el),-cos(az)*cos(el),sin(el)))*max(20,s*2);point_at(sc.camera,ref)
            sc.render.filepath=str(args.render_dir/(col.name+'_'+label+'.png'))
            bpy.ops.render.render(write_still=True,scene=sc.name)
