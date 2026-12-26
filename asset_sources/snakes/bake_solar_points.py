"""Bake canonical native 3D surface cells from the actual snake mesh.

blender -b --python asset_sources/snakes/bake_solar_points.py -- /tmp/serpent-solar
The output is packed by abbey4/tools/pack_snake_solar_points.gd; no
pigment, collision mask, animation, or existing lamp-voxel asset changes.
"""
from pathlib import Path
import math
import sys
import json
import numpy as np

# The cobra hook extends the same pose function for the hooded species.
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bake_cobra
import bake

OUT=Path(sys.argv[sys.argv.index("--")+1])
OUT.mkdir(parents=True,exist_ok=True)
meta={}
for kind in ("giant_snake","two_legged_snake","winged_snake","king_cobra"):
    frames=[]
    for clip,count in bake.CLIPS.items():
        for i in range(count):
            triangles,_=bake.triangles(bake.pose(kind,clip,i))
            # Dense barycentric sampling of surfaces (including membranes
            # and tapering tails). At most half-native spacing on each
            # triangle edge; quantize once to signed native voxel centers.
            # The canonical east rotation is the identical raster/voxel
            # convention: world (x,y) = (model y,-model x).
            points=triangles[:,:,[1,0,2]].copy()
            points[:,:,1]*=-1.
            edges=np.max(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2),axis=1)
            steps=np.maximum(1,np.ceil(edges/.5).astype(int))
            cells=[]
            for n in np.unique(steps):
                tris=points[steps==n]
                uv=np.array([(u/n,v/n) for u in range(n+1) for v in range(n+1-u)],np.float32)
                sample=tris[:,0,None,:]+uv[None,:,0,None]*(tris[:,1,None,:]-tris[:,0,None,:])+uv[None,:,1,None]*(tris[:,2,None,:]-tris[:,0,None,:])
                cells.append(np.floor(sample.reshape(-1,3)+.5).astype(np.int16))
            cells=np.unique(np.concatenate(cells),axis=0)
            assert np.all(cells>=-128) and np.all(cells<128)
            # Byte triples are decoded once per sprite frame; order is
            # canonical and deterministic, independent of solar azimuth.
            frames.append((cells+128).astype(np.uint8).tobytes())
    (OUT/(kind+".bin")).write_bytes(b"".join(frames))
    meta[kind]=[len(frame) for frame in frames]
    print(kind,len(frames),"frames",sum(meta[kind])//3,"native cells",flush=True)
(OUT/"manifest.json").write_text(json.dumps(meta,sort_keys=True))
