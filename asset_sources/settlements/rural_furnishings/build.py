"""Original metric-scale woven hazel hurdle and weathered grave markers."""
from pathlib import Path
import math, json, sys
import bpy
from mathutils import Vector
HERE=Path(__file__).resolve().parent
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'rural_furnishing_helpers'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})


def hurdle():
    m=MeshParts('Village_Wattle_Fence_Low',836)
    # Just below an adult waist; dense hazel rods woven around a
    # narrow row of rough stakes, not a planked modern garden fence.
    stakes=[-1.0,-.75,-.50,-.25,0,.25,.5,.75,1.0]
    for i,x in enumerate(stakes):
        end=i in (0,len(stakes)-1)
        top=.82 if end else .69+m.r.uniform(-.035,.04)
        tilt=0 if end else m.r.uniform(-.018,.018)
        radius=.075 if end else .041
        y=m.r.uniform(-.015,.015)
        m.round('Rough oak stakes',(x,y,0),(x+tilt,y+.012,top-.045),radius,radius*.84,m.mat('timber',2 if end else 1),7)
        m.round('Uneven exposed stake ends',(x+tilt,y+.012,top-.045),(x+tilt-.006,y+.01,top),radius*.84,radius*.55,m.mat('woodend',1),7)
    # Rods pass alternately to each side of successive stakes. Every second
    # course interlaces oppositely. Keep alternating rod shade restrained and
    # subtle broken/repaired strands inside the panel, no floating ends.
    for j in range(7):
        z=.135+j*.077
        prev=None
        tone=m.mat('timber',[1,2,1,3,2,1,2][j])
        radius=.041 if j not in (0,6) else .045
        for k in range(65):
            x=-1.01+2.02*k/64
            bend=.078*math.cos(math.pi*(x+1.)/.25+j*math.pi)+.008*math.sin(9*x+2*j)
            if k<3 or k>61:bend*=.62
            zz=z+.017*math.sin(4*x+j*.65)+.008*math.cos(10*x+j*.8)
            at=(x,bend,zz)
            if prev is not None:m.round('Interwoven hazel rods',prev,at,radius,radius,tone,7)
            prev=at
    return m


def grave_marker(key,variant):
    m=MeshParts(key,783+variant)
    # Compact sepulchral markers with sunk, broken asymmetric feet. They
    # can mark older crowded graves whose mounds are no longer distinct.
    if variant==0:
        m.prism('Embedded rough footing',[(-.29,-.13,0),(.27,-.16,0),(.29,.12,0),(-.24,.15,0)],(0,0,1),.16,m.mat('stone',1))
        # Stem rises out of ground; lean via slight y shift with height.
        points=[(-.23,-.025,.06),(.23,-.025,.06),(.20,.015,.59),(.14,.02,.71),(.045,.031,.75),(-.09,.025,.72),(-.21,.015,.63)]
        m.prism('Chipped stone slab',points,(0,1,0),.145,m.mat('dress',0))
        # A small recessed worn cross on the two broad faces. The cross
        # contrast is enough to read but deliberately not a printed outline.
        for side in (-1,1):
            y=side*.073+.002
            m.box('Worn incised cross',(0,y,.45),(.047,.018,.23),m.mat('stone',0))
            m.box('Worn incised cross',(0,y,.49),(.17,.019,.042),m.mat('stone',0))
    else:
        m.prism('Sunk irregular plinth',[(-.235,-.145,0),(.235,-.12,0),(.20,.16,0),(-.19,.17,0)],(0,0,1),.14,m.mat('stone',1))
        m.beam('Weathered stone cross shaft',(0,0,.035),(.035,.025,.83),.141,.135,m.mat('dress',1))
        m.beam('Chipped arms',(-.22,.012,.59),(.247,.025,.61),.148,.125,m.mat('dress',0))
    return m

models=[hurdle(),grave_marker('Town_Grave_Marker_Slab',0),grave_marker('Town_Grave_Marker_Cross',1)]
sc=create_scene('Village fence and weathered grave markers');bpy.context.window.scene=sc
manifest={'units':'metres','front':'-Y','up':'+Z','models':[]}
for i,m in enumerate(models):
    col,dim=m.finish();lo,hi=bounds(col)
    col.asset_data.description='Original period scenery, editable metric geometry.'
    instantiate(sc,col,m.name,((i-1)*3,0,0))
    manifest['models'].append({'collection':m.name,'dimensions_m':dim,'metric_bounds':[lo,hi]})
metric_witness(sc,-5,-1.7)
stage(sc,(0,0,.65),11,math.radians(18),math.radians(39))
for s in list(bpy.data.scenes):
    if s!=sc:bpy.data.scenes.remove(s)
bpy.context.preferences.filepaths.save_version=0
(HERE/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Village fence and gravestones.blend'),compress=True)
