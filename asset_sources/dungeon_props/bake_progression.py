#!/usr/bin/env python3
"""Native atlas, matching physical primitive rows, and three seamless floor pigments/reliefs.
One texel is two world units; no interpolation or supersampling.
"""
from pathlib import Path
import math, json, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import bake as B

ROOT=Path(__file__).resolve().parents[2]
KINDS=("mineral_deposit","spider_cocoon","explorer_remains")
B.PALETTE.update({
    "slate": ((11,16,19),(23,29,30),(38,45,43),(66,73,67),(98,108,99)),
    "crystal_dark": ((13,21,24),(22,49,49),(39,81,73),(75,127,108),(142,176,141)),
    "crystal_flare": ((27,30,39),(48,41,66),(74,64,96),(115,99,136),(177,157,182)),
    "silk": ((24,25,20),(48,48,35),(77,76,53),(125,119,84),(181,170,114)),
    "silk_thread": ((32,31,24),(68,64,43),(97,91,65),(151,141,100),(210,192,132)),
    "bone": ((39,35,27),(65,60,43),(104,94,64),(153,137,93),(200,181,125)),
    "worn_cloth": ((18,25,23),(33,42,38),(53,65,57),(79,91,71),(111,113,83)),
    "rusted_metal": ((26,25,25),(45,39,34),(68,56,43),(97,78,56),(137,111,75)),
})

_old_shade=B.shade
def pigment_shade(material,pos,normal,tag,kind):
    if material not in ("slate","crystal_dark","crystal_flare","silk","silk_thread","bone","worn_cloth","rusted_metal"):
        return _old_shade(material,pos,normal,tag,kind)
    nx,ny,nz=normal
    x,y,z=pos
    i,j,k=math.floor(x/2),math.floor(y/2),math.floor(z/2)
    grain=B.rnd(i,j,k,tag+13*kind)
    face=.94*nz-.66*ny-.47*nx
    tone=1.8+1.6*face+.55*(grain-.5)
    if material=="silk_thread": tone+=.55
    if material=="silk":
        spiral=(math.atan2(y,x)*4.+z*.78)%math.tau
        if spiral<.7: tone-=.85
        elif spiral<1.6: tone+=.7
    if material.startswith("crystal") and (tag%4==0 or (tag+j)%6==0): tone+=.28
    if grain<.035: tone-=1.2
    if grain>.94: tone+=.8
    idx=int(np.clip(math.floor(tone+.3+((i+j+k)&1)*.52),0,4))
    return B.PALETTE[material][idx]
B.shade=pigment_shade

def primitive(kind,a,b,c=(0,0,0,0),offset=(0,0,0),angle=0):
    return [kind,round(math.cos(angle),8),round(math.sin(angle),8),0,*offset,0,*a,*b,*c]

def taper(mesh,offset,z0,z1,hx,hy,HX,HY,mat,angle=0,tag=0):
    ox,oy,_=offset
    c,s=math.cos(angle),math.sin(angle)
    def ring(x,y,z):
        return [(ox+c*a-s*b,oy+s*a+c*b,z) for a,b in [(-x,-y),(x,-y),(x,y),(-x,y)]]
    lo=ring(hx,hy,z0); hi=ring(HX,HY,z1)
    for i in range(4):
        j=(i+1)%4
        mesh.polygon([lo[i],lo[j],hi[j],hi[i]],mat,tag=tag+i)
    mesh.polygon(hi,mat,normal=(0,0,1),tag=tag)
    mesh.polygon(lo[::-1],mat,normal=(0,0,-1),tag=tag)
    return primitive(2,(z0,z1,hx,hy),(HX,HY,0,0),offset=offset,angle=angle)

def lathe(mesh,offset,rings,mat,n=12,tag=0):
    temp=B.Mesh(); temp.lathe(rings,n=n,material=mat,cap_top=True,tag=tag)
    for v,norm,m,t in temp.triangles: mesh.triangles.append((v+np.array(offset),norm,m,t))
    return [primitive(3,(a[0],b[0],a[1],b[1]),(0,0,0,0),offset=offset) for a,b in zip(rings,rings[1:])]

def box(mesh,lo,hi,mat,top=None,tag=0):
    mesh.box(lo,hi,mat,top,tag)
    return primitive(1,(*lo,0),(*hi,0))

def beam(mesh,a,b,r,mat,tag=0):
    # Square beam visually closely enclosed by radius-adjusted capsule.
    mesh.beam(a,b,r*1.6,r*1.6,mat,tag)
    return primitive(4,(*a,r),(*b,0))

def deposit():
    m=B.Mesh(); rows=[]
    rows+= [taper(m,(0,0,0),0,8,15,12,12,10,"slate",.12,10),
            taper(m,(0,0,0),8,12,12,10,7,5,"slate",.12,20)]
    # Unequal angular crystals rise out of a dark matrix; each crystal carries
    # a real shaft and pyramidal termination rather than painted fake gleam.
    for i,(x,y,base,h,w,angle,mat) in enumerate([
        (-6,2,7,29,4,.34,"crystal_dark"),(3,-4,9,38,5,.06,"crystal_dark"),
        (7,5,5,21,3,.71,"crystal_flare"),(-11,-4,5,19,3,.17,"crystal_flare"),
        (0,7,8,23,3,.45,"crystal_dark")]):
        rows.append(taper(m,(x,y,0),base,h-6,w,w*.75,w*.86,w*.65,mat,angle,30+i*10))
        rows.append(taper(m,(x,y,0),h-6,h,w*.86,w*.65,.05,.05,mat,angle,60+i*10))
    return m,rows

def cocoon():
    m=B.Mesh(); rows=[]
    # Uneven narrow foot and a heart-shaped mass of darkly shaded web silk.
    rings=[(0,5),(3,9),(8,12),(17,14),(25,12.5),(32,9),(36,5),(40,1.5)]
    rows+=lathe(m,(0,0,0),rings,"silk",n=11,tag=80)
    # Irregular raised thread bands wrap the faceted cocoon and trail to the floor.
    for j in [1,2,3,4,5,6]:
        z,r=rings[j]
        band=[(z-.45,r+.16),(z+.75,r+.25)]
        rows+=lathe(m,(0,0,0),band,"silk_thread",n=11,tag=180+j)
    for i in range(5):
        a=i*math.tau/5+.31
        cos,sin=math.cos(a),math.sin(a)
        rows.append(beam(m,(cos*5,sin*5,1.0),(cos*14,sin*14,0.6),.55,"silk",300+i))
        rows.append(beam(m,(cos*11,sin*11,16),(cos*4,sin*4,35),.45,"silk_thread",320+i))
    return m,rows

def explorer():
    m=B.Mesh(); rows=[]
    # A prone ancient traveller: sunken head, tattered coat, oxidized
    # breastplate, outstretched limbs, and a faded narrow travel pack.
    rows += lathe(m,(-20,-2,0),[(0,3.8),(2,5),(7,4.7),(9,2.1)],"bone",n=9,tag=410)
    rows += [taper(m,(-8,-1,0),0,6,9,6,7,5,"worn_cloth",.1,415),
             taper(m,(-8,-1,0),6,10,7,5,4,4,"rusted_metal",.1,418),
             taper(m,(3,-1,0),0,5,8,5,6,4,"worn_cloth",-.1,420)]
    for i,(a,b,r) in enumerate([((7,-3,4),(22,-7,2),2.6),((8,2,3),(20,6,1.5),2.5),((-11,-4,5),(-1,-11,2),2),((-10,4,5),(-18,10,2),2)]):
        rows.append(beam(m,a,b,r,"worn_cloth",425+i))
    rows += [beam(m,(20,6,1.5),(25,7,1.8),2.1,"rusted_metal",440),
             beam(m,(22,-7,1.8),(26,-8,2),2.1,"rusted_metal",441),
             beam(m,(-18,10,2),(-21,11,1.3),1.1,"bone",442),
             beam(m,(-1,-11,2),(2,-13,1.5),1.0,"bone",443),
             box(m,(-8,3,0),(1,9,7),"wood_lid","brace",450)]
    return m,rows

def atlas():
    art=Image.new("RGBA",(512,192)); materials=Image.new("RGBA",art.size)
    rows=[]
    for row,model in enumerate([deposit,cocoon,explorer]):
        mesh,primitives=model(); rows.append([len(primitives),0,0,0]+[v for p in primitives for v in p])
        assert len(primitives)<=54
        for direction in range(8):
            pigment,relief=B.rasterize(mesh,direction,8+row)
            assert pigment.getbbox() and pigment.getchannel("A").tobytes()==relief.getchannel("A").tobytes()
            art.paste(pigment,(direction*64,row*64)); materials.paste(relief,(direction*64,row*64))
    out=ROOT/"abbey4/art/dungeon_props"
    art.save(out/"depth_props.png");materials.save(out/"depth_props_material.png")
    return art,rows

BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.
def _legacy_floors():
    # Pixel-space toroidal nearest-seed tiles: mortar and bevels never cut
    # at image boundaries. Upper rectangular slabs, catacomb diagonal tomb
    # pavestones, and deep broken/sharp natural scree are separately drawn.
    size=128
    out=ROOT/"abbey4/art/dungeon_props"
    palettes=[((19,22,22),(45,47,40),(64,61,51),(93,83,60)),
              ((18,17,20),(44,39,43),(66,54,54),(99,80,66)),
              ((10,17,20),(29,38,39),(47,55,54),(74,87,74))]
    imgs=[]
    for theme in [2]:
        rng=random.Random(2311+theme); sites=[]
        if theme==0:
            # staggered oblong masonry, enough broad areas to read as floor
            for y in range(8,128,16):
                for x in range(0,128,32): sites.append(((x+(16 if (y//16)%2 else 0)+rng.randrange(-3,4))%128,(y+rng.randrange(-1,2))%128,rng.random()))
        elif theme==1:
            for y in range(0,128,16):
                for x in range(0,128,16): sites.append(((x+(8 if y//16%2 else 0)+rng.randrange(-2,3))%128,(y+rng.randrange(-2,3))%128,rng.random()))
        else:
            for y in range(0,128,16):
                for x in range(0,128,16): sites.append(((x+rng.randrange(-7,8))%128,(y+rng.randrange(-7,8))%128,rng.random()))
        colors=np.zeros((size,size,3),np.uint8); normals=np.zeros_like(colors)
        xx,yy=np.meshgrid(np.arange(size),np.arange(size))
        distances=[]
        for x,y,_ in sites:
            dx=(xx-x+64)%128-64;dy=(yy-y+64)%128-64
            if theme==0: d=(abs(dx)/1.8)**6+abs(dy)**6;d=d**(1/6)
            elif theme==1: d=(abs(dx)*.8+abs(dy))
            else: d=np.sqrt(dx**2+dy**2)
            distances.append(d)
        distances=np.stack(distances); order=np.argsort(distances,axis=0)
        nearest=order[0]; second=order[1]
        contrast=np.take_along_axis(distances,order[:2],axis=0)
        gap=contrast[1]-contrast[0]
        for y in range(size):
            for x in range(size):
                a=sites[nearest[y,x]]; tone=a[2]
                dx=(x-a[0]+64)%128-64;dy=(y-a[1]+64)%128-64
                r=B.rnd(x,y,0,theme+30)
                d=BAYER[y%4,x%4]
                if gap[y,x]<.85:
                    col=0;z=42
                elif gap[y,x]<1.9:
                    col=3 if dx+dy<0 and d<.65 else (1 if dx+dy>0 else 2);z=123
                else:
                    col=2 if tone>.36 else 1;z=205 if theme<2 else 136
                    if r<.018 or (tone<.27 and d>.80): col=max(1,col-1)
                    if theme==2 and tone>.8 and r>.80 and abs(dy)<5: col=3
                    if theme==1 and tone>.88 and abs(dx)+abs(dy)<3: col=3
                    if r>.994: col=min(3,col+1)
                colors[y,x]=palettes[theme][col]
                normals[y,x]=(int(92+a[2]*71),int(113+a[2]*43),z)
        pigment=Image.fromarray(colors);relief=Image.fromarray(normals)
        pigment.save(out/f"depth_floor_{theme}.png");relief.save(out/f"depth_floor_{theme}_material.png")
        imgs.append(pigment)
    return imgs

def _wide_floor(theme, size=512):
    """Toroidal native paving field with 16x the old sample area.

    Compare only the neighboring staggered lattice sites instead of sorting
    hundreds of full-field distance maps. Relief and pigment use the identical
    winning site and gap; orientation is never mirrored or randomized at draw.
    """
    assert theme in (0,1) and size%32==0
    palettes=[((19,22,22),(45,47,40),(64,61,51),(93,83,60)),
              ((18,17,20),(44,39,43),(66,54,54),(99,80,66))]
    rng=random.Random(2311+theme)
    stride=32 if theme==0 else 16
    nx,ny=size//stride,size//16
    sites=np.zeros((ny,nx,3),float)
    for row in range(ny):
        for col in range(nx):
            sites[row,col]=((col*stride+(stride//2 if row%2 else 0)+rng.randrange(-4,5 if theme==0 else 4))%size,
                            (row*16+(8 if theme==0 else 0)+rng.randrange(-3,4))%size,
                            rng.random())
    xx,yy=np.meshgrid(np.arange(size),np.arange(size))
    bx,by=xx//stride,yy//16
    best=np.full_like(xx,np.inf,dtype=float); second=best.copy()
    local_x=np.zeros_like(best); local_y=local_x.copy(); tone=local_x.copy()
    for oy in range(-2,3):
        for ox in range(-2,3):
            site=sites[(by+oy)%ny,(bx+ox)%nx]
            dx=(xx-site[:,:,0]+size/2)%size-size/2
            dy=(yy-site[:,:,1]+size/2)%size-size/2
            if theme==0:
                dist=((np.abs(dx)/1.8)**6+np.abs(dy)**6)**(1/6)
            else:
                dist=np.abs(dx)*.8+np.abs(dy)
            wins=dist<best
            second=np.where(wins,best,np.minimum(second,dist))
            best=np.minimum(best,dist)
            local_x=np.where(wins,dx,local_x); local_y=np.where(wins,dy,local_y)
            tone=np.where(wins,site[:,:,2],tone)
    gap=second-best
    d=BAYER[yy%4,xx%4]
    # The original masonry palette and two-pixel bevel are retained. The
    # mid-tone stones use gentle native ordered clusters rather than a binary
    # all-dark/all-light plateau, so there is no repeating island of dark rock.
    coverage=np.clip((tone-.23)/.25,0,1)
    col=np.where(d<coverage,2,1)
    grain=np.fromiter((B.rnd(x,y,0,theme+30) for y in range(size) for x in range(size)),float).reshape(size,size)
    col=np.where((grain<.018)|((tone<.27)&(d>.8)),np.maximum(1,col-1),col)
    if theme==1:
        col=np.where((tone>.88)&(np.abs(local_x)+np.abs(local_y)<3),3,col)
    col=np.where(grain>.994,np.minimum(3,col+1),col)
    bevel=gap<1.9
    col=np.where(bevel,np.where((local_x+local_y<0)&(d<.65),3,np.where(local_x+local_y>0,1,2)),col)
    col=np.where(gap<.85,0,col)
    z=np.where(gap<.85,42,np.where(bevel,123,205))
    colors=np.array(palettes[theme],np.uint8)[col]
    normals=np.stack([92+tone*71,113+tone*43,z],axis=-1).astype(np.uint8)
    # The upper courses are intentionally horizontal; do not make a particularly
    # dark mortar row the artificial wrap boundary. Pick the shared toroidal
    # phase where both maps have ordinary neighboring-texel differences. Only
    # shift in multiples of four, preserving the ordered dither phase.
    for axis in (0,1):
        a=np.abs(colors.astype(float)-np.roll(colors,1,axis=axis).astype(float)).mean(axis=(1-axis,2))
        b=np.abs(normals.astype(float)-np.roll(normals,1,axis=axis).astype(float)).mean(axis=(1-axis,2))
        scores=np.abs(a/a.mean()-1)+np.abs(b/b.mean()-1)
        phase=min(range(0,size,4),key=lambda p:scores[p])
        colors=np.roll(colors,-phase,axis=axis)
        normals=np.roll(normals,-phase,axis=axis)
    return Image.fromarray(colors),Image.fromarray(normals)


def floors(regenerate_deep=True):
    out=ROOT/"abbey4/art/dungeon_props"
    imgs=[]
    for theme in (0,1):
        pigment,relief=_wide_floor(theme)
        pigment.save(out/f"depth_floor_{theme}.png")
        relief.save(out/f"depth_floor_{theme}_material.png")
        imgs.append(pigment)
    return imgs+(_legacy_floors() if regenerate_deep or not all((out/name).is_file() for name in ("depth_floor_2.png","depth_floor_2_material.png")) else [Image.open(out/"depth_floor_2.png")])

def main():
    art,rows=atlas(); imgs=floors()
    # Independently committed JSON is reproducible and is copied into GDScript
    # by the following code generator (legacy rows and opened chest untouched).
    (ROOT/"asset_sources/dungeon_props/depth_shape_rows.json").write_text(json.dumps(rows,indent=2)+"\n")
    sv=ROOT/"abbey4/prop_shadow_data.gd"
    script=sv.read_text(); marker="\n\t# 24: mineral deposit"
    if marker in script: script=script[:script.index(marker)]+"\n"+script[script.index("\n]\nstatic var cached:"):].lstrip("\n")
    old="\n]\nstatic var cached:"
    labels=["mineral deposit","spider cocoon","explorer remains"]
    insert="".join("\n\t# %d: %s\n\t%s,"%(24+i,labels[i],json.dumps(row,separators=(",",":"))) for i,row in enumerate(rows))
    script=script.replace(old,insert+old)
    sv.write_text(script)
    # Review contact sheet actual repeated tiles and native directional props.
    dest=Image.new("RGB",(1010,690),(18,20,19)); draw=ImageDraw.Draw(dest)
    font=ImageFont.truetype("DejaVuSans.ttf",18)
    for i,(label,img) in enumerate(zip(["Upper • weathered slabs","Middle • catacomb paving","Deep • natural scree"],imgs)):
        x=16+i*330; draw.text((x,9),label,font=font,fill=(218,204,167))
        tile=Image.new("RGB",(160,128)); tile.paste(img.crop((img.width-80,0,img.width,128))); tile.paste(img.crop((0,0,80,128)),(80,0))
        dest.paste(tile.resize((320,256),Image.Resampling.NEAREST),(x,35))
    for k,label in enumerate(["Mineral outgrowth","Silk cocoon","Explorer remains"]):
        y=310+k*120;draw.text((18,y+42),label,font=font,fill=(219,204,166))
        for h in range(8):
            cell=art.crop((h*64,k*64,(h+1)*64,(k+1)*64))
            tile=cell.crop((12,24,52,56)).resize((80,64),Image.Resampling.NEAREST)
            dest.paste(tile,(198+h*100,y+28),tile)
    dest.save(ROOT/"documentation/dungeon-depth-props.png")
if __name__=="__main__": main()
