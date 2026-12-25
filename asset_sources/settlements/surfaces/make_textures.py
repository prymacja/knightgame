"""Generate original periodic, unlit source maps. No reference images used.
Requires numpy and Pillow; run from any directory. The physical texel periods
are recorded in manifest.json; these are source maps, not game sprite tiles.
"""
from pathlib import Path
import numpy as np
from PIL import Image

SIZE = 384
OUT = Path(__file__).parent / "textures"
OUT.mkdir(exist_ok=True)
Y, X = np.mgrid[0:SIZE,0:SIZE].astype(float)
U,V = X/SIZE,Y/SIZE

def n(seed, freq_x, freq_y=None):
    """Toroidal cubic interpolation of seeded value-noise gradients."""
    freq_y=freq_y or freq_x
    rng=np.random.default_rng(seed)
    values=rng.random((freq_y,freq_x))
    px=U*freq_x; py=V*freq_y
    ix=np.floor(px).astype(int); iy=np.floor(py).astype(int)
    a=px-ix; b=py-iy
    a=a*a*(3-2*a); b=b*b*(3-2*b)
    return ((1-a)*(1-b)*values[iy%freq_y,ix%freq_x] + a*(1-b)*values[iy%freq_y,(ix+1)%freq_x]
         + (1-a)*b*values[(iy+1)%freq_y,ix%freq_x] + a*b*values[(iy+1)%freq_y,(ix+1)%freq_x])

def mix(a,b,x):
    return np.asarray(a)*(1-x[...,None])+np.asarray(b)*x[...,None]
def base(seed,lo,hi):
    return mix(lo,hi,np.clip(.60*n(seed,4)+.27*n(seed+1,19)+.13*n(seed+2,73),0,1))
def export(name,c,rough,height):
    # No directional shadow baked into albedo; increased cavity darkening is pigment only.
    Image.fromarray(np.uint8(np.clip(c,0,255)),mode="RGB").save(OUT/(name+"_color.png"),optimize=True)
    Image.fromarray(np.uint8(np.clip(rough*255,0,255)),mode="L").save(OUT/(name+"_roughness.png"),optimize=True)
    Image.fromarray(np.uint8(np.clip(height*255,0,255)),mode="L").save(OUT/(name+"_height.png"),optimize=True)
def stones(name,cols,rows,seed,lo,hi,mortar,rounded=False):
    rng=np.random.default_rng(seed)
    # Staggered periodic course pattern, disturbed but still legible as laid stone.
    best=np.ones_like(U)*99; second=best.copy(); shade=np.zeros_like(U)
    for row in range(rows):
        for col in range(cols):
            cx=(col+.5*(row%2)+rng.uniform(-.17,.17))/cols
            cy=(row+.5+rng.uniform(-.16,.16))/rows
            dx=((U-cx+.5)%1-.5)*cols;dy=((V-cy+.5)%1-.5)*rows
            if rounded: d=np.sqrt(dx*dx+dy*dy)
            else: d=(abs(dx)**3+abs(dy)**3)**(1/3)
            lower=d<best
            second=np.where(lower,best,np.minimum(second,d))
            best=np.minimum(d,best)
            shade=np.where(lower,rng.uniform(0,1),shade)
    dist=second-best + .07*(n(seed+99,53)-.5)
    inside=np.clip((dist-.045)*13,0,1)
    roundness=np.clip(dist*2.7,0,1)
    grain=n(seed+2,59)*.10+n(seed+3,17)*.2
    g=np.clip(shade*.64+n(seed+4,7)*.22+grain,0,1)
    c=mix(lo,hi,g)
    c*= (.80+.20*roundness)[...,None]
    mud=base(seed+5,mortar,np.asarray(mortar)+12)
    c=c*inside[...,None]+mud*(1-inside[...,None])
    moss=np.clip((n(seed+6,10)-.68)*5,0,.7)*(1-roundness)
    c=mix(c,[71,75,43],moss)
    export(name,c,.82+.12*(1-inside),inside*.69+roundness*.15+grain*.2)
def periodic_brick():
    seed=201; cols=8;rows=12
    x=(U*cols+0.5*(np.floor(V*rows)%2)+.07*(n(seed,57)-.5))%1
    y=(V*rows+.055*(n(seed+1,41)-.5))%1
    inside=np.clip(np.minimum(np.minimum(x,1-x)*2.1,np.minimum(y,1-y)) * 40 - .85,0,1)
    row=np.floor(V*rows).astype(int); col=np.floor(U*cols+.5*(row%2)).astype(int)
    vals=np.random.default_rng(seed).random((rows,cols));st=vals[row%rows,col%cols]
    c=mix([91,55,42],[157,108,76],np.clip(.67*st+.22*n(seed+4,19)+.11*n(seed+6,95),0,1))
    c=mix([80,75,56],c,inside)
    c=mix(c,[58,70,42],np.clip((n(seed+9,8)-.72)*2,0,.33))
    export("fired_brick",c,.86+.1*n(seed+8,35),inside*(.67+.12*n(seed+2,31)))
def plank():
    seed=205; seam=np.minimum((U*8)%1,1-(U*8)%1)
    inside=np.clip((seam-.018)*80,0,1)
    grain=.5+.5*np.sin(2*np.pi*(U*71+1.5*(n(seed,17,5)-.5)+.2*n(seed+1,51,7)))
    c=mix([64,46,30],[128,101,63],np.clip(.42*grain+.39*n(seed+2,8,2)+.19*n(seed+3,59,13),0,1))
    c=mix([37,33,23],c,inside)
    export("oak_boards",c,.80+.11*n(seed+4,10,3),inside*.66+grain*.13)
def thatch():
    seed=210; courses=(V*10+.08*(n(seed,17,9)-.5))%1
    stalk=.5+.5*np.sin(2*np.pi*(U*131+1.7*n(seed+1,47,5)+.21*n(seed+2,100,17)))
    s=np.clip(.44*stalk+.28*n(seed+3,12,23)+.28*n(seed+4,42,7),0,1)
    c=mix([78,65,35],[157,137,77],s)
    c*= (.74+.26*np.clip(courses*6,0,1))[...,None]
    export("bundled_thatch",c,.91+.08*n(seed+5,28),.38+.34*courses+.15*stalk)
stones("round_cobbles",16,18,101,[81,82,66],[152,148,116],[63,59,45],True)
stones("quarried_setts",12,16,105,[70,75,67],[138,137,111],[49,47,37])
stones("rubble_stone",8,10,108,[73,75,58],[139,133,98],[65,57,43],True)
periodic_brick()
for name,seed,lo,hi in (
    ("lime_plaster",214,[110,99,69],[186,174,128]),
    ("packed_earth",219,[65,52,34],[130,109,66]),
    ("village_grass",225,[49,60,30],[105,108,55]),
):
    c=base(seed,lo,hi); c=mix(c,[86,83,59] if name=="lime_plaster" else [65,66,40],np.clip((n(seed+8,6)-.72)*3,0,.32 if name=="lime_plaster" else .65))
    export(name,c,.83+.14*n(seed+4,23),.42+.2*n(seed+2,22)+.12*n(seed+3,60))
plank();thatch()
print("Created",len(list(OUT.glob("*.png"))),"original periodic source maps")
