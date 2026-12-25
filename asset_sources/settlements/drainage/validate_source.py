"""Reopen native drainage source, audit actual channel and crossing geometry.

blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/drainage/validate_source.py
"""
from pathlib import Path
import bpy,json,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
manifest=json.loads((HERE/'manifest.json').read_text())['models']
bpy.ops.wm.open_mainfile(filepath=str(HERE/'Drainage Kit.blend'))
checks=0
def check(v,*msg):
 global checks;checks+=1
 if not v:raise AssertionError(msg)
check(bpy.context.scene.unit_settings.system=='METRIC' and bpy.context.scene.unit_settings.scale_length==1,'metric')
def geometry(col,offset=(0,0,0)):
 vs=[];fs=[]
 for o in col.all_objects:
  check(o.type=='MESH' and len(o.data.polygons)>0,'editable meshes')
  check(all(m is not None for m in o.data.materials),'material assignment')
  check(all(abs(x-1)<1e-6 for x in o.scale),'native unit scale')
  i=len(vs);vs.extend(o.matrix_world@p.co+Vector(offset) for p in o.data.vertices)
  fs.extend(tuple(i+j for j in p.vertices) for p in o.data.polygons)
 return vs,fs
meshes={}
for m in manifest:
 col=bpy.data.collections[m['collection']]
 check(col.asset_data is not None and col.instance_offset.length<1e-5,'origin/assetmark')
 vs,fs=geometry(col)
 check(len(vs)==m['vertices'] and len(fs)==m['faces'],'geometry inventory')
 lo=[min(p[i] for p in vs) for i in range(3)];hi=[max(p[i] for p in vs) for i in range(3)]
 check(max(abs(a-b) for a,b in zip(lo,m['local_min_m']))<1e-4,'bounds min',m['collection'])
 check(max(abs(a-b) for a,b in zip(hi,m['local_max_m']))<1e-4,'bounds max',m['collection'])
 meshes[col.name]=(vs,fs)
# Three true repeated modules: no open break at their exact 2m ends.
vs=[];fs=[]
for x in (-2,0,2):
 a,b=meshes['Drain_Gutter_2m'];i=len(vs);vs.extend(v+Vector((x,0,0)) for v in a)
 fs.extend(tuple(i+j for j in f) for f in b)
tree=BVHTree.FromPolygons(vs,fs)
for i in range(119):
 x=-2.95+i*.05
 for y in (-.11,0,.11):
  hit=tree.ray_cast(Vector((x,y,1)),Vector((0,0,-1)),2)
  check(hit[0] is not None and -.18<hit[0].z<-.10,'uninterrupted depressed water/bed at repeat joins',x,y,hit[0])
 for y in (-.255,.255):
  hit=tree.ray_cast(Vector((x,y,1)),Vector((0,0,-1)),2)
  check(hit[0] is not None and -.045<hit[0].z<.05,'continuous stone-lined banks',x,y,hit[0])
tree=BVHTree.FromPolygons(*meshes['Drain_Stone_Footbridge'])
# Real raised stone crossing, spanning the channel, with room for its
# water to continue along X underneath the lintel.
for x in (-.49,-.25,.25,.49):
 for y in (-.38,-.20,0,.20,.38):
  hit=tree.ray_cast(Vector((x,y,1)),Vector((0,0,-1)),2)
  check(hit[0] is not None and .04<hit[0].z<.12,'shallow continuous slab deck',x,y,hit[0])
for y in (-.16,-.08,0,.08,.16):
 for z in (-.12,-.07,-.04,0):
  hit=tree.ray_cast(Vector((-.75,y,z)),Vector((1,0,0)),1.5)
  check(hit[0] is None,'unobstructed ditch under crossing',y,z,hit[0])
print(checks,'drainage actual Blender geometry checks, 0 failures.')
