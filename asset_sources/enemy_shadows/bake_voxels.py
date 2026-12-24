"""Conservative surface-voxel bake of the actual animated triangle streams.
Run with Blender's bundled NumPy; see README for extraction and rebuild.
A column stores 32 vertical bits, in little endian RGBA bytes.
"""
import json,struct,sys,re
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
src=Path(sys.argv[sys.argv.index('--')+1])
CELL=4
GRID=48
ZMIN=-16
COLS=16
FRAMES={'penitent':104,'cantor':76,'dragon':92,'drake':66}
DRAGON_TILES='--dragon-tiles' in sys.argv
if DRAGON_TILES:FRAMES={k:FRAMES[k] for k in ['dragon','drake']}
total=sum(FRAMES.values())
atlas=np.zeros(((total+COLS-1)//COLS*GRID,COLS*GRID,4),np.uint8)
meta={}
frame_id=0
for kind,count in FRAMES.items():
    data=(src/(kind+'.bin')).read_bytes(); offset=0
    bounds=[]; projections=[]; raw_tiles=[]
    stem='amphisbaena' if kind=='dragon' else kind+'_turn'
    tres=(ROOT/'abbey4/art'/f'{stem}.tres').read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',tres)]
    anchors=list(map(float,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',tres)[1].split(', ')))
    stride=8 if kind=='drake' else 16
    for i in range(count):
        n=struct.unpack_from('<I',data,offset)[0];offset+=4
        points=np.frombuffer(data,dtype='<f4',count=n*3,offset=offset).reshape(-1,3,3);offset+=n*12
        mn=points.min(axis=(0,1));mx=points.max(axis=(0,1))
        assert np.all(mn[:2]>=-GRID*CELL/2) and np.all(mx[:2]<GRID*CELL/2) and mn[2]>=ZMIN and mx[2]<ZMIN+32*CELL,(kind,i,mn,mx)
        # Dense barycentric sampling of every triangle includes the thin wing
        # membranes, extremities, disconnected horns, and actual skin pose.
        # <= 1 world unit edge spacing is conservatively below the 4-unit voxel.
        edge=np.max(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2),axis=1)
        steps=np.maximum(1,np.ceil(edge/1.0).astype(int))
        occupied=np.zeros((GRID,GRID,32),bool)
        for k in np.unique(steps):
            tris=points[steps==k]
            uv=np.array([(u/k,v/k) for u in range(k+1) for v in range(k+1-u)],np.float32)
            sample=tris[:,0,None,:]+uv[None,:,0,None]*(tris[:,1,None,:]-tris[:,0,None,:])+uv[None,:,1,None]*(tris[:,2,None,:]-tris[:,0,None,:])
            ij=np.floor((sample+np.array([GRID*CELL/2,GRID*CELL/2,-ZMIN]))/CELL).astype(int).reshape(-1,3)
            occupied[ij[:,1],ij[:,0],ij[:,2]]=True
        # Preserve voids/gaps (between legs, beneath lifted feet, between
        # spread wings and the chest). Store actual surface voxels, no hull.
        tile=np.packbits(occupied,axis=2,bitorder='little')
        raw_tiles.append(tile.tobytes())
        y,x=divmod(frame_id,COLS); atlas[y*GRID:(y+1)*GRID,x*GRID:(x+1)*GRID]=tile
        q=np.argwhere(occupied)
        low=q.min(axis=0);high=q.max(axis=0)+1
        bounds.append([int(low[1]*CELL-GRID*CELL/2),int(low[0]*CELL-GRID*CELL/2),int(low[2]*CELL+ZMIN),int(high[1]*CELL-GRID*CELL/2),int(high[0]*CELL-GRID*CELL/2),int(high[2]*CELL+ZMIN)])
        pts=points.reshape(-1,3)
        for heading in range(8):
            c=np.cos(heading*np.pi/4); s=np.sin(heading*np.pi/4)
            proj=np.stack([c*pts[:,0]-s*pts[:,1],s*pts[:,0]+c*pts[:,1]-pts[:,2]],axis=1)/2.
            k=i*stride+heading*stride//8
            a=anchors[2*k:2*k+2]; rect=boxes[k]
            native=[-a[0],-a[1],rect[2]-a[0],rect[3]-a[1]]
            predicted=[*proj.min(0).tolist(),*proj.max(0).tolist()]
            projections.append(max(abs(p-r) for p,r in zip(predicted,native)))
        frame_id+=1
    assert offset==len(data),(kind,offset,len(data))
    assert max(projections)<6. and float(np.median(projections))<1.,(kind,max(projections),np.median(projections))
    meta[kind]={'first':frame_id-count,'bounds':bounds,'max_projection_error_native_px':round(max(projections),2),'median_projection_error_native_px':round(float(np.median(projections)),2)}
    print(kind,'frames',count,'max/median projection error',meta[kind]['max_projection_error_native_px'],meta[kind]['median_projection_error_native_px'],flush=True)
    if DRAGON_TILES:
        (src/(kind+'_voxels.bin')).write_bytes(b''.join(raw_tiles))
        (src/(kind+'_voxels.json')).write_text(json.dumps({'grid':GRID,'cell':CELL,'zmin':ZMIN,'count':count,**meta[kind]},separators=(',',':'))+'\n')
# Runtime loads opaque byte data directly, never color-corrected or altered
# by PNG import/alpha bleeding. File has fixed dimensions and byte order.
if DRAGON_TILES:sys.exit(0)
(src/'enemy_shadow_voxels.bin').write_bytes(atlas.tobytes())
(src/'enemy_shadow_voxels.json').write_text(json.dumps({'grid':GRID,'cell':CELL,'zmin':ZMIN,'width':atlas.shape[1],'height':atlas.shape[0],'models':meta},separators=(',',':'))+'\n')
print('Baked',frame_id,'poses, atlas',atlas.shape,flush=True)
