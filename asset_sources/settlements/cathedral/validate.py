"""Audit the persisted editable Gothic exterior. Run:
blender -b 'Gothic Cathedral.blend' --python validate.py
"""
from pathlib import Path
import bpy, math, json, sys
from mathutils import Vector
ROOT=Path(__file__).resolve().parent
rec=json.loads((ROOT/'manifest.json').read_text())['models'][0]
checks=0;bad=[]
def ck(ok,label):
 global checks
 checks+=1
 if not ok:bad.append(label);print('FAIL',label)
col=bpy.data.collections.get(rec['collection'])
ck(col is not None,'stable cathedral collection')
ck(bool(col.asset_data),'marked as native Blender asset')
ck(col.library is None,'local source asset, not unresolved linked collection')
ck(tuple(col.instance_offset)==(0,0,0),'zero collection instance offset')
ck(col['units']=='1 m per Blender unit' and col['front']=='-Y' and col['ground_z']==0.,'metric centered coordinate convention')
ck(len(col.objects)==rec['objects'],'editable semantic geometry group count')
ck(sum(len(o.data.vertices) for o in col.objects)==rec['vertices'],'exact persisted vertex count')
mins=[float('inf')]*3;maxs=[float('-inf')]*3
for ob in col.objects:
 ck(ob.type=='MESH',f'{ob.name}: native editable mesh')
 ck(ob.location.length<1e-6 and ob.rotation_euler.to_quaternion().angle<1e-6 and all(abs(x-1)<1e-6 for x in ob.scale),f'{ob.name}: identity geometric transforms')
 ck(bool(ob.data.polygons) and bool(ob.data.materials),f'{ob.name}: faces and actual materials')
 ck(all(math.isfinite(x) for v in ob.data.vertices for x in v.co),f'{ob.name}: finite geometry')
 ck(all(p.material_index<len(ob.data.materials) for p in ob.data.polygons),f'{ob.name}: valid material assignments')
 for v in ob.data.vertices:
  for i,x in enumerate(v.co):
   mins[i]=min(mins[i],x);maxs[i]=max(maxs[i],x)
ck(abs(mins[2])<1e-5,'touches ground exactly')
ck(abs(maxs[0]+mins[0])<1e-5 and abs(maxs[1]+mins[1])<1e-5,'full footprint centered')
for i,x in enumerate(rec['dimensions_m']):ck(abs(maxs[i]-mins[i]-x)<.001,f'exact dimension {i}')
for key in ['Flying buttress voussoirs','Flying buttress support piers','Stone aperture reveals','Rose and foiled tracery','Belfry corner shafts','Open parapet tracery','Radially laid apse slates','Individually laid slate courses','Weathered ashlar courses','West entrance treads','Great west entrance treads','Transept angle buttresses','Crossing octagonal belfry','Stone devotional figures']:
 ck(col.objects.get(key) is not None,f'exterior Gothic feature group exists: {key}')
ref=bpy.data.collections.get('QA_Cathedral_Adult_1m75')
ck(ref is not None and ref.asset_data is None,'1.75 m QA figure is separate, not an asset')
ck(abs(max(v.co.z for o in ref.objects for v in o.data.vertices)-1.75)<1e-5,'reference 1.75 m exact')
ck(all(img.packed_file or img.source in {'GENERATED','VIEWER'} for img in bpy.data.images),'no external image dependencies')
ck(not bpy.data.libraries,'no external blend dependencies')
sc=bpy.data.scenes.get('Cathedral Exterior Source and Study')
ck(col.name in sc.collection.children and sc.camera is not None,'source/QA scene reopens with camera')
# Actual geometric rays from west through four upper tower windows. The old
# overlapping west end clerestory occluded the inward pair; verify nothing
# except the intended glass/tracery hits the interior region now.
deps=sc.view_layers[0].depsgraph
bpy.context.window.scene=sc
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
allowed=('Recessed aperture panels','Stained leaded glazing','Glass lead cames','Tracery bars','Rose and foiled tracery','Cut portal and window mouldings','Window sill and drip','Stone aperture reveals')
for sx in (-1,1):
 for win in (-1,1):
  xx=sx*5.78+win*1.06
  for xoff in [-.27,0,.27]:
   for z in [10.0,11.0,12.0,12.6]:
    result=sc.ray_cast(deps,Vector((xx+xoff,mins[1]-3,z)),Vector((0,1,0)),distance=10.)
    ob=result[4]
    ck(result[0] and ob is not None and ob.name.startswith(allowed),f'west tower glass ray {sx},{win},{xoff},{z}: '+(ob.name if ob else 'no hit'))
# Exact positions of front door and rose aperture center: these intentionally
# have a recessed physical backing rather than unsupported open shell.
for x,z,names in [(0,2.4,('Recessed aperture panels','Door boards and straps')),(5.78,1.8,('Recessed aperture panels','Door boards and straps')),(0,11.265,('Rose and foiled tracery','Rose window recessed glass','Rose pane fields'))]:
 result=sc.ray_cast(deps,Vector((x,mins[1]-3,z)),Vector((0,1,0)),distance=10.)
 ob=result[4]
 ck(result[0] and ob is not None and ob.name.startswith(names),f'west opening {x},{z}: '+(ob.name if ob else 'no hit'))
print(f'Gothic cathedral: {checks} checks, {len(bad)} failures. Measured extent {tuple(round(maxs[i]-mins[i],4) for i in range(3))}')
if bad:sys.exit(1)
