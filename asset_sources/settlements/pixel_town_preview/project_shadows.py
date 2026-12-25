"""Generate physically projected ground-shadow silhouettes for a diagnostic town
composition. Uses actual editable source meshes, not a circle or flattened sprite.
blender -b -t 2 -P project_shadows.py -- --request requests.json --out /tmp/shadows
Request list entries: collection/library/rotation_deg. Paths relative to settlements.
The compositor unions these binary/feathered masks so overlapping shade never darkens twice.
"""
import argparse, json, math, sys, ctypes, subprocess, tempfile, hashlib
from pathlib import Path
import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from mathutils import Matrix

ROOT=Path(__file__).resolve().parents[1]
PITCH=24.
# Same fixed screen-space upper-left sun as bake.py
LIGHT=(-.38,-.58,.72)
SUPER=2
def source_meshes(coll):
    bpy.context.scene.collection.children.link(coll)
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    meshes=[]
    for o in coll.all_objects:
        if o.type not in ('MESH','CURVE','SURFACE','FONT'): continue
        ev=o.evaluated_get(deps)
        mesh=ev.to_mesh()
        if not mesh: continue
        # A matrix multiplication once per object, not once per triangle.
        n=len(mesh.vertices); raw=np.empty(n*3,np.float32)
        mesh.vertices.foreach_get("co",raw)
        transform=np.array(ev.matrix_world,dtype=np.float32)
        points=raw.reshape((-1,3))@transform[:3,:3].T+transform[:3,3]
        loops=np.empty(len(mesh.loops),dtype=np.int32)
        mesh.loops.foreach_get("vertex_index",loops)
        start=np.empty(len(mesh.polygons),dtype=np.int32)
        count=np.empty_like(start)
        mesh.polygons.foreach_get("loop_start",start)
        mesh.polygons.foreach_get("loop_total",count)
        mesh.calc_loop_triangles()
        triangles=np.empty(len(mesh.loop_triangles)*3,dtype=np.int32)
        mesh.loop_triangles.foreach_get("vertices",triangles)
        if n and len(start): meshes.append((points,loops,start,count,triangles.reshape((-1,3))))
        ev.to_mesh_clear()
    bpy.context.scene.collection.children.unlink(coll)
    return meshes

def cast(meshes,heading):
    rad=math.radians(heading);c=math.cos(rad);s=math.sin(rad)
    # XY footprint of the oblique sun projection on the physical ground z=0.
    # Screen projection remains orthographic at 30 deg.
    matrix=np.array([[c,-s,-LIGHT[0]/LIGHT[2]],[-.5*s,-.5*c,.5*LIGHT[1]/LIGHT[2]]],dtype=np.float32)*PITCH
    polies=[]
    low=np.array([np.inf,np.inf]);high=-low
    for p,loops,start,count,_ in meshes:
        xy=p@matrix.T
        low=np.minimum(low,xy.min(axis=0));high=np.maximum(high,xy.max(axis=0))
        polies.append((xy,loops,start,count))
    x0,y0=np.floor(low).astype(int)-3
    x1,y1=np.ceil(high).astype(int)+3
    W,H=x1-x0,y1-y0
    im=Image.new("L",(W*SUPER,H*SUPER))
    d=ImageDraw.Draw(im)
    for xy,loops,start,count in polies:
        xy=np.round((xy-[x0,y0])*SUPER).astype(np.int32)
        for i,k in zip(start,count):
            if k<3:continue
            pp=xy[loops[i:i+k]]
            d.polygon([tuple(v) for v in pp.tolist()],fill=255)
    # One native pixel of edge feathering only. Full coverage stays exactly full.
    im=im.resize((W,H),Image.Resampling.BOX).filter(ImageFilter.GaussianBlur(.52))
    return im,[-int(x0),-int(y0)]

def compile_raster():
    # Build small local diagnostic helper in a temporary directory.
    # Linux/macOS compiler; the optional no-depth preview works on any host.
    home=tempfile.TemporaryDirectory(prefix="town-depth-")
    dylib=Path(home.name)/"raster.so"
    subprocess.run(["cc","-O3","-shared","-fPIC",str(Path(__file__).with_name("depth_raster.c")),"-o",str(dylib),"-lm"],check=True)
    lib=ctypes.CDLL(str(dylib))
    F=np.ctypeslib.ndpointer(np.float32,flags="C_CONTIGUOUS")
    I=np.ctypeslib.ndpointer(np.int32,flags="C_CONTIGUOUS")
    lib.raster_depth.argtypes=[F,ctypes.c_int,ctypes.c_int,F,I,ctypes.c_int]
    lib.raster_depth.restype=None
    return home,lib

def depth_projection(meshes,heading,frame,lib):
    # Same coordinate transform and trimmed anchor as actual directional bake.
    # Native 2x sample grid covers hard antialiased edge cells, and its maximum
    # reduction preserves the nearest surface at each covered texel.
    rad=math.radians(heading);c=math.cos(rad);s=math.sin(rad);co=math.sqrt(.75)
    matrix=np.array([[c,-s,0],[-.5*s,-.5*c,-co],[-co*s,-co*c,.5]],dtype=np.float32)
    W,H=map(int,frame["size"]);ax,ay=frame["anchor"]
    buf=np.full((2*H,2*W),-np.inf,dtype=np.float32)
    for p,_,_,_,tri in meshes:
        v=np.ascontiguousarray(p@matrix.T,dtype=np.float32)
        v[:,:2]*=PITCH
        v[:,:2]+=np.array([ax,ay],dtype=np.float32)
        v[:,:2]*=2
        lib.raster_depth(buf,2*W,2*H,v,tri,len(tri))
    dep=buf.reshape(H,2,W,2).max(axis=(1,3))
    # Quantize to 1/256m signed offset. Zero explicitly means no geometry;
    # precision is much smaller than one native texel.
    result=np.zeros((H,W),dtype=np.uint16)
    good=np.isfinite(dep)
    result[good]=np.clip(np.rint((dep[good]+80)*256),1,65535).astype(np.uint16)
    return Image.fromarray(result,"I;16")

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--request",required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--depth",action="store_true",help="Also project exact local mesh depth, matching frame rects")
    parser.add_argument("--resume",action="store_true",help="Reuse matching existing projected frames from the same source hash")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    args.out.mkdir(parents=True,exist_ok=True)
    records=json.loads(args.request.read_text())
    grouped={}
    for r in records: grouped.setdefault((r['library'],r['collection']),{})[r['rotation_deg']]=r
    raster_home,lib_raster=compile_raster() if args.depth else (None,None)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    idx_path=args.out/"shadows.json"
    index=json.loads(idx_path.read_text()) if args.resume and idx_path.exists() else {}
    @__import__('functools').lru_cache(maxsize=32)
    def digest(lib):
        return hashlib.sha256((ROOT/lib).read_bytes()).hexdigest()
    for (lib,name),rotations in sorted(grouped.items()):
        source_hash=digest(lib)
        def cached(rot,record):
            key=f"{name}:{int(rot)%360}"
            item=index.get(key,{})
            return item.get("source_sha256")==source_hash and (args.out/item.get("file","")).is_file() and (not args.depth or (item.get("depth_size")==record["size"] and item.get("depth_anchor")==record["anchor"] and (args.out/item.get("depth","")).is_file()))
        rotations={rot:r for rot,r in rotations.items() if not cached(rot,r)}
        if not rotations:continue
        with bpy.data.libraries.load(str(ROOT/lib),link=False,assets_only=True) as (src,dst):
            if name not in src.collections: raise RuntimeError(f"Unknown source asset {lib}/{name}")
            dst.collections=[name]
        coll=dst.collections[0]
        if coll.instance_offset.length>1e-5:raise RuntimeError('Non-zero source origin: '+name)
        meshes=source_meshes(coll)
        if not meshes:raise RuntimeError('No geometry for '+name)
        for rot,record in sorted(rotations.items()):
            mask,anchor=cast(meshes,rot)
            key=f"{name}:{int(rot)%360}"
            fn=f"{name}_{int(rot)%360}.png"
            mask.save(args.out/fn)
            index[key]={"file":fn,"anchor":anchor,"size":list(mask.size),"source_sha256":source_hash}
            if args.depth:
                dep=depth_projection(meshes,rot,record,lib_raster)
                df=f"{name}_{int(rot)%360}_depth.png"
                dep.save(args.out/df)
                index[key]["depth"]=df
                index[key]["depth_anchor"]=record["anchor"]
                index[key]["depth_size"]=record["size"]
        # Release only the just-appended local collection and its orphaned dependencies.
        bpy.data.collections.remove(coll)
        bpy.data.orphans_purge(do_local_ids=True,do_linked_ids=True,do_recursive=True)
        print(f"Ground shadow masks: {name} ({len(rotations)} angles)",flush=True)
        idx_path.write_text(json.dumps(index,indent=2))
    idx_path.write_text(json.dumps(index,indent=2))
    print("Validated physically projected silhouettes:",len(index),flush=True)

if __name__=="__main__":main()
