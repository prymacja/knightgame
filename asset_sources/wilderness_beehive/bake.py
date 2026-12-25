"""One native-scale wild hive and a matching inventory honeycomb.
blender -b -t 1 --python asset_sources/wilderness_beehive/bake.py
The standalone inventory sprite is a 32x32 texture (not an atlas slot).
"""
from pathlib import Path
import math,sys,random,json
import numpy as np
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC.parent/'wilderness_wagons'))
import bake as native
ROOT=SRC.parents[1]
OUT=ROOT/'abbey4/art/wilderness_props'
ICONS=ROOT/'abbey4/art/item_icons'
native.MAT.update({'wax':(181,149,82),'nest':(151,119,63),'ripple':(132,101,49),
                   'waxlight':(195,163,91),'cavity':(66,48,25),'stem':(118,90,45)})

def hive():
    native.parts.clear(); rng=random.Random(557)
    n=36; vs=[]; sections=[
      (0,.8,1,1.1),(1.2,2.4,2.0,.6),(2.6,4.4,3.8,.4),
      (3.15,5.1,4.5,.4),(4.1,5.5,4.6,.25),(4.85,5.3,4.1,.1),
      (5.6,6.6,5.3,-.15),(7,7.4,6.0,-.3),(7.7,7.0,5.8,-.4),
      (8.5,8,6.6,-.6),(10,8.35,6.9,-.6),(10.9,7.85,6.4,-.7),
      (12.0,8,6.6,-.8),(13.5,7.55,5.8,-.8),(14.4,6.55,5.1,-.8),
      (15.25,6.7,5.2,-.7),(16.4,5.8,4.6,-.7),(17.2,4.6,3.7,-.6),
      (18.2,3.0,2.5,-.4),(19.0,2.0,1.8,-.4),(20.0,1.4,1.45,-.4)]
    for j,(z,rx,ry,cx) in enumerate(sections):
        for i in range(n):
            t=2*math.pi*i/n
            # Thin paper/wax laminations form recurring raised rims,
            # with irregular slopes and a gently asymmetric nest profile.
            m=1+.025*math.sin(5*t+j*.64)+.045*math.cos(3*t-.2*j)+rng.uniform(-.015,.015)
            vs.append((cx+rx*math.cos(t)*m,ry*math.sin(t)*m,z+.25*math.sin(3*t+j*.61)+.10*math.cos(7*t-j*.17) if j>0 else 0))
    mats=['nest','nest','wax','nest','ripple','wax','waxlight','ripple','wax','waxlight',
          'ripple','wax','waxlight','ripple','wax','waxlight','nest','wax','nest','stem']
    for j in range(len(sections)-1):
        faces=[]
        for i in range(n):
            # One little entrance low on the outward-facing side; a recessed
            # dark inner surface, not a painted hole through the sprite.
            if j in (5,6,7) and i in (7,8,9,10): continue
            faces.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
        native.add('Irregular nest lamination',vs,faces,mats[j],(1,0,0))
    native.add('Closed top and belly',vs,[tuple(range(n-1,-1,-1)),tuple(range((len(sections)-1)*n,len(sections)*n))],'stem')
    # Hollow entrance opening with dark recessed inner cup. The tiny dark
    # interior is physically set behind the shell, so its lower lip remains lit.
    native.add('Recessed nest mouth',[(-2.6,4.2,4.8),(2.4,4.2,4.8),(2.5,4.2,8.5),(-2.7,4.2,8.5)],[(0,1,2,3)],'cavity')
    native.W,native.H,native.AX,native.AY=32,40,16,30
    native.save_blend(SRC/'Wild Hive.blend')
    c,s=native.bake(0)
    native.write_png(OUT/'beehive.png',c);native.write_png(OUT/'beehive_spec.png',s)
    # Native frame y includes depth in addition to true vertical height.
    # Top support anchor is the upper stem center in the projected image.
    pts=native.shadow_samples()
    (OUT/'beehive.json').write_text(json.dumps({'cell':[32,40],'anchor':[16,30],'attachment':[16,10],
       'directions':1,'height':20.2,'capsules':[],'shadow_points':pts},separators=(',',':'))+'\n')
    assert np.array_equal(c[:,:,3],s[:,:,3])
    # Standing nests are a genuinely smaller volume, rebaked at the same
    # world texel pitch (not a scaled display sprite or squeezed material).
    native.parts[:]=[(name,v*.65,faces,mat,grain) for name,v,faces,mat,grain in native.parts]
    native.W,native.H,native.AX,native.AY=24,30,12,22
    native.save_blend(SRC/'Wild Hive Standing.blend')
    sc,ss=native.bake(0)
    native.write_png(OUT/'beehive_standing.png',sc);native.write_png(OUT/'beehive_standing_spec.png',ss)
    (OUT/'beehive_standing.json').write_text(json.dumps({'cell':[24,30],'anchor':[12,22],'attachment':[12,9],
       'directions':1,'height':13.13,'capsules':[],'shadow_points':native.shadow_samples()},separators=(',',':'))+'\n')
    assert np.array_equal(sc[:,:,3],ss[:,:,3])
    assert len(component_counts(sc[:,:,3]))==1
    return c,s

# Native inventory plate, authored as polygons and hand-shaped wax cells.
# Two-layer profile, ochre underside and staggered hexagonal sockets on top.
def icon():
    from PIL import Image,ImageDraw
    im=Image.new('RGBA',(32,32),(0,0,0,0)); d=ImageDraw.Draw(im)
    face=[(4,9),(7,7),(9,5),(14,5),(16,3),(21,5),(23,5),(27,8),(26,13),(27,16),(25,20),(21,23),(17,25),(13,24),(10,26),(8,24),(4,23),(3,19),(4,16),(3,13)]
    side=[(x+2,y+2) for x,y in face]
    d.polygon(side,fill=(117,69,32,255))
    # Broad exposed wax cross section, lit top-left and shaded lower-right.
    d.polygon([(7,23),(11,27),(15,26),(18,27),(24,25),(28,22),(29,18),(27,16),(18,22)],fill=(152,96,39,255))
    d.polygon([(6,22),(10,25),(13,24),(15,25),(17,25),(17,27),(13,27),(10,27),(7,25)],fill=(181,119,51,255))
    d.polygon(face,fill=(207,147,57,255))
    mask=Image.new('1',(32,32)); ImageDraw.Draw(mask).polygon(face,fill=1)
    rng=random.Random(870)
    # Slab face = bright wax with warm amber honey inside a honeycomb lattice.
    # Hex cells 5 texels across, small staggered rows tilted up-right.
    for j in range(-1,7):
        for i in range(-1,7):
            x=5+i*6+(j%2)*3;y=6+j*5
            pts=[(x-1,y-3),(x+1,y-3),(x+3,y-1),(x+3,y+1),(x+1,y+3),(x-1,y+3),(x-3,y+1),(x-3,y-1)]
            layer=Image.new('RGBA',(32,32)); a=ImageDraw.Draw(layer)
            # Rim light falls across upper left, with clear amber openings
            a.polygon(pts,fill=rng.choice([(219,161,67,255),(216,153,59,255),(197,135,49,255)]))
            a.line([(x-3,y),(x-3,y-1),(x-1,y-3),(x,y-3)],fill=(239,193,101,255),width=1)
            if (i+j)%6==0: inner=(178,111,40,255)
            else: inner=rng.choice([(128,69,26,255),(137,75,27,255),(146,82,27,255),(151,88,31,255)])
            a.polygon([(x-1,y-2),(x+1,y-2),(x+2,y),(x+1,y+2),(x-1,y+2),(x-2,y)],fill=inner)
            if (i+2*j)%5==0:a.point((x,y-1),fill=(224,152,55,255))
            alpha=layer.getchannel('A');layer.putalpha(Image.composite(alpha,Image.new('L',(32,32)),mask))
            im.alpha_composite(layer)
    d=ImageDraw.Draw(im)
    # Broken edge clusters, no artificial black outline or stray corner pixels.
    for p,c in [((7,7),(238,190,96,255)),((8,6),(237,188,93,255)),
      ((14,5),(232,183,82,255)),((16,4),(243,197,104,255)),
      ((4,10),(232,174,76,255)),((8,24),(197,135,52,255)),
      ((22,23),(176,109,38,255)),((26,20),(154,87,29,255)),
      ((28,19),(130,77,31,255)),((26,23),(132,77,29,255))]:d.point(p,fill=c)
    im.save(ICONS/'honeycomb.png')
    return np.array(im)

def component_counts(a):
    s=set(zip(*np.where(a>0))); out=[]
    while s:
        q=[s.pop()];count=0
        while q:
            y,x=q.pop();count+=1
            for z in [(y+1,x),(y-1,x),(y,x+1),(y,x-1)]:
                if z in s:s.remove(z);q.append(z)
        out.append(count)
    return sorted(out,reverse=True)

if __name__=='__main__':
    c,s=hive()
    # Pillow is required for the native inventory plate.
    ic=icon()
    for name,p in [('beehive',c),('honeycomb',ic)]:
        if p is None:continue
        y,x=np.where(p[:,:,3]>0);cc=component_counts(p[:,:,3])
        print(name,p.shape,cc,'bounds',min(x),min(y),max(x),max(y))
        assert len(cc)==1 and min(x)>0 and min(y)>0 and max(x)<p.shape[1]-1 and max(y)<p.shape[0]-1
