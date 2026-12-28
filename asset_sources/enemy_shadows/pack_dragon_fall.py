"""Voxelize the 12 canonical Amphisbaena Fall triangles from Godot's bake.
Pass /tmp/amphisbaena-fall.bin (or the explicit temporary directory output).
The original live model's caster registry is not moved or replaced.
"""
import json,struct,sys
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent
raw=Path(sys.argv[1]).read_bytes();offset=0;tiles=[];bounds=[]
for i in range(12):
    n=struct.unpack_from('<I',raw,offset)[0];offset+=4
    tri=np.frombuffer(raw,dtype='<f4',count=n*3,offset=offset).reshape(-1,3,3);offset+=n*12
    edges=np.max(np.linalg.norm(tri-np.roll(tri,1,axis=1),axis=2),axis=1)
    steps=np.maximum(1,np.ceil(edges).astype(int));occupied=np.zeros((48,48,32),bool)
    for k in np.unique(steps):
        p=tri[steps==k];uv=np.array([(u/k,v/k) for u in range(k+1) for v in range(k+1-u)],np.float32)
        sample=p[:,0,None,:]+uv[None,:,0,None]*(p[:,1,None,:]-p[:,0,None,:])+uv[None,:,1,None]*(p[:,2,None,:]-p[:,0,None,:])
        ij=np.floor((sample+np.array([96,96,16]))/4).astype(int).reshape(-1,3)
        assert np.all(ij>=0) and np.all(ij<np.array([48,48,32]))
        occupied[ij[:,1],ij[:,0],ij[:,2]]=True
    q=np.argwhere(occupied);low=q.min(0);high=q.max(0)+1
    bounds.append([int(low[1]*4-96),int(low[0]*4-96),int(low[2]*4-16),int(high[1]*4-96),int(high[0]*4-96),int(high[2]*4-16)])
    tiles.append(np.packbits(occupied,axis=2,bitorder='little').tobytes())
assert offset==len(raw)
(ROOT/'creature_tiles/dragon_fall.bin').write_bytes(b''.join(tiles))
(ROOT/'creature_tiles/dragon_fall.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'count':12,'bounds':bounds},indent=2))
(ROOT/'dragon_fall_manifest.json').write_text(json.dumps([{'id':'dragon_fall','tiles':'creature_tiles/dragon_fall.bin','bounds':'creature_tiles/dragon_fall.json'}],indent=2)+'\n')
print('Dragon Fall casters',bounds[0],bounds[-1])
