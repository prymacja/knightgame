"""Reproducible, native 2-world-unit stone stairways and paired receiver art.

The facing plane is the real masonry UV; the descent's nearer treads occupy
the ground just south of the sill and disappear into the black arch. No
layout, gate, collision, lamp or source floor texture is changed.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
ART=ROOT/'abbey4'/'art'/'dungeon_props'
W,H=36,56
atlas=np.zeros((H*3,W*3,4),dtype=np.uint8)
arch_mat=np.zeros_like(atlas)
landing=np.zeros((20*3,W,4),dtype=np.uint8)
relief=np.zeros_like(landing)
bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])
def stain(tile,x,y,shade,seed=0):
    base=tile[(y*2+seed*31)%tile.shape[0],(x*2+seed*17)%tile.shape[1],:3].astype(float)
    # Borrow the actual themed pigments without introducing miniature
    # floor-mortar blobs in the faces of the much smaller stair stones.
    v=base*.36+mean*.64
    return np.clip(np.round((v*shade+(bayer[y%4,x%4]-7.5)*.51)/3)*3,0,255).astype(np.uint8)
for theme in range(3):
    tile=np.array(Image.open(ART/f'depth_floor_{theme}.png').convert('RGB'))
    mean=tile.mean((0,1))[:3]
    for down in (0,1,2):
        art=atlas[theme*H:(theme+1)*H,down*W:(down+1)*W]
        material=arch_mat[theme*H:(theme+1)*H,down*W:(down+1)*W]
        for y in range(H):
            # Real half-round archivolt. Two tiny chips in the outer contour
            # disturb the perfect curve, without detached native texels.
            outer=17. if y>=17 else 17.*math.sqrt(max(0.,1.-((y-17.)/17.)**2))
            inner=13. if y>=17 else 13.*math.sqrt(max(0.,1.-((y-17.)/12.)**2))
            for x in range(W):
                dist=abs(x-17.5)
                if dist>outer or ((x,y) in [(1,32),(34,43),(5,5)]):continue
                level=240
                if dist>inner or y<6:
                    # Each voussoir has its own plane, broken highlight,
                    # dark recessed joint and inward-facing arris.
                    angular=math.atan2(max(0,17-y),x-17.5)
                    wedge=int(angular*9/math.pi)
                    mortar=(y>=17 and (y+2*(x>18))%9<=0) or (y<17 and abs((angular*9/math.pi)%1-.5)<.055)
                    if mortar:
                        shade=.45;level=240
                    else:
                        shade=(1.34 if x<18 else 1.06)+((wedge*5+int(y/9)*3)%7-3)*.035
                        if dist>outer-1.:shade*=.84
                        elif dist<inner+1.:shade*=.63
                        level=250 if dist<inner+1. else 254
                    rgb=stain(tile,x,y,shade,theme+5)
                else:
                    # A lightless depth rather than a gray door slab.
                    rgb=np.array([0,0,0],np.uint8)
                    if not down:
                        levels=(55,48,42,37,32,28,24,21,19)
                        for i,bottom in enumerate(levels):
                            top=levels[i+1]+1 if i+1<len(levels) else 18
                            half=12.8-i*.66
                            if top<=y<=bottom and dist<=half:
                                illumination=(.14+1.50*(1-i/(len(levels)-1))**1.65)
                                # Upward flight: lit horizontal leading
                                # edge, rough darker vertical stone riser.
                                shade=illumination*(1.42 if y==top else .65 if y==bottom else 1.06)
                                if i>=7:shade*=.40
                                rgb=stain(tile,x,y,shade,5+i+theme)
                                level=252 if y==top else 242 if y==bottom else 249
                                if i<4 and ((x+i*4)%18 in (0,1)) and y>top:
                                    rgb=(rgb*.69).astype(np.uint8)
                                    level=240
                                break
                    elif y>=18 and inner-dist<1.6:
                        # Recessed inner sidewall fades to pure darkness;
                        # no raised sill crosses the descending stair mouth.
                        rgb=stain(tile,x,y,.20+.26*y/H,theme+7)
                        level=244
                    if down==2:
                        # The boss gate remains visibly barred. Steel and
                        # central locking plate authored on the same grid.
                        bar=x in (8,9,13,14,18,19,23,24,28,29) and y>=17
                        rail=40<=y<=42 and dist<13.
                        lock=39<=y<=45 and 15<=x<=20
                        if bar or rail or lock:
                            rgb=np.array([72,67,61] if x%5 in (3,4) else [47,44,41],np.uint8)
                            if rail:rgb=np.array([91,79,61] if y==40 else [55,47,40],np.uint8)
                            if lock:rgb=np.array([132,105,66] if x==15 or y==39 else [93,70,42],np.uint8)
                            if x==18 and y in (41,42,43):rgb=np.array([29,26,24],np.uint8)
                            level=252
                art[y,x]=[*rgb,255]
                # Masonry height scale is 128 (112 + 16). Same receiver
                # ID modulation as registered_wall_tile's normal map.
                material[y,x]=[round((H-y-.5)*2/128*255),255,level,255]
    # Near treads on the ground, viewed at the shared top-down pitch.
    # Three actual native planes (step lip, foot tread, recessed riser)
    # per step read as a descent even through the CRT shader.
    edges=(0,2,5,8,12,16,19)
    for y in range(20):
        half=12.5+2.5*(y/19)
        for x in range(W):
            dist=abs(x-17.5)
            if dist>half+1.5:continue
            if (x,y) in [(1,19),(34,18)]:continue
            if dist>half:
                shade=.72+.68*y/19
            else:
                fade=(y/19)**1.2
                shade=(.10+1.40*fade)*(1.45 if y in edges else .61 if y+1 in edges else 1.02)
                if y==0:shade=0.
            rgb=stain(tile,x,y,shade,theme+3) if shade>0 else np.zeros(3,np.uint8)
            landing[theme*20+y,x]=[*rgb,255]
            relief[theme*20+y,x]=[16,205,0,255]
Image.fromarray(atlas).save(ART/'stone_stairways.png',optimize=True)
Image.fromarray(arch_mat).save(ART/'stone_stairways_material.png',optimize=True)
Image.fromarray(landing).save(ART/'descending_stair_treads.png',optimize=True)
Image.fromarray(relief).save(ART/'descending_stair_treads_material.png',optimize=True)
print('Baked nine themed native arch cells with exact paired relief and three descending-stair ground cells.')
