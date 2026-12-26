"""Periodic native stone owner field for the terrain editor brush.

Derived from pixel_town_preview/paving.py. The jitter, relief and color are
unchanged in intent; wrap cell identity and broad warp at a physical number
of cells to keep both axes seamless without mirrored relief.
"""
import math
import numpy as np
from PIL import Image
def _periodic_paving(name,origin,size):
 W,H=size
 sets=name=='setts';sx=.34 if sets else .28;sy=.30 if sets else .29
 nx=round(W/24/sx);ny=round(H/12/sy)
 X=((np.arange(W,dtype=np.float32)-origin[0])%W)[None,:]/24.
 Y=((np.arange(H,dtype=np.float32)-origin[1])%H)[:,None]/12.
 px=X*24/W*math.tau;py=Y*12/H*math.tau
 def rnd(ix,iy,salt):
    # Independent deterministic spatial hash.
    x=(ix%nx).astype('uint32');y=(iy%ny).astype('uint32')
    h=x*np.uint32(0x9E3779B1)^y*np.uint32(0x85EBCA77)^np.uint32(salt)
    h^=h>>np.uint32(16);h*=np.uint32(0x7FEB352D);h^=h>>np.uint32(15);h*=np.uint32(0x846CA68B);h^=h>>np.uint32(16)
    return (h&np.uint32(0xFFFFFF)).astype(np.float32)/16777215.
 # Use physical sizes and squared anisotropic distance, not screen-pixel squares.
 u=X/sx;v=Y/sy
 u=u+.18*np.sin(3*py+px)+.12*np.cos(2*px-2*py)
 v=v+.26*np.sin(px+np.cos(2*py))+.20*np.cos(2*py)+.10*np.sin(3*px+3*py)
 ix=np.floor(u).astype('int32');iy=np.floor(v).astype('int32')
 d1=np.full((H,W),np.inf,np.float32);d2=d1.copy();bestx=np.zeros((H,W),np.int32);besty=bestx.copy();dx1=np.zeros((H,W),np.float32);dy1=dx1.copy()
 for oy in (-2,-1,0,1,2):
  gy=iy+oy
  for ox in (-2,-1,0,1,2):
   gx=ix+ox
   offset=(gy&1)*.5
   jx=(rnd(gx,gy,3712)-.5)*(.25 if sets else .51)
   jy=(rnd(gx,gy,1289)-.5)*(.22 if sets else .48)
   dx=(u-(gx+.5+offset+jx));dy=(v-(gy+.5+jy))
   if sets: dist=(np.abs(dx)**4+np.abs(dy)**4)**.5
   else:dist=dx*dx+dy*dy
   near=dist<d1
   d2=np.where(near,d1,np.minimum(d2,dist));d1=np.where(near,dist,d1)
   bestx=np.where(near,gx,bestx);besty=np.where(near,gy,besty)
   dx1=np.where(near,dx,dx1);dy1=np.where(near,dy,dy1)
 edge=np.clip((np.sqrt(d2)-np.sqrt(d1))/.20,0,1)
 # Mortar is muted earth; stone face color distinct per cobble with age.
 var=(rnd(bestx,besty,5902)-.5)*34
 tint=rnd(bestx,besty,987)
 base=np.stack([102+var+8*tint,104+var-2*tint,83+var-4*tint],axis=2) if sets else np.stack([109+var+5*tint,109+var-3*tint,88+var-5*tint],axis=2)
 # Top-left light, rounded relief with step edges.
 shade=13*(-dx1-dy1)-10*np.clip(d1-.13,0,1)+5*np.clip(edge-.3,0,1)
 wear=((np.sin(px*48+py*71+np.cos(py*59))>=0)*.62+np.cos(px*73-py*43)**2*.38)
 shade+=4*(wear-.5)
 broad=.96+.055*np.sin(2*px+np.cos(2*py)*2.1)*np.cos(3*py-2*px)+.03*np.cos(px+py)
 base=(base+shade[:,:,None])*broad[:,:,None]
 grout=np.array([77,74,57] if not sets else [71,70,53],np.float32)
 rgb=base*edge[:,:,None]+grout*(1-edge[:,:,None])
 # slight granular dither, no black outline
 b=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-.5
 jit=b[(np.arange(H)[:,None]-origin[1])%4,(np.arange(W)[None,:]-origin[0])%4]
 img=Image.fromarray(np.clip(np.floor(rgb/6+.5+jit[:,:,None]*.4)*6,0,255).astype('uint8'))
 # Optional exact Voronoi owner/center displacement and joint strength are
 # consumed only by the weathered runtime verge; original baking unchanged.
 return img
