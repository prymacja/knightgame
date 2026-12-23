#!/usr/bin/env python3
"""Three optional native bonfire animations: no changes to camp_flame.png.

Draws a advected, layered fuel-density field directly at 36x30 native texels.
Three independent profiles share the production anchor, cadence and bank
layout. Photos informed the broad billowing fire forms, no images sampled.
"""
from pathlib import Path
import argparse, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

CELL=(36,30); HEARTH=(18,26); FRAMES=48; BANKS=4; COLS=16; FPS=21
Y,X=np.mgrid[0:CELL[1],0:CELL[0]]
# Names intentionally distinguish the physical burning pattern.
DESIGNS={
    "forked": {
        "title":"A  Forked updraft",
        "roots":[(-7,24,6.7,1.04),(0,15,7.0,.90),(6,21,6.2,1.03)],
        "lean":.3,"breakup":.29,"gust":1.3,"core":.03,"curl":1.65,"converge":.12,
    },
    "rolling": {
        "title":"B  Rolling hearth",
        "roots":[(-9,15,6.9,1.0),(-2.5,19,7.7,1.05),(7,13,7.0,1.0)],
        "lean":-1.2,"breakup":.28,"gust":1.45,"core":.07,"curl":1.75,"converge":.05,
    },
    "flare": {
        "title":"C  Ragged flare",
        "roots":[(-7,14,5.7,.85),(-1,23,7.5,1.16),(5,26,6.2,1.08)],
        "lean":3.5,"breakup":.34,"gust":1.85,"core":-.02,"curl":2.0,"converge":.27,
    },
}
# Restrained ochre-red combustion rim. The strongest whites are confined to
# thin foreground fold crests, not a featureless flat yellow mass.
PALETTES=[
    ["65291c","86301b","b4411e","dd6125","ed9034","fec050","ffe18a","fff2bd"],
    ["7d2c19","a63a19","d64e1b","f07722","ffac35","ffd15d","ffe995","fff5c8"],
    ["983319","bd3d18","e95c1d","fa8627","ffb744","ffda76","ffebb2","fff7de"],
]
PAL=[np.array([list(bytes.fromhex(c))+( [255] ) for c in p],dtype=np.uint8) for p in PALETTES]

def wave(x,h,t,seed):
    # Coarse eddies, secondary eddies and native-size tattering all move
    # upward (phase subtracts from spatial height). Horizontal wobble changes
    # their lateral transport; all terms are 2.3s periodic.
    drift=1.5*math.sin(t+seed)
    x=x+drift
    a=np.sin(x*.52+h*.62-2*t+seed)
    b=np.sin(x*.97-h*.41+2*t+seed*1.7)
    c=np.cos(x*.34+h*1.1-3*t-seed*.4)
    d=np.sin(x*1.6+h*.96-4*t+seed*1.27)
    e=np.cos(x*2.7-h*1.9+5*t+seed)
    return .44*a+.26*b+.19*c+.08*d+.03*e

def flame_frame(kind,frame):
    cfg=DESIGNS[kind]; bank,k=divmod(frame,FRAMES)
    theta=k*math.tau/FRAMES
    # A monotonic base phase at equal temporal intervals is essential.
    # The old 5-frame phase ramp reversed time in banks 2/3 at their
    # tails, visibly stalling and replaying several flame frames.
    # Independent spatial turbulence seeds now vary smoothly across the
    # entire bank, sharing the same seam and derivative, never rewinding.
    phase=theta
    envelope=math.sin(theta*.5)**2
    variation=(0.,.44,-.52,.68)[bank]*envelope
    out=np.zeros((*Y.shape,4),dtype=np.uint8)
    # Back, middle and foreground volume slices of the same single fuel bed.
    # Their hearths are projected below one another so their roots overlap
    # in depth. Each slice combines overlapping burning parcels as a field
    # before contour extraction. This avoids separate long ribbon tentacles.
    for layer,(root_y,scale,sway,bias) in enumerate([(23,.96,-.7,-.13),(25.8,1.,.0,.00),(27.2,.72,.35,.055)]):
        h=root_y-Y + 1.05*np.sin((X-18)*.49+layer*.9+phase)+.62*np.cos((X-18)*1.12-layer*1.6-phase); hp=np.maximum(h,0.)
        eddy=wave(X-18,hp,phase,1.13+layer*2.47+variation*(.61+layer*.17))
        coarse=wave((X-18)*.74,hp*.57,phase,3.8+layer*1.47-variation*.53)
        fine=wave((X-18)*1.5,hp*1.27,phase,8.2+layer*.81+variation*.91)
        field=np.zeros_like(X,dtype=float)
        # Deposits are burning parcels with broad turbulent cross-sections
        # and a diminishing upward envelope. Different pulse phases make
        # the upper body boil rather than merely sway as a whole.
        for j,(center,height,width,mass) in enumerate(cfg["roots"]):
            local_phase=phase+1.9*j+layer*.73+variation*.30*math.sin(1.7*j+layer*.8)
            pulse=1.+.11*math.sin(2*local_phase)+.065*math.cos(3*local_phase+j)
            top=min(root_y-1.6,max(8.,height*scale*pulse+cfg["gust"]*math.sin(3*local_phase+.6*j)))
            p=hp/top
            # Broad roots are anchored to actual log clusters. Upward
            # convergence and gust create temporary shared folds.
            lateral=18+center*(1-cfg["converge"]*np.clip(p,0.,1.))+sway+cfg["lean"]*p
            lateral+=cfg["curl"]*np.clip(p,0.,1.2)*np.sin(.43*hp-2*local_phase+j)
            waist=width*(1-.42*np.clip(p,0.,1.))*(1+.11*np.sin(.57*hp-2*local_phase))
            # Continuous soft field is quantized only once, below.
            cross=np.exp(-((X-lateral)/np.maximum(1.,waist))**2*1.7)
            ceiling=np.clip(1.-p**2.05,0.,1.)
            field+=mass*cross*ceiling
        # Coarse correlated channels tear into the contour and interior
        # folds; the fine field breaks boundaries in clusters of native
        # pixels rather than artificial independent noise at each frame.
        erosion=(cfg["breakup"]+.14*np.clip(hp/19.,0,1.))*(eddy+.68*fine)
        density=field - (.49+layer*.017) + erosion + .10*coarse
        density-=.44*np.maximum(0,2.4-X)+.44*np.maximum(0,X-32.6)+.48*np.maximum(0,1.5-Y)
        # Small pocket voids inside rising gas, with broad hot layers behind.
        voids=(hp>5)&(field>.44)&(field<1.47)&(eddy<-.30)&(coarse<-.08)
        visible=(h>=0)&(h<=27)&(field>.16)&(density>0)&(~voids)
        # Heat is strongest at fuel and in the inner creases of turbulent
        # volume. Avoid uniform neon coverage: density controls warm/cool
        # outer bands and advected folds cut actual darker channels.
        temp=.15 + .49*np.tanh(np.maximum(density,0)*.95) + .19*(1.-np.clip(hp/22.,0,1)) + bias
        temp+=.17*coarse+.14*eddy+.065*fine + cfg["core"]
        temp-=.19*np.maximum(0, -eddy-.16)
        idx=np.clip(np.floor(temp*8.15).astype(int),0,7)
        # Cool, narrow rim only where combustion density is truly thin.
        idx=np.where(density<.13,np.minimum(idx,2+layer//2),idx)
        # At high altitude avoid a solid mass of white; sparks are a
        # separate production system and not baked into this body.
        idx=np.where(hp>15,np.minimum(idx,5),idx)
        out[visible]=PAL[layer][idx[visible]]
    # Front log interruptions remain transparent, not painted black.
    # These are physically registered to the existing crossed log bed.
    for x,y in [(10,26),(12,27),(19,28),(25,27)]:
        out[y,x]=0
    return Image.fromarray(out,"RGBA")

def make(kind,out,base,preview_dir):
    frames=[flame_frame(kind,i) for i in range(FRAMES*BANKS)]
    atlas=Image.new("RGBA",(CELL[0]*COLS,CELL[1]*(FRAMES*BANKS//COLS)))
    for i,frame in enumerate(frames):
        atlas.paste(frame,((i%COLS)*CELL[0],(i//COLS)*CELL[1]))
    atlas.save(out/f"camp_flame_{kind}.png",optimize=True)
    stats=[]
    for frame in frames:
        a=np.asarray(frame); mask=a[:,:,3]>0
        assert set(np.unique(a[:,:,3]))=={0,255}
        assert mask[24:29].any() and not mask[:,0].any() and not mask[:,-1].any() and not mask[0].any()
        stats.append(int(mask.sum()))
    # Verify enough genuinely different frames and shared bank seam.
    unique=len({frame.tobytes() for frame in frames})
    assert unique>=FRAMES*BANKS-12 and all(frames[i*FRAMES].tobytes()==frames[0].tobytes() for i in range(BANKS))
    changes=[]
    for i,frame in enumerate(frames):
        # Every authored transition, including each bank's last frame to
        # the common seam, must remain substantial and genuinely distinct.
        nxt=(i//FRAMES)*FRAMES+(i+1)%FRAMES
        changes.append(int(np.any(np.asarray(frame)!=np.asarray(frames[nxt]),axis=2).sum()))
    assert min(changes)>35, (kind,min(changes))
    print(kind,"opaque areas",min(stats),max(stats),"unique frames",unique,"adjacent changed pixels",min(changes),max(changes))
    def pane(frame):
        # The unchanged real camp ground sheet; direct native placement
        # then nearest-integer magnification, no antialiasing or repaint.
        target=Image.new("RGBA",(72,76),(42,37,29,255))
        if base:
            target.alpha_composite(base,(0,28))
        target.alpha_composite(frame,(36-HEARTH[0],28+24-HEARTH[1]))
        return target.convert("RGB")
    # Full four-bank animation preview in the production cadence.
    gifs=[pane(frame).resize((432,456),Image.Resampling.NEAREST) for frame in frames]
    gifs[0].save(preview_dir/f"bonfire_{kind}.gif",save_all=True,append_images=gifs[1:],duration=round(1000/FPS),loop=0,disposal=2,optimize=True)
    return frames,pane

def main():
    parser=argparse.ArgumentParser()
    default=Path(__file__).resolve().parents[2]/"abbey4/art/dungeon_props"
    parser.add_argument("--out",type=Path,default=default/"flame_candidates")
    parser.add_argument("--base",type=Path,default=default/"camp_lit.png")
    parser.add_argument("--previews",type=Path,default=Path("/tmp/bonfire-candidates"))
    args=parser.parse_args();args.out.mkdir(parents=True,exist_ok=True);args.previews.mkdir(parents=True,exist_ok=True)
    base=Image.open(args.base).convert("RGBA") if args.base.is_file() else None
    sheet=Image.new("RGB",(4*72*4,3*(76*4+32)),(40,34,27))
    draw=ImageDraw.Draw(sheet)
    for row,kind in enumerate(DESIGNS):
        frames,pane=make(kind,args.out,base,args.previews)
        draw.text((10,row*(76*4+32)+8),DESIGNS[kind]["title"],fill=(232,211,172))
        for col,k in enumerate([2,10,20,28]):
            im=pane(frames[k]).resize((72*4,76*4),Image.Resampling.NEAREST)
            sheet.paste(im,(col*72*4,row*(76*4+32)+32))
    sheet.save(args.previews/"bonfire-contact-sheet.png")
if __name__=="__main__":main()
