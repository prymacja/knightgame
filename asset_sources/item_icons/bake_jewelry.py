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

def ring(metal,stone=""):
    r=METALS[metal]
    img=Image.new("RGBA",(32,32))
    # Solid band, thick on the near-lower edge; transparent aperture.
    for y in range(2,30):
        for x in range(2,30):
            u,v=(x-15.5)/12.6,(y-19.0)/10.5
            d=u*u+v*v
            inner=ellipse(x,y,15.5,17.2,8.05,6.8)
            if d>1 or inner<1: continue
            t=2+int(u<-.3)+int(u<-.7)-int(u>.45)
            if d>.82 and u+v>.35:t=1
            elif inner<1.2:t=0 if u+v>.1 else 2
            elif v>.38:t=3+int(u<0)
            if hash2(x,y)==2:t-=1
            shade(img,x,y,r[max(0,min(t,5))])
    # Bezel with shoulder taper, flattened back wall; the identical
    # gemstone aperture is used for every specimen and every metal.
    metal_face(img,15.5,10,8.7,7.8,r)
    metal_face(img,15.5,8.8,6.5,5.9,r)
    if stone:
        stone_face(img,15.5,8.8,6.5,5.9,stone)
    else:
        # Unset signet, quietly worn top without engraved nonsense.
        for x,y in [(13,7),(14,6),(15,6),(12,8),(19,10)]:shade(img,x,y,r[4 if x<16 else 1])
    return img

def chain(img,r):
    draw=ImageDraw.Draw(img)
    # A laid-out chain curves around the bauble, both ends joined at bail.
    outer=[(20,16),(18,12),(18,8),(16,5),(12,3),(8,3),(5,5),(3,8),(3,12),(5,15),(8,17),(12,18),(16,17),(20,16)]
    inner=[(20,16),(17,14),(15,11),(14,8),(11,6),(8,6),(6,8),(6,11),(7,13),(10,15),(14,16),(20,16)]
    for line in (outer,inner):draw.line(line,fill=rgb(r[1]),width=1)
    # Individual links, alternate highlighted and dark sides, no smooth
    # line art or temporary scaling.
    for i,(x,y) in enumerate(outer):
        shade(img,x,y,r[4 if i%2==0 else 3])
        if i not in (0,len(outer)-1):
            shade(img,x+(1 if x<12 else -1),y,r[2])
    for i,(x,y) in enumerate(inner):
        shade(img,x,y,r[3 if i%2 else 2])
    # Ring-shaped joining bail is a fixed part of the silhouette.
    for x,y,t in [(19,15,4),(20,14,4),(21,15,2),(22,16,1),(21,17,3),(20,17,4),(19,16,3)]:
        shade(img,x,y,r[t])
def pendant(metal,stone="",cross=False):
    r=METALS[metal]
    img=Image.new("RGBA",(32,32))
    chain(img,r)
    if cross:
        # The cross occupies the same disk anchor, thickness, shadow
        # and chain registration as the round pendant: a Latin cross.
        d=ImageDraw.Draw(img)
        d.polygon([(18,17),(22,17),(23,18),(23,20),(26,20),(27,21),(29,21),
                   (29,24),(24,24),(24,28),(22,29),(19,29),(18,28),(18,24),
                   (14,24),(13,23),(13,20),(18,20)],fill=rgb(r[0]))
        d.polygon([(19,17),(22,17),(22,21),(28,21),(28,23),(22,23),(22,28),
                   (19,28),(19,23),(14,23),(14,21),(19,21)],fill=rgb(r[3]))
        d.line([(19,17),(19,21),(14,21)],fill=rgb(r[4]))
        d.line([(19,23),(19,28),(21,28)],fill=rgb(r[4]))
        d.line([(22,21),(28,21)],fill=rgb(r[4]))
        for x,y in [(21,18),(21,19),(21,24),(21,26),(21,27),(26,22)]:
            shade(img,x,y,r[2])
        shade(img,20,22,r[5])
        shade(img,18,22,r[2])
    else:
        metal_face(img,20.5,23,9.3,6.9,r)
        metal_face(img,20.5,22.2,7.3,5.15,r)
        if stone:
            stone_face(img,20.5,22.2,7.3,5.15,stone)
        else:
            # Plain disk: a little edge tooling and a reflected highlight.
            for x,y in [(16,21),(17,20),(18,19),(19,19),(17,23)]:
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