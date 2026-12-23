"""Native 32-pixel jewelry atlas. No resampling of stone or metal textures.
Run with Python + Pillow from the repository root.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json, hashlib, math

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

def ring_band(img, metal, stone=False):
    """Three-quarter view of a real annular band. A visible lip and
    inside wall are related by a single projected extrusion; the aperture
    remains open. Plain rings have no bezel or protruding crown."""
    r=METALS[metal]
    cx,cy=16.0,18.3 if stone else 15.0
    rx,ry=(12.7,8.2) if stone else (13.0,9.3)
    # Tilt the major axis slightly away from the viewer, not a front-on O.
    ca,sa=.9781,-.2079
    def uv(x,y,z):
        dx,dy=x-cx,y-cy-z
        return (dx*ca+dy*sa)/rx,(-dx*sa+dy*ca)/ry
    def annular(x,y,z):
        u,v=uv(x,y,z)
        return u*u+v*v<=1 and (u/.76)**2+(v/.70)**2>=1
    # Solid outer wall and inside wall are the exact visible extrusion of
    # the annulus. Back wall is darker than the near polished band.
    for z in (3,2,1,0):
        for y in range(2,30):
            for x in range(2,30):
                if not annular(x,y,z):continue
                u,v=uv(x,y,z)
                d=(u/.76)**2+(v/.70)**2
                if z:
                    t=3+int(u<-.38)-int(u>.50)
                    if v<-.05:t=1+int(u<-.4)
                    if z==3:t=max(0,t-1)
                else:
                    t=3+int(u+v<-.3)-int(u+v>.65)
                    # Bright narrow upper-left rim and dark far inside hem.
                    if d<1.38:t=1+int(v<0)+int(u<-.65)
                    elif u*u+v*v>.78:t=2+int(u+v<0)+int(u+v<-.55)
                    if v>.35 and -.62<u<-.12:t=5 if (x+y)%6 else 4
                    if v<-.45 and -.45<u<.25:t=4
                if hash2(x,y)==2 and t not in (0,5):t-=1
                shade(img,x,y,r[max(0,min(t,5))])

def ring(metal,stone=""):
    r=METALS[metal]
    img=Image.new("RGBA",(32,32))
    ring_band(img,metal,bool(stone))
    if not stone:
        return img
    # The cabochon rises above the far side of the shank. Tapered shoulders
    # join the real curved band, and the bezel's lower side remains visible
    # beneath the dome. This gives it physical depth rather than a gem
    # flattened onto a front-view ring.
    d=ImageDraw.Draw(img)
    d.polygon([(5,13),(6,10),(10,8),(20,8),(24,11),(26,14),
               (24,17),(21,15),(18,14),(12,14),(9,17),(6,19)],
              fill=rgb(r[1]))
    d.polygon([(5,13),(8,11),(10,11),(12,13),(9,16),(7,18),(6,17)],
              fill=rgb(r[3]))
    d.polygon([(20,10),(23,11),(25,13),(25,15),(23,16),(20,13)],
              fill=rgb(r[2]))
    d.line([(6,13),(8,12),(10,12)],fill=rgb(r[4]))
    d.line([(23,12),(24,13)],fill=rgb(r[3]))
    # Bezel is an oval setting with a rolled upper lip and an extruded wall.
    metal_face(img,15.2,10.7,8.5,6.6,r)
    metal_face(img,15.2,8.3,8.5,6.3,r)
    for y in range(3,16):
        for x in range(6,25):
            if ellipse(x,y,15.2,10.7,8.5,6.6)<=1 and ellipse(x,y,15.2,8.3,8.5,6.3)>1:
                shade(img,x,y,r[2+int(x<13)-int(x>19)])
    stone_face(img,15.2,8.0,6.7,5.6,stone)
    # Antique reflected metal lip, with the brightest cluster at the
    # upper-left and enough return on the lower-right to read at 2x.
    for x,y,t in [(9,5,4),(10,4,5),(11,3,4),(12,3,4),
                  (9,10,3),(10,12,4),(11,13,4),(19,13,2),(22,10,2)]:
        shade(img,x,y,r[t])
    return img

def chain(img,r):
    draw=ImageDraw.Draw(img)
    # The disk lies on the lower left of the table, with a loose oblong
    # chain loop well away in the upper-right. Its narrow connecting
    # length leaves clear negative space between loop and pendant.
    pts=[(13,15),(14,12),(16,10),(17,6),(20,3),(24,2),(28,3),
         (28,6),(27,9),(25,11),(21,12),(17,11),(15,12),(13,15)]
    draw.line(pts,fill=rgb(r[1]),width=2)
    draw.line(pts,fill=rgb(r[3]),width=1)
    for i,(x,y) in enumerate(pts):
        shade(img,x,y,r[4 if i%2==0 else 2])
        if i not in (0,len(pts)-1) and x<29 and y<29:
            shade(img,x+1,y,r[2])
    for x,y,t in [(12,15,4),(13,14,4),(14,15,2),(14,16,1),
                  (13,17,3),(12,17,3),(11,16,2)]:
        shade(img,x,y,r[t])

def pendant(metal,stone="",cross=False):
    r=METALS[metal]
    img=Image.new("RGBA",(32,32))
    chain(img,r)
    if cross:
        # A true Latin cross: the arm below the crossbar is more than
        # twice the length above it. Keep the existing shared bail.
        d=ImageDraw.Draw(img)
        d.polygon([(11,16),(14,16),(15,17),(15,19),(19,19),(20,20),
                   (20,22),(15,22),(15,28),(14,29),(11,29),(10,28),
                   (10,22),(6,22),(5,21),(5,19),(10,19),(10,17)],
                   fill=rgb(r[0]))
        d.polygon([(11,17),(14,17),(14,20),(19,20),(19,21),(14,21),
                   (14,28),(11,28),(11,21),(6,21),(6,20),(11,20)],fill=rgb(r[3]))
        d.line([(11,17),(11,19),(6,19)],fill=rgb(r[4]))
        d.line([(11,22),(11,28),(13,28)],fill=rgb(r[4]))
        d.line([(14,19),(19,19)],fill=rgb(r[4]))
        for x,y in [(13,18),(13,24),(13,26),(18,21)]:shade(img,x,y,r[2])
        shade(img,12,20,r[5])
    else:
        metal_face(img,12.0,23,9.3,6.9,r)
        metal_face(img,12.0,22.0,8.4,6.25,r)
        metal_face(img,12.0,22.0,7.3,5.15,r)
        if stone:
            stone_face(img,12.0,22.0,7.3,5.15,stone)
        else:
            for x,y in [(8,21),(9,20),(10,19),(11,19),(9,23)]:
                shade(img,x,y,r[4 if (x+y)%2 else 3])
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