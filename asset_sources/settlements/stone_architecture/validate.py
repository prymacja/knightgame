"""Reopen and validate the ten editable metre-scale stone architecture models."""
from pathlib import Path
import bpy,json,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parent
models=json.loads((root/'manifest.json').read_text())['models']
checks=0
def check(cond,label):
    global checks
    assert cond,label
    checks+=1
def trees(col):
    return [BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]) for o in col.objects if o.type=='MESH']
def first_hit(ts,origin,direction,length):
    hits=[t.ray_cast(Vector(origin),Vector(direction),length) for t in ts]
    return [h for h in hits if h[0] is not None]
check(len(models)==10,'ten asset entries')
for rec in models:
    col=bpy.data.collections[rec['collection']]
    check(col.asset_data is not None,col.name+' asset mark')
    check(tuple(col.instance_offset)==(0,0,0),col.name+' zero asset pivot')
    geom=[]
    for o in col.objects:
        check(o.type=='MESH' and len(o.data.polygons)>0,o.name+' geometry')
        check(bool(o.data.materials) and all(mat is not None for mat in o.data.materials),o.name+' material assignments')
        vv=[o.matrix_world@v.co for v in o.data.vertices]
        check(all(math.isfinite(x) for v in vv for x in v),o.name+' finite vertices')
        geom+=vv
    low=[min(v[i] for v in geom) for i in range(3)]
    high=[max(v[i] for v in geom) for i in range(3)]
    check(abs(low[2])<1e-5 and abs(low[0]+high[0])<1e-5 and abs(low[1]+high[1])<1e-5,col.name+' ground-centered')
    check(all(abs(a-b)<1e-5 for a,b in zip(low,rec['local_min_m'])),col.name+' low bounds')
    check(all(abs(a-b)<1e-5 for a,b in zip(high,rec['local_max_m'])),col.name+' high bounds')
    check(all(abs(high[i]-low[i]-rec['dimensions_m'][i])<1e-5 for i in range(3)),col.name+' exact dimensions')
    check(any(col in list(sc.collection.children) for sc in bpy.data.scenes),col.name+' source scene')
    print(col.name, 'origin, bounds, materials, scene, asset OK')
gate=bpy.data.collections['Stone_Postern_Gate'];ts=trees(gate)
# Gate is a true through opening, not an image of an arch in a solid wall.
for x in (-.90,-.45,0.,.45,.90):
    for z in (.27,.90,1.75,2.38,2.52):
        check(not first_hit(ts,(x,-8,z),(0,1,0),16),(x,z,'gate aperture physical ray'))
# Verify inner wall corridor does not extend indefinitely; ray through
# deliberate jamb at both sides must meet masonry instead.
for x in (-1.65,1.65):
    check(bool(first_hit(ts,(x,-8,1.7),(0,1,0),16)),('gate side pier',x))
for rec in models:
    if 'join_centres_m' not in rec:continue
    col=bpy.data.collections[rec['collection']]; ts=trees(col)
    for endpoint in rec['join_centres_m']:
        x,y,_=endpoint
        # The nominal end can be exactly on the last polygon edge; use
        # 0.05 m inboard. Wall walk and base must exist there.
        if abs(x-rec['local_min_m'][0])<.01:x+=.05
        elif abs(x-rec['local_max_m'][0])<.01:x-=.05
        if abs(y-rec['local_min_m'][1])<.01:y+=.05
        elif abs(y-rec['local_max_m'][1])<.01:y-=.05
        hits=first_hit(ts,(x,y,4.35),(0,0,-1),1)
        check(bool(hits) and abs(max(h[0].z for h in hits)-rec['walk_top_z_m'])<.015,(col.name,'continuous walk at end',endpoint))
gal=bpy.data.scenes['Stone Architecture — Overview']
check(len([o for o in gal.objects if o.instance_collection and o.instance_collection.name.startswith('Stone_')])==len(models),'gallery collection instances')
check(all(tuple(o.scale)==(1,1,1) for o in gal.objects if o.instance_collection),'unscaled gallery')
for sc in bpy.data.scenes:
    witnesses=[o for o in sc.objects if o.name.startswith('Scale ') and o.type=='MESH']
    if not witnesses:continue
    z=max((o.matrix_world@v.co).z for o in witnesses for v in o.data.vertices)
    check(abs(z-1.75)<.001,sc.name+' 1.75 m witness')
check(not bpy.data.libraries and all(i.source!='FILE' or i.packed_file for i in bpy.data.images),'no external dependencies')
print(f'Stone Architecture: {checks} checks passed, 0 failures; 25 direct passage rays and six modular joins.')
