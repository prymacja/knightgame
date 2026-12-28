"""Rebuild the placeholder outdoor monastery approach at native pixel pitch.

Only the new monastery directory is generated. Existing native facade, stone
curtain, combat scenery and churchyard sprites supply all of its pigment,
silhouette, collision and shadow samples. The collapsed masonry trims retain
the original dimensions/anchors (no enlargement or re-sampling).
"""
from pathlib import Path
import copy
import json
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from roadside_ground import roadside_ground
from combat_scenery import CombatScenery, SETTLEMENT_SOLAR, _silhouette_shadow
import churchyard

ROOT = Path(__file__).resolve().parents[3] / "abbey4/art/settlements"
OUT = ROOT / "monastery"
SIZE = (1280, 800)
EXTENT = [2*v for v in SIZE]

def translated(source, name, at, texture=None):
    """Retain the exact source footprint and sprite origin, translated."""
    d = copy.deepcopy(source)
    dx,dy = (at[0]-d["at"][0],at[1]-d["at"][1])
    d["id"],d["at"] = name,list(at)
    for k in ("rect","bounds"):
        d[k][0]+=dx;d[k][1]+=dy
    for r in d["collision"]:
        r[0]+=dx;r[1]+=dy
    d["sort_y"]+=dy
    if texture is not None:d["texture"]=texture
    return d

def weathered_fragment(source, breaks, name):
    """Drop the collapsed higher courses in irregular stair-stepped spans.
    The small exposed top and lower damp patches use the existing stone RGB;
    all unaltered masonry and openings keep their actual detail.
    """
    base=np.array(Image.open(ROOT/"sprites"/source).convert("RGBA"))
    h,w=base.shape[:2]
    rng=np.random.default_rng(len(name)*1741)
    top=np.empty(w,dtype=int)
    for x0,x1,y in breaks:top[x0:x1]=y
    # short native cracks and chipped fragments, not a smooth cut.
    for x in range(0,w,3):
        top[x:x+3]+=int(rng.integers(-2,3))
    yy,xx=np.indices((h,w))
    base[yy<top[xx],3]=0
    visible=base[:,:,3]>0
    rgb=base[:,:,:3].astype(float)
    edge=visible & (yy<top[xx]+3)
    rgb[edge]*=.74
    moss=(np.sin(xx*.24+np.sin(yy*.13)*2)+np.sin(yy*.18-xx*.08) > 1.24) & visible & (yy>h*.55)
    rgb[moss]=rgb[moss]*[.87,.96,.80]
    base[:,:,:3]=np.clip(rgb+.5,0,255).astype(np.uint8)
    base[~visible]=0
    im=Image.fromarray(base,"RGBA")
    im.save(OUT/name,optimize=True)
    return im

def align(mask,source,at):
    # Pillow max-union of native shadow masks; clip at the finite map edge.
    placed=Image.new("L",SIZE)
    placed.paste(source,at)
    return ImageChops.lighter(mask,placed)

def build():
    OUT.mkdir(exist_ok=True)
    originals=[]
    for mode in ("town","village"):
        originals+=json.loads((ROOT/mode/"layout.json").read_text())["objects"]
    by_tex={o["texture"].split("/")[-1]:o for o in originals}
    chapel=weathered_fragment("Stone_Romanesque_Church_0.png",[
        (0,15,176),(15,31,168),(31,45,158),(45,60,145),(60,75,132),
        (75,92,124),(92,105,143),(105,123,136),(123,138,150),(138,151,165),
        (151,164,157),(164,184,179)],"ruined_chapel.png")
    hwall=weathered_fragment("Stone_Curtain_Short_0.png",[
        (0,12,68),(12,23,54),(23,38,47),(38,51,39),(51,63,53),
        (63,76,67),(76,87,75),(87,98,85)],"broken_wall_h.png")
    hwall_b=weathered_fragment("Stone_Curtain_Short_0.png",[
        (0,11,91),(11,24,76),(24,40,82),(40,53,66),(53,65,56),
        (65,80,48),(80,88,64),(88,98,80)],"broken_wall_h_b.png")
    vwall=weathered_fragment("Stone_Curtain_Short_90.png",[
        (0,8,48),(8,15,37),(15,24,32),(24,30,47),(30,36,65)],"broken_wall_v.png")
    changed={"ruined_chapel.png":chapel,"broken_wall_h.png":hwall,"broken_wall_h_b.png":hwall_b,"broken_wall_v.png":vwall}
    objs=[]
    def place(source,name,at,texture=None):
        objs.append(translated(by_tex[source],name,at,texture))
    place("Stone_Romanesque_Church_0.png","ruined_sanctuary",(1280,460),"ruined_chapel.png")
    # Broken cloister perimeter: gaps leave alternate foot and mounted routes.
    for i,at in enumerate([(920,530),(710,530),(1640,530),(1852,532),
                           (710,1040),(922,1036),(1646,1044),(1850,1040)]):
        place("Stone_Curtain_Short_0.png",f"broken_cloister_{i}",at,
              "broken_wall_h_b.png" if i in (0,3,4,6,7) else "broken_wall_h.png")
    for i,at in enumerate([(630,656),(630,822),(638,968),(1930,658),(1930,934)]):
        place("Stone_Curtain_Short_90.png",f"broken_side_{i}",at,"broken_wall_v.png")
    place("Prop_01_MasonryWell_Open_0.png","old_well",(1510,890))
    place("Prop_17_WaysideStoneCross_0.png","wayside_cross",(1130,1190))
    graves=[("Town_Grave_Arched_270.png",(820,695)),("Town_Grave_Marker_Slab_0.png",(925,750)),
            ("Town_Grave_Stone_Cross_0.png",(845,820)),("Town_Grave_Marker_Cross_180.png",(975,883)),
            ("Town_Grave_Arched_0.png",(1735,710)),("Town_Grave_Wood_Cross_270.png",(1815,870)),
            ("Town_Grave_Marker_Slab_180.png",(1690,806)),("Town_Grave_Marker_Cross_0.png",(1800,962))]
    for i,(src,at) in enumerate(graves):place(src,f"grave_{i}",at)
    for i,(src,at) in enumerate([
        ("Combat_Tree_Oak_1_0.png",(380,350)),("Combat_Tree_Oak_2_0.png",(500,730)),
        ("Combat_Tree_Dead_Ash_0.png",(910,325)),("Combat_Tree_Oak_2_0.png",(2070,310)),
        ("Combat_Tree_Oak_1_0.png",(2190,715)),("Combat_Tree_Dead_Ash_0.png",(2110,1210)),
        ("Combat_Tree_Oak_1_0.png",(460,1260)),("Combat_Tree_Oak_2_0.png",(1940,1410)),
        ("Combat_Tree_Oak_2_0.png",(200,960)),("Combat_Tree_Oak_1_0.png",(2380,1150)),
        ("Combat_Tree_Oak_1_0.png",(1500,240)),("Combat_Stump_2_0.png",(1050,390)),
        ("Combat_Wagon_Ruined_45.png",(900,1250)),("Combat_Boulder_0_0.png",(1060,670)),
        ("Combat_Boulder_2_0.png",(1480,660)),("Combat_Stump_0_0.png",(1650,390)),
        ("Combat_Boulder_2_0.png",(682,1078)),("Combat_Boulder_0_0.png",(1890,1080))]):
        place(src,f"weathered_prop_{i}",at)
    # Low foliage appears in naturally irregular clusters along the
    # collapsed cloister/outer trees, never across the main entrance.
    rng=np.random.default_rng(12831)
    for i,(cx,cy) in enumerate([(690,550),(1930,1000),(760,1090),(480,1260),
                                (970,350),(2160,730),(2100,1240),(1800,400),
                                (1070,590),(1490,610),(1860,550),(1000,1180)]):
        for j in range(4):
            x=int(round((cx+int(rng.integers(-42,43)))/2))*2
            y=int(round((cy+int(rng.integers(-27,28)))/2))*2
            src=["Village_Dry_Grass_0.png","Village_Fern_0.png","Village_Scraggy_Shrub_0.png"][(i+j)%3]
            place(src,f"overgrowth_{i}_{j}",(x,y))
    # A tapered foot path and naturally connected dirt close / well branch.
    roads=[
        {"polygon":[[1190,1600],[1174,1440],[1145,1280],[1182,1138],[1195,1040],
                    [1360,1044],[1368,1140],[1314,1290],[1326,1440],[1335,1600],[1261,1600]],"wear":.88},
        {"polygon":[[1100,1110],[1012,1010],[1070,912],[1010,820],[1136,724],[1160,642],
                    [1402,654],[1440,783],[1562,853],[1564,942],[1466,1028],[1350,1115]],"wear":.78},
        {"polygon":[[1450,867],[1556,815],[1630,833],[1642,900],[1560,964],[1474,930]],"wear":.53},
    ]
    ground=roadside_ground({"seed":61839,"road_polygons":roads},(0,0),SIZE,lambda p:(p[0]//2,p[1]//2),details=True)
    # Whole map uses the same union shading convention as the existing
    # settlements. Grave/combat assets reuse their exact projected masks;
    # changed fragments project the new silhouette and join the true base.
    shadows=Image.new("L",SIZE)
    combat=CombatScenery()
    for o in objs:
        path=o["texture"].split("/")[-1]
        name=path.rsplit(".",1)[0]
        if path in changed:
            im=changed[path]
        else:
            im=Image.open(ROOT/"sprites"/path).convert("RGBA")
        key,_,angle=name.rpartition("_")
        if path in changed:
            # Solid masonry casts a contiguous low wall silhouette. Start
            # from its occupied baselines and project the collapsed courses
            # southeast, rather than flatten a textured tall facade or fill
            # the entire empty roofless rectangle behind the stone.
            support=Image.new("L",SIZE);draw=ImageDraw.Draw(support)
            ox,oy=o["rect"][0]//2,o["rect"][1]//2
            alpha=np.asarray(im)[:,:,3]
            previous=None
            for u in range(im.width):
                opaque=np.flatnonzero(alpha[:,u]>33)
                if not len(opaque):
                    previous=None;continue
                foot=(ox+u,oy+int(opaque[-1]))
                height=max(0,int(opaque[-1])-int(opaque[0]))
                # Lower projection slope for the worn wall caps; height
                # is sampled from each actual native column.
                tip=(foot[0]+round(height*.43),foot[1]+round(height*.20))
                if previous is not None:
                    draw.polygon([previous[0],foot,tip,previous[1]],fill=255)
                else:draw.line([foot,tip],fill=255,width=1)
                previous=(foot,tip)
            shadows=ImageChops.lighter(shadows,support.filter(ImageFilter.GaussianBlur(.52)))
            continue
        if combat.owns(key):mask,anchor=combat.shadow(key,int(angle))
        elif key in churchyard.KEYS:mask,anchor=churchyard.shadow(key,int(angle))
        else:
            mask,anchor=_silhouette_shadow(np.asarray(im)[:,:,3],o["anchor"],np.array(SETTLEMENT_SOLAR))
            mask=mask.filter(ImageFilter.GaussianBlur(.52))
        at=tuple(int(o["at"][axis]//2-anchor[axis]) for axis in (0,1))
        shadows=align(shadows,mask,at)
    rgb=np.asarray(ground,dtype=float)*(1-.29*np.asarray(shadows,dtype=float)[:,:,None]/255.)
    ground=Image.fromarray(np.uint8(rgb+.5),"RGB")
    tiles=[]
    for y in range(0,SIZE[1],512):
        for x in range(0,SIZE[0],512):
            w,h=min(512,SIZE[0]-x),min(512,SIZE[1]-y)
            fn=f"ground_{x//512}_{y//512}.png"
            ground.crop((x,y,x+w,y+h)).save(OUT/fn,optimize=True)
            tiles.append({"file":fn,"rect":[x*2,y*2,w*2,h*2]})
    # Explicit, widely separated clearance witnesses for the leper roster.
    # Exclude the entrance and road exit so neither can spawn under an actor.
    spawns=[]
    for y in range(520,1371,76):
        for x in range(650,1911,80):
            if (abs(x-1280)<120 and (y<810 or y>1330)):continue
            if any(a-30<=x<=a+w+30 and b-30<=y<=b+h+30 for o in objs for a,b,w,h in o["collision"]):continue
            spawns.append([x//2*2,y//2*2])
    layout={"schema":1,"extent":EXTENT,"walk_bounds":[90,195,2380,1302],
            "entry":[1280,1430],"ground_tiles":tiles,"objects":objs,
            "landmarks":[{"label":"Dungeon entrance","destination":"dungeon_entry","position":[1280,700],
                          "approach":[1280,700],"object_id":"ruined_sanctuary"},
                         {"label":"Monastery path","destination":"world","position":[1280,1470],
                          "approach":[1280,1430],"object_id":""}],
            "resident_spawns":spawns}
    (OUT/"layout.json").write_text(json.dumps(layout,separators=(",",":"))+"\n")
    print(f"{len(objs)} objects, {len(spawns)} resident spawn witnesses, {len(tiles)} native ground tiles")

if __name__=="__main__":build()
