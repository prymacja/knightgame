"""Reopen all source assets without touching runtime data or generating sprites.
blender -b --python asset_sources/settlements/validate_kit.py
"""
import bpy,json,math,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent
SOURCES={'town':'Town Buildings.blend','village':'Village_Architecture.blend','civic':'Civic Buildings.blend','props':'Settlement Props.blend','surfaces':'Settlement Surfaces.blend','gardens':'Gardens and Scale.blend'}
counts={};checks=0
def check(ok,label):
 global checks
 checks+=1
 if not ok:raise RuntimeError(label)
for folder,filename in SOURCES.items():
 p=ROOT/folder;spec=json.loads((p/'manifest.json').read_text());records=spec.get('models',spec.get('assets',[]));names=[]
 for r in records:
  n=r.get('collection',r.get('asset_collection',r.get('collection_name')));names.append(n)
 check(all(names) and len(names)==len(set(names)),folder+' unique collection registry')
 bpy.ops.wm.open_mainfile(filepath=str(p/filename),load_ui=False)
 check(not bpy.data.libraries,folder+' stand-alone source library')
 check(abs(bpy.context.scene.unit_settings.scale_length-1.)<1e-6,folder+' meter scale')
 mesh_count=0
 for n,r in zip(names,records):
  c=bpy.data.collections.get(n);check(c is not None and c.asset_data is not None,n+' registered Blender asset');check(c.instance_offset.length<1e-5,n+' zero collection offset')
  geometry=[o for o in c.all_objects if o.type in ('MESH','CURVE')];check(bool(geometry),n+' mesh/curve content');mesh_count+=len(geometry)
  for o in geometry:check((o.type=='CURVE' or (bool(o.data.vertices) and bool(o.data.polygons))) and len(o.data.materials)>0,n+' meaningful geometry/material '+o.name)
  scene=bpy.context.scene;linked=c.name not in scene.collection.children
  if linked:scene.collection.children.link(c)
  bpy.context.view_layer.update()
  points=[o.matrix_world@Vector(v) for o in geometry for v in o.bound_box]
  if linked:scene.collection.children.unlink(c)
  lo=[min(v[i] for v in points) for i in range(3)];hi=[max(v[i] for v in points) for i in range(3)];dims=[hi[i]-lo[i] for i in range(3)]
  check(all(math.isfinite(x) for x in lo+hi) and all(0.<x<30 for x in dims),n+' finite metric bounds')
  measured=r.get('dimensions_m',r.get('dimensions'))
  if measured is not None:check(max(abs(float(measured[i])-dims[i]) for i in range(3))<.035,n+' recorded bounds match mesh')
 for img in bpy.data.images:
  if img.source=='FILE' and img.size[0]>0:check(img.packed_file is not None or Path(bpy.path.abspath(img.filepath)).is_file(),folder+' resolved image '+img.name)
 counts[folder]=len(names);print(folder,len(names),'assets',mesh_count,'meshes')
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'Settlement Review.blend'),load_ui=False)
check(len(bpy.data.scenes)==2,'two independent review scenes')
check(len(bpy.data.libraries)==6,'all six source libraries linked')
for lib in bpy.data.libraries:check(lib.filepath.startswith('//') and Path(bpy.path.abspath(lib.filepath)).is_file(),'portable source link '+lib.filepath)
for sc in bpy.data.scenes:
 assets=[o for o in sc.objects if o.instance_collection]
 check(len(assets)>30 and all(tuple(o.scale)==(1.,1.,1.) for o in assets),sc.name+' unscaled collection instance layout')
 print(sc.name,len(assets),'metric instances')
check(sum(counts.values())==67,'66 editable source assets plus one metric scale witness')
print('Settlement Blender kit: ',checks,' checks, 0 failures',counts)
