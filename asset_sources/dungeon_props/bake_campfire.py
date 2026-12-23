"""Native three-quarter camp ground and bonfire flame cells, no world resampling."""
from PIL import Image, ImageDraw
from pathlib import Path
import math, random

ROOT = Path(__file__).resolve().parents[2]
ART=ROOT/'abbey4/art/dungeon_props'
N=(72,48)
ANCHOR=(36,24)
FLAME_N=(36,30)
FLAME_BASE=26 # hearth center at row 26; foreground embers extend ~3 rows lower
FRAMES=32 # per bank; 2.3 seconds of evolving ribbons at 14fps
BANKS=4
COLS=16
rng=random.Random(3107)
def xy(x,y): return (x+ANCHOR[0],y+ANCHOR[1])
def poly(points,color): d.polygon([xy(x,y) for x,y in points],fill=color)
def point(x,y,c): d.point(xy(x,y),fill=c)
def line(pts,c,w=1): d.line([xy(x,y) for x,y in pts],fill=c,width=w)

def bedroll(cx,cy,lean):
    # Rasterize continuous local cloth geometry directly onto native cells.
    # u is width, v is length. v grows down-right on left and down-left
    # on right, so both axes are diagonal without resampling a source sprite.
    for y in range(cy-13,cy+14):
        for x in range(cx-13,cx+14):
            dx,dy=x-cx,y-cy
            u=(dx-lean*dy)*math.sqrt(.5)
            v=(lean*dx+dy)*math.sqrt(.5)
            uneven=.28*math.sin(v*1.1+cx)+.21*math.cos(u*1.7)
            w=4.5-0.8*max(0,(abs(v)-6.5)/2.0)+uneven
            if abs(u)>w or v< -8.7 or v>9.2: continue
            # Warm brown cloth, rolled upper edge and weathered green-tan fold.
            # Shading is across the cloth itself, with no uniform boundary line.
            noise=rng.random()
            if v< -4.5:
                ridge=math.sin((v+8.7)/4.2*math.pi)
                rank=int(2*ridge + (u<-1)) if ridge>0 else 0
                c=['#71634f','#9a886a','#b39f7e','#c5b495'][min(3,rank)]
                if noise<.15: c='#81705a'
            elif v>7.5:
                c=('#6c5e4d' if noise<.55 else '#80705a')
            elif abs(v-.5)<.65 or abs(v-5.0)<.60:
                c=('#836344' if u<-1 or noise>.58 else '#594936')
            else:
                crease=math.sin(u*1.7+v*.45)
                lit=(u<-1.2)+int(crease>.35)
                c=['#7b6d59','#97866b','#ac9b80'][lit]
                if noise<.10: c='#ad9c80'
                if noise>.91: c='#625748'
            point(x,y,c)

def build(lit):
    global im,d,rng
    rng=random.Random(3107)
    im=Image.new('RGBA',N); d=ImageDraw.Draw(im)
    # Burned soil: ragged ash-bed, broken coarse grains fading to transparent edge.
    for y in range(-10,11):
        for x in range(-19,20):
            r=x*x/335+y*y/100
            if r < .88 or (r<1.17 and rng.random()<.30):
                point(x,y,rng.choice(['#2c2823','#302b25','#373028','#302923','#39322a','#25221f']))
    # Substantial charred logs with directional bark planes, not black contours.
    for a,b in [((-12,2),(7,-5)),((-7,-5),(11,4)),((-9,5),(5,0)),((2,5),(10,-3))]:
        ax,ay=a; bx,by=b
        line([a,b],'#382e25',4)
        line([(ax,ay-1),(bx,by-1)],'#57412d',3)
        line([(ax,ay-2),(bx,by-2)],'#75573a',1)
        for t in (0.25,.48,.69,.83):
            x=round(ax+(bx-ax)*t); y=round(ay+(by-ay)*t)
            line([(x,y-2),(x+1,y+1)],'#342b22')
        point(bx,by,'#8a6544')
    # Irregular fieldstone ring: broad slate/olive side planes, broken highlights.
    stones=[(-16,-1,5,4),(-13,-6,5,3),(-8,-9,4,3),(-2,-9,5,3),(4,-10,5,4),(10,-7,4,3),(15,-4,4,3),(17,0,4,4),(14,5,5,3),(8,8,5,3),(1,9,5,3),(-5,8,4,4),(-12,7,5,3),(-17,4,4,3)]
    for i,(x,y,w,h) in enumerate(stones):
        p=[(x-w//2-1,y),(x-w//2,y-h//2),(x+1,y-h//2-1),(x+w//2,y-1),(x+w//2+1,y+1),(x+1,y+h//2),(x-w//2,y+h//2)]
        poly(p,rng.choice(['#4d4d43','#535047','#56584c','#484941']))
        poly([(x-w//2,y-1),(x-w//2+1,y-h//2),(x+1,y-h//2),(x+w//2,y-1),(x+1,y)],rng.choice(['#777368','#79766a','#888076','#64665b']))
        point(x,y+1,'#43443c')
        if i%3==0: point(x-1,y-1,'#a09a84')
        if i%4==0: point(x+1,y,'#696b5d')
    bedroll(-25,5,1)
    bedroll(25,8,-1)
    # Splinters, a spent cup and collapsed bundle use their own natural pigment.
    for x,y in [(-23,-10),(-23,-7),(19,-9),(23,-8),(14,14),(15,15),(-11,14),(-8,15),(4,-15),(6,-15)]:
        line([(x,y),(x+2,y-1)],'#514536'); point(x,y,'#786145')
    poly([(23,-3),(27,-4),(29,-1),(27,1),(23,1),(22,-1)],'#574c3c')
    line([(23,-3),(27,-3),(28,-2)],'#a8895f')
    point(25,-2,'#44392d')
    poly([(-22,12),(-20,10),(-15,12),(-17,15),(-21,15)],'#544435')
    line([(-20,11),(-18,13),(-16,12)],'#ad8351')
    # In lit art only ember pigment changes. Silhouette and coverage stay fixed.
    for y in range(-4,5):
        for x in range(-10,11):
            if x*x/90+y*y/21<1 and rng.random()<.32:
                point(x,y,rng.choice(['#aa542c','#d77d37','#f5b04a','#863922']) if lit else rng.choice(['#302b24','#4c4034','#716454','#302820']))
    return im

def flame_frame(i):
    # Draw independently flickering flame lobes in depth order. Their
    # roots span the crossed logs in both x and ground-y coordinates,
    # including front-facing roots below the hearth center. The thin
    # rising tips are driven by curved turbulent ribbons, not cones.
    f=Image.new('RGBA',FLAME_N)
    bank,k=divmod(i,FRAMES)
    phase=k*math.tau/FRAMES
    blend=min(1.,min(k,FRAMES-k)/4.)
    blend=blend*blend*(3-2*blend)
    # Banks share seam states. Phase variation changes both silhouette
    # and break-up without abruptly jumping to new pixels.
    variation=bank*.47*blend
    def tongue(rootx, rooty, height, width, lean, seed, palette, holes=True):
        tphase=2*phase+seed*1.73+variation*math.sin(seed*1.1)
        lphase=phase+seed*.83
        h=round(height+2.6*math.sin(tphase)+1.2*math.cos(2*tphase+seed)+.5*math.sin(lphase))
        for j in range(h):
            t=j/max(1,h-1)
            y=rooty-j
            if y<0 or y>=FLAME_N[1]: continue
            mid=rootx+lean*t+math.sin(t*7+tphase)*t*2.7+math.sin(t*14-tphase)*t*1.0
            rad=width*(1-t)**.70*(.91+.18*math.sin(t*11-tphase))
            for x in range(max(0,math.floor(mid-rad-2)),min(FLAME_N[0],math.ceil(mid+rad+2))):
                rel=abs(x-mid)/max(.6,rad)
                # Corrugate edge clusters, divots and forked 1-2px ribbons.
                # Multi-pixel serrations and scattered one-pixel flakes:
                # holes deepen toward older tips but the glowing roots
                # remain intact. Coherent drifting noise avoids random
                # on/off speckle flicker.
                wav=.29*math.sin(x*1.4+y*.74+seed+tphase)+.23*math.cos(x*.91-y*1.46+tphase*2)
                grain=(.52*math.sin(x*1.67+y*.86+tphase*1.5+seed)+
                       .32*math.cos(x*.72-y*1.64-tphase*2)+
                       .16*math.sin(x*2.25+y*2.08+lphase))
                threshold=1+wav
                if rel>threshold:
                    # Occasional fiery flakes separate just outside the
                    # ribbon. Their color is cooler than the main tongue.
                    if .38<t<.91 and rel<threshold+.55 and grain>.52:
                        f.putpixel((x,y),tuple(bytes.fromhex(palette[1]))+(255,))
                    continue
                if t>.18 and rel>.50 and grain>.25: continue
                if holes and .25<t<.92 and rel>.23 and grain>.61: continue
                heat=(1-rel)*.75+(1-t)*.36+.09*math.sin(x*1.5+y*.79+tphase)
                if rel>.45 and grain>.04: heat-=.15
                # Cool reddish outer edge; yellow and white confined to
                # narrow folds near the roots of the nearest lobes.
                c=palette[min(len(palette)-1,max(0,int(heat*(len(palette)-.15))))]
                if y==rooty and math.sin(x*1.87+seed+tphase)>.77: continue
                f.putpixel((x,y),tuple(bytes.fromhex(c))+(255,))
    rear=['75311e','a44421','d35a24','eb8432','ffad38']
    mid=['a13a21','cf4b22','f07626','ffab38','ffcf56']
    front=['bb4220','e96520','ff972b','ffc241','ffe080','fff2b5']
    # Rear flames only peek between larger mid-depth tongues, then the
    # overlapping front lobes interrupt their edges with warmer folds.
    tongue(12,23,17,3.8,-1,1,rear)
    tongue(23,23,18,3.9,3,2,rear)
    tongue(17,25,23,4.6,-2,3,mid)
    tongue(25,26,16,4.2,-1,4,mid)
    tongue(9,26,12,3.4,1,5,mid)
    tongue(15,28,15,4.0,1,6,front)
    tongue(22,28,17,3.9,-1,7,front)
    # Pinholes from charred timber and ragged discontinuities expose
    # the actual background between the flames, not a flat dark outline.
    for x,y in [(11,26),(12,25),(19,27),(20,28),(25,26),(26,27)]:
        f.putpixel((x,y),(0,0,0,0))
    return f

images=[build(False),build(True)]
for key,image in zip(['unlit','lit'],images): image.save(ART/f'camp_{key}.png')
flames=[flame_frame(i) for i in range(FRAMES*BANKS)]
atlas=Image.new('RGBA',(FLAME_N[0]*COLS,FLAME_N[1]*math.ceil(FRAMES*BANKS/COLS)))
for i,f in enumerate(flames): atlas.paste(f,((i%COLS)*FLAME_N[0],(i//COLS)*FLAME_N[1]))
atlas.save(ART/'camp_flame.png')
# Preview the exact native art of three real frames, all at the same pitch.
# A little more headroom is necessary for the new tall flame.
sheet=Image.new('RGB',(N[0]*4+6,76),'#302b25')
for i,k in enumerate([None,3,39,89]):
    pane=Image.new('RGBA',(N[0],76))
    pane.alpha_composite(images[0 if k is None else 1],(0,28))
    if k is not None: pane.alpha_composite(flames[k],(ANCHOR[0]-FLAME_N[0]//2,28+ANCHOR[1]-FLAME_BASE))
    sheet.paste(pane,(i*(N[0]+2),0),pane)
sheet.resize((sheet.width*4,sheet.height*4),Image.Resampling.NEAREST).save(ROOT/'documentation/dungeon-camp-preview.png')
