"""Deterministic native-grid continuous cobble/setts ground proof.

The physical stone centers are jittered in metres, not screen coordinates.
Palette follows the authored settlement source material swatches. This avoids
the repeating 384px-map lattice when covering a whole town: no mirrored
tile, resampling, hard black outline or artificial bright round patches.
"""
import numpy as np
from PIL import Image
def _paving_strip(name,origin,size,fields=False):
 W,H=size
 X=(np.arange(W,dtype=np.float32)-origin[0])[None,:]/24.
 Y=(np.arange(H,dtype=np.float32)-origin[1])[:,None]/12.
 def rnd(ix,iy,salt):
    # Independent deterministic spatial hash.
    x=ix.astype('uint32');y=iy.astype('uint32')
    h=x*np.uint32(0x9E3779B1)^y*np.uint32(0x85EBCA77)^np.uint32(salt)
    h^=h>>np.uint32(16);h*=np.uint32(0x7FEB352D);h^=h>>np.uint32(15);h*=np.uint32(0x846CA68B);h^=h>>np.uint32(16)
    return (h&np.uint32(0xFFFFFF)).astype(np.float32)/16777215.
 # Use physical sizes and squared anisotropic distance, not screen-pixel squares.
 sets=name=='setts';sx=.34 if sets else .28;sy=.30 if sets else .29
 u=X/sx;v=Y/sy
 u=u+.18*np.sin(Y*.73+X*.31)+.12*np.cos(X*.57-Y*.41)
 v=v+.26*np.sin(X*.46+np.cos(Y*.39))+.20*np.cos(Y*.47)+.10*np.sin(X*1.14+Y*.64)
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
 wear=rnd((X*24).astype(np.int32),(Y*12).astype(np.int32),112)
 shade+=4*(wear-.5)
 broad=.96+.055*np.sin(X*.76+np.cos(Y*.4)*2.1)*np.cos(Y*.57-X*.5)+.03*np.cos(X*.31+Y*.29)
 base=(base+shade[:,:,None])*broad[:,:,None]
 grout=np.array([77,74,57] if not sets else [71,70,53],np.float32)
 rgb=base*edge[:,:,None]+grout*(1-edge[:,:,None])
 # slight granular dither, no black outline
 b=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-.5
 jit=b[(np.arange(H)[:,None]-origin[1])%4,(np.arange(W)[None,:]-origin[0])%4]
 img=Image.fromarray(np.clip(np.floor(rgb/6+.5+jit[:,:,None]*.4)*6,0,255).astype('uint8'))
 # Optional exact Voronoi owner/center displacement and joint strength are
 # consumed only by the weathered runtime verge; original baking unchanged.
 return (img,bestx,besty,dx1,dy1,edge) if fields else img

def paving(name, origin, size, strip_height=160):
    """Render a strip at a time; the world-coordinate hash and dither phase
    produce exactly the same bytes across chunk or camera boundaries."""
    W,H=size
    result=Image.new("RGB",(W,H))
    for y in range(0,H,strip_height):
        block=_paving_strip(name,(origin[0],origin[1]-y),(W,min(strip_height,H-y)))
        result.paste(block,(0,y))
    return result
