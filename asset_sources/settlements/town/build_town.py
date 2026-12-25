"""Build original late-medieval urban exterior mesh kit (Blender 4.3+).
Run: blender -b -t 2 -P build_town.py -- --output /path/town.blend [--preview /tmp/town-preview]
All dimensions metres; front -Y, ground Z=0, collection local origin footprint centre.
"""
import argparse, json, math, random, sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

args=argparse.ArgumentParser(); args.add_argument('--output',type=Path,default=Path(__file__).with_name('Town Buildings.blend'));args.add_argument('--preview',type=Path);cfg=args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS={}; rng=random.Random(44)
def lin(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
def mat(name,hexcol, rough=.88, noise=.075):
 rgb=tuple(lin(int(hexcol[i:i+2],16)/255) for i in (0,2,4)); m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.roughness=rough;m.use_nodes=True
 n=m.node_tree.nodes; l=m.node_tree.links; bs=n.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*rgb,1);bs.inputs['Roughness'].default_value=rough
 if noise:
  tex=n.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=10.;tex.inputs['Detail'].default_value=2.
  co=n.new('ShaderNodeTexCoord');l.new(co.outputs['Object'],tex.inputs['Vector']);r=n.new('ShaderNodeValToRGB');r.color_ramp.elements[0].position=.2;r.color_ramp.elements[1].position=.8
  r.color_ramp.elements[0].color=(*(v*(1-noise*2) for v in rgb),1);r.color_ramp.elements[1].color=(*(min(1,v*(1+noise*2)) for v in rgb),1);l.new(tex.outputs['Fac'],r.inputs[0]);l.new(r.outputs['Color'],bs.inputs['Base Color'])
  bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.11;bump.inputs['Distance'].default_value=.025;l.new(tex.outputs['Fac'],bump.inputs['Height']);l.new(bump.outputs['Normal'],bs.inputs['Normal'])
 MATS[name]=m;return name
for name,col in [('Oak.Dark','45382a'),('Oak.Worn','69513a'),('Oak.Peg','846c49'),('Oak.End','56462e'),('Plaster.Bone','b0a387'),('Plaster.Gold','a59972'),('Plaster.Grey','8a907e'),('Plaster.Ochre','a77a57'),('Plaster.Patch','817662'),('Plaster.Chalk','bcb194'),('Brick.Mortar','71614d'),('Stone.Mortar','5b5c4d'),('Stone.Light','b1aa8d'),('Iron','34342e'),('Recess','292923'),('Glass','657568'),('Lead','514b37'),('Sign.Red','705044'),('Cloth.Faded','8f826b'),('Soot','534b3a'),('Human.Cloth','775247'),('Human.Skin','b19b7c'),('Human.Legs','50493a'),('Ground','726956')]:mat(name,col)
for prefix,colors in [('Tile.Rust',['8b5544','925b49','855244','9d6551','765044','805749']),('Tile.Dark',['716354','766757','675b50','806d58','63594e','817565']),('Tile.Olive',['797761','666c59','8a8064','706b58','857960']),('Stone',['77776c','898676','99947e','868a76','727767','9d9a85']),('Brick',['88513f','9a614a','8a5a46','a66a50','97533d','7b4a3c'])]:
 for i,c in enumerate(colors):mat(f'{prefix}.{i}',c)
def choice(prefix):return rng.choice([n for n in MATS if n.startswith(prefix+'.') and n.split('.')[-1].isdigit()])
def wood():return rng.choices(['Oak.Dark','Oak.Worn','Oak.End'],[.6,.24,.16])[0]

class Builder:
 def __init__(self,col):self.col=col;self.groups={}
 def poly(self,g,verts,faces,m):
  vs,fs,ms=self.groups.setdefault(g,([],[],[])); off=len(vs);vs.extend(tuple(p) for p in verts);fs.extend(tuple(off+i for i in f) for f in faces);ms.extend([m]*len(faces))
 def box(self,g,center,dims,m, basis=None):
  if min(dims)<=0:return
  c=Vector(center);axes=[Vector(x) for x in basis] if basis else [Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1))]
  vs=[c+sum((axis*dims[j]*s[j]*.5 for j,axis in enumerate(axes)),Vector((0,0,0))) for s in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
  self.poly(g,vs,[(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)],m)
 def beam(self,g,a,b,w,d,m):
  a,b=Vector(a),Vector(b); axis=(b-a).normalized();q=Vector((0,1,0)) if abs(axis.y)<.9 else Vector((1,0,0));h=axis.cross(q).normalized();q=h.cross(axis).normalized();self.box(g,(a+b)*.5,(w,d,(b-a).length),m,(h,q,axis))
 def prism(self,g,xy,z0,z1,m):
  n=len(xy);v=[(*p,z) for z in [z0,z1] for p in xy];f=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)];self.poly(g,v,f,m)
 def ring(self,g,c,r1,r2,z0,z1,m,n=12):
  vs=[]
  for z in [z0,z1]:
   for r in [r1,r2]:vs.extend([(c[0]+r*math.cos(2*math.pi*i/n),c[1]+r*math.sin(2*math.pi*i/n),z) for i in range(n)])
  fs=[]
  for i in range(n):j=(i+1)%n;fs.extend([(i,j,j+2*n,i+2*n),(n+j,n+i,n+i+2*n,n+j+2*n),(i+n,j+n,j,i),(i+2*n,j+2*n,j+3*n,i+3*n)])
  self.poly(g,vs,fs,m)
 def flush(self):
  for name,(v,f,ms) in self.groups.items():
   mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update(); obj=bpy.data.objects.new(name,mesh); self.col.objects.link(obj)
   used=list(dict.fromkeys(ms)); [obj.data.materials.append(MATS[m]) for m in used];index={m:i for i,m in enumerate(used)}
   for p,m in zip(mesh.polygons,ms):p.material_index=index[m]
   # Geometry is assembled in several mirrored local frames. Orient every
   # disconnected solid consistently for future material/light sprite bakes.
   bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free();mesh.update()

def face(side,cx,cy,w,d):
 # Horizontal direction viewed from the exterior, inward positive depth? N outward.
 if side=='front':return Vector((cx,cy-d/2,0)),Vector((1,0,0)),Vector((0,-1,0)),w
 if side=='back':return Vector((cx,cy+d/2,0)),Vector((-1,0,0)),Vector((0,1,0)),w
 if side=='left':return Vector((cx-w/2,cy,0)),Vector((0,-1,0)),Vector((-1,0,0)),d
 return Vector((cx+w/2,cy,0)),Vector((0,1,0)),Vector((1,0,0)),d
Z=Vector((0,0,1))
def local(O,U,N,u,z,p=0):return O+U*u+Z*z+N*p
def onbox(b,g,O,U,N,u,z,ww,hh,prof,dep,m):b.box(g,local(O,U,N,u,z,dep),(ww,prof,hh),m,(U,N,Z))
def member(b,side,O,U,N,u0,z0,u1,z1,width=.15,depth=.14):
 a,c=local(O,U,N,u0,z0,.055),local(O,U,N,u1,z1,.055); axis=(c-a).normalized(); across=N.cross(axis).normalized();b.box('02 • Structural carpentry',(a+c)*.5,(width,depth,(c-a).length),wood(),(across,N,axis))
 if (c-a).length>.7:
  for frac in [.08,.92]:
   p=a.lerp(c,frac)+N*depth*.51;b.box('03 • Joinery pegs',p,(.038,.017,.041),'Oak.Peg',(U,N,Z))

def wall(b,side,cx,cy,w,d,z0,z1,style,openings,plaster='Plaster.Bone',frame='regular',brick='Brick'):
 O,U,N,L=face(side,cx,cy,w,d);half=L/2;dh=z1-z0;ox=[]
 # Each opening = (kind, centre-u, base-z, width, height). Carve true recess holes.
 for kind,u,z,ww,hh in openings:ox.append((u-ww/2,u+ww/2,z,z+hh))
 xs=sorted(set([-half,half]+[v for k in ox for v in k[:2] if -half<v<half]));zs=sorted(set([z0,z1]+[v for k in ox for v in k[2:] if z0<v<z1]))
 def inhole(u,z):return any(a<u<c and v<z<t for a,c,v,t in ox)
 for a,c in zip(xs,xs[1:]):
  for v,t in zip(zs,zs[1:]):
   if inhole((a+c)*.5,(v+t)*.5):continue
   m=plaster if style=='timber' else brick+'.Mortar';onbox(b,'01 • Infill and masonry cores',O,U,N,(a+c)*.5,(v+t)*.5,c-a,t-v,.18,-.087,m)
 if style=='masonry':
  # Brick bond / rubble: true individual facets & recessed lime joints.
  h=.185 if brick=='Brick' else .32; row=0;z=z0
  while z<z1-.05:
   top=min(z1,z+h*(rng.uniform(.83,1.22) if brick=='Stone' else 1));j=-half-(.21 if row%2 else 0)
   while j<half:
    wide=rng.uniform(.31,.51) if brick=='Stone' else .40
    a,c=max(j,-half),min(j+wide,half)
    # Trim each block against apertures exactly with horizontal/vertical clip.
    zz=[z,top]+[v for k in ox for v in k[2:] if z<v<top];xx=[a,c]+[v for k in ox for v in k[:2] if a<v<c];zz.sort();xx.sort()
    for aa,cc in zip(xx,xx[1:]):
     for vv,tt in zip(zz,zz[1:]):
      if inhole((aa+cc)*.5,(vv+tt)*.5) or cc-aa<.045 or tt-vv<.04:continue
      gap=.013 if brick=='Brick' else .024
      onbox(b,'04 • Individual masonry courses',O,U,N,(aa+cc)*.5,(vv+tt)*.5,cc-aa-gap,tt-vv-gap,rng.uniform(.035,.065),.005,choice(brick))
    j+=wide
   row+=1;z=top
 else:
  # Continuous sill, tie, posts at corners; braces confined to solid bays.
  for zz in [z0+.05,z1-.065]:member(b,side,O,U,N,-half,zz,half,zz,.17,.16)
  for u in [-half+.075,half-.075]:member(b,side,O,U,N,u,z0,u,z1,.16,.17)
  # Intermediate posts choose positions clear of opening spans; do not put decorative beams across glass.
  spacing=1.05 if frame=='close' else 1.65
  n=max(1,round(L/spacing));posts=[-half+.075,half-.075]
  for i in range(1,n):
   u=-half+L*i/n
   if any(a-.065<u<c+.065 for a,c,v,t in ox):continue
   member(b,side,O,U,N,u,z0,u,z1,.115 if frame=='close' else .15,.145);posts.append(u)
  for j,(aa,cc) in enumerate(zip(sorted(posts),sorted(posts)[1:])):
   # Long sway braces only in bays free from openings.
   if cc-aa<.6 or any(a-.12<cc and c+.12>aa for a,c,v,t in ox): continue
   if (j+len(side))%2==0:member(b,side,O,U,N,aa,z0+.20,cc-.07,z1-.20,.12,.135)
   else:member(b,side,O,U,N,cc,z0+.20,aa+.07,z1-.20,.12,.135)
  # Broken daub patches broadly readable at native pixels, restrained.
  for _ in range(max(2,round(L*1.6))):
   u=rng.uniform(-half+.2,half-.2);z=rng.uniform(z0+.22,z1-.22)
   if any(a-.28<u<c+.28 and v-.2<z<t+.2 for a,c,v,t in ox):continue
   ww=rng.uniform(.14,.40);hh=rng.uniform(.10,.29)
   if abs(u)+ww*.5>half-.10 or z+hh*.5>z1-.1 or z-hh*.5<z0+.1:continue
   pts=[(u-ww*.46,z-hh*.2),(u-ww*.3,z+hh*.45),(u+ww*.25,z+hh*.5),(u+ww*.5,z-hh*.10),(u+ww*.08,z-hh*.5)]
   vs=[local(O,U,N,a,c,.006) for a,c in pts];b.poly('05 • Weathered daub patches',vs,[tuple(range(5))],rng.choice(['Plaster.Patch','Plaster.Chalk']))
 for kind,u,z,ww,hh in openings:opening(b,side,O,U,N,kind,u,z,ww,hh,style)

def opening(b,side,O,U,N,kind,u,z,w,h,style):
 # recessed darkness inset behind jambs; frames are actual projected depth.
 onbox(b,'06 • Recesses',O,U,N,u,z+h*.5,w,h,.035,-.16,'Recess')
 fw=.12 if kind!='door' else .15
 m='Stone.Light' if style=='masonry' else 'Oak.Worn'
 for x in [u-w*.5,u+w*.5]:onbox(b,'07 • Aperture jambs',O,U,N,x,z+h*.5,fw,h+.10,.20,.012,m)
 for zz in [z,z+h]:onbox(b,'07 • Aperture jambs',O,U,N,u,zz,w+fw,fw,.24,.03,m)
 if kind=='door' or kind=='hatch':
  if kind=='door' and h>1.8: onbox(b,'08 • Worn stone threshold',O,U,N,u,z-.028,w+.25,.13,.36,.15,'Stone.Light')
  n=round(w/.17)
  for i in range(n):onbox(b,'09 • Plank doors',O,U,N,u-w/2+(i+.5)*w/n,z+h/2,w/n-.018,h-.12,.06,-.035,rng.choice(['Oak.Worn','Oak.End','Oak.Dark']))
  for zz in [z+.32,z+h-.32]:onbox(b,'10 • Strap hinges',O,U,N,u-w*.14,zz,w*.68,.075,.026,.004,'Iron')
  onbox(b,'10 • Latch and fastenings',O,U,N,u+w*.32,z+.83,.09,.13,.055,.022,'Iron')
  if h>2.0 and style=='masonry':
   # shallow segmental brick relieving arch in front of wall; actual voussoir wedge prisms.
   arch(b,O,U,N,u,z+h-.03,w/2+.03,.20,.27,12,'Brick')
 elif kind=='shop':
  # Counter shutter folds towards customer; dark interior visible behind.
  dep=.50;onbox(b,'11 • Shop counter',O,U,N,u,z-.04,w+.13,.12,dep+.2,dep*.5-.035,'Oak.Worn')
  n=max(3,round(w/.25))
  for i in range(n):onbox(b,'11 • Shop counter boards',O,U,N,u-w/2+(i+.5)*w/n,z+.027,w/n-.012,.035,dep+.17,dep*.5-.03,wood())
  # Upper shutter opened upward to a slight pitch with legible support braces.
  a=local(O,U,N,u,z+h+.04,0.06);v=(N*.93-Z*.36).normalized();depth=.73;norm=U.cross(v).normalized();b.box('12 • Hinged shop canopy',a+v*depth/2,(w+.14,depth,.065),'Oak.Worn',(U,v,norm))
  for x in [u-w*.42,u+w*.42]:b.beam('12 • Hinged shop canopy braces',local(O,U,N,x,z+h-.49,.03),local(O,U,N,x,z+h-.20,.55),.055,.052,'Oak.Dark')
  for x in [u-w*.22,u+w*.22]:onbox(b,'07 • Aperture jambs',O,U,N,x,z+h*.52,.085,h-.09,.06,-.04,'Oak.Dark')
 elif kind=='shutter':
  onbox(b,'13 • Small unglazed lights',O,U,N,u,z+h*.5,.065,h-.1,.065,.005,'Oak.Worn')
  for sign in [-1,1]:
   x=u+sign*w*.75
   for i in range(3): onbox(b,'14 • Open shutters',O,U,N,x-w*.25+(i+.5)*w*.5/3,z+h*.5,w*.5/3-.013,h-.08,.075,.10,'Oak.End')
   for zz in [z+.18,z+h-.18]:onbox(b,'10 • Strap hinges',O,U,N,x,zz,w*.44,.045,.02,.15,'Iron')
 else:
  # small medieval leaded panes, or close lattice; muted green, never modern glazing.
  onbox(b,'13 • Leaded lights',O,U,N,u,z+h*.5,w-.08,h-.08,.03,-.05,'Glass')
  for i in [-.25,0,.25]:onbox(b,'13 • Leaded lights',O,U,N,u+w*i,z+h*.5,.039,h-.1,.045,-.019,'Lead')
  for i in [-.23,.23]:onbox(b,'13 • Leaded lights',O,U,N,u,z+h*.5+h*i,w-.09,.040,.045,-.019,'Lead')
  onbox(b,'13 • Leaded lights',O,U,N,u,z+h*.5,.087,h-.06,.085,.02,'Oak.Worn')

def arch(b,O,U,N,u,z,r,h,depth,n,prefix):
 # Shallow, low segmental arch, ornamental relief only but true wedge geometry.
 for k in range(n):
  a=math.pi*k/n+.014;c=math.pi*(k+1)/n-.014;pts=[(u+r*math.cos(a),z+h*math.sin(a)),(u+(r+.16)*math.cos(a),z+(h+.12)*math.sin(a)),(u+(r+.16)*math.cos(c),z+(h+.12)*math.sin(c)),(u+r*math.cos(c),z+h*math.sin(c))]
  vs=[local(O,U,N,x,y,p) for p in [.015,depth] for x,y in pts];b.poly('15 • Relieving arches',vs,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],choice(prefix))

def foundation(b,cx,cy,w,d,z=.32):
 b.box('00 • Foundation core',(cx,cy,z*.5),(w+.04,d+.04,z),'Stone.Mortar')
 for side in ['front','back','left','right']:
  O,U,N,L=face(side,cx,cy,w+.07,d+.07);u=-L/2
  while u<L/2-.055:
   length=min(rng.uniform(.33,.56),L/2-u);onbox(b,'04 • Footing rubble',O,U,N,u+length*.5,z*.5,length-.018,z-.024,.09,.01,choice('Stone'));u+=length

def story(b,cx,cy,w,d,z0,z1,style,apertures,plaster='Plaster.Bone',frame='regular',brick='Brick'):
 for side in ['front','back','left','right']:wall(b,side,cx,cy,w,d,z0,z1,style,apertures.get(side,[]),plaster,frame,brick)
 b.box('16 • Closed floors',(cx,cy,z0+.04),(w-.15,d-.15,.09),'Oak.Dark')
 # Closed upper floor provides a physically shaded interior.
 b.box('16 • Closed floors',(cx,cy,z1-.045),(w-.14,d-.14,.09),'Oak.End')

def jetty(b,cx,cy,w,d,z):
 O,U,N,L=face('front',cx,cy,w,d)
 member(b,'front',O,U,N,-L/2,z, L/2,z,.30,.23)
 for u in [-L*.42,-L*.15,L*.15,L*.42]:
  b.box('17 • Projecting joist tails',local(O,U,N,u,z-.12,.05),(.19,.62,.22),'Oak.Worn',(U,N,Z))
  b.beam('17 • Jetty brackets',local(O,U,N,u,z-.63,-.31),local(O,U,N,u,z-.04,.20),.16,.19,'Oak.Dark')

def roof(b,cx,cy,w,d,z,rise,tile='Tile.Rust',axis='y',gable='timber',plaster='Plaster.Bone',step_gable=False):
 # Local q perpendicular to ridge, v along ridge. Roof planes have acute medieval pitch.
 U=Vector((1,0,0)) if axis=='y' else Vector((0,1,0));V=Vector((0,1,0)) if axis=='y' else Vector((1,0,0)); C=Vector((cx,cy,z));span=(w if axis=='y' else d)/2;run=(d if axis=='y' else w)/2
 def p(q,v,h):return C+U*q+V*v+Z*h
 e=.24;re=-.23 if step_gable else .20; slope=math.sqrt((span+e)**2+rise**2)
 for sign in [-1,1]:
  base=p(sign*(span+e),0,-e*rise/span);ridge=p(0,0,rise);R=(ridge-base).normalized();N=R.cross(V).normalized();N=-N if N.z<0 else N;length=(ridge-base).length;mid=(base+ridge)*.5
  b.box('18 • Roof boards',mid,(2*(run+re),length,.095),'Oak.Dark',(V,R,N))
  # Overlap like individual peg tiles, stagger courses; dark narrow joints, slight tone/size variation.
  rows=max(2,math.ceil(length/.30));course=length/rows;cols=max(2,round(2*(run+re)/.30));tilew=2*(run+re)/cols
  for row in range(rows):
   along=course*(row+.48);start=-run-re-(tilew*.5 if row%2 else 0);i=0
   while start<run+re-.02:
    end=min(start+tilew,run+re);a=max(start,-run-re)
    if end-a>.045:
     c=base+R*along+V*((a+end)*.5)+N*(.067+rng.uniform(-.007,.014));twidth=end-a-.013;th=course+.040
     # Bevel/chamfer lower corners; a slight taper makes individual eaves readable.
     coords=[(-twidth/2+.018,-th/2), (twidth/2-.018,-th/2),(twidth/2,-th/2+.026),(twidth/2,th/2),(-twidth/2,th/2),(-twidth/2,-th/2+.026)];vs=[c+V*x+R*y+N*off for off in [-.017,.02] for x,y in coords];n=len(coords);faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(k,(k+1)%n,(k+1)%n+n,k+n) for k in range(n)];b.poly('19 • Individual overlapping roof tiles',vs,faces,choice(tile))
    start+=tilew;i+=1
  # Visible eaves board & projecting old rafters.
  b.beam('20 • Bargeboards and eaves',base-V*(run+re+.02),base+V*(run+re+.02),.16,.13,'Oak.Dark')
  for j in range(max(2,round(2*run/.62))+1):
   v=(-run-re+j*(2*(run+re)/max(2,round(2*run/.62)))) if step_gable else (-run+j*(2*run/max(2,round(2*run/.62))));b.box('20 • Eaves rafter tails',base+V*v+N*(-.10),(.10,.30,.11),wood(),(V,R,N))
 # Triangular gables, wood/timber infill or brick stepped parapet.
 for sign in [-1,1]:
  normal=V*sign; vv=run*sign
  if step_gable:
   # The stepped silhouette is one continuous backing screen. Independent
   # brick bands meet at shared elevations, never at overlapping courses.
   # The tile run ends at the rear of the screen instead of emerging through it.
   num=6; step=span/num; extension=.24; levels=[0]+[rise*j/num+extension for j in range(1,num+1)]
   outline=[(-span,0),(span,0)]
   for j in range(num):
    outer=span-j*step;outline.append((outer,levels[j+1]))
    if j<num-1:outline.append((outer-step,levels[j+1]))
   for j in reversed(range(num)):
    outer=span-j*step;outline.append((-outer,levels[j+1]))
    outline.append((-outer,levels[j]))
   # Prune coincident closing points; make the mortar backing a manifold prism.
   compact=[]
   for pt in outline:
    if not compact or pt!=compact[-1]:compact.append(pt)
   if compact[-1]==compact[0]:compact.pop()
   verts=[p(q,vv+sign*dep,h) for dep in [-.225,.032] for q,h in compact];n=len(compact)
   faces=[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
   b.poly('21 • Gable infill',verts,faces,'Brick.Mortar')
   uo=p(0,vv,0);un=U;nn=normal; k=0
   for j in range(num):
    qhalf=span-j*step;low,high=levels[j:j+2]
    # Keep each brick in exactly one tier. Stagger the bond across the entire screen.
    rows=max(2,round((high-low)/.17))
    for row in range(rows):
     h=low+(high-low)*row/rows;t=low+(high-low)*(row+1)/rows;a=-qhalf-(.19 if k%2 else 0)
     while a<qhalf:
      aa,bb=max(-qhalf,a),min(qhalf,a+.38)
      if bb-aa>.025:onbox(b,'22 • Stepped brick parapets',uo,un,nn,(aa+bb)/2,(h+t)/2,bb-aa-.013,t-h-.014,.070,.050,choice('Brick'))
      a+=.38
     k+=1
    # A tread coping only occupies the exposed ledge, not the next brick band.
    if j<num-1:
     for side in [-1,1]:onbox(b,'22 • Stepped brick parapets',uo,un,nn,side*(qhalf-step*.5),high+.039,step+.026,.078,.34,-.07,'Stone.Light')
    else:onbox(b,'22 • Stepped brick parapets',uo,un,nn,0,high+.049,step*2+.06,.098,.37,-.07,'Stone.Light')
  else:
   vs=[p(q,vv+off,r) for off in [0,-sign*.17] for q,r in [(-span,0),(span,0),(0,rise)]];b.poly('21 • Gable infill',vs,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],plaster if gable=='timber' else 'Brick.Mortar')
   O=p(0,vv,0)
   for s in [-1,1]:b.beam('20 • Bargeboards and eaves',p(s*(span+e),vv+sign*(re+.04),-e*rise/span),p(0,vv+sign*(re+.04),rise),.19,.15,'Oak.Worn')
   if gable=='timber':
    member(b,'gable',O,U,normal,-span,0,span,0,.16,.16);member(b,'gable',O,U,normal,0,.05,0,rise-.06,.14,.15)
    for s in [-1,1]:
     q=span*.50*s;member(b,'gable',O,U,normal,q,0,q,rise*.46,.125,.14)
     member(b,'gable',O,U,normal,q,.10,0,rise*.50,.105,.12)
    if rise>1.7:
     onbox(b,'06 • Recesses',O,U,normal,0,rise*.45,.45,.65,.065,.012,'Recess')
     for x in [-.25,.25]:onbox(b,'07 • Aperture jambs',O,U,normal,x,rise*.45,.10,.76,.10,.052,'Oak.Dark')
 # Ridge roll tiles in short overlapping segments, single gently curved arc.
 n=max(1,math.ceil(2*(run+re)/.36))
 for k in range(n):
  a=-run-re+k*2*(run+re)/n-.025;c=a+2*(run+re)/n+.05;rad=.17;vs=[p(rad*math.cos(math.pi*i/6),v,rise+.055+rad*math.sin(math.pi*i/6)) for v in [a,c] for i in range(7)];fs=[tuple(reversed(range(7))),tuple(range(7,14))]+[(i,i+7,i+8,i+1) for i in range(6)];b.poly('23 • Overlapping ridge caps',vs,fs,choice(tile))

def chimney(b,x,y,base,top,w=.6,d=.67):
 b.box('24 • Chimney core',(x,y,(base+top)/2),(w,d,top-base),'Brick.Mortar');z=base
 while z<top-.06:
  h=min(.17,top-z);b.box('24 • Chimney brick courses',(x,y,z+h/2),(w+rng.uniform(.01,.04),d+rng.uniform(.01,.04),h-.015),choice('Brick'));z+=h
 b.box('25 • Chimney coping',(x,y,top), (w+.16,d+.16,.13),'Stone.Light');b.box('25 • Dark flue',(x,y,top+.068),(w*.58,d*.57,.013),'Recess')
def sign(b,x,y,z,kind='inn'):
 b.box('26 • Hanging shop sign arm',(x,y-.35,z),(.14,.84,.16),'Oak.Dark');b.beam('26 • Hanging shop sign arm',(x,y,z-.47),(x,y-.65,z),.075,.075,'Oak.Worn')
 # painted wooden perpendicular board with suspended iron stays
 for dy in [-.50,-.73]:b.box('26 • Sign stays',(x,y+dy,z-.18),(.035,.035,.28),'Iron')
 b.box('26 • Wooden signboard',(x,y-.61,z-.50),(.105,.61,.46),'Sign.Red' if kind=='inn' else 'Oak.Worn')
 # tankard silhouette, no text, visible from both sides
 if kind=='inn':
  for s in [-1,1]:
   b.box('26 • Sign tankard',(x+s*.061,y-.61,z-.50),(.013,.18,.23),'Cloth.Faded');b.box('26 • Sign tankard',(x+s*.064,y-.51,z-.48),(.015,.05,.14),'Cloth.Faded')
 else:
  for s in [-1,1]:b.box('26 • Sign device',(x+s*.061,y-.61,z-.49),(.013,.30,.09),'Stone.Light')

def base(col,w,d,cx=0,cy=0):foundation(col,cx,cy,w,d)
def make_burgage(b):
 w,d=3.9,6.65;base(b,w,d);story(b,0,0,w,d,.30,2.77,'timber',{'front':[('door',1.22,.31,.87,1.97),('shop',-.65,1.0,1.74,1.20)],'back':[('door',-.8,.31,.86,1.98),('shutter',.8,1.28,.72,.69)],'left':[('shutter',1.5,1.2,.65,.7)],'right':[]},'Plaster.Gold','regular')
 for i,(z0,z1,cy,depth) in enumerate([(2.77,5.16,-.18,d+.36),(5.16,7.44,-.34,d+.68)]):
  jetty(b,0,cy,w+.12*i,depth,z0+.04);story(b,0,cy,w+.12*i,depth,z0,z1,'timber',{'front':[('glass',-.96,z0+.69,.88,1.05),('glass',.94,z0+.69,.88,1.05)],'back':[('shutter',-.7,z0+.69,.66,.82),('shutter',.72,z0+.69,.66,.82)],'left':[('shutter',.3,z0+.71,.62,.77)],'right':[]},'Plaster.Bone','close')
 roof(b,0,-.34,w+.12,d+.68,7.44,2.38,'Tile.Rust');sign(b,1.55,-d/2,2.55,'shop')
def make_artisan(b):
 w,d=4.8,5.2;base(b,w,d);story(b,0,0,w,d,.28,2.78,'timber',{'front':[('door',1.55,.29,.90,1.98),('shop',-.65,.94,2.18,1.49)],'left':[('shutter',.76,1.26,.98,.79)],'right':[('shutter',-.8,1.15,.62,.82)],'back':[('door',.1,.29,.90,1.97)]},'Plaster.Grey','regular');roof(b,0,0,w,d,2.78,1.95,'Tile.Dark','x');chimney(b,1.46,1.25,3.0,5.02,.58,.67)
 # Low rickety attached lean-to for storing fuel/tools, against broad side wall.
 x=2.40; y=.95; length=1.05;v=1.7
 for dy in [-v/2,v/2]:b.beam('27 • Lean-to posts',(x+length,y+dy,0),(x+length,y+dy,2.05),.12,.12,'Oak.Worn')
 R=Vector((-1,0,.55)).normalized();N=Vector((.55,0,1)).normalized();b.box('27 • Lean-to roof',(x+length*.5,y,2.33),(1.85,1.38,.14),'Tile.Dark.2',(Vector((0,1,0)),R,N));b.box('27 • Lean-to stack',(x+.63,y,.32),(.62,1.20,.50),'Oak.Dark')
 for k in range(5):b.box('27 • Fuel billets',(x+.64,y-.40+k*.20,.57),(.54,.155,.16),wood())
def make_merchant(b):
 w,d=5.1,7.45;base(b,w,d,.0);story(b,0,0,w,d,.32,3.20,'masonry',{'front':[('door',1.25,.33,1.13,2.25),('shop',-.83,1.02,1.6,1.32)],'back':[('door',.7,.33,1.05,2.05),('shutter',-1.08,1.18,.78,.85)],'left':[('shutter',-.7,1.28,.75,.9)],'right':[]},brick='Brick')
 for z0,z1 in [(3.2,5.85),(5.85,8.35)]:
  story(b,0,0,w,d,z0,z1,'masonry',{'front':[('glass',-1.25,z0+.64,1.05,1.42),('glass',1.25,z0+.64,1.05,1.42)],'back':[('shutter',-.8,z0+.65,.7,1.06),('shutter',.8,z0+.65,.7,1.06)],'left':[('glass',1.55,z0+.69,.76,1.03)],'right':[('shutter',-1.65,z0+.84,.63,.88)]},brick='Brick')
  O,U,N,L=face('front',0,0,w,d);onbox(b,'28 • Stone stringcourse',O,U,N,0,z0,w+.12,.14,.24,.05,'Stone.Light')
 roof(b,0,0,w,d,8.35,2.46,'Tile.Olive','y','masonry',step_gable=True);chimney(b,1.24,2.4,8.3,10.45,.63,.74)
def make_hall(b):
 # Broad Wealden-style hall, recessed upper central bay flanked by taller cross-wing.
 w,d=7.6,5.15;base(b,w,d);story(b,0,0,w,d,.30,2.85,'timber',{'front':[('door',-.36,.30,1.13,2.08),('glass',-2.27,1.12,1.15,1.16),('shutter',1.93,1.14,1.10,1.03)],'back':[('door',1.65,.30,.88,2.04),('shutter',-.90,1.25,.87,.8)],'left':[('shutter',.2,1.25,.77,.84)],'right':[('shutter',-.75,1.30,.72,.8)]},'Plaster.Grey','regular')
 # Hall recessed front upper; flanking crosswing 1.5m wide left/right, all surfaces fully walled.
 story(b,0,0,w,d,2.85,4.90,'timber',{'front':[('glass',0,3.18,1.78,1.10)],'back':[('shutter',-1.0,3.37,.78,.76),('shutter',1.1,3.37,.77,.76)],'left':[],'right':[]},'Plaster.Grey','regular');roof(b,0,0,w,d,4.90,2.15,'Tile.Dark','x')
 # Independent front-facing cross-gabled raised bay (shallow, visible upper storey).
 for x in [-2.49,2.49]:
  wingw=2.60;wingd=1.12;cy=-d/2-.12;jetty(b,x,cy,wingw,wingd,2.85);story(b,x,cy,wingw,wingd,2.85,5.07,'timber',{'front':[('glass',0,3.43,1.15,1.18)],'left':[],'right':[],'back':[]},'Plaster.Bone','close');roof(b,x,cy,wingw,wingd,5.07,1.58,'Tile.Rust','y')
def make_tavern(b):
 w,d=7.0,5.6;base(b,w,d);story(b,0,0,w,d,.30,2.9,'timber',{'front':[('door',0,.30,1.22,2.09),('glass',-2.18,1.07,1.50,1.22),('glass',2.08,1.07,1.50,1.22)],'back':[('door',-.8,.3,1.0,2.0),('shutter',1.7,1.1,.89,1.)],'left':[('glass',-.65,1.16,1.02,1.20)],'right':[('shutter',.88,1.12,.75,.98)]},'Plaster.Ochre','regular')
 cy=-.20;jetty(b,0,cy,w,d+.4,2.9);story(b,0,cy,w,d+.40,2.90,5.43,'timber',{'front':[('glass',x,3.64,1.04,1.16) for x in [-2.30,0,2.30]],'back':[('shutter',-1.4,3.6,.8,1.),('shutter',1.0,3.6,.8,1.)],'left':[('glass',.6,3.6,.85,1.05)],'right':[('shutter',-.6,3.6,.83,1.04)]},'Plaster.Gold','regular');roof(b,0,cy,w,d+.4,5.43,2.23,'Tile.Olive','x');chimney(b,2.3,.49,5.8,8.2,.69,.78)
 sign(b,2.95,-d/2-.38,3.05,'inn')
 # Benches under overhanging jetty, separate shared timber meshes.
 for x in [-2.0,2.1]:
  b.box('29 • Tavern threshold bench',(x,-d/2-.49,.48),(1.73,.38,.13),'Oak.Worn');
  for dd in [-.62,.62]:b.box('29 • Tavern threshold bench',(x+dd,-d/2-.49,.22),(.16,.29,.44),'Oak.Dark')
def make_weaver(b):
 w,d=4.35,6.2;base(b,w,d);story(b,0,0,w,d,.30,2.62,'timber',{'front':[('door',-1.36,.3,.85,1.98),('shop',.68,.92,1.85,1.22)],'back':[('door',0,.3,.90,1.99),('shutter',-1.38,1.2,.65,.72)],'left':[],'right':[('shutter',1.28,1.25,.82,.6)]},'Plaster.Ochre','regular')
 story(b,0,0,w,d,2.62,4.99,'timber',{'front':[('glass',0,3.23,1.95,1.35)],'back':[('shutter',-.9,3.3,.68,.85),('shutter',.72,3.3,.68,.85)],'left':[('shutter',-1,3.25,.62,.86)],'right':[('shutter',.95,3.24,.62,.88)]},'Plaster.Ochre','regular');roof(b,0,0,w,d,4.99,2.12,'Tile.Dark','y')
 # Two draped cloth lengths outside shop on pegged beam, weathered dye selection, faceted heavy fold.
 for j,(x,m) in enumerate([(-.10,'Cloth.Faded'),(.64,'Sign.Red')]):
  y=-d/2-.54;top=1.88;n=6;verts=[]
  for z in [top,top-.62-j*.13]:
   verts.extend([(x-.32+i*.64/n,y+.035*(i%2),z-.04*(i%3)) for i in range(n+1)])
  faces=[(i,i+1,i+1+n+1,i+n+1) for i in range(n)];b.poly('30 • Weaver display cloth',verts,faces,m)
def make_store(b):
 w,d=5.55,6.85;base(b,w,d);story(b,0,0,w,d,.30,2.95,'masonry',{'front':[('door',0,.28,2.05,2.45),('shutter',-1.9,1.53,.52,.65),('shutter',1.9,1.53,.52,.65)],'back':[('door',-.90,.33,1.08,2.05)],'left':[('shutter',1.3,1.65,.56,.67)],'right':[]},brick='Stone')
 story(b,0,0,w,d,2.95,5.45,'masonry',{'front':[('hatch',0,3.15,1.23,1.75),('shutter',-1.75,3.72,.56,.65),('shutter',1.75,3.72,.56,.65)],'back':[('shutter',-.7,3.72,.55,.63),('shutter',.7,3.72,.55,.63)],'left':[('shutter',-.58,3.73,.56,.68)],'right':[('shutter',1.0,3.78,.52,.68)]},brick='Stone');roof(b,0,0,w,d,5.45,2.17,'Tile.Rust','y','masonry')
 # Simple projecting hoist beam and pulley fixed to upper loading gable; no modern machinery.
 b.beam('31 • Loading hoist',(0,-d/2+1.0,5.84),(0,-d/2-.78,5.84),.20,.20,'Oak.Dark');b.beam('31 • Loading hoist',(0,-d/2,5.14),(0,-d/2-.70,5.78),.12,.12,'Oak.Worn');b.beam('31 • Hoist rope',(0,-d/2-.70,5.81),(0,-d/2-.70,2.85),.033,.033,'Cloth.Faded')
 b.box('31 • Hoist pulley',(0,-d/2-.70,5.66),(.15,.16,.24),'Oak.Worn')

models=[('Town_Jettied_Burgage',make_burgage,'Narrow three-storey shop-house, consecutive street jetties and peg-tile gable.'),('Town_Artisan_Workshop',make_artisan,'Modest one-storey smith or artisan shop with lean-to and chimney.'),('Town_Brick_Merchant',make_merchant,'Hanseatic brick townhouse, stepped gables, ornamental stone stringcourses.'),('Town_Hall_House',make_hall,'Broader prosperous hall with projecting twin upper end bays.'),('Town_Tavern',make_tavern,'Eaves-on-front two-storey inn with benches, hanging pictorial tankard.'),('Town_Weaver_Shop',make_weaver,'Small ochre framed weaver house and workshop with folded fabrics.'),('Town_Stone_Storehouse',make_store,'Rubble-stone merchant storage with upper loading hatch and hand hoist.')]

def make_scale(col,at=(0,0,0)):
 h=Builder(col);x,y,z=at
 # Human proportion mannequin: shoes, lower legs, simple skirted coat, neck and head.
 for s in [-1,1]:
  h.box('Scale shoes',(x+.095*s,y-.035,z+.06),(.16,.31,.12),'Human.Legs');h.box('Scale legs',(x+.095*s,y,z+.45),(.16,.17,.71),'Human.Legs')
 h.box('Scale torso',(x,y,z+1.05),(.40,.23,.58),'Human.Cloth');h.box('Scale waist',(x,y,z+.78),(.45,.24,.18),'Human.Cloth');h.box('Scale head',(x,y,z+1.60),(.22,.22,.30),'Human.Skin');h.box('Scale neck',(x,y,z+1.44),(.105,.105,.11),'Human.Skin')
 for s in [-1,1]:h.beam('Scale arms',(x+.22*s,y,z+1.28),(x+.29*s,y,z+.86),.13,.14,'Human.Cloth');h.box('Scale hands',(x+.29*s,y,z+.79),(.095,.10,.13),'Human.Skin')
 h.flush()
def setup_scene(scene):
 scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1;scene.render.engine='BLENDER_WORKBENCH'; scene.render.resolution_x=720;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
 s=scene.display.shading;s.light='STUDIO';s.studiolight_rotate_z=0.7;s.color_type='MATERIAL';s.show_shadows=True;s.show_cavity=True;s.cavity_type='BOTH';s.curvature_ridge_factor=1.16;s.curvature_valley_factor=.90;s.cavity_ridge_factor=1.18;s.cavity_valley_factor=1.05;s.show_specular_highlight=False;s.background_type='WORLD';scene.world=bpy.data.worlds.new(scene.name+' studio');scene.world.color=(.075,.071,.061)
 scene.view_settings.view_transform='Standard';scene.view_settings.look='None';scene.view_settings.exposure=0.;scene.view_settings.gamma=1.;scene.display.render_aa='16'
def cam(scene,target,pos,scale):
 c=bpy.data.cameras.new(scene.name+' camera');o=bpy.data.objects.new(scene.name+' camera',c);scene.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();c.type='ORTHO';c.ortho_scale=scale;scene.camera=o;return o

def dims(col):
 pts=[o.matrix_world@Vector(p) for o in col.objects if o.type=='MESH' for p in o.bound_box];mins=[min(p[i] for p in pts) for i in range(3)];maxs=[max(p[i] for p in pts) for i in range(3)];return mins,maxs

# Build each local model with its own scene and separate exportable collection.
manifest={'units':'metres','front':'-Y','up':'+Z','pivot':'local origin at main footprint centre, ground Z=0','human_reference_m':1.75,'models':[]}
assets=[];review=[]
for i,(name,fn,desc) in enumerate(models):
 rng.seed(8671+int(i)*143);col=bpy.data.collections.new(name);col.asset_mark();col.asset_data.description=desc;col.asset_data.author='Lord’s Will';col['ground_pivot']='(0, 0, 0)';col['front']='-Y';col['unit']='metres'
 b=Builder(col);fn(b);b.flush();bpy.context.view_layer.update();mn,mx=dims(col)
 scene=bpy.data.scenes.new(name+' • Edit');scene.collection.children.link(col);setup_scene(scene);ref=bpy.data.collections.new('QA ONLY • '+name+' scale and floor');scene.collection.children.link(ref)
 make_scale(ref,(mn[0]-.95,mn[1]+.5,0));p=Builder(ref);p.box('Scale floor',(0,0,-.09),(14,14,.18),'Ground');p.flush()
 target=(0,0,(mx[2]+mn[2])*.46);scale=max(12.,mx[2]+2.5,mx[0]-mn[0]+3,mx[1]-mn[1]+3)
 c=cam(scene,target,(13,-19,15),scale);review.append((scene,c,target,scale));assets.append((name,col))
 manifest['models'].append({'asset_collection':name,'name':name,'collection':name,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],'description':desc,'local_min_m':[round(x,3) for x in mn],'local_max_m':[round(x,3) for x in mx],'dimensions_m':[round(c-a,3) for a,c in zip(mn,mx)],'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects),'faces':sum(len(o.data.polygons) for o in col.objects),'materials':sorted({m.name for o in col.objects for m in o.data.materials})})
# Gallery default scene; independent linked instances of all asset collections.
gallery=bpy.context.scene;gallery.name='Town kit • Asset gallery';setup_scene(gallery);gallery.render.resolution_x=1600;gallery.render.resolution_y=1000
for i,(name,col) in enumerate(assets):
 x=(i%4-1.5)*12;y=(1-i//4)*14;o=bpy.data.objects.new(name+' instance',None);o.instance_type='COLLECTION';o.instance_collection=col;o.location=(x,y,0);gallery.collection.objects.link(o);make_scale(gallery.collection,(x-4.3,y-3.7,0))
ground=Builder(gallery.collection);ground.box('Gallery ground',(0,6,-.10),(52,30,.20),'Ground');ground.flush();cam(gallery,(0,6,2.9),(32,-49,42),61)
# Set viewport to gallery and useful preset angle, no object selected.
for screen in bpy.data.screens:
 for region in screen.areas:
  if region.type=='VIEW_3D':
   region.spaces.active.region_3d.view_distance=55;region.spaces.active.region_3d.view_location=(0,5.5,2.5);region.spaces.active.region_3d.view_rotation=gallery.camera.rotation_euler.to_quaternion()
manifest['assets']={entry['collection']:entry for entry in manifest['models']}
# Validate local footprint, object geometry and no external textures.
for entry in manifest['models']:
 assert entry['local_min_m'][2]>=-.002,entry
 assert entry['vertices']>1000 and entry['dimensions_m'][2]>4,entry
assert all(i.source!='FILE' or i.packed_file for i in bpy.data.images)
cfg.output.parent.mkdir(exist_ok=True,parents=True);bpy.context.window.scene=gallery
bpy.ops.wm.save_as_mainfile(filepath=str(cfg.output),compress=True);cfg.output.with_name('manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
if cfg.preview:
 cfg.preview.mkdir(exist_ok=True,parents=True)
 for scene,c,target,scale in review:
  bpy.context.window.scene=scene
  # Same scale among models, so silhouette scale is visually comparable.
  c.data.ortho_scale=14.5
  for name,p in [('front',(12,-20,15)),('rear',(-12,20,15))]:
   c.location=p;c.rotation_euler=(Vector(target)-c.location).to_track_quat('-Z','Y').to_euler();scene.render.resolution_x=600;scene.render.resolution_y=600;scene.render.filepath=str(cfg.preview/(scene.name.split(' • ')[0]+'-'+name+'.png'));bpy.ops.render.render(write_still=True)
 bpy.context.window.scene=gallery;gallery.render.filepath=str(cfg.preview/'gallery.png');bpy.ops.render.render(write_still=True)
