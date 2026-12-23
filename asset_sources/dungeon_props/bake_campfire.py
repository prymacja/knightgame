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
FRAMES=384 # per bank; 27 seconds at 14fps
BANKS=4
COLS=32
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

# Advect multiple band-limited noise octaves upward through a broad,
# contracting combustion volume. No independently drawn wispy limbs.
# Each 384-frame bank shares its seam state and derivatives with the
# others; a smooth envelope gives bank-specific chaos throughout. Any
# bank can follow any other without a one-frame discontinuity.
def turbulence(x,y,k,seed):
    bank,k=divmod(k,FRAMES)
    blend=min(1.,min(k,FRAMES-k)/16.)
    blend=blend*blend*(3-2*blend)
    seed+=bank*1.41*blend
    t=k*math.tau/FRAMES
    return (.41*math.sin(x*.48+y*.42+t*21+seed)
            +.26*math.sin(x*.83-y*.64-t*37+seed*3.1)
            +.17*math.sin(x*1.49+y*.98+t*59-seed)
            +.36*math.sin(x*.28-y*.25-t*12+seed*2.7)
            +.20*math.sin(x*.19+y*.33+t*17-seed*1.7)
            +.09*math.sin(x*2.4-y*1.31-t*83+seed))

def flame_frame(i):
    f=Image.new('RGBA',FLAME_N)
    phase=(i%FRAMES)*math.tau/FRAMES
    bank,k=divmod(i,FRAMES)
    blend=min(1.,min(k,FRAMES-k)/16.)
    phase+=bank*.05*blend*blend*(3-2*blend)
    # Deep orange vapor behind the front volume; shadier rear/lateral
    # faces and luminous interior folds give real depth even at 1x.
    palette=['94341f','c84922','ec6924','ff9231','ffb93d','ffdb68','fff1ae']
    for y in range(FLAME_N[1]):
        z=FLAME_BASE+2-y
        if z<0: continue
        taper=max(.2,1.0-z/30)
        sway=1.5*math.sin(phase*8+z*.27)+.6*math.sin(phase*23-z*.31)
        for x in range(FLAME_N[0]):
            dx=x-17.5-sway*z/26
            # Convex section creates an even, broad lower fire; faster
            # turbulent fluctuations break its high thin silhouette.
            spread=12.7*taper**.42
            shape=1.16-(abs(dx)/spread)**2.1-z*.036
            shape+=.24*math.sin(dx*.42+phase*13)*min(1,z/13)
            shape+=.13*math.cos(dx*.78-z*.15+phase*22)*min(1,z/16)
            variation=turbulence(x,z,i,1.9)*(.39+.018*z)
            density=shape+variation
            # Flame tips break and recombine, and some darker interior
            # eddies allow glimpses of ember logs in the bottom zone.
            if density<.10 or (z>23 and density<.27): continue
            if z<3 and abs(dx)>6.5+(z*.6): continue
            if z<6 and turbulence(x,z,i,4.0)>.55 and density<.75: continue
            # Light is hottest in the thick lower core and varies in
            # folds through the volume rather than layering linework.
            heat=.57*density+.25*(1-z/29)+.29*turbulence(x,z,i,3.8)
            heat-=.12*abs(dx)/max(1,spread)
            rank=max(0,min(6,int((heat-.03)*6.5)))
            f.putpixel((x,y),tuple(bytes.fromhex(palette[rank]))+(255,))
    # Reject isolated lobes floating far off the body; actual independent
    # sparks are emitted by the game. Keep ragged 1px breaks only near
    # the edge of the connected flame envelope.
    opaque={(x,y) for y in range(FLAME_N[1]) for x in range(FLAME_N[0]) if f.getpixel((x,y))[3]}
    roots={p for p in opaque if p[1]>=FLAME_BASE-3}
    seen=set(roots); queue=list(roots)
    while queue:
        x,y=queue.pop()
        for dx in (-1,0,1):
            for dy in (-1,0,1):
                q=(x+dx,y+dy)
                if q in opaque and q not in seen:
                    seen.add(q); queue.append(q)
    for x,y in opaque-seen:
        if not any((x+dx,y+dy) in seen for dx in (-1,0,1) for dy in (-2,-1,0,1,2)):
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
for i,k in enumerate([None,17,493,1031]):
    pane=Image.new('RGBA',(N[0],76))
    pane.alpha_composite(images[0 if k is None else 1],(0,28))
    if k is not None: pane.alpha_composite(flames[k],(ANCHOR[0]-FLAME_N[0]//2,28+ANCHOR[1]-FLAME_BASE))
    sheet.paste(pane,(i*(N[0]+2),0),pane)
sheet.resize((sheet.width*4,sheet.height*4),Image.Resampling.NEAREST).save(ROOT/'documentation/dungeon-camp-preview.png')
