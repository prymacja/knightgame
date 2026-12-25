"""Run: blender -b 'Civic Buildings.blend' --python validate.py"""
from pathlib import Path
import bpy, json, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parent
models=json.loads((root/'manifest.json').read_text())['models']
assert len(models)==6
for rec in models:
    col=bpy.data.collections[rec['collection']]
    assert col.asset_data is not None, col.name
    assert tuple(col.instance_offset)==(0,0,0)
    pts=[]
    for o in col.objects:
        assert o.type=='MESH' and len(o.data.polygons)>0
        assert o.data.materials and all(m is not None for m in o.data.materials)
        for v in o.data.vertices:
            p=o.matrix_world @ v.co
            assert all(math.isfinite(x) for x in p)
            pts.append(p)
    low=[min(p[i] for p in pts) for i in range(3)]
    high=[max(p[i] for p in pts) for i in range(3)]
    assert abs(low[2])<1e-5 and abs(low[0]+high[0])<1e-5 and abs(low[1]+high[1])<1e-5,(col.name,low,high)
    assert all(abs(high[i]-low[i]-rec['dimensions_m'][i])<.001 for i in range(3))
    assert col in list(bpy.data.scenes[col.name+' Source'].collection.children)
    print(col.name, 'origin, bounds, materials, scene, asset OK')
gate=bpy.data.collections['Civic_Town_Gatehouse']
trees=[]
for o in gate.objects:
    trees.append(BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices], [p.vertices[:] for p in o.data.polygons]))
for x in (-.70,0,.70):
    for z in (.30,1.30,1.75,2.4):
        for tree in trees:
            assert tree.ray_cast(Vector((x,-8,z)),Vector((0,1,0)),16)[0] is None,(x,z,'gate passage obstructed')
human=bpy.data.collections['QA_Human_1m75']
assert abs(max((o.matrix_world @ v.co).z for o in human.objects for v in o.data.vertices)-1.75)<.001
gal=bpy.data.scenes['Civic Kit Overview']
assert len([o for o in gal.objects if o.instance_collection and o.instance_collection.name.startswith('Civic_')])==6
assert not bpy.data.libraries and all(i.source!='FILE' or i.packed_file for i in bpy.data.images)
print('All 6 assets validated; open gate clearance 12/12 rays; human 1.75 m; gallery; no external dependencies.')
