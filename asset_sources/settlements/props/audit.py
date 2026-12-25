"""Reopen the delivered .blend and check asset identity, scale and dependencies."""
import json, math
from pathlib import Path
import bpy
from mathutils import Vector
p=Path(bpy.data.filepath).parent
records=json.loads((p/'manifest.json').read_text())['models']
assert len(records)==18
scene=bpy.context.scene
# The source collections are only instantiated in the QA gallery, deliberately
# not offset as if their gallery positions were asset coordinates.
for row in records:
    c=bpy.data.collections[row['collection']]
    assert c.asset_data is not None, c.name
    assert c.instance_offset.length<1e-6, c.name
    assert len(c.objects)==row['objects'], c.name
    scene.collection.children.link(c)
bpy.context.view_layer.update()
for row in records:
    c=bpy.data.collections[row['collection']]
    pts=[ob.matrix_world@Vector(v) for ob in c.objects for v in ob.bound_box]
    lo=[min(v[i] for v in pts) for i in range(3)]
    hi=[max(v[i] for v in pts) for i in range(3)]
    assert all(abs((hi[i]-lo[i])-row['dimensions_m'][i])<.001 for i in range(3)), c.name
    assert abs(lo[2])<.001 and abs(lo[0]+hi[0])<.001 and abs(lo[1]+hi[1])<.001, c.name
    assert all(ob.type in ('MESH','CURVE') and len(ob.data.materials)>0 for ob in c.objects),c.name
    assert all(math.isfinite(coord) for v in pts for coord in v),c.name
    scene.collection.children.unlink(c)
    print(c.name, 'OK',row['dimensions_m'],'m',len(c.objects),'objects')
assert scene.unit_settings.scale_length==1.0 and scene.unit_settings.system=='METRIC'
assert not [i for i in bpy.data.images if i.source=='FILE' and i.filepath and not i.packed_file]
assert not list(bpy.data.libraries)
print('Settlement prop audit: 18 collections, dimensions, origins, materials and dependencies correct.')
