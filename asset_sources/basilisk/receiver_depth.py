"""Reproject the existing Basilisk shadow volume into its native sprite cells.

Run: python asset_sources/basilisk/receiver_depth.py
The 50 registered caster volumes are already baked from the original mesh.
This adds only a height-receiver page and never alters any of the approved
pigment, normal, mask, palette, animation or voxel resources.
"""
from pathlib import Path
import math,re
import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ART=HERE.parents[1]/'abbey4'/'art'
meta=(ART/'basilisk_turn.tres').read_text()
boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',meta)]
pivots=list(map(float,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',meta)[1].split(', ')))
pigment=np.asarray(Image.open(ART/'basilisk_turn.png').convert('RGBA'))
depth=np.zeros_like(pigment)
# Each registered model is a 48x48 field of 32 little-endian Z bits,
# in canonical east, four world units per voxel, origin (-96,-96,-16).
volumes=np.unpackbits(np.frombuffer((HERE/'basilisk_tiles.bin').read_bytes(),dtype=np.uint8).reshape(50,48,48,4),axis=3,bitorder='little').astype(bool)
missing_total=visible_total=0
max_edge_distance=0.
heights=np.arange(111.75,-16.,-.5,dtype=np.float32)[None,None,:]
z_index=np.floor((heights+16.)/4.).astype(np.int32)
for index,(x,y,w,h) in enumerate(boxes):
    ax,ay=pivots[2*index:2*index+2]
    # The source raster uses (world.x, world.y - height)/2;
    # nearest surface to its 45-degree camera has the highest z.
    XX,YY=np.meshgrid((np.arange(w,dtype=np.float32)+.5-ax)*2.,(np.arange(h,dtype=np.float32)+.5-ay)*2.)
    c,s=math.cos(index%8*math.pi/4),math.sin(index%8*math.pi/4)
    vol=volumes[index//8]
    def trace(dx,dy):
        wx=XX[:,:,None]+dx;wy=YY[:,:,None]+dy+heights
        cx=np.floor((c*wx+s*wy+96.)/4.).astype(np.int32)
        cy=np.floor((-s*wx+c*wy+96.)/4.).astype(np.int32)
        inside=(cx>=0)&(cx<48)&(cy>=0)&(cy<48)
        hit=inside&vol[np.clip(cy,0,47),np.clip(cx,0,47),z_index]
        first=np.argmax(hit,axis=2)
        return np.where(hit.any(axis=2),heights[0,0,first],np.nan)
    solid=trace(0.,0.)
    # For thin outlines missed by the central ray sample the same native
    # square's four corners, retaining the actual nearest surface.
    mask=pigment[y:y+h,x:x+w,3]>0
    missing=mask&~np.isfinite(solid)
    if missing.any():
        with np.errstate(invalid='ignore'):
            samples=np.stack([trace(dx,dy) for dx,dy in [(-.5,-.5),(.5,-.5),(-.5,.5),(.5,.5)]])
            fallback=np.max(np.where(np.isfinite(samples),samples,-100.),axis=0)
        solid[missing&(fallback>-100)]=fallback[missing&(fallback>-100)]
    # Raster coverage is authoritative. Rare edge cells absent from the
    # surface voxel bake borrow the nearest valid same-pose receiver.
    missing=np.argwhere(mask&~np.isfinite(solid))
    valid=np.argwhere(mask&np.isfinite(solid))
    missing_total+=len(missing);visible_total+=int(mask.sum())
    for yy,xx in missing:
        squared=np.sum((valid-[yy,xx])**2,axis=1)
        nearest=valid[np.argmin(squared)]
        max_edge_distance=max(max_edge_distance,float(squared.min())**.5)
        solid[yy,xx]=solid[tuple(nearest)]
    # Soften only sub-voxel quantisation within one coherent surface;
    # do not mix the tail/legs through a raised wing or a silhouette gap.
    solid[~mask]=np.nan
    total=np.where(mask,solid,0.).copy()
    count=mask.astype(np.int32)
    padded=np.pad(solid,1,constant_values=np.nan)
    for dx,dy in [(0,1),(0,-1),(1,0),(-1,0)]:
        near=padded[1+dy:1+dy+h,1+dx:1+dx+w]
        same=mask&np.isfinite(near)&(np.abs(near-solid)<=5.)
        total[same]+=near[same];count[same]+=1
    average=total/np.maximum(count,1)
    # Quarter native texel height = half ordinary world-unit per code,
    # multiplied by 3 (1.5) on the boss in the actual shader.
    encoded=np.clip(np.round(average*2),0,255).astype(np.uint8)
    depth[y:y+h,x:x+w,:3]=np.where(mask,encoded,0)[:,:,None]
    depth[y:y+h,x:x+w,3]=pigment[y:y+h,x:x+w,3]
assert len(boxes)==400 and np.array_equal(depth[:,:,3],pigment[:,:,3])
print('400 registered poses;',missing_total,'/',visible_total,'edge reassignments; max distance',max_edge_distance,'native pixels; height code',depth[:,:,0].max())
assert missing_total/visible_total<.06 and max_edge_distance<=6.
Image.fromarray(depth).save(ART/'basilisk_boss_receiver.png',optimize=True)
