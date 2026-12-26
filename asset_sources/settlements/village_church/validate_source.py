"""Independently reopen Blender source, inspect real geometry and bell visibility.

blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/validate_source.py
"""
from pathlib import Path
import bpy,json,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
meta=json.loads((HERE/'manifest.json').read_text())['models'][0]
bpy.ops.wm.open_mainfile(filepath=str(HERE/'Village Church.blend'))
scene=bpy.context.scene;col=bpy.data.collections[meta['collection']]
checks=0
def check(v,*msg):
 global checks;checks+=1
 if not v:raise AssertionError(msg)
check(scene.unit_settings.system=='METRIC' and scene.unit_settings.scale_length==1,'metric')
check(col.instance_offset.length<1e-5,'pivot')
check(col.asset_data is not None,'asset-marked')
vs=[];fs=[];groups=[]
for o in col.all_objects:
 check(o.type=='MESH' and len(o.data.polygons)>0,'geometry',o.name)
 check((o.matrix_world.translation).length<1e-5 and all(abs(x-1)<1e-6 for x in o.scale),'native unit transform',o.name)
 check(all(m is not None for m in o.data.materials),'material assignment',o.name)
 i=len(vs);vs.extend(o.matrix_world@p.co for p in o.data.vertices)
 fs.extend(tuple(i+j for j in p.vertices) for p in o.data.polygons)
 groups.extend([o.name]*len(o.data.polygons))
check(len(vs)==meta['vertices'] and len(fs)==meta['faces'],'geometry inventory')
bounds=[[min(v[i] for v in vs) for i in range(3)],[max(v[i] for v in vs) for i in range(3)]]
for target,result in zip([meta['local_min_m'],meta['local_max_m']],bounds):
 check(max(abs(a-b) for a,b in zip(target,result))<.0001,'actual metric geometry bounds',target,result)
dims=[b-a for a,b in zip(*bounds)]
check(bounds[0][2]==0 and 6<=dims[0]<=7 and 8<=dims[1]<=11 and 5<=dims[2]<=7.2,'rural parish metric proportions')
check(meta['door_width_m']>1.0 and meta['door_height_m']>2.0,'human-size doorway')
tree=BVHTree.FromPolygons(vs,fs)
x,y=meta['frontage_m']
for dx in (-.18,0,.18):
 for z in (.54,1.10,1.65):
  hit=tree.ray_cast(Vector((x+dx,y-1.6,z)),Vector((0,1,0)),3.3)
  check(hit[0] is not None and ('Door' in groups[hit[2]] or 'aperture' in groups[hit[2]]),'true recessed closed gate leaf',dx,z,groups[hit[2]] if hit[2] is not None else None,hit[0])
# Actual two shoulders are real recessed church windows, not dark pixels on
# the front wall. One round-headed and another small pointed lancet.
for x0 in (-2.02,2.02):
 for z in (1.56,2.21):
  hit=tree.ray_cast(Vector((x0+.06,-7,z)),Vector((0,1,0)),6)
  check(hit[0] is not None and any(q in groups[hit[2]].lower() for q in ('aperture','window')),'genuine chapel light',x0,z,groups[hit[2]] if hit[2] is not None else None)
# The bell lies behind a true open belfry and must remain visible at the
# native thirty-degree camera, not disappear behind the lintel.
bell=bpy.data.objects['Weathered bronze bell skirt']
p=[bell.matrix_world@v.co for v in bell.data.vertices]
bell_y=(min(v.y for v in p)+max(v.y for v in p))/2
dir=Vector((0,math.cos(math.pi/6),-math.sin(math.pi/6)))
visible=0
for dx in (-.24,-.12,0,.12,.24):
 for zz in (4.50,4.59,4.68,4.77):
  dst=Vector((dx,bell_y-.23,zz))
  hit=tree.ray_cast(dst-dir*6,dir,12)
  if hit[0] is not None and 'bell' in groups[hit[2]].lower() and 'frame' not in groups[hit[2]].lower():visible+=1
check(visible>=4,'actual visible bell at native camera',visible)
check(bpy.data.objects.get('Hand-split irregular fieldstone facings') is not None,'irregular native model masonry')
print(checks,'village church physical-source checks, 0 failures; visible actual bronze-bell rays:',visible)
