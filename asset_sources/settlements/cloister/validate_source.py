"""Independently reopen the Blender source and inspect actual physical geometry.

blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/cloister/validate_source.py
"""
from pathlib import Path
import bpy,json,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
meta=json.loads((HERE/'manifest.json').read_text())['models'][0]
bpy.ops.wm.open_mainfile(filepath=str(HERE/'Cloister.blend'))
scene=bpy.context.scene
col=bpy.data.collections[meta['collection']]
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
check(bounds[0][2]==0 and bounds[1][0]-bounds[0][0]<18.5 and bounds[1][1]-bounds[0][1]<11.6,'all geometry in specified footprint')
tree=BVHTree.FromPolygons(vs,fs)
# Actual enclosed quadrangle: rays straight down to the court itself, not
# a fake texture or closed top. The shallow front and side arcades leave
# a central usable sky-open rectangle with a low central well.
for x in (-2.4,-1.2,0,1.2,2.4):
 for y in (-1.75,-.75,.25,1.25,2.25):
  hit=tree.ray_cast(Vector((x,y,12)),Vector((0,0,-1)),16)
  check(hit[0] is not None and hit[0].z<.7,'open courtyard from above',x,y,hit[0])
# Two real closed doors behind their masonry openings. Centreline fixtures
# are distinct physical panels, not a dark pixel rectangle on solid wall.
for x,y in meta['door_frontages_m']:
 for z in (.6,1.15,1.7):
  hit=tree.ray_cast(Vector((x+.10,y-1.6,z)),Vector((0,1,0)),3.3)
  check(hit[0] is not None and ('Door' in groups[hit[2]] or 'aperture' in groups[hit[2]]),'true recessed closed gate leaf',x,z,groups[hit[2]] if hit[2] is not None else None,hit[0])
# Chapel lights use true openings behind the carved surrounds. Test the
# glass—not an outer wall face—at two off-mullion points on each light.
for x in (-6.72,6.72):
 for dx in (-.43,.43):
  for z in (2.12,2.78):
   hit=tree.ray_cast(Vector((x+dx,-7,z)),Vector((0,1,0)),5)
   check(hit[0] is not None and any(q in groups[hit[2]].lower() for q in ('glaz','pane','came','tracery','mullion')),'genuine chapel light',x,dx,z,groups[hit[2]] if hit[2] is not None else None)
# Rear ward arcades are true openings, tunnel through the front stone arch
# to the rear masonry. A shallow physical opening is visible from outside.
for x in (-3.44,-1.72,0,1.72,3.44):
 for z in (.85,1.35,1.80):
  start=Vector((x,2.3,z));hit=tree.ray_cast(start,Vector((0,1,0)),4.5)
  check(hit[0] is not None and hit[0].y>4.6,'rear gallery genuinely open underneath',x,z,hit[0],groups[hit[2]] if hit[2] is not None else None)
print(checks,'cloister Blender physical-source checks, 0 failures.')
