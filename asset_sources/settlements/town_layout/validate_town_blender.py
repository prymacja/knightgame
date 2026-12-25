"""Audit reopened linked Blender file and actual portal geometry.
Blender -b -t 2 --python .../validate_town_blender.py
"""
from pathlib import Path
import bpy,json,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
d=json.loads((HERE/'Town Layout.json').read_text())
bpy.ops.wm.open_mainfile(filepath=str(HERE/'Medieval Town.blend'))
scene=bpy.context.scene
checks=0
def check(v,*msg):
 global checks
 checks+=1
 if not v:raise AssertionError(msg)
check(scene.unit_settings.system=='METRIC' and scene.unit_settings.scale_length==1,'metric')
objs=[o for o in scene.objects if o.instance_type=='COLLECTION']
check(len(objs)==len(d['instances']),'instances',len(objs),len(d['instances']))
bounds={}
for v in d['instances']:
 o=bpy.data.objects.get(v['id']);check(o is not None,v['id'])
 check(o.instance_collection.name==v['collection'],v['id'],'wrong collection')
 check(o.instance_collection.instance_offset.length<1e-4,v['id'],'nonzero pivot')
 check((o.location-Vector((v['x'],v['y'],v['z']))).length<1e-4,v['id'],'translation')
 check(all(abs(s-1)<1e-6 for s in o.scale),v['id'],'scale')
 check(abs((math.degrees(o.rotation_euler.z)-v['rotation_deg']+180)%360-180)<1e-4,v['id'],'heading')
 c=o.instance_collection
 if c.name not in bounds:
  pts=[p.matrix_world@Vector(b) for p in c.all_objects if p.type in ('MESH','CURVE') for b in p.bound_box]
  check(bool(pts),v['id'],'no geometry')
  lo=[min(p[i] for p in pts) for i in range(3)];hi=[max(p[i] for p in pts) for i in range(3)]
  bounds[c.name]=(lo,hi)
 lo,hi=bounds[c.name]
 check(max(abs(a-b) for a,b in zip(lo,v['bounds_min_m']))<.005,v['id'],'min',lo,v['bounds_min_m'])
 check(max(abs(a-b) for a,b in zip(hi,v['bounds_max_m']))<.005,v['id'],'max',hi,v['bounds_max_m'])
for lib in bpy.data.libraries:
 check(lib.filepath.startswith('//../'),lib.filepath)
 check(Path(bpy.path.abspath(lib.filepath)).is_file(),lib.filepath)
 check('pass-' not in lib.filepath,lib.filepath,'temporary path')
# Intersect the actual scene geometry (not the plan's conservative rectangular
# footprints) through every gate. Include neighboring curtain/tower instances
# so a visually open arch cannot hide a masonry segment through its tunnel.
for gate in [v for v in d['instances'] if v['kind']=='fortification' and 'Gate' in v['collection']]:
 ob=bpy.data.objects[gate['id']]
 vs=[];fs=[]
 for other in [v for v in d['instances'] if v['kind']=='fortification' and math.hypot(v['x']-gate['x'],v['y']-gate['y'])<13]:
  inst=bpy.data.objects[other['id']]
  for src in inst.instance_collection.all_objects:
   if src.type!='MESH':continue
   m=inst.matrix_world@src.matrix_world;i=len(vs);vs.extend(m@p.co for p in src.data.vertices)
   fs.extend(tuple(i+j for j in p.vertices) for p in src.data.polygons)
 tree=BVHTree.FromPolygons(vs,fs)
 direction=ob.matrix_world.to_quaternion()@Vector((0,1,0))
 for x in (-.6,-.3,0,.3,.6):
  for z in (.3,.9,1.55,2.1):
   start=ob.matrix_world@Vector((x,-8,z))
   hit=tree.ray_cast(start,direction,16)
   check(hit[0] is None,'Blocked actual portal',gate['id'],x,z,hit)
# Closed castle gate and true connection to retained northern curtains.
castle=next(v for v in d['instances'] if v['collection']=='Castle_North_Facade')
check(castle.get('gate_closed'), 'castle gate is a closed facade')
verts=[];faces=[]
for other in [v for v in d['instances'] if v['kind']=='fortification' and v['y']>45]:
 inst=bpy.data.objects[other['id']]
 for src in inst.instance_collection.all_objects:
  if src.type!='MESH':continue
  mat=inst.matrix_world@src.matrix_world;i=len(verts)
  verts.extend(mat@p.co for p in src.data.vertices)
  faces.extend(tuple(i+j for j in p.vertices) for p in src.data.polygons)
tree=BVHTree.FromPolygons(verts,faces)
for x in (-.6,-.3,0,.3,.6):
 for z in (.3,.9,1.55,2.1):
  hit=tree.ray_cast(Vector((castle['x']+x,castle['y']-8,z)),Vector((0,1,0)),16)
  check(hit[0] is not None,'Closed actual castle gate must stop entry',x,z)
# Rays across northern enclosure at a human body height. Dense sampling
# catches visually disconnected wall stretches, especially the new joins.
for i in range(841):
 x=-52+i*.05
 hit=tree.ray_cast(Vector((x,47,1.1)),Vector((0,1,0)),14)
 check(hit[0] is not None,'Unjoined north perimeter castle geometry',x)
print(checks,'Blender assembly checks, 0 failures; exact bounds for',len(bounds),'instanced assets; actual gate clearances verified.',flush=True)
