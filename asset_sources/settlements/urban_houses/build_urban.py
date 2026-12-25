"""Build expanded late-medieval London/Paris-inspired urban exterior mesh kit (Blender 4.3+).
Run: blender -b -t 2 -P build_urban.py -- --output /path/urban.blend [--preview /tmp/town-preview]
All dimensions metres; front -Y, ground Z=0, collection local origin footprint centre.
"""
import argparse, json, math, random, sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

args=argparse.ArgumentParser(); args.add_argument('--output',type=Path,default=Path(__file__).with_name('Urban Houses.blend'));args.add_argument('--preview',type=Path);cfg=args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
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
  h=.185 if brick=='Brick' else (.22 if brick=='Flint' else .32); row=0;z=z0
  while z<z1-.05:
   top=min(z1,z+h*(rng.uniform(.83,1.22) if brick!='Brick' else 1));j=-half-(.21 if row%2 else 0)
   while j<half:
    wide=rng.uniform(.20,.39) if brick=='Flint' else (rng.uniform(.31,.51) if brick=='Stone' else .40)
    a,c=max(j,-half),min(j+wide,half)
    # Trim each block against apertures exactly with horizontal/vertical clip.
    zz=[z,top]+[v for k in ox for v in k[2:] if z<v<top];xx=[a,c]+[v for k in ox for v in k[:2] if a<v<c];zz.sort();xx.sort()
    for aa,cc in zip(xx,xx[1:]):
     for vv,tt in zip(zz,zz[1:]):
      if inhole((aa+cc)*.5,(vv+tt)*.5) or cc-aa<.045 or tt-vv<.04:continue
      gap=.013 if brick=='Brick' else .024
      if brick=='Flint':
       x0,x1=aa+.014,cc-.014;y0,y1=vv+.014,tt-.014;W=x1-x0;H=y1-y0
       if min(W,H)<.025:continue
       corners=[(x0,y0+H*.24),(x0+W*.19,y0),(x1-W*.21,y0+H*.04),(x1,y0+H*.26),(x1-W*.04,y1-H*.21),(x1-W*.25,y1),(x0+W*.22,y1-H*.04),(x0+W*.03,y1-H*.22)]
       ox1=(x0+x1)/2;oy=(y0+y1)/2;verts=[local(O,U,N,x,z,-.022) for x,z in corners]+[local(O,U,N,ox1+(x-ox1)*.86,oy+(z-oy)*.86,.037+rng.uniform(-.004,.012)) for x,z in corners]
       b.poly('04 • Knapped field flint',verts,[(7,6,5,4,3,2,1,0),tuple(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)],choice(brick))
      else:onbox(b,'04 • Individual masonry courses',O,U,N,(aa+cc)*.5,(vv+tt)*.5,cc-aa-gap,tt-vv-gap,rng.uniform(.035,.065),.005,choice(brick))
    j+=wide
   row+=1;z=top
 else:
  # Continuous sill, tie, posts at corners; braces confined to solid bays.
  for zz in [z0+.05,z1-.065]:member(b,side,O,U,N,-half,zz,half,zz,.17,.16)
  for u in [-half+.075,half-.075]:member(b,side,O,U,N,u,z0,u,z1,.16,.17)
  # Intermediate posts choose positions clear of opening spans; do not put decorative beams across glass.
  spacing=.50 if frame=='studs' else (1.05 if frame=='close' else 1.65)
  n=max(1,round(L/spacing));posts=[-half+.075,half-.075]
  for i in range(1,n):
   u=-half+L*i/n
   if any(a-.065<u<c+.065 for a,c,v,t in ox):continue
   member(b,side,O,U,N,u,z0,u,z1,.105 if frame=='studs' else (.115 if frame=='close' else .15),.145);posts.append(u)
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
 for kind,u,z,ww,hh in openings:
  if kind.startswith('arch'): archway(b,O,U,N,u,z,ww,hh,kind)
  else: opening(b,side,O,U,N,kind,u,z,ww,hh,style)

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

# Urban-specific model construction follows; common primitives above are derived
# from the existing project-owned Town Buildings generator.

for name,col in [('Plaster.Ash','a39e8a'),('Plaster.OchreSoft','9f9675'),('Plaster.Soot','7e7765'),('Stone.Warm','a99c81'),('Glass.Dark','4b5952'),('Flint.Mortar','8b8370'),('Lead.Roof','666e68'),('Timber.Wet','514234')]:mat(name,col)
for i,col in enumerate(['4d514f','636964','7b7a69','85877b','535958','9b9784','686c63']):mat(f'Flint.{i}',col)

def slabface(b,g,O,U,N,coords,near,far,m):
    """Prism built from planar facade coordinates; use for spandrels and curved arch wedges."""
    n=len(coords);verts=[local(O,U,N,x,z,d) for d in [near,far] for x,z in coords]
    b.poly(g,verts,[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],m)

def archway(b,O,U,N,u,z,w,h,kind):
    # Three-centred (flattened segmental) stone profile, with proper jamb penetration.
    # Arch curves are explicitly sampled; spandrel fills are not drawn across the aperture.
    spring=z+h*.68;r=w/2;rise=h*.32;segments=15
    curve=[(u+r*math.cos(math.pi*i/segments),spring+rise*math.sin(math.pi*i/segments)) for i in range(segments+1)]
    for i,(p,q) in enumerate(zip(curve,curve[1:])):
        slabface(b,'Stone arch spandrel',O,U,N,[p,q,(q[0],z+h+.015),(p[0],z+h+.015)],-.18,.032,'Stone.Mortar')
        th0=math.pi*(i+.025)/segments;th1=math.pi*(i+.975)/segments
        points=[(u+r*math.cos(th0),spring+rise*math.sin(th0)),(u+(r+.16)*math.cos(th0),spring+(rise+.18)*math.sin(th0)),(u+(r+.16)*math.cos(th1),spring+(rise+.18)*math.sin(th1)),(u+r*math.cos(th1),spring+rise*math.sin(th1))]
        slabface(b,'Dressed limestone voussoirs',O,U,N,points,-.025,.16,rng.choice(['Stone.Light','Stone.Warm','Stone.2']))
    for s in [-1,1]:
        for i in range(max(2,round((spring-z)/.32))):
            k=max(2,round((spring-z)/.32));height=(spring-z)/k
            onbox(b,'Dressed jamb blocks',O,U,N,u+s*(r+.10),z+(i+.5)*height,.20,height-.012,.36,.065,rng.choice(['Stone.Light','Stone.Warm']))
        onbox(b,'Arch impost moulding',O,U,N,u+s*(r+.10),spring-.04,.32,.11,.41,.075,'Stone.Light')
    # Rear dark inner polygon precisely follows the arch.
    outline=[(u-r,z),(u+r,z),*curve]
    slabface(b,'Arch recess',O,U,N,outline,-.18,-.15,'Recess')
    if kind=='archdoor':
        n=max(3,round(w/.17))
        for i in range(n):
            l=u-r+i*w/n+.012;t=u-r+(i+1)*w/n-.012
            f=lambda a:spring+rise*math.sqrt(max(0,1-((a-u)/r)**2))-.041
            slabface(b,'Fitted arched oak planks',O,U,N,[(l,z+.035),(t,z+.035),(t,f(t)),(l,f(l))],-.10,-.04,wood())
        for height in [z+.33,z+(spring-z)*.85]:
            onbox(b,'Door strapwork',O,U,N,u-.12,height,w*.84,.074,.023,-.026,'Iron')
        onbox(b,'Door latch',O,U,N,u+r*.6,z+.92,.088,.12,.08,-.005,'Iron')
        onbox(b,'Threshold',O,U,N,u,z-.023,w+.4,.12,.39,.14,'Stone.Light')
    else:
        onbox(b,'Market counter',O,U,N,u,z+.07,w+.22,.15,.65,.26,'Oak.Worn')
        for i in range(1,4):
            x=u-r+i*w/4
            onbox(b,'Shop bars',O,U,N,x,z+(spring-z)*.5,.06,spring-z-.10,.10,-.05,'Oak.End')
        # A hinged pair of plank shutters, swung away from the aperture.
        for s in ([-1] if kind=='archshop_l' else ( [1] if kind=='archshop_r' else [-1,1])):
            x=u+s*(r+.30)
            for i in range(3):onbox(b,'Open arch shop shutter',O,U,N,x+(i-1)*.18,z+(spring-z)*.5,.16,spring-z-.05,.06,.24,'Oak.Worn')

def sway_crosses(b,cx,cy,w,d,z0,z1,side='front',start=None,end=None,panels=2):
    # Small X-braced spandrels; never overlay the glazing. Call only in window-free strips.
    O,U,N,L=face(side,cx,cy,w,d);half=L*.5
    start=-half+.11 if start is None else start;end=half-.11 if end is None else end
    # The diagonals land on true panel sill/rail and intermediate studs, not floating
    # in the plaster. Keep the whole braced assembly below the aperture jambs.
    member(b,side,O,U,N,start,z0,end,z0,.12,.143)
    member(b,side,O,U,N,start,z1,end,z1,.12,.143)
    for i in range(panels+1):
        u=start+(end-start)*i/panels
        member(b,side,O,U,N,u,z0,u,z1,.115,.14)
    for i in range(panels):
        lo=start+(end-start)*i/panels;hi=start+(end-start)*(i+1)/panels
        member(b,side,O,U,N,lo,z0,hi,z1,.09,.13);member(b,side,O,U,N,hi,z0,lo,z1,.09,.13)

def oriel(b,cx,cy,w,d,z,u,width=1.5,height=1.28,side='front',dep=.36):
    O,U,N,L=face(side,cx,cy,w,d)
    # Splayed projecting bay with genuine glass planes and masonry/carpentry support.
    pane_z=z+.20;cap=z+height
    cross=[(u-width*.50,0),(u-width*.34,dep),(u+width*.34,dep),(u+width*.50,0)]
    plan=[tuple(local(O,U,N,x,0,p)[:2]) for x,p in cross]
    b.prism('Oriel thick bottom panels',plan,z,z+.23,'Oak.End')
    b.prism('Oriel cornice',plan,cap-.12,cap+.04,'Oak.Worn')
    for i,(a,c) in enumerate(zip(cross,cross[1:])):
        dist=math.dist(a,c);j=Vector(local(O,U,N,a[0],0,a[1]));k=Vector(local(O,U,N,c[0],0,c[1]));axis=(k-j).normalized();normal=Z.cross(axis).normalized()
        if normal.dot(N)<0:normal=-normal
        o=(j+k)*.5;up=cap-.15;lo=z+.22
        onbox(b,'Oriel glass planes',o,axis,normal,0,(lo+up)/2,dist-.035,up-lo,.035,0,'Glass.Dark')
        for v in [-dist*.5,dist*.5]:onbox(b,'Oriel mullions',o,axis,normal,v,(lo+up)/2,.087,up-lo+.08,.11,.018,'Oak.Worn')
        count=4 if i==1 else 2
        for q in range(1,count):onbox(b,'Oriel lead strips',o,axis,normal,-dist/2+q*dist/count,(lo+up)/2,.046,up-lo,.039,.025,'Lead')
        for f in [.33,.66]:onbox(b,'Oriel lead strips',o,axis,normal,0,lo+(up-lo)*f,dist-.11,.044,.041,.027,'Lead')
    # Splayed lead hood, projected low enough not to conflict with the jetty above.
    roofpts=[local(O,U,N,u-width*.55,cap+.19,-.01),local(O,U,N,u+width*.55,cap+.19,-.01),local(O,U,N,u+width*.36,cap+.025,dep+.065),local(O,U,N,u-width*.36,cap+.025,dep+.065)]
    verts=[p+Z*offset for offset in [-.025,.037] for p in roofpts]
    b.poly('Oriel weathering hood',verts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'Lead.Roof')
    for s in [-1,1]:
        a=local(O,U,N,u+s*width*.29,z-.48,-.01);c=local(O,U,N,u+s*width*.29,z+.035,dep*.91)
        b.beam('Oriel curved support bracket',a,a.lerp(c,.47)+N*.09,.14,.15,'Oak.End')
        b.beam('Oriel curved support bracket',a.lerp(c,.47)+N*.09,c,.16,.15,'Oak.Worn')

def jetty_side(b,cx,cy,w,d,z,side):
    O,U,N,L=face(side,cx,cy,w,d);member(b,side,O,U,N,-L/2,z,L/2,z,.24,.23)
    for i in range(max(3,round(L/.95))):
        x=-L/2+.24+i*(L-.48)/max(1,max(3,round(L/.95))-1)
        onbox(b,'Side jetty joist ends',O,U,N,x,z-.085,.17,.19,.52,.025,'Oak.Worn')
        b.beam('Side jetty corbels',local(O,U,N,x,z-.57,-.27),local(O,U,N,x,z-.04,.15),.14,.16,'Oak.Dark')

def dormer(b,cx,cy,w,d,eave,rise,x,y,side,tile='Tile.Dark',span=1.0):
    # Real gabled wall ornament facing down the roof slope, set into the host roof.
    s=-1 if side=='front' else 1;h=eave+rise*(.42);dd=.94
    y0=y
    foundation_z=h-.12
    story(b,x,y0,span,dd,foundation_z,h+.94,'timber',{'front' if s==-1 else 'back':[('shutter',0,h+.14,.45,.60)]},'Plaster.Ash','regular')
    roof(b,x,y0,span,dd,h+.94,.57,tile,'y','timber','Plaster.Ash')

def canopy(b,cx,cy,w,d,z,depth=.82,side='front'):
    O,U,N,L=face(side,cx,cy,w,d)
    # Broad weathered lean-to canopy with its own panels rather than painted awning.
    a=local(O,U,N,0,z,0);R=(N*.93-Z*.36).normalized();D=U.cross(R).normalized();D=-D if D.z<0 else D
    for i in range(max(4,round(L/.27))):
        n=max(4,round(L/.27));x=-L/2+(i+.5)*L/n
        b.box('Projecting street pent roof',a+U*x+R*depth/2,(L/n-.018,depth+.025,.07),rng.choice(['Tile.Dark.0','Tile.Dark.1','Tile.Dark.3','Tile.Olive.1']),(U,R,D))
    for x in [-L*.42,0,L*.42]:b.beam('Pent roof brace',local(O,U,N,x,z-.67,.03),local(O,U,N,x,z-.29,.68),.075,.075,'Oak.Dark')

def gable_window(b,cx,cy,w,d,z,rise,u=0,side='front',width=.82):
    # Add a deliberately narrow pair of glazed attic lights above timber sill.
    O,U,N,L=face(side,cx,cy,w,d);height=min(.72,rise*.46);zz=z+rise*.43
    onbox(b,'Attic light recess',O,U,N,u,zz,width,height,.07,.092,'Recess')
    onbox(b,'Attic glass',O,U,N,u,zz,width-.14,height-.14,.035,.15,'Glass.Dark')
    for x in [u-width/2,u,u+width/2]:onbox(b,'Attic window mullions',O,U,N,x,zz,.07,height+.10,.12,.16,'Oak.Worn')
    for q in [-1,1]:onbox(b,'Attic window sill',O,U,N,u,zz+q*height/2,width+.1,.085,.14,.17,'Oak.Worn')

# Regionally inspired original houses. Heights are intentionally differentiated; no arbitrary resizing.
def make_paris_narrow(b):
    w,d=3.55,7.0;base(b,w,d)
    story(b,0,0,w,d,.30,2.78,'masonry',{'front':[('archdoor',1.03,.30,.90,2.13),('archshop_l',-.55,.93,1.53,1.45)],'back':[('door',0,.30,.86,1.99),('shutter',1.02,1.40,.58,.67)],'left':[('shutter',1.44,1.42,.62,.65)]},brick='Stone')
    # Parisian street houses have tall gables, narrow lots and irregularly arranged braces.
    z0=2.78
    for k in range(3):
        z1=z0+(2.18 if k==2 else 2.46);cy=-.06-.065*k;dd=d-.2+abs(cy)*2
        story(b,0,cy,w+.04,dd,z0,z1,'timber',{'front':[('glass',-.82,z0+.67,.89,1.21),('glass',.82,z0+.67,.89,1.21)],'back':[('shutter',-.7,z0+.68,.65,.82),('shutter',.7,z0+.68,.65,.82)],'left':[('shutter',-1.10,z0+.73,.70,.86)],'right':[('glass',1.44,z0+.68,.69,.88)]},'Plaster.Ash' if k!=2 else 'Plaster.Bone','regular')
        sway_crosses(b,0,cy,w+.04,dd,z0+.12,z0+.61,panels=2)
        for side in ['left','right']:
            O,U,N,L=face(side,0,cy,w+.04,dd)
            for aa in ([-L*.35,L*.22] if side=='left' else [-L*.35,L*.34]):
                member(b,side,O,U,N,aa,z0+.22,aa+.6,z1-.22,.11,.13)
        z0=z1
    roof(b,0,cy,w+.04,dd,z1,1.92,'Tile.Dark','y','timber','Plaster.Ash')
    gable_window(b,0,cy,w+.04,dd,z1,1.92,width=.86)
    sign(b,1.49,-d/2,2.59,'shop')
    chimney(b,-.78,1.38,z1-.01,z1+2.01,.54,.60)

def make_paris_twin(b):
    w=3.22;d=6.6;gap=.58;c0=-(w+gap)/2
    # Twin tenements sharing a narrow service party boundary; each roof has a distinct ridge.
    for i,x in enumerate([c0,-c0]):
        cy=0 if i==0 else .19;zbase=.30;base(b,w,d,x,cy)
        z1=2.60 if i==0 else 2.76
        story(b,x,cy,w,d,zbase,z1,'timber',{'front':[('door',-.99,.30,.82,1.92),('shop',.60,.91,1.40,1.19)],'back':[('door',-.76,.30,.79,1.93),('shutter',.70,1.35,.61,.68)],'left':[('shutter',-.90,1.37,.67,.73)] if i==0 else [],'right':[('shutter',.86,1.34,.65,.72)] if i else []},'Plaster.OchreSoft' if i==0 else 'Plaster.Bone','regular')
        for j in range(2):
            lo=z1;z1+=2.43 if i==0 else 2.27
            story(b,x,cy-.10,w+.05,d+.2,lo,z1,'timber',{'front':[('glass',0,lo+.72,1.74,1.20)],'back':[('shutter',0,lo+.68,.87,.90)],'left':[('shutter',1.12,lo+.73,.62,.81)] if i==0 else [],'right':[('shutter',.9,lo+.76,.78,.85)] if i else []},'Plaster.OchreSoft' if i==0 else 'Plaster.Bone','studs' if i==0 else 'regular')
            sway_crosses(b,x,cy-.10,w+.05,d+.2,lo+.14,lo+.66,panels=3 if i==0 else 2)
        roof(b,x,cy-.10,w+.05,d+.2,z1,1.83 if i==0 else 2.12,'Tile.Dark' if i==0 else 'Tile.Rust','y','timber','Plaster.OchreSoft' if i==0 else 'Plaster.Bone')
        chimney(b,x+.70,cy+1.78,z1,z1+1.85,.56,.67)
    # Narrow masonry party wall and street-side downspout channel at the boundary.
    b.box('Joining party masonry',(0,0,1.30),(gap-.025,d-.29,2.60),'Stone.Mortar')
    for row in range(10):
        b.box('Party wall ashlar',(0,-d/2+.02,(row+.5)*.255),(gap-.035,.13,.239),choice('Stone'))

def make_corner(b):
    w,d=5.3,6.6;base(b,w,d)
    story(b,0,0,w,d,.30,2.81,'timber',{'front':[('shop',-1.12,.93,2.25,1.41),('door',1.62,.31,.89,2.0)],'right':[('shop',-.70,.93,1.67,1.24),('door',1.93,.31,.87,2.02)],'back':[('door',-.63,.31,.90,1.97),('shutter',1.03,1.32,.81,.81)],'left':[('shutter',-.65,1.37,.81,.8)]},'Plaster.Gold','regular')
    x=.21;y=-.20;W=w+.42;D=d+.40
    for k,(lo,hi) in enumerate([(2.81,5.25),(5.25,7.60)]):
        if k:
            x+=.13;y-=.14;W+=.26;D+=.28
        jetty_side(b,x,y,W,D,lo,'front');jetty_side(b,x,y,W,D,lo,'right')
        story(b,x,y,W,D,lo,hi,'timber',{'front':[('glass',-1.34,lo+.69,1.13,1.22),('glass',1.10,lo+.69,1.13,1.22)],'right':[('glass',-1.34,lo+.67,1.35,1.22),('glass',1.24,lo+.67,1.24,1.22)],'back':[('shutter',-1.0,lo+.64,.80,.89),('shutter',1.06,lo+.64,.75,.88)],'left':[('shutter',-1.2,lo+.75,.71,.83)]},'Plaster.Bone','regular')
        O,U,N,L=face('front',x,y,W,D)
        member(b,'front',O,U,N,-.38,lo,-.38,hi,.135,.15)
        sway_crosses(b,x,y,W,D,lo+.13,lo+.60,start=-W*.47,end=-.38,panels=2)
        sway_crosses(b,x,y,W,D,lo+.13,lo+.60,side='back',panels=3)
        oriel(b,x,y,W,D,lo+.68,1.08,1.32,1.23,'front',.33)
        if k==0:oriel(b,x,y,W,D,lo+.67,-1.34,1.5,1.24,'right',.35)
    roof(b,x,y,W,D,7.60,2.18,'Tile.Dark','y','timber','Plaster.Bone')
    chimney(b,-1.65,1.20,7.63,9.76,.70,.78)
    sign(b,1.9,-d/2-.24,2.61,'shop')

def make_close(b):
    w,d=5.5,6.9;base(b,w,d)
    story(b,0,0,w,d,.30,2.79,'timber',{'front':[('door',0,.30,1.02,2.10),('shop',-1.70,.96,1.40,1.27),('shop',1.71,.96,1.40,1.27)],'back':[('door',-.85,.30,.92,1.96),('shutter',1.27,1.35,.76,.76)],'left':[('shutter',-.87,1.35,.77,.76)],'right':[('shutter',.87,1.35,.77,.76)]},'Plaster.Ash','studs')
    cy=-.23;D=d+.46;jetty_side(b,0,cy,w,D,2.79,'front')
    story(b,0,cy,w,D,2.79,5.39,'timber',{'front':[('glass',-1.46,3.52,1.6,1.38),('glass',1.46,3.52,1.60,1.38)],'back':[('shutter',-1.36,3.6,.89,.86),('shutter',1.35,3.6,.89,.86)],'left':[('glass',-.87,3.60,.82,1.03)],'right':[('glass',.87,3.62,.81,1.05)]},'Plaster.Bone','studs')
    # Rich merchant chamber window has a shallow splayed oriel and closely spaced mullions.
    for u in [-1.46,1.46]:oriel(b,0,cy,w,D,3.50,u,1.83,1.40,'front',.22)
    sway_crosses(b,0,cy,w,D,2.92,3.44,panels=5)
    roof(b,0,cy,w,D,5.39,2.41,'Tile.Rust','x','timber','Plaster.Ash')
    # A small off-center dormer and hand-worked chimney break the long eaves.
    dormer(b,0,cy,w,D,5.39,2.41,1.35,-D*.27+cy,'front','Tile.Rust',1.20)
    chimney(b,-1.80,1.29,5.8,8.35,.67,.75)

def make_gallery(b):
    w,d=7.6,8.0;base(b,w,d)
    story(b,0,0,w,d,.30,3.00,'masonry',{'front':[('archdoor',0,.30,1.33,2.36),('archshop',-2.22,.96,1.68,1.40),('archshop',2.22,.96,1.68,1.40)],'back':[('door',-1.10,.30,1.0,2.00),('shutter',1.4,1.32,.87,.83)],'left':[('shutter',-1.60,1.33,.79,.78)],'right':[('shutter',1.50,1.36,.79,.78)]},brick='Stone')
    # Rear covered timber gallery sits over a service court. Include its true walk, rail and columns.
    cy=-.47;DD=d-.70
    story(b,0,cy,w,DD,3.0,5.56,'timber',{'front':[('glass',x,3.79,1.07,1.15) for x in [-2.4,0,2.4]],'back':[('door',x,3.0,.89,2.03) for x in [-2.40,0,2.4]],'left':[('shutter',.60,3.79,.79,.94)],'right':[('shutter',-.60,3.79,.79,.94)]},'Plaster.Ochre','regular')
    by=cy+DD*.5;dep=1.55
    b.box('Covered gallery deck',(0,by+dep*.5,3.00),(w+.07,dep,.16),'Oak.Dark')
    n=round(w/.23)
    for i in range(n):b.box('Gallery floor boards',(-w/2+(i+.5)*w/n,by+dep*.5,3.09),(w/n-.012,dep-.06,.055),wood())
    for x in [-w*.45,-w*.16,w*.15,w*.45]:
        b.box('Gallery posts',(x,by+dep-.10,4.36),(.19,.20,2.54),'Oak.Worn')
        b.beam('Gallery corbel',(x,by+.02,2.20),(x,by+dep-.16,2.99),.19,.18,'Oak.Dark')
        for s in [-1,1]:b.beam('Gallery upper brace',(x,by+dep-.10,5.05),(x+s*.43,by+dep-.10,5.51),.11,.12,'Oak.End')
    for z in [3.28,4.08]:b.box('Gallery balustrade rails',(0,by+dep-.08,z),(w,.14,.15),'Oak.End')
    for i in range(21):b.box('Gallery oak balusters',(-w*.47+i*w*.94/20,by+dep-.08,3.67),(.075,.085,.79),'Oak.Worn')
    for x in [-w*.49,w*.49]:b.box('Gallery end handrails',(x,by+dep*.5,4.08),(.15,dep,.12),'Oak.Worn')
    # Entire rear gallery is beneath the long eave roof, connected with front section and no intersecting pitch.
    roof(b,0,cy+dep*.5,w,DD+dep,5.56,2.20,'Tile.Dark','x','timber','Plaster.Ochre')
    chimney(b,-2.62,-.80,5.55,8.20,.69,.80);chimney(b,2.51,.94,5.58,8.13,.62,.72)
    sign(b,2.98,cy-DD*.5-.06,2.93,'inn')

def make_underframe(b):
    w,d=5.0,7.2;base(b,w,d)
    story(b,0,0,w,d,.30,3.04,'masonry',{'front':[('archdoor',1.40,.30,1.0,2.32),('archshop_l',-.66,.83,2.22,1.62)],'back':[('archdoor',-.86,.30,.98,2.15),('shutter',.87,1.35,.73,.75)],'left':[('shutter',-.60,1.46,.70,.80)],'right':[('shutter',1.2,1.48,.72,.81)]},brick='Stone')
    for side in ['front','back','left','right']:
        O,U,N,L=face(side,0,0,w,d);onbox(b,'Continuous stone string course',O,U,N,0,3.00,L+.12,.14,.28,.05,'Stone.Warm')
    cy=-.15;D=d+.30
    story(b,0,cy,w+.06,D,3.04,5.64,'timber',{'front':[('glass',0,3.75,2.38,1.37)],'back':[('glass',-1.20,3.77,.93,1.04),('shutter',1.20,3.76,.87,.87)],'left':[('glass',-.70,3.86,.82,.95)],'right':[('shutter',1.32,3.83,.77,.92)]},'Plaster.Ash','studs')
    oriel(b,0,cy,w+.06,D,3.73,0,2.56,1.40,'front',.38)
    roof(b,0,cy,w+.06,D,5.64,2.30,'Tile.Olive','y','timber','Plaster.Ash')
    gable_window(b,0,cy,w+.06,D,5.64,2.30,width=1.02)
    chimney(b,1.46,.94,5.69,8.17,.65,.74)

def make_flint(b):
    w,d=4.60,6.40;base(b,w,d)
    story(b,0,0,w,d,.30,2.87,'masonry',{'front':[('archdoor',1.10,.30,.94,2.15),('glass',-.91,1.31,1.12,.90)],'back':[('door',-.50,.30,.90,1.98),('shutter',.90,1.31,.66,.68)],'left':[('shutter',1.39,1.38,.73,.75)],'right':[('shutter',-.9,1.40,.74,.71)]},brick='Flint')
    story(b,0,0,w,d,2.87,5.39,'masonry',{'front':[('glass',-.99,3.61,.87,1.14),('glass',.99,3.61,.87,1.14)],'back':[('shutter',-.71,3.64,.72,.92),('shutter',.71,3.64,.72,.92)],'left':[('glass',-1.10,3.65,.72,1.03)],'right':[('glass',.9,3.60,.75,1.04)]},brick='Flint')
    # Contrasting limestone quoins, long and short alternation at all corners.
    for side in ['front','back','left','right']:
        O,U,N,L=face(side,0,0,w,d)
        for e in [-1,1]:
            for i in range(17):
                width=.37 if i%2 else .25; z=.30+(i+.5)*(5.09/17)
                onbox(b,'Long and short limestone quoins',O,U,N,e*(L/2-width/2+.055),z,width,5.09/17-.014,.115,.071,rng.choice(['Stone.Warm','Stone.Light','Stone.2']))
        onbox(b,'Stone band',O,U,N,0,2.87,L+.12,.14,.23,.06,'Stone.Warm')
    roof(b,0,0,w,d,5.39,2.52,'Tile.Dark','y','timber','Plaster.Ash')
    chimney(b,-1.62,1.50,5.42,8.05,.60,.77)

def make_annex(b):
    w,d=3.5,6.0;base(b,w,d)
    story(b,0,0,w,d,.28,2.57,'timber',{'front':[('door',-.91,.28,.85,1.94),('shutter',.68,1.30,.82,.85)],'back':[('door',.56,.28,.84,1.92),('shutter',-.84,1.29,.71,.72)],'left':[('shutter',1.45,1.38,.70,.73)],'right':[]},'Plaster.Soot','regular')
    # An artisan's modest late-medieval tenement: short half-height chamber and tile roof.
    story(b,0,0,w,d,2.57,3.76,'timber',{'front':[('shutter',.13,2.85,.79,.64)],'back':[('shutter',0,2.84,.77,.63)],'left':[],'right':[]},'Plaster.OchreSoft','regular')
    roof(b,0,0,w,d,3.76,1.8,'Tile.Olive','y','timber','Plaster.Soot')
    chimney(b,.98,1.51,3.88,5.72,.55,.68)
    canopy(b,0,0,w,d,2.28,.68)

def make_arcade(b):
    w,d=7.2,6.7;base(b,w,d)
    # A continuous merchant parade, deep open ground-floor bays with heavy post-supported jetty.
    story(b,0,.42,w,d-.84,.30,2.83,'timber',{'front':[('shop',-2.18,.92,1.65,1.3),('shop',0,.92,1.74,1.3),('shop',2.18,.92,1.65,1.3)],'back':[('door',-2.30,.30,.90,1.98),('door',2.30,.30,.90,1.98),('shutter',0,1.33,.85,.77)],'left':[('shutter',1.05,1.38,.79,.77)],'right':[('shutter',-1.06,1.39,.80,.80)]},'Plaster.OchreSoft','regular')
    y0=-d*.5-.38
    for x in [-w*.47,-w*.16,w*.16,w*.47]:
        b.box('Arcade bearing post',(x,y0,1.43),(.23,.24,2.72),'Oak.Dark')
        b.box('Arcade plinth',(x,y0,.20),(.37,.37,.40),'Stone.Warm')
        b.box('Arcade capital',(x,y0,2.72),(.39,.38,.16),'Oak.End')
        for s in [-1,1]:b.beam('Arcade curved knee',(x,y0,2.20),(x+s*.39,y0,2.79),.14,.16,'Oak.Worn')
    cy=-.28;DD=d+.55
    story(b,0,cy,w+.08,DD,2.83,5.27,'timber',{'front':[('glass',-2.30,3.50,1.22,1.24),('glass',0,3.50,1.68,1.24),('glass',2.30,3.50,1.22,1.24)],'back':[('shutter',-1.83,3.51,.86,.89),('shutter',1.80,3.51,.85,.86)],'left':[('shutter',-.80,3.57,.82,.91)],'right':[('shutter',.80,3.57,.82,.91)]},'Plaster.Bone','studs')
    # Cloth-drapers' pattern: close studding with decorative diagonal panels below windows, not later ornate Tudor curves.
    sway_crosses(b,0,cy,w+.08,DD,2.94,3.42,panels=6)
    roof(b,0,cy,w+.08,DD,5.27,2.10,'Tile.Rust','x','timber','Plaster.Bone')
    chimney(b,2.32,.76,5.47,7.87,.64,.76)
    # Sparse folded wares in muted, natural colors. Their dimensions correspond to an actual cloth bolt.
    for x,co in [(-2.20,'Sign.Red'),(0,'Cloth.Faded'),(2.18,'Plaster.Grey')]:
        for k in range(2):
            b.box('Folded wool on counters',(x+.25,y0+.72,1.06+k*.095),(.57,.44,.085),co)
    sign(b,-2.76,y0+.02,2.62,'shop')

models=[
 ('Urban_Paris_Narrow_Shop',make_paris_narrow,'Tall narrow Parisian gable-fronted shop, ashlar lower storey, spandrel X braces.'),
 ('Urban_Paris_Twin_Gables',make_paris_twin,'Adjacent contrasting timber-fronted tenements and independent steep gables.'),
 ('Urban_London_Corner_Jetty',make_corner,'Double jettied corner commercial house with return frontage, timber oriels and carved support.'),
 ('Urban_London_Close_Studded',make_close,'Close-studded street house, paired shallow oriels, eaves-on-front peg-tile roof and dormer.'),
 ('Urban_Galleried_Inn',make_gallery,'Substantial stone-ground-floor inn and rear covered timber chamber gallery.'),
 ('Urban_Stone_Underframe',make_underframe,'Wealthy merchant dwelling on dressed stone arcade with timber upper storey and glazed oriel.'),
 ('Urban_Flint_Rubble_House',make_flint,'High-status urban flint and rubble house with long-and-short limestone quoins, steep framed gable.'),
 ('Urban_Row_Annex',make_annex,'Modest artisan tenement with low chamber, small shuttered windows and pent roof.'),
 ('Urban_Drapers_Arcade',make_arcade,'Open-front drapers row with oak bearing posts, three counters, close-studded chambers and muted folded wares.'),
]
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
gallery=bpy.context.scene;gallery.name='Urban houses • Asset gallery';setup_scene(gallery);gallery.render.resolution_x=1600;gallery.render.resolution_y=1000
for i,(name,col) in enumerate(assets):
 x=(i%3-1)*15;y=(1-i//3)*16;o=bpy.data.objects.new(name+' instance',None);o.instance_type='COLLECTION';o.instance_collection=col;o.location=(x,y,0);gallery.collection.objects.link(o);make_scale(gallery.collection,(x-4.3,y-3.7,0))
ground=Builder(gallery.collection);ground.box('Gallery ground',(0,0,-.10),(48,49,.20),'Ground');ground.flush();cam(gallery,(0,0,3.8),(32,-49,55),68)
# Set viewport to gallery and useful preset angle, no object selected.
for screen in bpy.data.screens:
 for region in screen.areas:
  if region.type=='VIEW_3D':
   region.spaces.active.region_3d.view_distance=55;region.spaces.active.region_3d.view_location=(0,0,3.2);region.spaces.active.region_3d.view_rotation=gallery.camera.rotation_euler.to_quaternion()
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
  c.data.ortho_scale=15.8
  for name,p in [('front',(12,-20,15)),('rear',(-12,20,15))]:
   c.location=p;c.rotation_euler=(Vector(target)-c.location).to_track_quat('-Z','Y').to_euler();scene.render.resolution_x=600;scene.render.resolution_y=600;scene.render.filepath=str(cfg.preview/(scene.name.split(' • ')[0]+'-'+name+'.png'));bpy.ops.render.render(write_still=True)
 bpy.context.window.scene=gallery;gallery.render.filepath=str(cfg.preview/'gallery.png');bpy.ops.render.render(write_still=True)
