"""Reopen the delivered blend and validate its appendable source collections."""
import bpy, json, math
from pathlib import Path
from mathutils import Vector

here = Path(__file__).resolve().parent
data = json.loads((here / "manifest.json").read_text())
assert len(data["collections"]) == 23
assert len(data["assets"]) == 23
assert {a["collection"] for a in data["assets"]} == set(data["collections"])
count = 0
for name, record in data["collections"].items():
    coll = bpy.data.collections[name]
    assert coll.asset_data is not None, name
    assert coll.instance_offset.length < 1e-6 and record["instance_offset"] == [0,0,0], name
    meshes = [o for o in coll.objects if o.type == "MESH"]
    assert meshes and len(meshes) == record["mesh_count"], name
    assert all(o.location.length < 1e-6 for o in meshes), name
    verts = [o.matrix_basis @ Vector(v) for o in meshes for v in o.bound_box]
    for i in range(3):
        lo,hi=min(v[i] for v in verts),max(v[i] for v in verts)
        assert abs(lo-record["local_bounds_m"][0][i]) < 1e-5, name
        assert abs(hi-record["local_bounds_m"][1][i]) < 1e-5, name
        if record["category"] == "road" and i < 2:
            assert abs(lo+2) < 1e-5 and abs(hi-2) < 1e-5, name
    for o in meshes:
        assert o.data.uv_layers, o.name
        assert all(math.isfinite(x) for v in o.data.vertices for x in v.co), o.name
        assert all(p.material_index < len(o.data.materials) for p in o.data.polygons), o.name
        count += len(o.data.polygons)
textures=[im for im in bpy.data.images if im.filepath.startswith("//textures/")]
assert len(textures)==27
for im in textures:
    assert im.packed_file and im.packed_file.size>0, im.name
    assert tuple(im.size)==(384,384),im.name
    assert (here/im.filepath[2:]).is_file(),im.name
for m in bpy.data.materials:
    if m.use_nodes:
        for node in m.node_tree.nodes:
            if node.type=="TEX_IMAGE":
                assert node.image and node.image.packed_file, (m.name,node.name)
assert len(bpy.data.scenes)==3
assert bpy.data.objects["Top view"].type=="CAMERA"
assert not bpy.data.libraries
print(f"Verified 23 local assets, {count:,} faces, 27 packed maps and three orthographic galleries.")
