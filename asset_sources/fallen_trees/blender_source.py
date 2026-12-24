"""Rebuild editable Blender meshes from the same deterministic bake geometry.

python asset_sources/fallen_trees/bake.py --skip-bake --mesh-json /tmp/fallen-trees-mesh.json
blender -b -t 1 -P asset_sources/fallen_trees/blender_source.py -- /tmp/fallen-trees-mesh.json
"""
import bpy
import sys
import json
from pathlib import Path
src=Path(sys.argv[sys.argv.index('--')+1])
data=json.loads(src.read_text())
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for block in list(bpy.data.meshes):
 if block.users==0: bpy.data.meshes.remove(block)
for block in list(bpy.data.materials):
 if block.users==0:bpy.data.materials.remove(block)
for index,tree in enumerate(data):
 verts=[];lookup={};faces=[];slots=[]
 for v,mat,var in tree['triangles']:
  face=[]
  for point in v:
   key=tuple(round(x,6) for x in point)
   if key not in lookup:
    lookup[key]=len(verts);verts.append(key)
   face.append(lookup[key])
  if len(set(face))<3:continue
  faces.append(face);slots.append(mat)
 mesh=bpy.data.meshes.new(f"{tree['name']} | Native geometry")
 mesh.from_pydata(verts,[],faces);mesh.update()
 ob=bpy.data.objects.new(tree['name'],mesh)
 bpy.context.collection.objects.link(ob)
 ob.location=(0,(index-4.5)*34,0)
 ob["native_pitch_world"]=2
 ob["source_bake"]="bake.py"
 ob["heading_zero"]="+X east"
 for name,rgb in zip(('Bark','Exposed timber','Hollow rotten wood','Moss','Shelf fungus'),tree['colors']):
  mat=bpy.data.materials.new(f"{tree['name']} – {name}")
  # Input palette is sRGB pigment; viewport uses linear display color.
  srgb=[x/255 for x in rgb]
  mat.diffuse_color=tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in srgb)+(1,)
  mesh.materials.append(mat)
 for polygon,slot in zip(mesh.polygons,slots):
  polygon.material_index=slot
bpy.ops.object.select_all(action='DESELECT')
bpy.context.scene.unit_settings.system='NONE'
for screen in bpy.data.screens:
 for area in screen.areas:
  if area.type=='VIEW_3D':
   area.spaces.active.region_3d.view_distance=180
   area.spaces.active.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).parent/'Fallen Trees.blend'),compress=True)
