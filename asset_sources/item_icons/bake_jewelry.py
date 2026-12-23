"""Native 32-pixel jewelry atlas. No resampling of stone or metal textures.
Run with Python + Pillow from the repository root.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json, hashlib, math
from functools import lru_cache

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "abbey4/art/item_icons"
METALS = {
    # Old patinated cast bronze, pewter-like silver, subdued warm gold.
    "bronze": ("362921","604333","885b3b","b27c50","dba975","eacda0"),
    "silver": ("303335","4e5353","767b76","a0a49a","c3c6b6","eee5cd"),
    "gold": ("3d3021","72552c","a37c36","ca9f52","e0c17a","f5e1a3"),
}
# Four body values (low to high), accent/inclusion, polished or matte.
# Cabochons portray the same specimens as the approved stone set; their
# individually authored mineral bands and inclusions are retained at 13px.
STONES = {
    "diamond": ("Diamond", ("454b50","7d8d8e","a5bcc0","e4e6d9"),"d2edf1","clear"),
    "amethyst": ("Amethyst", ("312637","5a456e","9372a3","c3a9c5"),"d4c7e4","clear"),
    "ruby": ("Ruby", ("351b23","6f2634","b54550","d67372"),"eea49a","clear"),
    "emerald": ("Emerald", ("203b2e","356447","4f9367","84b78a"),"bedcb5","clear"),
    "amber": ("Amber", ("583421","8f5228","bd823a","e3b66b"),"ffdd89","honey"),
    "agate": ("Agate", ("463d35","736457","ab9b7e","d6c5a5"),"e2cfa4","agate"),
    "bezoar": ("Bezoar Stone", ("493126","77523a","ad7854","cb9d68"),"cfb17d","grain"),
    "chalazia": ("Chalazia Stone", ("626365","a2a3a0","c9c6b8","ded9c8"),"f0ead4","chalk"),
    "coral": ("Coral", ("5b2427","9d4743","c77561","e2997d"),"e6ac84","coral"),
    "emery": ("Emery Stone", ("373c3b","565b54","777771","9c9585"),"b28b4d","emery"),
    "eumetis": ("Eumetis Stone", ("292a2b","444546","68675f","969387"),"c4bbac","flint"),
    "fire_stones": ("Fire Stones", ("582e22","965232","c87d40","e3a456"),"ecd08b","fire"),
    "haematite": ("Hematite Stone", ("2f3035","525457","838583","bfbeb1"),"9f4b39","hematite"),
    "heliotrope": ("Heliotrope Stone", ("273d30","3c5a44","557c57","7d9966"),"ad3e33","blood"),
    "jasper": ("Jasper", ("542a22","874534","b96d50","d19368"),"5d3328","jasper"),
    "nusae": ("Nusae Stone", ("777066","ada68c","d3c9ae","e6dac1"),"995c48","nusae"),
    "onyx": ("Onyx", ("171c20","343b3c","59605a","89877b"),"d0ba9a","onyx"),
    "pontica": ("Pontica Stone", ("233d49","3f6778","70959c","a9c7bc"),"b65b4e","pontica"),
    "pyrites": ("Pyrite Stone", ("4a3f2a","817346","ad9854","d7c78c"),"e9d8a6","pyrite"),
    "sapphire": ("Sapphire", ("202c4c","334f83","577eae","93a6c8"),"c4d2ec","clear"),
    "sarcophagus": ("Sarcophagus Stone", ("4b493c","6c6857","9a9278","c3b99e"),"c7bba1","rock"),
    "sard": ("Sard Stone", ("402322","79372b","ab6249","cf9a75"),"efb987","warm"),
    "sardonyx": ("Sardonyx Stone", ("362c29","94513e","bc9881","d1c5ae"),"dbd4ba","sardonyx"),
    "sideritis": ("Sideritis Stone", ("353c3b","596968","819c91","c2c4ac"),"ced5bb","iron"),
    "thirsitis": ("Thirsitis Stone", ("4e2523","85403d","bc574c","e39a84"),"e8baa0","thirsitis"),
    "topaz": ("Topaz", ("554223","92743a","c6a253","e4cb80"),"f5e3b1","clear"),
    "turquoise": ("Turquoise", ("766d47","aca06b","d1c68a","e4dbac"),"f0e5c4","turquoise"),
}

def rgb(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def shade(img,x,y,h):
    img.putpixel((x,y),rgb(h))
def ellipse(x,y,cx,cy,rx,ry):
    return ((x-cx)/rx)**2+((y-cy)/ry)**2
def hash2(x,y): return (x*29+y*17+x*y*11)%23
def metal_face(img,cx,cy,rx,ry,ramp):
    """Broad stepped light planes, chipped reflections at the upper-left."""
    for y in range(2,30):
        for x in range(2,30):
            u,v=(x-cx)/rx,(y-cy)/ry
            d=u*u+v*v
            if d>1: continue
            t=2+int(u+v<-.3)+int(u+v<-.9)-int(u+v>.65)
            if d>.62:
                t=4 if u+v<-.3 else 1 if u+v>.3 else 2
                t+=int(t==4 and (x+y)%5==0)
            elif hash2(x,y)==2: t-=1
            shade(img,x,y,ramp[max(0,min(t,5))])

def stone_face(img,cx,cy,rx,ry,stone):
    _,r,accent,kind=STONES[stone]
    for y in range(2,30):
        for x in range(2,30):
            u,v=(x-cx)/rx,(y-cy)/ry
            d=u*u+v*v
            if d>1: continue
            t=2+int(u+v<-.65)-int(u+v>.2)-int(u+v>.9)
            if d>.78: t=max(0,t-1)
            noise=hash2(x,y)
            special=False
            if kind=="clear":
                # Reflected smooth dome, with a bright narrow glint and
                # internal triangular refraction at the right base.
                if (u+v<-.55 and v<-.2 and abs(u)<.7): t=3
                if u>.08 and .0<v<.5 and u+v<.78: t=1
                if d>.3 and u<-.1 and -.66<v<-.3: special=True
            elif kind in ("honey","warm"):
                if -.45<v<.38 and -.72<u<-.2: t=3
                if noise in (0,6) and d<.65: t=max(0,t-1)
                if v<-.3 and -.6<u<-.25 and kind=="honey": special=True
            elif kind=="agate":
                bands=ellipse(x,y,cx-3,cy+1,rx*1.1,ry)
                if .2<bands<.48 or .8<bands<1.17 or 1.65<bands<2.1: special=True
                elif .48<=bands<=.8: t=0
            elif kind=="grain":
                if noise in (1,5,8,12,17): t=max(0,min(3,t+(-1 if noise%2 else 1)))
                if noise==4: special=True
            elif kind=="chalk":
                if (u+.4)**2+(v+.35)**2<.35: t=3
                elif noise in (0,4): t=max(0,t-1)
            elif kind=="coral":
                if abs(u+.18+v*.45)<.12 or abs(u-.38+v*.65)<.15: t=1
                if noise in (3,7): t=max(0,t-1)
                special=noise in (1,12) and u<0
            elif kind=="emery":
                if noise in (0,4,8,12,16): special=True
                elif noise in (5,9,13): t=max(0,t-1)
            elif kind=="flint":
                if abs((u+.3)**2+(v+.3)**2-.48)<.15 or abs((u+.3)**2+(v+.3)**2-1.1)<.15: t=3
                if noise==6: t=0
            elif kind=="fire":
                if abs(u+.3*math.sin(v*4))<.2: t=0
                elif u<-.2 and v<.4: t=3
                if .1<u<.6 and -.6<v<-.25: special=True
            elif kind in ("hematite","jasper","nusae","turquoise"):
                vein=abs(u+.42*v+.13*math.sin(5*v))<.11 or (v>.03 and abs(u-.5*v+.4)<.12)
                if kind=="hematite" and u+v<-.4: t=3
                special=vein
            elif kind=="blood":
                special=any((u-a)**2+(v-b)**2<r2 for a,b,r2 in [(-.45,-.2,.06),(.28,.38,.07),(.4,-.46,.035),(-.2,.55,.033)])
            elif kind=="onyx":
                special=.38<v<.64
                if v>.65:t=0
            elif kind=="pontica":
                special=any((u-a)**2+(v-b)**2<.035 for a,b in [(-.3,.3),(.37,-.24),(.2,.52)])
                if u+v<-.7:t=3
            elif kind=="pyrite":
                if abs(u+v*.2)<.15 or abs(v+.25)<.12: t=0
                elif u<-.1 and v<-.25:t=3
                special=abs(u+v+.6)<.12
            elif kind=="rock":
                if abs(u-v*.42)<.13 or abs(v+.4+u*.16)<.1:t=0
                special=noise in (0,3,7) and u<.1
            elif kind=="sardonyx":
                stripe=v+.17*u
                t=0 if stripe>.38 else 1 if stripe<-.3 else 2
                special=-.28<stripe<.22
            elif kind=="iron":
                if abs(u-v*.4)<.12 or abs(v+.36)<.12:t=0
                elif u+v<-.3:t=3
                special=u<0 and abs(u+v+.7)<.18
            elif kind=="thirsitis":
                if abs(v+.2+.3*u)<.1 or abs(v-.35+.4*u)<.1:t=1
                special=noise in (1,8,12) and v<.1
            shade(img,x,y,accent if special else r[max(0,min(t,3))])
    # Distinct controlled reflection; matte specimens keep grain and no shine.
    if kind in {"clear","honey","warm","blood","agate","onyx","pontica","hematite","pyrite","iron","sardonyx"}:
        px,py=round(cx-rx*.35),round(cy-ry*.37)
        shade(img,px,py,accent if kind in {"clear","honey","warm","pyrite","iron"} else r[3])

@lru_cache(maxsize=6)
def ring_band(metal, mounted=False):
    """Native ray cast through a rounded, solid annular band. All pixels
    come from the closest visible surface; inner wall and near outer wall
    cannot accidentally share arbitrary painted reflections."""
    img=Image.new("RGBA",(32,32))
    ramp=METALS[metal]
    cx,cy=16.,18.1 if mounted else 15.8
    # Camera elevated over the ring, plus the same slight screen roll
    # established for the inventory shape. Actual band cross-section.
    angle=math.radians(49 if mounted else 44)
    st,ct=math.sin(angle),math.cos(angle)
    rot=math.radians(-12)
    sa,ca=math.sin(rot),math.cos(rot)
    rad=11.15 if mounted else 11.35
    rw=1.55 if mounted else 1.65
    height=2.55 if mounted else 2.95
    bevel=1.0
    def coords(x,y,z):
        u=(x-cx)*ca+(y-cy)*sa
        V=-(x-cx)*sa+(y-cy)*ca
        v=V*ct+z*st
        h=-V*st+z*ct
        return u,v,h
    def sdf(x,y,z):
        u,v,h=coords(x,y,z)
        A=abs(math.hypot(u,v)-rad)-rw+bevel
        B=abs(h)-height+bevel
        return math.hypot(max(A,0),max(B,0))+min(max(A,B),0)-bevel
    def normalize(x,y,z):
        mag=math.sqrt(x*x+y*y+z*z) or 1
        return x/mag,y/mag,z/mag
    # Metallic directional reflections: a large upper-left softbox, a
    # skinny bright window in it, and muted lower/back environment. The
    # far inner wall reflects from its own normal and is self-shadowed.
    L=normalize(-.55,-.58,.60)
    S=normalize(-.43,-.40,.80)
    F=normalize(-.52,.62,.60)
    for y in range(2,30):
        for x in range(2,30):
            z=18.
            while z>=-18.:
                dist=sdf(x,y,z)
                if dist<.025:break
                z-=max(.09,dist*.75)
            if z<-18.:continue
            u,v,h=coords(x,y,z)
            nx,ny,nz=normalize(sdf(x+.02,y,z)-sdf(x-.02,y,z),
                               sdf(x,y+.02,z)-sdf(x,y-.02,z),
                               sdf(x,y,z+.02)-sdf(x,y,z-.02))
            nr=math.hypot(u,v)
            # Reflected viewing direction in the same fixed light frame.
            rx,ry,rz=2*nz*nx,2*nz*ny,2*nz*nz-1
            env=max(0,rx*L[0]+ry*L[1]+rz*L[2])
            spec=max(0,rx*S[0]+ry*S[1]+rz*S[2])
            diffuse=max(0,nx*L[0]+ny*L[1]+nz*L[2])
            # Bright and dark panels in the environment reflect as long,
            # physically oriented ribbons around the curved surface.
            reflection=.15+.29*env**1.5+.17*diffuse+.64*spec**16
            reflection+=.11 if ry<-.45 and rz>-.35 else 0
            fill=max(0,rx*F[0]+ry*F[1]+rz*F[2])
            reflection+=.29*fill**1.5+.45*fill**10
            reflection-=.13 if abs(ry)<.12 and rz<.5 else 0
            # The back inside face is exposed but shadowed by the rim;
            # own geometry casts shadow in the main light direction.
            blocker=False
            for k in (0.6,1.2,2.1,3.8,5.5,8.,11.):
                if sdf(x+L[0]*k,y+L[1]*k,z+L[2]*k)<-.08:
                    blocker=True;break
            if blocker:reflection*=.53
            if nr<rad and h<.4:reflection*=.84
            t=min(5,max(0,int(reflection*6.)))
            if hash2(x,y)==2 and 1<t<5:t-=1
            shade(img,x,y,ramp[t])
    # Remove a one-texel projection tangent that otherwise produces a
    # connected but visually stray peak at the upper or lower rim.
    alpha=img.getchannel("A")
    for y in range(2,30):
        for x in range(2,30):
            if alpha.getpixel((x,y)) and sum(bool(alpha.getpixel((x+dx,y+dy))) for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)))<=1:
                img.putpixel((x,y),(0,0,0,0))
    return img
def ring(metal,stone=""):
    r=METALS[metal]
    img=ring_band(metal,bool(stone)).copy()
    if not stone:
        return img
    # Tapered slender shoulders stay inside the rounded shank's envelope;
    # small curves bend upward into the socket. Avoid heavy triangular
    # wings or any protruding lone pixel at either side of the crown.
    d=ImageDraw.Draw(img)
    d.polygon([(7,13),(9,10),(11,10),(12,12),(10,15),(8,17),(7,17)],
              fill=rgb(r[2]))
    d.polygon([(20,11),(22,10),(24,12),(25,15),(24,16),(22,13)],
              fill=rgb(r[2]))
    d.line([(8,13),(9,12),(10,12)],fill=rgb(r[4]))
    d.line([(23,12),(24,14)],fill=rgb(r[3]))
    # A thin cast bezel surrounds the domed stone; the return wall is
    # minimized and its reflected strip runs along the actual rim.
    metal_face(img,15.2,10.1,7.9,5.9,r)
    metal_face(img,15.2,8.3,8.15,6.15,r)
    for y in range(3,16):
        for x in range(7,24):
            if ellipse(x,y,15.2,10.1,7.9,5.9)<=1 and ellipse(x,y,15.2,8.3,8.15,6.15)>1:
                shade(img,x,y,r[2+int(x<13)-int(x>19)])
    stone_face(img,15.2,8.0,6.7,5.6,stone)
    # Highlight only already occupied metal pixels.
    for x,y,t in [(9,5,4),(10,4,5),(11,3,4),(12,3,4),
                  (9,10,3),(10,12,4),(11,13,4),(19,13,2),(22,10,2)]:
        if img.getpixel((x,y))[3] and ellipse(x,y,15.2,8.0,6.7,5.6)>1:
            shade(img,x,y,r[t])
    alpha=img.getchannel("A")
    for y in range(2,30):
        for x in range(2,30):
            if alpha.getpixel((x,y)) and sum(bool(alpha.getpixel((x+dx,y+dy))) for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)))<=1:
                img.putpixel((x,y),(0,0,0,0))
    return img

CHAIN_PATH=[(12,15),(9,12),(8,9),(9,6),(13,3),(18,2),(24,3),(28,5),
            (28,8),(27,11),(25,13),(21,15),(17,16),(13,15)]
ROPE=("493b2c","786244","a68c62","c7a77b")

def chain(img,r,rope=False):
    """Loose tilted oval necklace loop, resting beyond a front-readable
    pendant. Tiny alternating link edges versus rough plant fiber."""
    draw=ImageDraw.Draw(img)
    pts=CHAIN_PATH
    if rope:
        draw.line(pts,fill=rgb(ROPE[0]),width=2)
        draw.line(pts,fill=rgb(ROPE[2]),width=1)
        for i,(x,y) in enumerate(pts):
            shade(img,x,y,ROPE[3 if i%3==0 else 1])
        for x,y,t in [(12,15,2),(11,16,2),(12,17,0),(13,16,3),(14,17,1),
                      (12,18,3),(11,19,2),(13,18,0)]:
            shade(img,x,y,ROPE[t])
        return
    draw.line(pts,fill=rgb(r[0]),width=2)
    draw.line(pts,fill=rgb(r[3]),width=1)
    # Opposing thin link edges and intermittent pinpoint reflections.
    for i,(x,y) in enumerate(pts):
        shade(img,x,y,r[4 if i%2==0 else 2])
        if i not in (0,len(pts)-1) and x<28 and y<29:
            shade(img,x+1,y,r[2])
    for x,y,t in [(11,14,4),(12,14,3),(13,15,2),(14,16,1),
                  (13,17,3),(12,17,3),(11,16,2)]:
        shade(img,x,y,r[t])

def disk_face(img,metal,stone=""):
    """Circular front-facing disk. A small right/lower side return, then
    a matching bevel and darker inside hem; never an oblique flattened oval."""
    r=METALS[metal]
    cx,cy=10.4,21.5
    rx,ry=8.3,7.9
    for y in range(2,30):
        for x in range(2,30):
            d=ellipse(x,y,cx+.7,cy+.65,rx,ry)
            if d<=1:shade(img,x,y,r[1 if x>cx else 2])
    for y in range(2,30):
        for x in range(2,30):
            u,v=(x-cx)/rx,(y-cy)/ry
            d=u*u+v*v
            if d>1:continue
            # Round lip normal and light on the left-facing metal edge.
            near=math.sqrt(d)
            key=-(u*.67+v*.74)
            if near>.80:
                t=4 if key>.32 else 2 if key>-.35 else 1
                if key>.72 and .82<near<.99:t=5
            elif near>.68:t=2 if key>.14 else 3
            else:
                t=3+int(key>.35)-int(key<-.30)
                if hash2(x,y) in (0,5):t-=1
            shade(img,x,y,r[t])
    if stone:
        stone_face(img,cx,cy,6.35,6.15,stone)
        # Clear crystals retain the stones' established palettes, but the
        # presentation is now a front-facing cut with discernible facets.
        _,colors,accent,kind=STONES[stone]
        if kind=="clear":
            d=ImageDraw.Draw(img)
            d.polygon([(7,17),(10,16),(13,17),(11,20),(8,20)],fill=rgb(colors[3]))
            d.polygon([(13,17),(15,19),(15,23),(11,21)],fill=rgb(colors[1]))
            d.polygon([(8,20),(11,20),(13,24),(9,26),(6,23)],fill=rgb(colors[2]))
            d.polygon([(11,21),(15,23),(13,26),(9,26)],fill=rgb(colors[1]))
            d.line([(7,18),(9,17)],fill=rgb(accent))
    else:
        for x,y,t in [(7,18,4),(7,19,4),(9,17,4),(10,18,3),(12,24,2)]:
            shade(img,x,y,r[t])

def pendant(metal,stone="",cross=False):
    r=METALS[metal]
    img=Image.new("RGBA",(32,32))
    chain(img,r)
    if cross:
        # Standard Latin cross. From the center (12,20), the three
        # shorter arms terminate five texels away (top, left, right);
        # the lower arm extends nine texels. The chain eyelet above
        # the upright is deliberately separate from the top arm.
        d=ImageDraw.Draw(img)
        d.polygon([(11,15),(13,15),(14,16),(14,18),(17,18),(17,21),
                   (14,21),(14,28),(13,29),(11,29),(10,28),(10,21),
                   (7,21),(7,18),(10,18),(10,16)],fill=rgb(r[0]))
        d.polygon([(11,16),(13,16),(13,19),(16,19),(16,20),(13,20),
                   (13,28),(11,28),(11,20),(8,20),(8,19),(11,19)],fill=rgb(r[3]))
        d.line([(11,15),(11,18),(8,18)],fill=rgb(r[4]))
        d.line([(11,21),(11,28),(12,28)],fill=rgb(r[4]))
        d.line([(14,18),(16,18)],fill=rgb(r[4]))
        for x,y in [(13,17),(13,24),(13,26),(16,20)]:shade(img,x,y,r[2])
        shade(img,12,20,r[5])
    else:
        disk_face(img,metal,stone)
    return img

# A rough undrilled mounting is not a miniature metal amulet: it is a
# naturally shaped specimen with a neck/hole and cord knotted through it.
# Six natural silhouettes distinguish crystal cuts, smooth pebbles, lumps,
# flat mineral fragments and branching coral without any metal bezel.
RAW_SHAPES={
    "clear":[(11,15),(15,17),(17,22),(14,28),(8,29),(4,24),(4,19),(7,16)],
    "honey":[(11,16),(15,18),(17,22),(15,27),(10,29),(5,26),(4,21),(7,18)],
    "agate":[(11,16),(15,17),(17,21),(16,25),(13,28),(7,27),(4,23),(5,19)],
    "grain":[(11,16),(13,17),(17,20),(18,25),(14,28),(8,29),(4,26),(3,21),(6,18)],
    "coral":[(11,16),(13,18),(13,20),(16,18),(17,21),(14,24),(15,28),(12,29),
             (10,25),(7,26),(4,23),(4,21),(7,20),(8,22),(10,18)],
    "rock":[(11,16),(16,18),(18,22),(15,27),(10,29),(5,27),(4,24),(3,20),(7,17)]
}
def bare_pendant(stone):
    img=Image.new("RGBA",(32,32))
    chain(img,None,True)
    _,r,accent,kind=STONES[stone]
    form=kind if kind in RAW_SHAPES else "clear" if kind in ("pyrite","iron","hematite","flint") else "rock"
    points=RAW_SHAPES[form]
    d=ImageDraw.Draw(img)
    d.polygon(points,fill=rgb(r[0]))
    mask=Image.new("1",(32,32))
    ImageDraw.Draw(mask).polygon(points,fill=1)
    gem=Image.new("RGBA",(32,32))
    stone_face(gem,10.6,22.0,8.0,7.4,stone)
    for y in range(15,30):
        for x in range(3,19):
            if mask.getpixel((x,y)) and gem.getpixel((x,y))[3]:
                img.putpixel((x,y),gem.getpixel((x,y)))
    if form=="clear":
        d.polygon([(7,17),(11,16),(14,18),(11,20),(6,21)],fill=rgb(r[3]))
        d.polygon([(14,18),(16,22),(12,27),(11,22)],fill=rgb(r[1]))
        d.line([(6,19),(9,17)],fill=rgb(accent if kind=="clear" else r[2]))
    # A short, irregular knot over the neck or drilled hole retains
    # several exposed rope pixels and contrasting tan fiber.
    for x,y,t in [(11,15,1),(12,16,3),(11,17,2),(12,18,0),
                  (13,17,2),(14,18,1),(11,19,2),(12,19,3)]:
        shade(img,x,y,ROPE[t])
    return img
def all_items():
    for metal in METALS:
        price={"bronze":3,"silver":5,"gold":9}[metal]
        title=metal.capitalize()
        yield f"ring_{metal}",f"{title} ring",price,ring(metal)
        yield f"pendant_{metal}",f"{title} pendant",price,pendant(metal)
        yield f"cross_{metal}",f"{title} cross pendant",price,pendant(metal,cross=True)
        for gem,(name,*_) in STONES.items():
            premium=3 if gem in {"diamond","ruby","emerald","sapphire","amethyst","topaz"} else 1
            yield f"ring_{metal}_{gem}",f"{title} {name.lower()} ring",price+premium,ring(metal,gem)
            yield f"pendant_{metal}_{gem}",f"{title} {name.lower()} amulet",price+premium,pendant(metal,gem)

    # Appended, preserving every legacy metal jewelry atlas index.
    for gem,(name,*_) in STONES.items():
        price=4 if gem in {"diamond","ruby","emerald","sapphire","amethyst","topaz"} else 2
        yield f"pendant_rope_{gem}",f"{name} cord pendant",price,bare_pendant(gem)

def main():
    items=list(all_items())
    cols=12
    atlas=Image.new("RGBA",(32*cols,32*math.ceil(len(items)/cols)))
    manifest=[]
    for i,(id,label,price,im) in enumerate(items):
        x,y=i%cols*32,i//cols*32
        atlas.paste(im,(x,y))
        manifest.append({"id":id,"label":label,"price":price,"rect":[x,y,32,32],"rgba_sha256":hashlib.sha256(im.tobytes()).hexdigest()})
    atlas.save(ART/"jewelry.png")
    (ART/"jewelry_manifest.json").write_text(json.dumps({"columns":cols,"items":manifest},indent=2)+"\n",encoding="utf-8")
    print(f"Baked {len(items)} native jewelry icons.")

if __name__=="__main__":main()