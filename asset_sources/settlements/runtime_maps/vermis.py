"""Deterministic native-grid art finish for Blender-derived settlement pigments.
The original scale, geometry, alpha and anchors never change. Limited shared
material hue ramps, clustered ordered dithering and quiet irregular patina
reduce the photorealistic smoothness without random floating pixels or outlines.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import uniform_filter

# Shared luma ramp, with material-specific chroma retained. Values referred to
# luminance; actual RGB varies by the restrained pigment families below.
LEVELS=np.array([9,22,36,52,70,89,109,132,155,183,211,239,255],dtype=np.float32)
GROUND_LEVELS=np.array([9,22,36,48,61,75,89,104,121,139,159,182,211,239,255],dtype=np.float32)
# cluster-dot dither: compact native pixel groups rather than single-pixel Bayer
# confetti. Alternate cluster phase using coarse world-stable stain fields.
CLUSTER=np.array([[12,5,6,13],[4,0,1,7],[11,3,2,8],[15,10,9,14]],dtype=np.float32)
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],dtype=np.float32)
# RGB deviations at a reference 100 luma. Each adjusted to preserve perceived
# brightness before quantization; chroma is gentler in deep shade.
CHROMA=np.array([
    [2,0,-8],        # ash/neutral stone
    [4,1,-11],       # warm olive limestone, plaster
    [-3,1,-7],       # cool slate / desaturated roof
    [10,-1,-15],     # aged timber / sienna
    [15,-5,-15],     # red clay / roof tiles
    [10,1,-23],      # straw/ochre
    [-4,5,-25],      # grass, moss
    [-7,2,1],        # muted blue/green glass
],dtype=np.float32)
CHROMA-= (CHROMA@np.array([.2126,.7152,.0722],dtype=np.float32))[:,None]

def material_class(chroma):
    r,g,b=np.moveaxis(chroma,-1,0);rg=r-g;gb=g-b
    mat=np.ones(r.shape,dtype=np.uint8)
    mat[(np.maximum.reduce([r,g,b])-np.minimum.reduce([r,g,b]))<9]=0
    mat[(rg<-3)&(gb<16)&(gb>0)]=2
    mat[(rg>=6)&(gb>=6)]=3
    mat[(rg>=22)&(rg>gb*1.3)]=4
    mat[(rg>=4)&(gb>21)&(rg<18)]=5
    mat[(rg<4)&(gb>19)]=6
    mat[(rg<-7)&(gb<8)]=7
    return mat

def stain_field(X,Y,cell,seed):
    """Low-frequency deterministic interpolated weathering, registered to the
    native anchor/world coordinate. No independent per-pixel random draws."""
    gx=np.floor(X/cell).astype(np.int32);gy=np.floor(Y/cell).astype(np.int32)
    fx=X/cell-gx;fy=Y/cell-gy
    fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy)
    def h(x,y):
        n=x.astype(np.int64)*73856093 ^ y.astype(np.int64)*19349663 ^ seed
        n=(n^(n>>13))*1274126177
        return ((n^(n>>16))&4095).astype(np.float32)/2047.5-1
    return ((1-fx)*h(gx,gy)+fx*h(gx+1,gy))*(1-fy)+((1-fx)*h(gx,gy+1)+fx*h(gx+1,gy+1))*fy

def style(image,origin=(0,0),ground=False):
    rgba=image.convert('RGBA');raw=np.asarray(rgba,dtype=np.uint8);rgb=raw[:,:,:3].astype(np.float32);alpha=raw[:,:,3];cover=(alpha>0).astype(np.float32)
    # Alpha-aware local chroma averaging steadies material classes, not edges.
    # No luma blur on paving: mortar, chamfer, and relief stay physically exact.
    if ground:
        smooth=rgb
    else:
        w=uniform_filter(cover,3,mode='nearest');smooth=np.stack([uniform_filter(rgb[:,:,i]*cover,3,mode='nearest') for i in range(3)],axis=2)/np.maximum(w[:,:,None],.001)
    material=material_class(smooth);luma=rgb@np.array([.2126,.7152,.0722],dtype=np.float32)
    if not ground:
        # Only attenuate small, fine tone variations, leaving defined mortar,
        # door silhouettes, structural outlines, large relief and highlights.
        local=smooth@np.array([.2126,.7152,.0722],dtype=np.float32)
        near=np.clip(1-np.abs(luma-local)/22,0,1)
        luma=luma*.80+(.20*near)*local+(.20*(1-near))*luma
    X=(np.arange(rgb.shape[1],dtype=np.float32)+origin[0])[None,:];Y=(np.arange(rgb.shape[0],dtype=np.float32)+origin[1])[:,None]
    # Stains are waves at several physical scales, not random single-pixel
    # speckles or circular patches. They only affect existing pigment; alpha
    # outside the silhouette remains byte-identical.
    coarse=6.2*stain_field(X,Y,31,7612)+3.6*stain_field(X,Y,11,19013)+2.3*stain_field(X,Y,5,749)
    tone=(luma-67)*(1.08 if ground else 1.22)+67
    tone+=coarse*(.48 if ground else 1.)
    tone=np.where(luma<6,luma,tone)
    tone=np.clip(tone,0,255)
    xi=(X.astype(np.int64)%4);yi=(Y.astype(np.int64)%4)
    if ground:
        # Stagger the pattern phase in coarse, registered patches, preserving
        # exact density while avoiding a mechanically uniform dot carpet.
        phase_x=np.floor(X/19).astype(np.int32);phase_y=np.floor(Y/17).astype(np.int32)
        phase=(phase_x*1997 ^ phase_y*5971)
        xi=(xi+(phase&3))%4;yi=(yi+((phase>>2)&3))%4
    clustered=(CLUSTER[yi,xi]+.5)/16
    ordered=(BAYER[yi,xi]+.5)/16
    # Broadly use clustered stipple; occasional Bayer sectors connect thin
    # shallow transitions. This is absolute-texel registered, hence seamless
    # across native ground tile cuts and stationary under a scrolling camera.
    mix=np.clip(.22+.28*np.sin(X*.019-Y*.027),0,.5)
    threshold=clustered*(1-mix)+ordered*mix
    levels=GROUND_LEVELS if ground else LEVELS
    hi=np.searchsorted(levels,tone,side='right').clip(1,len(levels)-1);low=hi-1
    part=(tone-levels[low])/np.maximum(1,levels[hi]-levels[low]);value=levels[np.where(part>=threshold,hi,low)]
    # Deep shades share nearly neutral hues; midtones retain enough warmth and
    # chroma so a plastered burgher's house isn't mistaken for a stone tower.
    scale=np.clip(value/72,.20,1.10)
    stylized=np.rint(value[:,:,None]+CHROMA[material]*scale[:,:,None]).clip(0,255).astype(np.uint8)
    out=raw.copy();out[:,:,:3]=np.where((alpha>0)[:,:,None],stylized,raw[:,:,:3])
    im=Image.fromarray(out,'RGBA')
    return im.convert('RGB') if image.mode=='RGB' else im
