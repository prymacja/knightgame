"""Generate the village church's one native south-front image and real projected mask.
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/bake.py
The runtime files are ordinary PNG/JSON, in exactly the existing crop convention.
"""
from pathlib import Path
import tempfile,importlib.util,hashlib,json
from types import SimpleNamespace
import bpy
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
def load(path,name):
    spec=importlib.util.spec_from_file_location(name,path);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
bake=load(HERE.parent/'bake'/'bake.py','settlement_native_bake')
shadow=load(HERE.parent/'pixel_town_preview'/'project_shadows.py','village_church_projection')
vermis=load(HERE.parent/'runtime_maps'/'vermis.py','settlement_native_vermis')
out=HERE.parents[2]/'abbey4'/'art'/'settlements'/'village_church'
src=HERE/'Village Church.blend';name='Village_Stone_Parish_Church'
cfg=SimpleNamespace(samples=24,threads=2,max_pixels=3500000)
s,camera,aov,direction=bake.init_scene(cfg)
with bpy.data.libraries.load(str(src),link=False,assets_only=True) as (available,dest):
    assert name in available.collections
    dest.collections=[name]
coll=dest.collections[0]
points,lo,hi=bake.bounds_of(s,coll)
palette=bake.add_material_aov(coll)
with tempfile.TemporaryDirectory(prefix='village-church-native-') as tmp:
    raw=bake.render_pack(s,camera,aov,direction,coll,points,[2],cfg,Path(tmp))
    i,c,m,anchor=raw[0]
    color,material,anchor=bake.reduce_pixels(c,m,anchor,palette,False)
# Final art treatment stays in the exact existing native crop; the common
# settlement palette is shared by the other town and village assets. Do not process
# the registered material or shadow mask through the pigment finish.
color=np.array(vermis.style(Image.fromarray(color),origin=(-anchor[0],-anchor[1])))
out.mkdir(parents=True,exist_ok=True)
Image.fromarray(color).save(out/(name+'.png'),compress_level=8)
Image.fromarray(material).save(out/(name+'_spec.png'),compress_level=8)
mesh=shadow.source_meshes(coll);footfall,shadow_anchor=shadow.cast(mesh,0)
footfall.save(out/(name+'_shadow.png'),compress_level=8)
h,w=color.shape[:2]
meta={'schema':1,'collection':name,'source':src.relative_to(HERE.parent).as_posix(),'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),
      'px_per_m':24,'elevation_deg':30,'heading_order':['S'],'angles_deg':[0],
      'frames':[{'heading':'S','rotation_deg':0,'rect':[0,0,w,h],'anchor':list(anchor),'opaque_pixels':int(np.count_nonzero(color[:,:,3]))}],
      'metric_bounds':[[round(v,5) for v in lo],[round(v,5) for v in hi]],'atlas_size_px':[w,h],
      'pigment':name+'.png','material':name+'_spec.png','material_channels':['response_strength','gloss','warm_metal_tint','coverage'],
      'anchor_convention':'relative to trimmed rect, top-left corner, integer pixel boundary at projected local ground origin',
      'projection':'x=24*world_x, y=-12*world_y-24*cos(30deg)*world_z; world y points north; no independent scaling',
      'render_samples':cfg.samples,'source_responses':palette,'coverage_rule':'half coverage',
      'pigment_finish':'shared Vermis native-grid clustered ordered dither and clustered weathering',
      'shadow':{'file':name+'_shadow.png','anchor':shadow_anchor,'size':list(footfall.size),'solar_direction':list(shadow.LIGHT)},
      'frontage_m':json.loads((HERE/'manifest.json').read_text())['models'][0]['frontage_m'],'exterior_only':True}
(out/(name+'.json')).write_text(json.dumps(meta,indent=2)+'\n')
print('Village church sprite',w,h,'anchor',anchor,'shadow',footfall.size,shadow_anchor,flush=True)
