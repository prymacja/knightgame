"""Editable metric late-medieval garden modules for Lord's Will.
Blender 4.3+: blender -b --python build_gardens.py. No external dependencies.
No sprite bake; collections are independent, instanced in a separate gallery.
"""
import bpy, math, random, json
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
OUT=Path(__file__).resolve().parent
rng=random.Random(54128)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1.0
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Overcast earth');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.24,.25,.20,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.55
scene.view_settings.view_transform='AgX'
COLS={}; M={}
def mat(name,c,rough=.91):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;M[name]=m;return m
for n,c in {'soil':(.115,.079,.049),'soil_dark':(.067,.044,.027),'soil_light':(.175,.124,.075),'turf':(.13,.16,.075),'turf_shade':(.075,.105,.044),'wood':(.19,.117,.052),'wood_old':(.105,.074,.035),'wood_lit':(.255,.169,.079),'leaf':(.15,.23,.074),'leaf_dark':(.075,.14,.043),'leaf_light':(.245,.31,.11),'stalk':(.29,.30,.095),'stem':(.12,.15,.045),'grain':(.40,.27,.09),'grain_pale':(.55,.38,.15),'grain_dark':(.26,.17,.052),'fruit':(.31,.075,.038),'stone':(.24,.23,.18),'stone_dark':(.13,.14,.105),'wicker':(.27,.18,.075),'wicker_light':(.39,.27,.10),'wicker_dark':(.15,.105,.055),'iron':(.105,.105,.09),'skin':(.55,.35,.21),'tunic':(.24,.24,.15),'leggings':(.17,.13,.087),'hair':(.105,.067,.042)}.items():mat(n,c)
# Restful broad mottling in the material itself, with no external images.
# The later native bake may sample color attributes/these editable shaders.
for name in ['soil','soil_dark','soil_light','turf','turf_shade','wood','wood_old','wood_lit','leaf','leaf_dark','leaf_light','wicker','wicker_light','wicker_dark']:
 m=M[name];nodes=m.node_tree.nodes;links=m.node_tree.links;bsdf=nodes.get('Principled BSDF');base=tuple(m.diffuse_color[:3]);co=nodes.new('ShaderNodeTexCoord');noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=13.0 if name.startswith('soil') else 8.0;noise.inputs['Detail'].default_value=2.;noise.inputs['Roughness'].default_value=.65;links.new(co.outputs['Object'],noise.inputs['Vector']);ramp=nodes.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.16;ramp.color_ramp.elements[0].color=(*[x*.72 for x in base],1);ramp.color_ramp.elements[1].position=.84;ramp.color_ramp.elements[1].color=(*[min(1,x*1.22) for x in base],1);links.new(noise.outputs['Fac'],ramp.inputs['Fac']);links.new(ramp.outputs['Color'],bsdf.inputs['Base Color'])

# Bake-friendly per-material editable polygon meshes. Geometry uses actual metric positions.
class Batch:
 def __init__(self):self.v=[];self.f=[];self.ids=[]
 def add(self,v,f,material):
  k=len(self.v);self.v.extend(v);self.f.extend(tuple(k+i for i in p) for p in f);self.ids.extend([material]*len(f))
 def emit(self,name,col):
  mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.v,[],self.f);mesh.update();ob=bpy.data.objects.new(name,mesh);col.objects.link(ob)
  for n in dict.fromkeys(self.ids):mesh.materials.append(M[n])
  ix={x.name:i for i,x in enumerate(mesh.materials)}
  for p,n in zip(mesh.polygons,self.ids):p.material_index=ix[n]
  return ob
 def box(self,c,s,m,rz=0.):
  cx,cy,cz=c;hx,hy,hz=[a*.5 for a in s];v=[]
  for z in [-hz,hz]:
   for x,y in [(-hx,-hy),(hx,-hy),(hx,hy),(-hx,hy)]:v.append((cx+x*cos(rz)-y*sin(rz),cy+x*sin(rz)+y*cos(rz),cz+z))
  self.add(v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
 def rod(self,a,b,r1,r2,m,n=6):
  a,b=Vector(a),Vector(b);axis=(b-a).normalized();u=axis.cross(Vector((0,0,1)))
  if u.length<.0001:u=axis.cross(Vector((0,1,0)))
  u.normalize();w=axis.cross(u);v=[tuple(p+r*(cos(i*2*pi/n)*u+sin(i*2*pi/n)*w)) for p,r in [(a,r1),(b,r2)] for i in range(n)]
  f=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)];self.add(v,f,m)
 def blob(self,c,s,m,n=8,rings=4):
  cx,cy,cz=c;sx,sy,sz=s;v=[(cx,cy,cz-sz)]
  for j in range(1,rings):
   t=-pi/2+pi*j/rings
   for i in range(n):a=2*pi*i/n;v.append((cx+sx*cos(t)*cos(a),cy+sy*cos(t)*sin(a),cz+sz*sin(t)))
  v.append((cx,cy,cz+sz));f=[(0,1+(i+1)%n,1+i) for i in range(n)]
  for j in range(rings-2):
   a,b=1+j*n,1+(j+1)*n
   f.extend((a+i,a+(i+1)%n,b+(i+1)%n,b+i) for i in range(n))
  a=1+(rings-2)*n;f.extend((len(v)-1,a+i,a+(i+1)%n) for i in range(n));self.add(v,f,m)
 def leaf(self,a,b,w,m):
  a,b=Vector(a),Vector(b);d=b-a;side=Vector((-d.y,d.x,0)).normalized()*w;mid=a.lerp(b,.55);top=mid+Vector((0,0,w*.45));self.add([tuple(a),tuple(mid+side),tuple(b),tuple(mid-side),tuple(top)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],m)
def make_col(name,info):
 col=bpy.data.collections.new(name);col.asset_mark();col.asset_data.description=info;col['description']=info;col['front']='-Y';col['units']='metres';COLS[name]=col;return col

def soil_base(batch,w,d,matname='soil'):
 batch.box((0,0,-.045),(w,d,.09),matname)
 # Quiet texture in low-relief stones and earth clods, not random painted floaters.
 for _ in range(round(w*d*4)):
  x=rng.uniform(-w/2+.065,w/2-.065);y=rng.uniform(-d/2+.065,d/2-.065);r=rng.uniform(.025,.069)
  batch.blob((x,y,.005),(r,r*.75,r*.36),rng.choice(['soil_dark','soil_light','soil']),6,3)

def mound(batch,x,y,w,d,h):
 n=8;rows=24;v=[]
 for j in range(rows+1):
  yy=y-d*.5+j*d/rows;zvar=1. if j in [0,rows] else rng.uniform(.72,1.26)
  for i in range(n+1):
   t=i/n;v.append((x+(t-.5)*w,yy,.005+h*zvar*math.sin(pi*t)**.66))
 f=[(j*(n+1)+i,j*(n+1)+i+1,(j+1)*(n+1)+i+1,(j+1)*(n+1)+i) for j in range(rows) for i in range(n)]
 # Close both ends down into the basal earth; never leave an open pipe.
 start=len(v);v.extend([(x-w*.5,y-d*.5,0.),(x+w*.5,y-d*.5,0.),(x-w*.5,y+d*.5,0.),(x+w*.5,y+d*.5,0.)]);f.append(tuple([start,start+1]+list(range(n,-1,-1))));last=rows*(n+1);f.append(tuple([start+3,start+2]+list(range(last,last+n+1))));f.append((start,start+2,start+3,start+1))
 batch.add(v,f,'soil_light')
 for k in range(10):
  xx=x+rng.uniform(-w*.35,w*.35);yy=y+rng.uniform(-d*.48,d*.48);rr=rng.uniform(.028,.062)
  batch.blob((xx,yy,.057),(rr,rr*.8,rr*.45),rng.choice(['soil_dark','soil_light','soil']),6,3)

def root_cabbage(b,x,y):
 z=.12;r=rng.uniform(.16,.24)
 for i in range(7):
  a=i*2*pi/7+rng.uniform(-.12,.12);tail=(x+r*cos(a),y+r*sin(a),rng.uniform(.09,.17));b.leaf((x,y,z),tail,r*.43,rng.choice(['leaf','leaf_dark','leaf_light']))
 b.blob((x,y,.17),(r*.50,r*.47,.11),'leaf',8,4)

def leek(b,x,y):
 h=rng.uniform(.27,.46);b.rod((x,y,.09),(x,y,h*.65),.027,.023,'stalk',5)
 for i in range(5):
  a=i*2*pi/5+rng.uniform(-.4,.4);b.leaf((x,y,.15),(x+cos(a)*.10,y+sin(a)*.10,h),.025,rng.choice(['leaf','leaf_light','leaf_dark']))

def herbs(b,x,y):
 for i in range(7):
  a=rng.uniform(0,2*pi);r=rng.uniform(.08,.15);h=rng.uniform(.12,.27);b.leaf((x,y,.09),(x+r*cos(a),y+r*sin(a),h),.050,rng.choice(['leaf','leaf_dark','leaf_light']))
 for i in range(3):
  a=rng.uniform(0,2*pi);r=.07;h=rng.uniform(.24,.31);b.rod((x,y,.09),(x+r*cos(a),y+r*sin(a),h),.008,.005,'stem',4);b.blob((x+r*cos(a),y+r*sin(a),h),(.027,.027,.02),'grain_pale',5,3)

def plots():
 col=make_col('Garden_Kitchen_Croft','4 × 4 m small domestic garden, collards/leeks/herbs and footpaths')
 ground=Batch();soil_base(ground,4,4);ground.box((0,0,.012),(.40,3.8,.025),'soil_dark');ground.box((0,0,.012),(3.8,.40,.025),'soil_dark');ground.emit('Kitchen garden earth and footpath',col)
 framework=Batch(); plants=Batch();
 for k,(x,y) in enumerate([(-1.0,-1.0),(1.0,-1.0),(-1.0,1.0),(1.0,1.0)]):
  for s in [-1,1]:
   framework.box((x+s*.76,y,.10),(.08,1.58,.20),rng.choice(['wood','wood_old','wood_lit']));framework.box((x,y+s*.76,.10),(1.58,.08,.20),rng.choice(['wood','wood_old','wood_lit']))
  for xx in [-.76,.76]:
   for yy in [-.76,.76]:framework.box((x+xx,y+yy,.13),(.10,.10,.26),'wood_old')
  framework.box((x,y,.054),(1.46,1.46,.11),'soil_light')
  n=3 if k==0 else 4
  for i in range(n):
   for j in range(n):
    xx=x+(i-(n-1)/2)*.37+rng.uniform(-.035,.035);yy=y+(j-(n-1)/2)*.37+rng.uniform(-.035,.035)
    [root_cabbage,leek,herbs,herbs][k](plants,xx,yy)
 framework.emit('Rough timber edging and soil beds',col);plants.emit('Collards, leeks and household medicinal herbs',col)

def field(crop):
 name='Garden_Grain_Strip' if crop else 'Garden_Fallow_Furrows';col=make_col(name,'4m tiling field strip, mature cereal' if crop else '4m tiling ploughed field strip')
 ground=Batch();soil_base(ground,4,4);verts=[];faces=[]
 # Continuous edge-to-edge furrows, 0.5m pitch, directly tile in Y.
 for i in range(8):
  x=-1.75+i*.5;mound(ground,x,0,.46,4,.09)
 ground.emit('Furrowed field and clods',col)
 if crop:
  grains=Batch()
  for i in range(8):
   for j in range(20):
    for sub in range(4):
     x=max(-1.96,min(1.96,-1.75+i*.5+rng.uniform(-.17,.17)));y=max(-1.96,min(1.96,-1.9+j*.2+rng.uniform(-.10,.10)));h=rng.uniform(.60,.99);lean=rng.uniform(-.05,.05);top=(x+lean,y+.03,h);grains.rod((x,y,.06),top,.0075,.005,'grain_dark',5)
     grains.leaf((x,y,h*.42),(x+lean+.07,y+.035,h*.65),.014,'grain');grains.rod((top[0],top[1],h-.13),top,.022,.012,rng.choice(['grain','grain_pale']),6)
     for k in range(4):
      z=h-.115+k*.026;grains.blob((top[0]+(-1)**k*.017,top[1],z),(.020,.016,.027),rng.choice(['grain_pale','grain','grain_dark']),6,3)
  grains.emit('Mature grain ears and stalks',col)

def orchard():
 col=make_col('Garden_Apple_Orchard_Tree','Old small orchard apple tree, pruned low, ripe fruit');b=Batch();b.rod((0,0,0),(.04,.03,.84),.14,.11,'wood_old',8);b.rod((.04,.03,.84),(-.04,.05,1.45),.10,.065,'wood',8)
 ends=[]
 for i in range(7):
  a=i*2*pi/7+rng.uniform(-.22,.22);root=(.01,.035,rng.uniform(.82,1.21));el=(.40*cos(a),.40*sin(a),rng.uniform(1.34,1.58));tip=(rng.uniform(.72,.90)*cos(a),rng.uniform(.72,.90)*sin(a),rng.uniform(1.80,2.25));b.rod(root,el,.065,.044,'wood',7);b.rod(el,tip,.044,.015,'wood_lit',6);ends.append(tip)
 for i in range(4):
  a=i*2*pi/4+.2;b.rod((0,0,.04),(.37*cos(a),.37*sin(a),.015),.08,.025,'wood_old',6)
 b.emit('Gnarled trunk, roots and pruned fruit branches',col)
 leaves=Batch();fruit=Batch()
 for tip in ends+[(0,0,2.20)]:
  for k in range(11):
   p=(tip[0]+rng.uniform(-.33,.33),tip[1]+rng.uniform(-.33,.33),tip[2]+rng.uniform(-.20,.20));r=rng.uniform(.18,.32);leaves.blob(p,(r,r*rng.uniform(.65,.94),r*rng.uniform(.43,.75)),rng.choice(['leaf','leaf_dark','leaf_light']),7,3)
  for k in range(16):
   a=rng.uniform(0,2*pi);r=rng.uniform(.16,.42);h=rng.uniform(-.21,.20);p=(tip[0]+.12*cos(a),tip[1]+.12*sin(a),tip[2]+h);end=(tip[0]+r*cos(a),tip[1]+r*sin(a),tip[2]+h+rng.uniform(-.10,.07));leaves.leaf(p,end,.055,rng.choice(['leaf','leaf_dark','leaf_light']))
  for k in range(4):
   p=(tip[0]+rng.uniform(-.27,.27),tip[1]+rng.uniform(-.27,.27),tip[2]+rng.uniform(-.20,.04));fruit.blob(p,(.048,.043,.045),'fruit',7,4)
 leaves.emit('Apple tree foliage clusters',col);fruit.emit('Ripe apples',col)

def skep(b,x,y,z):
 # Wicker frame and alternating woven rows, real open front-side bee entry.
 n=28;r=.25;h=.55
 for k in range(11):
  t=(k+.5)/11;rr=r*(1-t*t)**.55;zz=z+t*h
  for i in range(n):
   a=i*2*pi/n;aa=(i+1)*2*pi/n
   if k<2 and (abs((a+pi*.5+pi)%(2*pi)-pi)<.14 or abs((aa+pi*.5+pi)%(2*pi)-pi)<.14):continue
   b.rod((x+rr*cos(a),y+rr*sin(a),zz+.009*sin(2*a+k*pi)),(x+rr*cos(aa),y+rr*sin(aa),zz+.009*sin(2*aa+k*pi)),.023,.023,rng.choice(['wicker','wicker_light','wicker_dark']),6)
 for i in range(12):
  a=i*2*pi/12;prev=(x+r*cos(a),y+r*sin(a),z)
  for k in range(1,9):
   t=k/8.;rr=r*(1-t*t)**.55;end=(x+rr*cos(a),y+rr*sin(a),z+t*h);b.rod(prev,end,.011,.010,'wicker_dark',5);prev=end
 b.rod((x-.035,y,z+h),(x+.035,y,z+h+.035),.025,.022,'wicker',6)

def apiary():
 col=make_col('Garden_Wicker_Skep_Apiary','Small domestic medieval apiary with sheltered wicker skeps and wooden seats')
 wood=Batch();roof=Batch();skeps=Batch()
 for x in [-1.12,1.12]:
  for y in [-.48,.48]:wood.box((x,y,.82),(.13,.13,1.64),'wood_old',.02)
 for y in [-.48,.48]:wood.box((0,y,1.55),(2.45,.12,.12),'wood');wood.box((0,y,.31),(2.45,.12,.10),'wood_old')
 for j in range(7):wood.box((0,-.45+j*.15,.38),(2.35,.14,.09),rng.choice(['wood','wood_lit','wood_old']))
 # Two roof slopes, overlapping weathered board profiles.
 for sign in [-1,1]:
  for j in range(9):
   x=-1.15+j*.29;z=1.88-.19;ang=sign*math.atan2(.38,.75)
   # Explicit pitched roof plank face (slope in y-z plane).
   x0=x-.16;x1=x+.16;y0=0.;y1=sign*.78
   roof.add([(x0,y0,1.94),(x1,y0,1.94),(x1,y1,1.56),(x0,y1,1.56),(x0,y0,1.89),(x1,y0,1.89),(x1,y1,1.51),(x0,y1,1.51)],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],rng.choice(['wood','wood_lit','wood_old']))
 for x in [-.73,0,.73]:skep(skeps,x,-.13,.43)
 wood.emit('Timber shelter and skep seats',col);roof.emit('Weathered pitched plank roof',col);skeps.emit('Three woven wicker bee skeps',col)

def human():
 col=make_col('Reference_Human_175m','Non-game neutral clothed human metric scale witness, 1.75m tall');b=Batch()
 # Standing commoner, head crown exactly 1.75m, real scale only.
 b.blob((0,0,1.63),(.095,.092,.12),'skin',8,5);b.blob((0,.015,1.685),(.098,.096,.065),'hair',8,4);b.rod((0,0,1.48),(0,0,1.55),.055,.052,'skin',7)
 b.blob((0,0,1.23),(.22,.12,.30),'tunic',8,4);b.box((0,0,.98),(.33,.21,.23),'tunic');b.box((0,0,1.06),(.34,.22,.04),'wood_old')
 for s in [-1,1]:
  b.rod((s*.092,0,.92),(s*.105,0,.52),.085,.067,'leggings',8);b.rod((s*.105,0,.52),(s*.11,0,.13),.067,.048,'leggings',7);b.blob((s*.11,-.055,.07),(.072,.13,.07),'wood_old',8,4)
  b.rod((s*.19,0,1.42),(s*.25,0,1.56),.070,.050,'tunic',7);b.rod((s*.25,0,1.56),(s*.26,-.025,.98),.047,.034,'tunic',7);b.blob((s*.26,-.026,.93),(.039,.032,.065),'skin',7,4)
 b.emit('Scale-only commoner, not a future sprite',col)
plots();field(True);field(False);orchard();apiary();human()
# Asset collections remain at local origin, not linked to the active gallery.
# Only collection instances are laid out for presentation; they preserve local pivot.
gallery=bpy.data.collections.new('Garden kit preview — instances only');scene.collection.children.link(gallery)
def instance(col,at):
 ob=bpy.data.objects.new(col.name+' inst',None);ob.instance_type='COLLECTION';ob.instance_collection=col;ob.location=at;gallery.objects.link(ob);return ob
layout=[('Garden_Kitchen_Croft',(-4.6,-2.8,0)),('Garden_Grain_Strip',(0,-2.8,0)),('Garden_Fallow_Furrows',(4.6,-2.8,0)),('Garden_Apple_Orchard_Tree',(-3,2.8,0)),('Garden_Wicker_Skep_Apiary',(1.0,2.8,0)),('Reference_Human_175m',(4.0,2.8,0))]
for name,at in layout:instance(COLS[name],at)
floor=Batch();floor.box((0,0,-.12),(14,10,.12),'turf_shade');floor.emit('Preview ground only',gallery)
def aim(ob,at):ob.rotation_euler=(Vector(at)-ob.location).to_track_quat('-Z','Y').to_euler()
cam_data=bpy.data.cameras.new('Metric orthographic');cam_data.type='ORTHO';cam_data.ortho_scale=17.4;cam=bpy.data.objects.new('Metric orthographic',cam_data);gallery.objects.link(cam);cam.location=(7,-12,12);aim(cam,(0,0,.15));scene.camera=cam
ld=bpy.data.lights.new('Sun key','SUN');ld.energy=2.2;ld.angle=.16;sun=bpy.data.objects.new('Sun key',ld);gallery.objects.link(sun);sun.location=(-4,-6,9);aim(sun,(0,0,0))
scene.render.resolution_x=1440;scene.render.resolution_y=1000;scene.render.image_settings.file_format='PNG';scene.render.filepath='/tmp/kg-settlement-gardens.png'
# Save metric editable source before rendering; no pixels or game assets written.
manifest={"units":"m","up":"+Z","front":"-Y","assets":[]}
for name,c in COLS.items():
 points=[o.matrix_world@Vector(v) for o in c.objects if o.type=='MESH' for v in o.bound_box];mins=[min(p[i] for p in points) for i in range(3)];maxs=[max(p[i] for p in points) for i in range(3)]
 manifest['assets'].append({'name':name,'collection':name,'dimensions':[round(maxs[i]-mins[i],4) for i in range(3)],'bounds_min':[round(x,4) for x in mins],'bounds_max':[round(x,4) for x in maxs],'collection_instance_offset':[0,0,0],'description':c['description'],'scale_reference_only':name.startswith('Reference_')})
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Gardens and Scale.blend'),compress=True)
bpy.ops.render.render(write_still=True)
