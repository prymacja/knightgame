"""Editable metre-scale open drainage channel and low stone foot crossing.

blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/drainage/build.py
Local X is gutter direction; its continuation joints are exactly at x=±1m.
Both collections retain their common physical ground origin at z=0. The drain
is excavated below that plane; the foot crossing is a shallow stone lintel.
"""
from pathlib import Path
import math,json,sys
import bpy
from mathutils import Vector
HERE=Path(__file__).resolve().parent
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'drainage_geometry_helpers'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})

# Authored dull wet sediment, shallow standing water and harder capstones.
# This is a street drainage channel, not crystalline saturated blue water.
# RGB values are aligned with the existing packed settlement paving.
def set_material(name,rgb,rough):
    mat=bpy.data.materials.new(name);c=rgba(rgb);mat.diffuse_color=c;mat.use_nodes=True
    p=mat.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=c;p.inputs['Roughness'].default_value=rough
    # Unlike a pristine flagstone icon, the original source itself carries
    # weathered mottling and small mineral relief in physical metres. At
    # 24px/m the larger variation becomes coherent native clusters, not
    # arbitrary tiny dots on the outer silhouette.
    if 'stone' in name or 'limestone' in name:
        nt=mat.node_tree;nd=nt.nodes;lk=nt.links
        coord=nd.new('ShaderNodeTexCoord');noise=nd.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value=7.6;noise.inputs['Detail'].default_value=2.;noise.inputs['Roughness'].default_value=.68
        lk.new(coord.outputs['Object'],noise.inputs['Vector'])
        ramp=nd.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.16;ramp.color_ramp.elements[0].color=(*[x*.55 for x in c[:3]],1)
        ramp.color_ramp.elements[1].position=.89;ramp.color_ramp.elements[1].color=(*[min(1,x*1.14+.005) for x in c[:3]],1)
        lk.new(noise.outputs['Fac'],ramp.inputs['Fac']);lk.new(ramp.outputs['Color'],p.inputs['Base Color'])
        relief=nd.new('ShaderNodeTexNoise');relief.inputs['Scale'].default_value=20;relief.inputs['Detail'].default_value=1.5
        lk.new(coord.outputs['Object'],relief.inputs['Vector'])
        bump=nd.new('ShaderNodeBump');bump.inputs['Distance'].default_value=.012;bump.inputs['Strength'].default_value=.26
        lk.new(relief.outputs['Fac'],bump.inputs['Height']);lk.new(bump.outputs['Normal'],p.inputs['Normal'])
    MLIST.append(mat);return len(MLIST)-1
mud=set_material('Drainage • damp sediment','403e2c',.84)
wet=set_material('Drainage • muddy water','414635',.28)
basestone=set_material('Drainage • wet mortar stone','4d493b',.88)
stone_ids=[set_material('Drainage • rough limestone '+str(i),c,.87) for i,c in enumerate(('787565','8b846e','746e5a','98917b','696657','847c68'))]
slab_ids=[set_material('Drainage • chiseled flagstone '+str(i),c,.90) for i,c in enumerate(('8b8671','9e947a','77745f','878271','a0977f','776f5f'))]

def rough_stone(m,group,x0,x1,y0,y1,z0,z1,mat,seed,hard_end=False):
    """Eight-edged rough rectangle with abraded top edge. The two module
    end faces stay exactly on their joint plane to avoid visible seam gaps."""
    dx=x1-x0;dy=y1-y0
    a=min(.035,dx*.14);b=min(.028,dy*.16)
    if hard_end:
        # Keep every corner of an end touching the exact joint rectangular.
        if abs(abs(x0)-1)<1e-5:a0=0
        else:a0=a
        if abs(abs(x1)-1)<1e-5:a1=0
        else:a1=a
    else:a0=a1=a
    outline=[(x0+a0,y0),(x1-a1,y0),(x1,y0+b),(x1,y1-b),(x1-a1,y1),(x0+a0,y1),(x0,y1-b),(x0,y0+b)]
    import random
    rng=random.Random(seed)
    mid=((x0+x1)/2,(y0+y1)/2)
    vs=[];n=len(outline)
    vs.extend((x,y,z0) for x,y in outline)
    # Only the abraded upper edges move inward, not the footprint.
    for x,y in outline:
        ex=mid[0]+(x-mid[0])*.94;ey=mid[1]+(y-mid[1])*.79
        ex=x if hard_end and abs(abs(x)-1)<1e-5 else ex
        vs.append((ex,ey,z1-.018+rng.uniform(-.007,.007)))
    # Triangulated uneven mineral crown, low irregular relief.
    vs.extend([(mid[0]+rng.uniform(-dx*.15,dx*.15),mid[1],z1+rng.uniform(-.004,.008))])
    fs=[tuple(range(n-1,-1,-1))]
    fs+= [(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]
    fs+= [(j+n,(j+1)%n+n,2*n) for j in range(n)]
    m.add(group,vs,fs,mat)

def gutter():
    m=MeshParts('Drain_Gutter_2m',8137)
    # Continuous excavated channel bottom. Two meter nominal repeat, and rim
    # widths are true physical coordinates, matched to a painted ground ditch.
    m.box('Damp shallow bed',(0,0,-.167),(2,.40,.026),mud)
    # The stone sided drainage trough slopes upward to pavement level.
    for side in (-1,1):
        p=[(-1,side*.195,-.154),(1,side*.195,-.154),(1,side*.265,-.025),(-1,side*.265,-.025)]
        m.prism('Stone-lined sloping gutter return',p,Vector((0,side*.88,-.48)),.035,basestone)
        m.box('Footing behind gutter lip',(0,side*.263,-.040),(2,.070,.080),basestone)
        # 9 roughly cut narrow coping blocks. Exact joins are preserved at
        # segment ends while mortar seams between stones vary naturally.
        edges=[-1,-.77,-.56,-.31,-.06,.17,.42,.67,.87,1]
        for j,(a,b) in enumerate(zip(edges,edges[1:])):
            x0=a if j==0 else a+.013
            x1=b if j==len(edges)-2 else b-.010
            yy=side*.256;dy=.088
            rough_stone(m,'Weathered gutter coping stones',x0,x1,yy-dy/2,yy+dy/2,-.038,.017+m.r.uniform(-.005,.006),stone_ids[(j+3*int(side==1))%len(stone_ids)],j+31*int(side==1),True)
    # A thin, restrained muddy wet run at the bottom, broken by occasional
    # sediment islands rather than broad blue puddles. End water continues.
    m.box('Narrow shallow runoff',(0,0,-.148),(2,.245,.010),wet)
    for x,y,d,w in [(-.71,.095,.24,.065),(-.12,-.080,.18,.07),(.39,.07,.30,.055),(.79,-.08,.12,.08)]:
        m.box('Damp silt patches',(x,y,-.138),(d,w,.008),mud)
    return m

def bridge():
    m=MeshParts('Drain_Stone_Footbridge',9631)
    # Two slightly uneven hand-hewn lintel slabs rest on both banks. Across
    # the water the true under-surface rises to leave an open 0.4m channel.
    # No parapets or step tall enough to interrupt walkable street level.
    for j,(x0,x1) in enumerate(((-.575,-.020),(.004,.575))):
        # Low stone bridge deck is highest at the centre, with worn shallow
        # bed joints near the bank. Chiselled-away corners avoid a perfect
        # rectangular high-resolution cutout but retain load-bearing span.
        rows=[(-.43,-.028,.060),(-.30,-.025,.081),(-.18,.014,.094),(0,.035,.102),(.18,.014,.091),(.30,-.024,.080),(.43,-.03,.047)]
        rng=m.r
        vs=[]
        for i,(y,zlo,zhi) in enumerate(rows):
            inset=.028 if i in (0,len(rows)-1) else (.012 if i in (1,len(rows)-2) else 0)
            a=x0+inset+(.006 if i%2 else 0);b=x1-inset-(.006 if i%2 else 0)
            vs += [(a,y,zlo),(b,y,zlo),(b-rng.uniform(.012,.024),y,zhi+rng.uniform(-.006,.005)),(a+rng.uniform(.009,.021),y,zhi+rng.uniform(-.008,.004))]
        fs=[(3,2,1,0)]
        for i in range(len(rows)-1):
            a=4*i;b=a+4
            fs.extend([(a,a+1,b+1,b),(a+1,a+2,b+2,b+1),(a+2,a+3,b+3,b+2),(a+3,a,b,b+3)])
        k=4*(len(rows)-1);fs.append((k,k+1,k+2,k+3))
        m.add('Bridge hewn spanning flagstones',vs,fs,slab_ids[0 if j==0 else 1])
        # Each bank abutment is set very low, mostly below flagstone; the
        # true ditch remains unblocked between y=±0.20.
        for s in (-1,1):
            rough_stone(m,'Low dressed bearing flags',x0+.025,x1-.025,s*.30-.055,s*.30+.055,-.095,-.025,stone_ids[(j+4)%6],71+j+11*int(s==1))
    # Stone edge wear is genuine facet geometry, not speckled random pixels.
    # Uneven chipped corner is recessed inside the slab top, so its shading
    # has a physically continuous silhouette.
    return m

def finish_ground(m):
    # MeshParts.finish() normalizes all bounds to z=0 by default; restore the
    # actual authored positive/negative ground datum for these two modules.
    raw=[v for part in m.parts.values() for v in part[0]]
    mn=[min(p[i] for p in raw) for i in range(3)];mx=[max(p[i] for p in raw) for i in range(3)]
    cx=(mn[0]+mx[0])/2;cy=(mn[1]+mx[1])/2
    col,dim=m.finish()
    for obj in col.all_objects:
        for v in obj.data.vertices:v.co+=Vector((cx,cy,mn[2]))
        obj.data.update()
    return col

manifest={'units':'metres','front':'-Y','up':'+Z','pivot':'local groove intersection at pavement datum z=0','models':[]}
sc=create_scene('Drainage kit — metric ground modules');bpy.context.window.scene=sc
cols=[]
for build,desc in [(gutter,'Stone-lined open drainage channel, exactly 2m repeat along local X, pavement datum z=0.'),(bridge,'Two hand-hewn slab foot crossing, spanning the local X gutter along local Y, open underneath.')]:
    m=build();col=finish_ground(m);col.asset_data.description=desc
    lo,hi=bounds(col)
    col['ground_z']=0.;col['long_axis']='X' if build==gutter else 'Y crossing over X gutter'
    row={'asset_collection':col.name,'name':col.name,'collection':col.name,'description':desc,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],
         'local_min_m':lo,'local_max_m':hi,'dimensions_m':[round(hi[i]-lo[i],6) for i in range(3)],'objects':len(col.objects),
         'vertices':sum(len(o.data.vertices) for o in col.objects),'faces':sum(len(o.data.polygons) for o in col.objects),
         'materials':sorted({mat.name for o in col.objects for mat in o.data.materials}),'ground_z':0.,'walkable':True}
    if build==gutter:row.update({'nominal_length_m':2.,'inner_channel_width_m':.40,'coping_width_m':.60,'nominal_depth_m':.16,'join_centres_m':[[-1,0,0],[1,0,0]]})
    else:row.update({'gutter_axis':'X','crossing_axis':'Y','nominal_width_m':1.15,'nominal_span_m':.86,'clear_channel_width_m':.40})
    manifest['models'].append(row);cols.append(col)
# A review scene shows exactly repeated 2m source modules with the bridge
# in the centre. The visible cobble plane is separate and never baked into
# either transparent sprite collection.
for x in (-2,0,2):instantiate(sc,cols[0],'2m gutter module',(x,0,0))
instantiate(sc,cols[1],'Stone foot crossing',(0,0,0))
# Make separate irregular simple pavement strips as a source scale witness,
# reserving an actual open hole where the gutter is excavated. They are NOT
# asset collections. Rim stones remain at the pavement datum.
p=MeshParts('Review pavement',751)
for s in (-1,1):
 for j in range(24):
    for k in range(4):
        x=-3+(j+.5)*.25;y=s*(.38+(k+.5)*.18)
        rough_stone(p,'Review paving witness',x-.116,x+.116,y-.082,y+.082,-.065,.016+p.r.uniform(-.006,.007),stone_ids[(j+k)%6],j*11+k)
for grp,(v,f,c) in p.parts.items():
 mesh=bpy.data.meshes.new(grp);mesh.from_pydata(v,[],f);mesh.update();obj=bpy.data.objects.new(grp,mesh);sc.collection.objects.link(obj)
 ids=sorted(set(c));idx={k:i for i,k in enumerate(ids)}
 for a in ids:mesh.materials.append(MLIST[a])
 for poly,j in zip(mesh.polygons,c):poly.material_index=idx[j]
metric_witness(sc,1.48,-.83)
stage(sc,(0,0,.2),7.1,math.radians(18),math.radians(39));sc.render.resolution_x=1200;sc.render.resolution_y=650
for obj in sc.objects:
    if obj.type=='LIGHT':obj.data.energy*=.33
for s in list(bpy.data.scenes):
 if s!=sc:bpy.data.scenes.remove(s)
bpy.context.preferences.filepaths.save_version=0
(HERE/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Drainage Kit.blend'),compress=True)
for row in manifest['models']:print('DRAINAGE',row,flush=True)
