"""Native three-quarter dungeon camp floor decals, two states, no resize."""
from PIL import Image, ImageDraw
from pathlib import Path
import random

ROOT = Path(__file__).resolve().parents[2]
ART=ROOT/'abbey4/art/dungeon_props'
N=(72,48)
ANCHOR=(36,24)
OUTLINE='#181816'
rng=random.Random(3107)
def xy(x,y): return (x+ANCHOR[0],y+ANCHOR[1])
def poly(points,color,outline=None):
    d.polygon([xy(x,y) for x,y in points],fill=color,outline=outline)
def point(x,y,c): d.point(xy(x,y),fill=c)
def line(pts,c,w=1): d.line([xy(x,y) for x,y in pts],fill=c,width=w)

def build(lit):
    global im,d,rng
    rng=random.Random(3107)
    im=Image.new('RGBA',N); d=ImageDraw.Draw(im)
    # Burned soil: ragged ash-bed, dark coarse grains fading to transparent edge.
    for y in range(-10,11):
        for x in range(-19,20):
            r=x*x/335+y*y/100
            if r < .88 or (r<1.17 and rng.random()<.30):
                point(x,y,rng.choice(['#211e1a','#25221e','#302923','#302923','#39322a','#1a1918']))
    # Five substantial, partly split logs are lying in the blackened pit.
    for a,b in [((-12,2),(7,-5)),((-7,-5),(11,4)),((-9,5),(5,0)),((2,5),(10,-3))]:
        ax,ay=a; bx,by=b
        line([a,b],'#151413',4)
        line([(ax,ay-1),(bx,by-1)],'#4b3827',3)
        line([(ax,ay-2),(bx,by-2)],'#75573a',1)
        for t in (0.25,.48,.69,.83):
            x=round(ax+(bx-ax)*t); y=round(ay+(by-ay)*t)
            line([(x,y-2),(x+1,y+1)],'#26211d')
        point(bx,by,'#8a6544')
    # Irregular fieldstone ring, individual lower shadow and upper facet.
    stones=[(-16,-1,5,4),(-13,-6,5,3),(-8,-9,4,3),(-2,-9,5,3),(4,-10,5,4),(10,-7,4,3),(15,-4,4,3),(17,0,4,4),(14,5,5,3),(8,8,5,3),(1,9,5,3),(-5,8,4,4),(-12,7,5,3),(-17,4,4,3)]
    for i,(x,y,w,h) in enumerate(stones):
        # Variation at corners means no perfectly clean circle.
        p=[(x-w//2-1,y),(x-w//2,y-h//2),(x+1,y-h//2-1),(x+w//2,y-1),(x+w//2+1,y+1),(x+1,y+h//2),(x-w//2,y+h//2)]
        poly(p,'#3f403a',OUTLINE)
        poly([(x-w//2,y-1),(x-w//2+1,y-h//2),(x+1,y-h//2),(x+w//2,y-1),(x+1,y)],rng.choice(['#777368','#79766a','#888076','#53534d']))
        point(x,y+1,'#282924')
        if i%3==0: point(x-1,y-1,'#a09a84')
    # Bedrolls: rolled head, damaged folds, stitched seams, leather straps.
    for x,y,flip in [(-27,4,1),(24,10,-1)]:
        def q(px,py): return (x+px*flip,y+py)
        qpoly=lambda pts,c,o=None:poly([q(*p) for p in pts],c,o)
        qline=lambda pts,c,w=1:line([q(*p) for p in pts],c,w)
        qpoly([(-4,-7),(3,-8),(5,-4),(5,7),(2,9),(-5,8),(-6,4),(-5,-4)],'#6c6250',OUTLINE)
        qpoly([(-4,-3),(3,-4),(4,6),(2,7),(-4,7)],'#92836b')
        qpoly([(-4,-5),(4,-6),(5,-4),(2,-2),(-4,-2),(-6,-4)],'#a49378',OUTLINE)
        qline([(-3,-5),(2,-5),(3,-4)],'#c0ac8d')
        qline([(-4,-1),(-1,0),(-2,3),(-1,7)],'#574b3e')
        qline([(2,-2),(3,2),(2,5)],'#5d5142')
        qline([(-4,2),(4,1)],'#493b2b')
        qline([(-4,3),(4,2)],'#a1784c')
        qline([(-4,6),(3,5)],'#493b2b')
        qline([(-4,7),(3,6)],'#a1784c')
        for u,v in [(-4,0),(2,-1),(3,4),(-3,4),(0,5)]: point(*q(u,v),'#b2a287')
    # Tiny scattered ash/splinters, a spent cup, and collapsed bundle.
    for x,y in [(-23,-10),(-23,-7),(19,-9),(23,-8),(14,14),(15,15),(-11,14),(-8,15),(4,-15),(6,-15)]:
        line([(x,y),(x+2,y-1)],'#4a3e2e'); point(x,y,'#786145')
    poly([(23,-3),(27,-4),(29,-1),(27,1),(23,1),(22,-1)],'#574c3c',OUTLINE)
    line([(23,-3),(27,-3),(28,-2)],'#a8895f')
    point(25,-2,'#26241c')
    poly([(-22,12),(-20,10),(-15,12),(-17,15),(-21,15)],'#544435',OUTLINE)
    line([(-20,11),(-18,13),(-16,12)],'#ad8351')
    # A lit bed has patches of glowing embers, not luminous stones.
    for y in range(-4,5):
        for x in range(-10,11):
            if x*x/90+y*y/21<1 and rng.random()<.32:
                point(x,y,rng.choice(['#aa542c','#d77d37','#f5b04a','#863922']) if lit else rng.choice(['#302b24','#4c4034','#716454','#1d1b19']))
    return im

images=[build(False),build(True)]
for key,image in zip(['unlit','lit'],images): image.save(ART/f'camp_{key}.png')
# Preview the same native animated tongues used by Floor on one chosen
# animation tick. Only the contact sheet is magnified for review.
lit_frame=images[1].copy()
flames=Image.open(ROOT/'abbey4/art/wall_torch_flame.png').convert('RGBA')
for i,(x,y) in enumerate([(-7,0),(6,1),(-4,-3),(3,-3),(0,-6),(0,1)]):
    frame=int((.37+i*.16)*14)%6
    flame=flames.crop((frame*11,0,(frame+1)*11,16))
    lit_frame.alpha_composite(flame,(ANCHOR[0]+x-5,ANCHOR[1]-2+y-12))
sheet=Image.new('RGB',(N[0]*2+2,N[1]),'#25221d')
for i,im in enumerate([images[0],lit_frame]): sheet.paste(im,(i*(N[0]+2),0),im)
sheet.resize((sheet.width*6,sheet.height*6),Image.Resampling.NEAREST).save(ROOT/'documentation/dungeon-camp-preview.png')
