"""Original editable historical town furnishings, with no animated execution mechanic."""
from pathlib import Path
import math, json, sys
import bpy
from mathutils import Vector
HERE=Path(__file__).resolve().parent
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'churchyard_helpers'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})

def gallows():
    m=MeshParts('Town_Gallows',125)
    for x in (-1.12,1.12):
        m.box('Worn stone footings',(x,0,.12),(.47,.48,.24),m.mat('stone'))
        m.beam('Old oak pillars',(x,0,.18),(x+.025,0,3.55),.26,.24,m.mat('timber',2))
        m.beam('Diagonal oak braces',(x,0,2.52),(x*.48,0,3.35),.17,.16,m.mat('timber',1))
    m.box('Cross timber',(0,0,3.45),(2.82,.29,.29),m.mat('timber',2))
    for x in (-1.12,1.12):
        m.box('Peg ends',(x,-.15,3.45),(.09,.055,.09),m.mat('woodend'))
    # A weathered suspended rope silhouette is static period scenery.
    for i in range(9):
        z=3.30-i*.14
        m.round('Rope',(0,0,z),(.01,0,z-.145),.032,.032,m.mat('dress',2),6)
    pts=[(.13*math.sin(i*math.tau/16),0,1.82+.24*math.cos(i*math.tau/16)) for i in range(17)]
    for a,b in zip(pts,pts[1:]):m.round('Rope loop',a,b,.031,.031,m.mat('dress',2),6)
    return m

def stocks():
    m=MeshParts('Town_Wooden_Stocks',705)
    for x in (-.77,.77):
        m.box('Uprights',(x,0,.56),(.16,.18,1.12),m.mat('timber',2))
        m.box('Splayed feet',(x,0,.075),(.23,.66,.15),m.mat('timber',1))
    # Distinct pierced plank silhouette. Build wood panels around a pair of
    # stylized empty openings, no functional simulation.
    w=1.44; lo=.36; hi=.88; mid=.62;holes=(-.34,0,.34);rad=.106
    for j in range(16):
        z0=lo+(hi-lo)*j/16;z1=lo+(hi-lo)*(j+1)/16
        distance=abs((z0+z1)/2-mid)
        span=math.sqrt(max(0,rad**2-distance**2))
        cut=[(c-span,c+span) for c in holes] if span>0 else []
        for a,b in split_intervals(-w/2,w/2,cut):
            if b-a>.004:m.box('Pierced weathered planks',((a+b)/2,0,(z1+z0)/2),(b-a,.14,z1-z0),m.mat('woodend',1 if j>=8 else 0))
    for x in (-.65,.65):
        m.box('Dull metal hinge plates',(x,-.088,.63),(.14,.035,.28),m.mat('iron',1))
    return m

def grave(key,variant):
    m=MeshParts(key,900+variant)
    # Low, irregular ancient earth mound, not a pristine modern tomb.
    pts=[(-1.06,-.30),(-.78,-.43),(.49,-.41),(1.02,-.26),(1.07,.23),(.62,.40),(-.65,.36),(-1.04,.21)]
    vs=[(x,y,0) for x,y in pts]+[(x*.84,y*.78,.10+m.r.uniform(.0,.06)) for x,y in pts]+[(0,0,.19)]
    fs=[tuple(range(7,-1,-1))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)]+[(i+8,(i+1)%8+8,16) for i in range(8)]
    m.add('Earth mound',vs,fs,m.mat('soil'))
    # Traditional east-west burials, head markers at the west end.
    x=-.93
    if variant in (0,1):
        m.box('Worn stone base',(x,0,.13),(.36,.64,.26),m.mat('stone',0))
        if variant==0:
            profile=[(-.24,.19),(.24,.19),(.22,.78),(.13,.96),(0,1.02),(-.14,.91),(-.23,.77)]
            m.prism('Chipped arched grave marker',[(x,y,z) for y,z in profile],(1,0,0),.15,m.mat('dress',0))
            m.box('Incised shallow cross',(x+.081,0,.65),(.012,.065,.30),m.mat('stone',0))
            m.box('Incised cross arms',(x+.082,0,.72),(.013,.24,.055),m.mat('stone',0))
        else:
            m.beam('Ancient stone cross',(x,0,.19),(x+.02,0,1.10),.19,.18,m.mat('dress',1))
            m.box('Stone cross arms',(x,.0,.80),(.17,.61,.18),m.mat('dress',0))
    else:
        m.beam('Leaning oak grave marker',(x,0,.05),(x+.12,.03,.89),.12,.13,m.mat('timber',2))
        m.beam('Wood cross arms',(x+.08,-.28,.65),(x+.08,.28,.67),.11,.12,m.mat('timber',1))
    return m

models=[gallows(),stocks(),grave('Town_Grave_Arched',0),grave('Town_Grave_Stone_Cross',1),grave('Town_Grave_Wood_Cross',2)]
sc=create_scene('Town civic and churchyard furnishings');bpy.context.window.scene=sc
manifest={'units':'metres','front':'-Y','up':'+Z','models':[]}
for i,m in enumerate(models):
    col,dim=m.finish();lo,hi=bounds(col)
    col.asset_data.description='Original period town scenery, editable metric geometry. No execution or burial simulation.'
    instantiate(sc,col,m.name,((i-2)*3.5,0,0))
    manifest['models'].append({'collection':m.name,'dimensions_m':dim,'metric_bounds':[lo,hi]})
metric_witness(sc,-8,-1.7)
stage(sc,(0,0,1),19,math.radians(18),math.radians(39))
for s in list(bpy.data.scenes):
    if s!=sc:bpy.data.scenes.remove(s)
bpy.context.preferences.filepaths.save_version=0
(HERE/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Churchyard and civic props.blend'),compress=True)
