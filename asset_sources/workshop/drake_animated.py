"""Rebuild the recovered Drake as a keyframed miniature and bake native game sheets.
Run in Blender 5.3:
  blender -b --python asset_sources/workshop/drake_animated.py
The recovered Draco/Drake sources are read-only. This creates a separate animated
workshop file plus the color, view-normal/gloss atlas and matching Godot resource.
"""
import bpy as b, numpy as np, math, sys, struct, zlib
PALETTE_ONLY="--palette-only" in sys.argv
SHADOW_ONLY='--shadow-only' in sys.argv
FALL_ONLY='--fall-only' in sys.argv
from mathutils import Vector, Matrix, Quaternion
from pathlib import Path
from math import sin,cos,pi,tau,sqrt
ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'asset_sources/workshop'
ART=ROOT/'abbey4/art'
SOURCE=Path(sys.argv[sys.argv.index('--source-blend')+1]) if '--source-blend' in sys.argv else WORK/'Drake.blend'
CLIPS={'Idle':12,'Walk':16,'Strike':30,'Recoil':8,'Fall':12}
SCALE=16.0
SIZE=160
PIVOT=(80,95)
DOTS=np.array([0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]).reshape((4,4))
b.ops.wm.open_mainfile(filepath=str(SOURCE))
original={o.name:o for o in b.data.objects if o.type=='MESH'}
assert set(original)=={'Drake','Mask','Tail','PawL','PawR','ClawL','ClawR'}
parts={}
wing_folded={}
def v(x):return Vector(x)
def T(x):return Matrix.Translation(v(x))
def R(axis,a):return Matrix.Rotation(a,4,axis)
def around(p,mat):return T(p)@mat@T(-v(p))
def smooth(a,z,t):
    t=max(0,min(1,(t-a)/(z-a))); return t*t*(3-2*t)
def hump(a,z,c,d,t):return smooth(a,z,t)*(1-smooth(c,d,t))

# Recovered meshes retain their exact primitive vertex ranges and per-face
# Patina vertex colors. Separate mechanically articulated regions without
# altering their vertices or silhouette at zero pose.
material=b.data.materials.new('Drake patina');material.use_nodes=True
nodes=material.node_tree.nodes; links=material.node_tree.links
vc=nodes.new('ShaderNodeVertexColor');vc.layer_name='Patina'
bs=nodes.get('Principled BSDF');links.new(vc.outputs['Color'],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=.82
def split(source,name,start,end,piv):
    src=original[source];verts=[src.matrix_world@x.co for x in src.data.vertices[start:end]]
    faces=[];colors=[]
    attr=src.data.color_attributes['Patina']
    for poly in src.data.polygons:
        if all(start<=j<end for j in poly.vertices):
            faces.append([j-start for j in poly.vertices])
            colors.append(tuple(attr.data[poly.loop_indices[0]].color))
    assert faces,name
    p=v(piv);mesh=b.data.meshes.new(name)
    mesh.from_pydata([q-p for q in verts],[],faces);mesh.update()
    col=mesh.color_attributes.new(name='Patina',type='FLOAT_COLOR',domain='CORNER')
    for poly,c in zip(mesh.polygons,colors):
        for j in poly.loop_indices:col.data[j].color=c
    mesh.materials.append(material)
    ob=b.data.objects.new(name,mesh);b.context.collection.objects.link(ob)
    ob.location=p
    mesh.calc_loop_triangles()
    triangles=np.array([tuple(t.vertices) for t in mesh.loop_triangles],dtype=np.int32)
    swatches=np.array([colors[t.polygon_index][:3] for t in mesh.loop_triangles],dtype=np.float32)**(1/2.2)
    parts[name]=(ob,p,np.array([tuple(q-p) for q in verts],dtype=np.float32),triangles,swatches)
def whole(source,name,piv):split(source,name,0,len(original[source].data.vertices),piv)
# The torso primitive, neck tubes and dorsal spine rods share the
# original vertex ranges. Separating them allows the neck to slacken
# in defeat, but all live poses retain the exact common body transform.
split('Drake','Body',0,40,(0,0,1.05))
split('Drake','Neck',40,64,(0,-.35,1.05))
split('Drake','Spines',64,len(original['Drake'].data.vertices),(0,0,1.05))
split('Mask','Head',0,52,(0,-.66,1.7))
split('Mask','Face',64,len(original['Mask'].data.vertices),(0,-.66,1.7))
split('Mask','Jaw',52,64,(0,-.85,1.61))
for i,p in enumerate([(0,.45,1),(.1,1.1,.6),(.6,1.58,.29),(1.2,1.65,.18)]):
    split('Tail',f'Tail{i}',i*12,i*12+12,p)
for s,label in [(-1,'R'),(1,'L')]:
    whole('Claw'+label,'Wing'+label,(s*.32,.02,1.34))
    for j,y in enumerate([-.53,.39]):
        base=j*60
        split('Paw'+label,'Upper'+label+str(j),base,base+12,(s*.3,y,1.07))
        split('Paw'+label,'Shin'+label+str(j),base+12,base+24,(s*.6,y+.15,.5))
        split('Paw'+label,'Claws'+label+str(j),base+24,base+60,(s*.54,y,.09))
for obj in original.values():b.data.objects.remove(obj,do_unlink=True)

# Fold the actual arm/finger rods about their anatomical endpoints, while
# membrane panels pleat tightly inside the finger bundle. At full fold
# the hidden fan is degenerate along its supporting finger; no broad red
# membrane remains exposed. The original geometry is retained in Basis.
for s,label in [(-1,'R'),(1,'L')]:
    name='Wing'+label
    ob,p,points,tri,swatch=parts[name]
    def side(q):return v((s*q[0],q[1],q[2]))
    root=side((.31,0,1.31)); wrist=side((1.05,-.21,2.47)); horn=side((1.08,-.32,2.77))
    finger=[side(q) for q in [(.53,1.03,1.02),(1.22,1.48,1.15),(1.8,1.29,1.49),(2.21,.86,1.86),(2.35,.21,2.12)]]
    folded_wrist=side((.38,-.20,1.66)); folded_horn=side((.36,-.30,1.86))
    # Finger tips hug the flank and taper into the tail root. The wrist
    # lies at the shoulder ridge, not above the head. All rods retain
    # their original cross sections rather than flattening the wing.
    folded_finger=[side(q) for q in [(.42,.59,1.11),(.40,.73,1.17),(.36,.85,1.20),(.31,.96,1.15),(.27,1.04,1.08)]]
    def rod(start,a,z,new_a,new_z):
        # Endpoint-preserving rotation; only the axial distance changes.
        axis=(z-a).normalized(); rotation=(z-a).rotation_difference(new_z-new_a)
        for i in range(start,start+12):
            q=v(points[i])+p-a
            along=q.dot(axis)
            wing_folded[name][i]=tuple(new_a+rotation@(q+axis*along*((new_z-new_a).length/(z-a).length-1))-p)
    wing_folded[name]=points.copy()
    assert len(points)==99,(name,len(points))
    rod(0,root,wrist,root,folded_wrist);rod(12,wrist,horn,folded_wrist,folded_horn)
    last=root
    for j,(f,nf) in enumerate(zip(finger,folded_finger)):
        start=24+15*j
        rod(start,wrist,f,folded_wrist,nf)
        wing_folded[name][start+12:start+15]=[tuple(q-p) for q in [folded_wrist,folded_wrist,nf]]
        last=nf
    ob.shape_key_add(name='Basis'); key=ob.shape_key_add(name='Gathered wing')
    for i,co in enumerate(wing_folded[name]):key.data[i].co=co

# Shared value for Blender editable timeline and both native bake layers.
def fold_amount(clip,index):
    t=index/(CLIPS[clip]-1)
    if clip=='Strike':return 1-hump(.03,.34,.61,.94,t)
    if clip=='Fall':return [1.,.88,.55,.42,.52,.62,.75,.80,.90,1.,1.,1.][index]
    return 1.

def segment(a,z,new_a,new_z):
    a,z,new_a,new_z=map(v,(a,z,new_a,new_z))
    length=(z-a).length;target=(new_z-new_a).length
    rotation=(z-a).rotation_difference(new_z-new_a).to_matrix().to_4x4()
    # Along-bone longitudinal scale accommodates modest bent gait, but
    # radial width is not re-scaled.
    axis=(z-a).normalized()
    scale=Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            scale[i][j]+=(target/length-1)*axis[i]*axis[j]
    return T(new_a)@rotation@scale@T(-a)

# Death is a separate pose-to-pose action, not the live rig tipped around
# its anchor. Forequarters give way while the rear feet catch the weight;
# one wing flares for balance, the skull lands, the hips follow, and the
# tail and jaw release last. Each joint has an independent authored track.
def death_pose(i):
    if i==0:return pose('Idle',0)
    i=min(i,10)
    front=[0,.03,.18,.38,.64,.77,.82,.83,.80,.83,.83,.83][i]
    rear=[0,0,.03,.12,.19,.38,.60,.71,.76,.76,.76,.76][i]
    neck=[0,-.12,.06,.36,.78,1.08,1.13,1.05,1.11,1.12,1.12,1.12][i]
    twist=[0,-.06,.08,.19,.35,.55,.76,.98,.90,.94,.94,.94][i]
    lunge=[0,-.05,-.10,-.18,-.24,-.31,-.34,-.35,-.35,-.35,-.35,-.35][i]
    # Tilt only the torso around its anatomical centre; the limbs are solved
    # to independent ground targets in world coordinates, not rotated with it.
    body=T((-.14*twist,lunge,-(front+rear)*.42))@around((0,0,1.05),R('X',(front-rear)*.60)@R('Y',-twist))
    frames={'Body':body,'Spines':body}
    neck_mat=body@around((0,-.35,1.05),R('X',neck*.88)@R('Z',-.43*front))
    frames['Neck']=neck_mat
    head=neck_mat@around((0,-.66,1.7),R('X',[0,-.14,-.24,.05,.22,.38,.48,.39,.45,.46,.46,.46][i])@R('Y',.58*front))
    frames['Head']=head;frames['Face']=head
    jaw=[0,.20,.43,.70,.82,.64,.34,.48,.20,.16,.16,.16][i]
    frames['Jaw']=head@around((0,-.85,1.61),R('X',jaw))
    chain=[v(p) for p in [(0,.45,1),(.1,1.1,.6),(.6,1.58,.29),(1.2,1.65,.18),(1.7,1.32,.37)]]
    start=body@chain[0]
    for k in range(4):
        delay=max(0,i-k)
        q=[0,.03,.13,.31,.52,.71,.86,.97,1.,1.,1.,1.][delay]
        # Preserve joint continuity and length while gravity settles the
        # detached distal mass one joint at a time.
        original=chain[k+1]-chain[k]
        rest_dir=(body.to_3x3()@original).normalized()
        ground_dir=v((.22+.26*k,.84-.13*k,-.05-.12*(k==0))).normalized()
        axis=rest_dir.lerp(ground_dir,q).normalized()
        end=start+axis*original.length
        end.z=max(.12,end.z)
        frames[f'Tail{k}']=segment(chain[k],chain[k+1],start,end)
        start=end
    for s,label in [(-1,'R'),(1,'L')]:
        wing=[0,.20,.65,.82,.65,.35,.15,.08,.04,.05,.05,.05][i]
        # One wing catches the falling body and drags along the floor; far
        # side folds only after the rear legs have yielded.
        pivot=(s*.32,.02,1.34)
        frames['Wing'+label]=body@around(pivot,R('Z',s*(.55 if s<0 else -.30)*wing)@R('Y',s*(.38 if s<0 else -.62)*wing)@R('X',-.22*wing+.12*rear))
        for j,y in enumerate([-.53,.39]):
            shoulder=v((s*.3,y,1.07));knee=v((s*.6,y+.15,.5));foot=v((s*.54,y,.09))
            q=front if j==0 else rear
            # Fore claws skid forward and outward then curl under the chest;
            # rear paws take a short bracing step before their knees fold.
            step=([0,0,-.05,-.16,-.33,-.40,-.43,-.43,-.43,-.43,-.43,-.43] if j==0 else [0,.03,.13,.21,.23,.17,.02,-.08,-.09,-.09,-.09,-.09])[i]
            side_shift=(.43 if s<0 else -.23)*q
            new_shoulder=body@shoulder
            new_foot=foot+v((s*side_shift-.15*q,step+(.13*q if s>0 else -.09*q),.04*q if s>0 else 0.))
            new_knee=knee+v((s*(.24*q if j==0 else .30*q),(.15 if j==0 else -.22)*q,-.36*q))
            # Keep knee below shoulder and above the foot; adjust for the
            # falling shoulder without crushing or stretching the shin.
            new_knee.z=max(.12,min(new_shoulder.z+.11,new_knee.z))
            tag=label+str(j)
            frames['Upper'+tag]=segment(shoulder,knee,new_shoulder,new_knee)
            frames['Shin'+tag]=segment(knee,foot,new_knee,new_foot)
            frames['Claws'+tag]=T(new_foot-foot)@around(foot,R('X',-.20*q)@R('Z',s*.18*q))
    result={name:mat@T(parts[name][1]) for name,mat in frames.items()}
    amount=fold_amount('Fall',i)
    low=min(float((np.array(mat,dtype=np.float32)[2,:3]@(parts[name][2]+(wing_folded[name]-parts[name][2])*amount if name in wing_folded else parts[name][2]).T+mat[2][3]).min()) for name,mat in result.items())
    # Clip only tiny penetration; do not make an airborne wing carry the torso.
    return {name:T((0,0,.025-low))@mat for name,mat in result.items()}

def pose(clip,index):
    if clip=='Fall':return death_pose(index)
    n=CLIPS[clip];t=index/(n-1);phase=tau*index/n
    walk=clip=='Walk';idle=clip=='Idle'
    wind=hump(.05,.35,.37,.52,t) if clip=='Strike' else 0
    snap=hump(.36,.55,.57,.89,t) if clip=='Strike' else 0
    mouth=hump(.15,.43,.48,.66,t) if clip=='Strike' else .035*(1+sin(phase)) if idle else 0
    recoil=hump(0,.23,.27,1,t) if clip=='Recoil' else 0
    death=[0,.18,.46,.78,1.,1.,1.,1.,1.,1.,1.,1.][index] if clip=='Fall' else 0
    roll=[0.,0.,.04,.14,.36,.63,.88,1.03,1.,1.,1.,1.][index] if clip=='Fall' else 0
    if clip=='Fall' and index==0:return pose('Idle',0)
    sway=.024*sin(phase) if idle or walk else 0
    body_shift=v((sway,-.32*snap+.13*wind+.15*recoil,.045*sin(phase*2)**2*walk-.10*wind+.06*snap-.45*death))
    body_pitch=.12*wind-.23*snap+.18*recoil
    body=T(body_shift)@around((0,0,1.05),R('X',body_pitch))
    fall=around((0,0,1.05-.45*death),R('Y',-2.10*roll))
    fall=T((-.12*roll,0,0))@fall
    neck=body@around((0,-.35,1.05),R('X',1.10*death))
    frames={'Body':body,'Neck':neck,'Spines':body}
    head=neck@around((0,-.66,1.7),R('X',.18*wind-.25*snap+.2*recoil+.03*sin(phase)*idle+.35*death))
    head=T((0,-.14*snap+.06*wind,.05*wind))@head
    frames['Head']=head;frames['Face']=head
    frames['Jaw']=head@around((0,-.85,1.61),R('X',.57*mouth+.35*death))
    tail_transform=body
    for i,p in enumerate([(0,.45,1),(.1,1.1,.6),(.6,1.58,.29),(1.2,1.65,.18)]):
        angle=.075*sin(phase-i*.85)*float(walk or idle)-.12*wind+.16*snap+.30*death
        tail_transform=tail_transform@around(p,R('Z',angle)@R('X',.035*sin(phase-i*.5)*float(walk or idle)))
        frames[f'Tail{i}']=tail_transform
    for s,label in [(-1,'R'),(1,'L')]:
        pivot=(s*.32,.02,1.34)
        # Wings flare during the telegraph, then fold back as the head snaps.
        # The visible finger bones and membranes move as one coordinated span.
        wing_angle=s*(.03+.02*sin(phase+s*.25)*float(idle or walk)-.26*wind+.07*snap+.12*death)
        wing_sweep=s*(.025*walk*sin(phase+s*.7)-.08*wind+.08*snap+.25*death)
        opening=1.-fold_amount(clip,index)
        frames['Wing'+label]=body@around(pivot,R('Z',wing_sweep*opening)@R('Y',wing_angle*opening)@R('X',(-.08*wind+.12*snap)*opening))
        for j,y in enumerate([-.53,.39]):
            shoulder=v((s*.3,y,1.07))
            knee=v((s*.6,y+.15,.5))
            foot=v((s*.54,y,.09))
            leg_phase=phase+pi*(int(s<0)^j)
            step=.24*sin(leg_phase)*walk
            lift=.16*max(0,cos(leg_phase))*walk
            new_shoulder=body@shoulder
            push=-.22*snap*(1-j)+.10*wind*(1-j)
            new_foot=foot+v((.035*s*wind,step+push,lift))
            new_knee=knee+.53*(new_shoulder-shoulder)+.47*(new_foot-foot)
            if death:
                # Withers sink first, the forelegs fold and slide inward.
                # Once the body rolls, the exposed paws lie beside it,
                # not beneath it as in a stiff standing side rotation.
                fold=death*(1. if j==0 else .82)
                new_foot=foot+v((-.16*s*fold, (.30 if j==0 else -.28)*fold, .06*fold-.34*roll))
                new_knee=knee+v((-.16*s*fold, (.22 if j==0 else -.20)*fold,-.22*fold))
            tag=label+str(j)
            frames['Upper'+tag]=segment(shoulder,knee,new_shoulder,new_knee)
            frames['Shin'+tag]=segment(knee,foot,new_knee,new_foot)
            frames['Claws'+tag]=T(new_foot-foot)@around(foot,R('X',-.18*lift/.16 if walk else -.1*death))
    result={name:fall@mat@T(parts[name][1]) for name,mat in frames.items()}
    if death:
        # Keep the folded wings and body above the floor throughout the collapse.
        low=min(float((np.array(mat,dtype=np.float32)[2,:3]@(wing_folded[name] if name in wing_folded else parts[name][2]).T+mat[2][3]).min()) for name,mat in result.items())
        result={name:T((0,0,.025-low))@mat for name,mat in result.items()}
    return result

# Render using the same view conventions as the existing Godot baker:
# E, SE, S, SW, W, NW, N, NE; ortho camera from south/elevated at 45°,
# ground origin remains registered to native integer pixel coordinates.
def render(pose_mats,heading,fold):
    angle=pi*.5-heading*tau/8
    rot=np.array(R('Z',angle),dtype=np.float32)[:3,:3]
    ss=2 # fixed coverage supersampling, native final pitch
    sz=SIZE*ss
    grid=np.arange(sz,dtype=np.float32)+.5
    zbuf=np.full((sz,sz),-1e6,dtype=np.float32)
    color=np.zeros((sz,sz,3),dtype=np.float32)
    spec=np.zeros_like(color)
    material_ids=np.zeros((sz,sz),dtype=np.uint8)
    cam=np.array([[1,0,0],[0,1/sqrt(2),1/sqrt(2)],[0,-1/sqrt(2),1/sqrt(2)]],np.float32)
    normal_transform=cam@np.diag([1,1/sqrt(2),1/sqrt(2)])
    key_dir=np.array([-.34,.83,.4],np.float32); key_dir/=np.linalg.norm(key_dir)
    for name,(ob,p,points,tri,swatch) in parts.items():
        m=np.array(pose_mats[name],dtype=np.float32)
        points=points+(wing_folded[name]-points)*fold if name in wing_folded else points
        world=(points@m[:3,:3].T+m[:3,3])@rot.T
        sx=(PIVOT[0]+SCALE*world[:,0])*ss
        sy=(PIVOT[1]-SCALE*(world[:,1]+world[:,2]))*ss
        depth=world[:,2]-world[:,1]
        tv=world[tri];norm=np.cross(tv[:,1]-tv[:,0],tv[:,2]-tv[:,0])@normal_transform.T
        norm/=np.maximum(1e-8,np.linalg.norm(norm,axis=1)[:,None])
        norm[norm[:,2]<0]*=-1
        key=np.maximum(0,norm@key_dir)
        rim=(1-np.abs(norm[:,2]))**2
        light=.73+.46*key+.12*np.maximum(0,norm[:,1])*rim
        skin=np.clip((swatch[:,1]-swatch[:,0]-.04)/.08,0,1)
        pigment=swatch*((1-skin[:,None])*np.array([1.13,1.13,1.03])+skin[:,None]*np.array([.88,1.02,1.04]))
        # Related dark woodcut facets with slightly warmer bone and leather.
        pigment*=((.10+np.floor(light*6)/6)*(1-.49*rim))[:,None]
        pigment+=np.clip((key-.79)/.21,0,1)[:,None]*np.array([.09,.12,.10])
        horn=np.clip((swatch[:,0]-.44)/.18,0,1)
        gloss=.13+.44*horn
        # Wing membrane = mostly matte. Eyes glossy, hide subtle.
        gloss=np.where((swatch[:,0]>.7)&(swatch[:,1]<.5),.7,gloss)
        val=np.column_stack((.5+.5*norm[:,:2],gloss))
        for j,(a,b,c) in enumerate(tri):
            sw=swatch[j]
            material_id=1 # hide/scales
            if sw[0]>.78 and sw[1]>.62 and sw[2]>.37:material_id=2 # bone, horns, teeth, talons
            elif name.startswith("Wing") and sw[0]>sw[1]*1.6:material_id=3 # membrane triangles
            elif sw[0]>.85 and sw[1]<.5 and sw[2]<.2:material_id=4 # eye
            elif name=="Jaw" or (sw[0]>sw[1]*1.13 and sw[1]>sw[2]*1.2):material_id=5 # underbelly and mouth
            xx=sx[[a,b,c]];yy=sy[[a,b,c]]
            x0=max(0,int(np.floor(xx.min())));x1=min(sz,int(np.ceil(xx.max()))+1)
            y0=max(0,int(np.floor(yy.min())));y1=min(sz,int(np.ceil(yy.max()))+1)
            if x1<=x0 or y1<=y0:continue
            det=(yy[1]-yy[2])*(xx[0]-xx[2])+(xx[2]-xx[1])*(yy[0]-yy[2])
            if abs(det)<1e-9:continue
            y=grid[y0:y1,None];x=grid[None,x0:x1]
            w0=((yy[1]-yy[2])*(x-xx[2])+(xx[2]-xx[1])*(y-yy[2]))/det
            w1=((yy[2]-yy[0])*(x-xx[2])+(xx[0]-xx[2])*(y-yy[2]))/det
            w2=1-w0-w1
            d=w0*depth[a]+w1*depth[b]+w2*depth[c]
            view=zbuf[y0:y1,x0:x1]
            mask=(w0>=-1e-6)&(w1>=-1e-6)&(w2>=-1e-6)&(d>view)
            view[mask]=d[mask]
            color[y0:y1,x0:x1][mask]=pigment[j]
            spec[y0:y1,x0:x1][mask]=val[j]
            material_ids[y0:y1,x0:x1][mask]=material_id
    cover=zbuf>-1e5
    coverage=cover.reshape(SIZE,ss,SIZE,ss).sum(axis=(1,3))
    mask=coverage>=2
    agg=lambda im:im.reshape(SIZE,ss,SIZE,ss,3).sum(axis=(1,3))/np.maximum(1,coverage)[:,:,None]
    col=agg(color); surface=agg(spec)
    edge=mask&(~np.roll(mask,1,0)|~np.roll(mask,-1,0)|~np.roll(mask,1,1)|~np.roll(mask,-1,1))
    tone=col@np.array([.2126,.7152,.0722]);level=tone*np.where(edge&(tone<.48),.7,1)
    threshold=(np.tile(DOTS,(SIZE//4,SIZE//4))+.5)/16
    value=np.clip(np.floor((level-.035)*7+threshold)/7+.045,.045,1)
    hue=col/np.maximum(.05,tone)[:,:,None]
    mix=np.clip((value-.02)/.16,0,1);mix=mix*mix*(3-2*mix)
    rgb=np.array([.045,.044,.058])*(1-mix[:,:,None])+hue*value[:,:,None]*mix[:,:,None]
    rgba=lambda im:np.concatenate((np.uint8(np.clip(im,0,1)*255+.5),np.uint8(mask*255)[:,:,None]),axis=2)
    cp,sp=rgba(rgb),rgba(surface);cp[~mask]=0;sp[~mask]=0
    ids=material_ids.reshape(SIZE,ss,SIZE,ss)
    votes=np.stack([(ids==j).sum(axis=(1,3)) for j in range(1,6)],axis=2)
    majority=votes.argmax(axis=2)+1
    mp=np.zeros((SIZE,SIZE,4),dtype=np.uint8);mp[:,:,0]=majority;mp[:,:,3]=mask*255;mp[~mask]=0
    ys,xs=np.where(mask);assert xs.size
    x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
    assert min(x0,y0)>=1 and max(x1,y1)<SIZE-1,(x0,y0,x1,y1,heading)
    return cp[y0:y1,x0:x1],sp[y0:y1,x0:x1],mp[y0:y1,x0:x1],(PIVOT[0]-x0,PIVOT[1]-y0)

def png(path,im):
    h,w,_=im.shape
    def chunk(tag,data):return struct.pack('!I',len(data))+tag+data+struct.pack('!I',zlib.crc32(tag+data)&0xffffffff)
    raw=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('!2I5B',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw,8))+chunk(b'IEND',b''))

# Save editable, shared clip timeline on the divided original meshes.
scene=b.context.scene; scene.render.fps=30
scene.frame_start=1; scene.frame_end=sum(CLIPS.values())
all_poses=[];markers=[];fold_values=[]
for clip,count in CLIPS.items():
    markers.append((clip,len(all_poses),count))
    scene.timeline_markers.new(clip,frame=len(all_poses)+1)
    for i in range(count):
        mats=pose(clip,i);all_poses.append(mats);fold_values.append(fold_amount(clip,i))
        frame=len(all_poses)
        for name,(ob,*_) in parts.items():
            ob.rotation_mode='QUATERNION'
            ob.matrix_world=mats[name]
            if name in wing_folded:
                key=ob.data.shape_keys.key_blocks['Gathered wing'];key.value=fold_values[-1];key.keyframe_insert(data_path='value',frame=frame,group=clip)
            for k in ('location','rotation_quaternion','scale'):ob.keyframe_insert(data_path=k,frame=frame,group=clip)
scene.timeline_markers.new('Strike Contact',frame=1+CLIPS['Idle']+CLIPS['Walk']+16)
scene.frame_set(1)
b.context.preferences.filepaths.save_version=0
if not PALETTE_ONLY and not SHADOW_ONLY and not FALL_ONLY:b.ops.wm.save_as_mainfile(filepath=str(WORK/'Drake Animated.blend'),compress=True)
if SHADOW_ONLY:
    # The same exact geometry/morph as the native image rasterizer, in
    # canonical east-facing world coordinates. 4-byte vertex count then
    # float32 triples per pose, matching extract_enemy_shadow_geometry.gd.
    output=Path(sys.argv[sys.argv.index('--shadow-only')+1])
    with output.open('wb') as stream:
        rot=np.array(R('Z',pi*.5),dtype=np.float32)[:3,:3]
        for frame in range(sum(CLIPS[c] for c in ['Idle','Walk','Strike','Recoil'])):
            scene.frame_set(frame+1)
            pieces=[]
            for name,(ob,p,points,tri,swatch) in parts.items():
                mat=np.array(ob.matrix_world,dtype=np.float32)
                points=points+(wing_folded[name]-points)*fold_values[frame] if name in wing_folded else points
                world=(points@mat[:3,:3].T+mat[:3,3])@rot.T
                world[:,1]*=-1
                pieces.append(world[tri].reshape(-1,3)*32.)
            vertices=np.concatenate(pieces).astype('<f4')
            stream.write(struct.pack('<I',len(vertices)));stream.write(vertices.tobytes())
    print('SHADOW STREAM',output,flush=True);sys.exit(0)
if FALL_ONLY:
    # The 66 accepted live phases never leave their original rects. Only
    # replace the existing 96 Fall cells, using the identical native
    # raster and material planes and actual evaluated geometry.
    from PIL import Image
    import re,json
    stem=ART/'drake_turn'
    metadata=stem.with_suffix('.tres').read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',metadata)]
    pivots=list(map(int,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',metadata)[1].split(', ')))
    start=66;assert len(boxes)==78*8
    pages=[np.array(Image.open(str(stem)+s+'.png').convert('RGBA')) for s in ('','_spec','_palette')]
    for x,y,w,h in boxes[start*8:]:
        for page in pages:page[y:y+h,x:x+w]=0
    live_h=max(y+h for x,y,w,h in boxes[:start*8]);width=pages[0].shape[1]
    base_h=live_h+2
    pages=[np.pad(page[:base_h],((0,max(0,base_h-page.shape[0])+1600),(0,0),(0,0))) for page in pages]
    row_x,row_y,row_height=1,base_h,0
    shadow=Path(sys.argv[sys.argv.index('--fall-only')+1])
    rot=np.array(R('Z',pi*.5),dtype=np.float32)[:3,:3]
    with shadow.open('wb') as stream:
        for f in range(12):
            frame=start+f;scene.frame_set(frame+1)
            mats={name:ob.matrix_world.copy() for name,(ob,*_) in parts.items()}
            fold=fold_values[frame]
            geometry=[]
            for name,(ob,p,points,tri,swatch) in parts.items():
                mat=np.array(mats[name],dtype=np.float32)
                points=points+(wing_folded[name]-points)*fold if name in wing_folded else points
                world=(points@mat[:3,:3].T+mat[:3,3])@rot.T
                world[:,1]*=-1
                geometry.append(world[tri].reshape(-1,3)*32.)
            vertices=np.concatenate(geometry).astype('<f4');stream.write(struct.pack('<I',len(vertices)));stream.write(vertices.tobytes())
            for heading in range(8):
                c,m,p,anchor=render(mats,heading,fold)
                if f==0:
                    x,y,w,h=boxes[heading]
                    c,m,p=(page[y:y+h,x:x+w].copy() for page in pages)
                    anchor=pivots[heading*2:heading*2+2]
                h,w,_=c.shape
                if row_x+w+1>width:row_x=1;row_y+=row_height+2;row_height=0
                for page,image in zip(pages,(c,m,p)):page[row_y:row_y+h,row_x:row_x+w]=image
                k=frame*8+heading;boxes[k]=(row_x,row_y,w,h);pivots[k*2:k*2+2]=anchor
                row_x+=w+2;row_height=max(row_height,h)
            print('Drake fall frame',f,flush=True)
    for page,name in zip(pages,('','_spec','_palette')):png(Path(str(stem)+name+'.png'),page[:row_y+row_height+2])
    metadata=re.sub(r'metadata/cells = [^\n]+','metadata/cells = Array[Rect2i](['+', '.join('Rect2i(%d, %d, %d, %d)'%box for box in boxes)+'])',metadata)
    metadata=re.sub(r'metadata/anchors = [^\n]+','metadata/anchors = PackedVector2Array('+', '.join(map(str,pivots))+')',metadata)
    stem.with_suffix('.tres').write_text(metadata)
    b.ops.wm.save_as_mainfile(filepath=str(WORK/'Drake-fall.blend'),compress=True)
    print('Drake Fall-only bake: 96 cells, exact 66 original live frames retained',flush=True)
    sys.exit(0)
# Evaluate Blender's saved keyframes for actual bake, not separate pose math.
# The editor transforms reproduce the bake and make all parts editable.
sheets=[np.zeros((4096,2048,4),np.uint8) for _ in range(3)]
cells=[];anchors=[];cursor=[1,1];bottom=1
preview=np.zeros((5*SIZE,8*SIZE,4),np.uint8)
chosen=[0,CLIPS['Idle']+4,CLIPS['Idle']+CLIPS['Walk']+8,CLIPS['Idle']+CLIPS['Walk']+16,sum(CLIPS.values())-1]
for frame in range(len(all_poses)):
    scene.frame_set(frame+1)
    mats={name:ob.matrix_world.copy() for name,(ob,*_) in parts.items()}
    for heading in range(8):
        col,spec,material_id,anchor=render(mats,heading,fold_values[frame])
        h,w,_=col.shape
        if cursor[0]+w+1>2048:cursor=[1,bottom+1]
        x,y=cursor
        assert y+h+1<4096,'Atlas too tall'
        sheets[0][y:y+h,x:x+w]=col;sheets[1][y:y+h,x:x+w]=spec;sheets[2][y:y+h,x:x+w]=material_id
        cells.append((x,y,w,h));anchors.append(anchor)
        cursor[0]+=w+2;bottom=max(bottom,y+h+1)
        if frame in chosen:
            r=chosen.index(frame);px=heading*SIZE+PIVOT[0]-anchor[0];py=r*SIZE+PIVOT[1]-anchor[1]
            preview[py:py+h,px:px+w]=col
    if frame%8==0:print('Baked',frame+1,'/',len(all_poses),flush=True)
png(ART/"drake_turn_palette.png",sheets[2][:bottom])
if PALETTE_ONLY:
    print("PALETTE SUCCESS",len(cells),flush=True);sys.exit(0)
for atlas,name in zip(sheets,['drake_turn.png','drake_turn_spec.png']):png(ART/name,atlas[:bottom])
lines=['[gd_resource type="Resource" format=3]','','[resource]','metadata/clips = {']
lines+=[f'"{clip}": Vector2i({start}, {count})'+(',' if index!=len(markers)-1 else '') for index,(clip,start,count) in enumerate(markers)]
lines+=['}','metadata/directions = 8','metadata/cells = Array[Rect2i](['+', '.join('Rect2i(%d, %d, %d, %d)'%c for c in cells)+'])','metadata/anchors = PackedVector2Array('+', '.join(str(v) for a in anchors for v in a)+')']
(ART/'drake_turn.tres').write_text('\n'.join(lines)+'\n',encoding='utf-8')
png(ROOT/'documentation/drake-native-preview.png',preview)
print('SUCCESS',len(cells),'cells',2048,'x',bottom,'bounds',max(c[2] for c in cells),max(c[3] for c in cells),flush=True)
