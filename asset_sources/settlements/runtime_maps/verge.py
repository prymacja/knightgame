"""Weathered stone-road edges, anchored to the existing native stone cells.
All polygon/physical road and collision metadata stays untouched. The outer
union of cobble/setts receives weathering, not the internal material seam.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from paving import _paving_strip
from vermis import stain_field

def road_verge(underlying,grass,origin,cobbles,setts,strip_height=160,protected=None):
    W,H=underlying.size
    cob=np.asarray(cobbles,dtype=np.uint8)>0;sett=np.asarray(setts,dtype=np.uint8)>0
    union=cob|sett
    protect=(np.asarray(protected,dtype=np.uint8)>0)&union if protected is not None else np.zeros_like(union)
    if not union.any():return underlying.copy()
    inside=distance_transform_edt(union).astype(np.float32)
    outside=distance_transform_edt(~union).astype(np.float32)
    signed=inside-outside;del inside,outside
    # Material ownership at the real outer edge, including loose setts.
    # Within either original road the original ordering is preserved exactly.
    if cob.any() and sett.any():
        dc=distance_transform_edt(~cob).astype(np.float32);ds=distance_transform_edt(~sett).astype(np.float32)
        setts_owner=sett|((~union)&(ds<dc));del dc,ds
    else:setts_owner=sett if not sett.any() else np.ones_like(union)
    result=underlying.copy()
    X=(np.arange(W,dtype=np.float32)-origin[0])[None,:]
    for y0 in range(0,H,strip_height):
        h=min(strip_height,H-y0);d=signed[y0:y0+h];Y=(np.arange(y0,y0+h,dtype=np.float32)-origin[1])[:,None]
        # Narrow native verge only. Growth follows correlated elongated edge
        # patches; there are no independently scattered round stamps.
        patina=.6*stain_field(X,Y,23,9812)+.4*stain_field(X,Y,8,3251)
        grass_cover=np.clip((patina+.15)*1.5,0,.82)*np.clip(1-np.abs(d+1)/10.,0,1)
        base=np.asarray(underlying.crop((0,y0,W,y0+h)),dtype=np.float32)
        green=np.asarray(grass.crop((0,y0,W,y0+h)),dtype=np.float32)
        base=base*(1-grass_cover[:,:,None])+green*grass_cover[:,:,None]
        mixed=base.copy()
        for name,owner,scale_x,scale_y in [('cobbles',~setts_owner[y0:y0+h],.28,.29),('setts',setts_owner[y0:y0+h],.34,.30)]:
            if not owner.any():continue
            img,gx,gy,dx,dy,joint=_paving_strip(name,(origin[0],origin[1]-y0),(W,h),fields=True)
            # Measure signed edge distance at each original jittered stone's
            # center. A cell-stable hash means weathering removes clustered
            # whole stones instead of merely noisy one-pixel polygon clipping.
            cx=np.clip(np.rint(np.arange(W,dtype=np.float32)[None,:]-dx*scale_x*24),0,W-1).astype(np.int32)
            cy=np.clip(np.rint(np.arange(y0,y0+h,dtype=np.float32)[:,None]-dy*scale_y*12),0,H-1).astype(np.int32)
            center=signed[cy,cx]
            # Coordinate hash is native stone identity (not arbitrary texture
            # grain) and center field gives coherence along the worn verge.
            v=(gx.astype(np.int64)*73856093 ^ gy.astype(np.int64)*19349663 ^ 88172)
            v=(v^(v>>13))*1274126177
            chance=((v^(v>>16))&4095).astype(np.float32)/4095.
            threshold=1.0+(chance-.5)*7.0+patina*4.4
            keep=center>threshold
            # Intact center courses, then buried/broken crevices. Loose stones
            # extend at most 7 native px beyond the old ideal contour. Mortar
            # opens to grass and dirt where a neighboring stone has fallen out.
            face=np.clip((joint-.10)/.30,0,1)
            mortar=np.clip((d-1.6)/7.,0,1)
            coverage=np.where(d>=9,1.,keep*(face+(1-face)*mortar))
            coverage=np.where(protect[y0:y0+h],1.,coverage)
            coverage*=owner&(d>=-7)
            # Dust/moss in surviving joints within the verge, not an outlining
            # ink stroke. Original highlights and relief remain on stone faces.
            rgb=np.asarray(img,dtype=np.float32)
            moss=np.clip((patina+.2)*.48,0,.38)*np.clip(1-np.abs(d-1.8)/10,0,1)*(1-face)*(~protect[y0:y0+h])
            rgb=rgb*(1-moss[:,:,None])+green*moss[:,:,None]
            mixed=mixed*(1-coverage[:,:,None])+rgb*coverage[:,:,None]
        result.paste(Image.fromarray(np.rint(mixed).clip(0,255).astype(np.uint8),'RGB'),(0,y0))
    return result
