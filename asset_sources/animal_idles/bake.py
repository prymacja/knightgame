"""Append original articulated idle actions to the approved eight-way native sheets.

Run with Python + NumPy + Pillow for lossless append and shadow tiles, or
Blender --background --python this.py -- --models-only for editable shape-key
source models. Existing atlas prefixes and old canonical voxel streams are
never replaced. Units, geometry, material, shading and pivots are those of
the original species-specific model bakers.
"""
from pathlib import Path
import math, json, re, sys, importlib.util, types
import numpy as np
from math import sin, cos, pi
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'animal_idles'; ART=ROOT/'abbey4'/'art'
MODEL_ONLY='--models-only' in sys.argv
if not MODEL_ONLY: sys.modules.setdefault('bpy',types.ModuleType('bpy'))
def module(name,dir):
    path=ROOT/'asset_sources'/dir/'bake.py'
    spec=importlib.util.spec_from_file_location(name,path);obj=importlib.util.module_from_spec(spec);spec.loader.exec_module(obj);return obj
can=module('canine_source','canine')
wood=module('woodland_source','woodland_beasts')
rat=module('rat_source','beasts');rat.KIND='giant_rat'
V=lambda a:np.array(a,float)
DATA={
 'wolf':('Idle Yawn',16,100,64,32,40,1.60),
 'dog':('Idle Yawn',16,100,64,32,40,1.60),
 'bear':('Idle Yawn',16,48,96,48,70,1.80),
 'boar':('Idle Root',20,48,80,40,55,2.40),
 'giant_rat':('Idle Groom',24,38,64,32,34,2.40),
}
def rx(a):return np.array([[1.,0.,0.],[0.,cos(a),-sin(a)],[0.,sin(a),cos(a)]])
def rz(a):return np.array([[cos(a),-sin(a),0.],[sin(a),cos(a),0.],[0.,0.,1.]])
def rotate(v,p,r):return (v-p)@r.T+p
def edit(parts,name,fn):
    v,f,m=parts[name];parts[name]=(fn(v),f,m)
def smooth(t):return t*t*(3-2*t)
def smooth_keys(i,keys):
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if i<=b:
            t=smooth((i-a)/(b-a))
            return x+(y-x)*t
    return keys[-1][1]
def add(parts,name,mesh,mat):parts[name]=(mesh[0],mesh[1],mat)
def scale_at(v,c,scale):return (v-c)*V(scale)+c
def env_yawn(i):
    # Gradual inhale, sustained wide yawn, slower recovery.
    return smooth_keys(i,[(0,0.),(2,.16),(5,.84),(7,1.),(9,.96),(12,.28),(15,0.)])

def canine_yawn(kind,i):
    dog=kind=='dog';scale=V((.76,.76,.76) if dog else (1.13,1.,1.))
    base=can.pose('Idle',0,dog)
    # Work in the same pre-pigment model coordinates as the old rig.
    parts={name:(v/scale,f,m) for name,(v,f,m) in base.items()}
    y=env_yawn(i)
    head=V((0,11.9,21.)); hinge=head+V((0,.75,-1.55))
    head_pivot=V((0,9.3,18.9))
    opening=rx(-y*.93)
    head_lift=rx(y*.36)
    head_shift=V((0,1.42*y,.42*y))
    # Keep body/paws/tail in their exact neutral registration. Rotate
    # lower jaw around its own joint, then entire skull at the atlas neck.
    for name in ('lower jaw','mouth line'):
        edit(parts,name,lambda v:rotate(v,hinge,opening))
    # Existing fangs extend naturally as the lips part; add matching lower
    # canines and small side teeth. At zero aperture the additional
    # geometry collapses inside its parent jaw, never a floating decal.
    tooth=can.MATERIALS.index('tooth');mouth=can.MATERIALS.index('mouth')
    for s in (-1,1):
        fang=head+V((s*(.96+.16*y),4.5+1.04*y,-1.9-.20*y))
        # Same named upper fang with slightly fuller root in the yawn.
        if y>0:
            add(parts,'fang'+str(s),can.tube(fang,fang+V((0,.05,-.30-2.8*y)),.36+.48*y,.10,5),tooth)
        upper=head+V((s*1.20,3.24,-1.74))
        add(parts,'yawn upper molar '+str(s),can.tube(upper,upper+V((0,.03,-.01-1.14*y)),.045+.53*y,.025+.09*y,6),tooth)
        for k,pos in enumerate((V((s*1.05,4.95,-2.1)),V((s*1.03,3.55,-2.03)),V((s*1.20,2.35,-1.8)))):
            q=head+pos
            # Lower canines point into the opening along the mandible.
            root=rotate(q[None,:],hinge,opening)[0]
            tip=rotate((q+V((0,.1,(1.82 if k==0 else .91)*y)))[None,:],hinge,opening)[0]
            if y==0:tip=root+V((0,0,.01))
            add(parts,'yawn lower teeth '+str(s)+' '+str(k),can.tube(root,tip,.05+(.64 if k==0 else .45)*y,.015+.07*y,6),tooth)
    # Soft dark cavity remains behind the visible dental arcade.
    cavity=hinge+V((0,1.2*y,-.30*y))
    add(parts,'yawn throat cavity',can.ellipsoid(cavity,(.04+1.55*y,.04+1.45*y,.04+1.60*y),6,10),mouth)
    head_names=['throat','skull','occiput','muzzle bridge','nose','lower jaw','mouth line','yawn throat cavity']
    head_names += [n for n in parts if n.startswith(('brow','eye','cheek','fang','ear','yawn lower teeth','yawn upper molar'))]
    for s in (-1,1):
        name='eye'+str(s)
        if y>0:
            v,f,m=parts[name];c=(v.min(axis=0)+v.max(axis=0))/2.
            # During a yawn eyes narrow and close; do not pretend a
            # wolf is biting by showing a full red stare.
            parts[name]=(scale_at(v,c,(1.-.30*y,1.-.20*y,1.-.95*y))+V((-s*.78*y,-.28*y,0)),f,m)
    for name in head_names:
        edit(parts,name,lambda v:rotate(v,head_pivot,head_lift)+head_shift)
    # Part of the noseward neck bends with the skull; its root is planted.
    v,f,m=parts['neck']; t=np.clip((v[:,1]-7)/5,0,1)*y
    parts['neck']=(v+(rotate(v,head_pivot,rx(.36))+V((0,1.42,.42))-v)*t[:,None],f,m)
    return {n:(v*scale,f,m) for n,(v,f,m) in parts.items()}

def bear_yawn(i):
    parts=wood.rig('bear','Idle',0);y=env_yawn(i)
    head=V((0,18,20));hinge=head+V((0,-.86,-1.8));pivot=V((0,14,19.5))
    jaw_rotation=rx(-.91*y); head_rotation=rx(.33*y)
    head_shift=V((0,1.35*y,.5*y))
    for name in ('Lower jaw','Mouth'):
        edit(parts,name,lambda v:rotate(v,hinge,jaw_rotation))
    # The bear's oral cavity sits at the hinge, and the lip separates
    # from the compact muzzle. Teeth emerge with the wide gape.
    add(parts,'Yawn throat',wood.ellipsoid(hinge+V((0,1.5*y,-.3*y)),(.05+2.7*y,.05+2.0*y,.05+2.05*y),7,12),'jaw')
    for s in (-1,1):
        for k in range(3):
            root=head+V((s*(2.15-.20*k),5.65-1.13*k,-3.15+.04*k))
            tip=root+V((0,.04,-(.01+(2.62 if k==0 else 1.24)*y)))
            add(parts,f'Yawn upper tooth {s} {k}',wood.tube(root,tip,.04+(.90 if k==0 else .58)*y,.03+.10*y,7),'tusk')
            root=head+V((s*(2.0-.12*k),5.55-1.08*k,-2.25))
            tip=root+V((0,.02,.01+(2.1 if k==0 else .95)*y))
            root,tip=rotate(np.array([root,tip]),hinge,jaw_rotation)
            add(parts,f'Yawn lower tooth {s} {k}',wood.tube(root,tip,.04+(.78 if k==0 else .53)*y,.03+.08*y,7),'tusk')
    for s in (-1,1):
        name='Small eye '+str(s);v,f,m=parts[name];c=(v.min(axis=0)+v.max(axis=0))/2
        parts[name]=(scale_at(v,c,(1.,1.,1.-.91*y))+V((-s*.25*y,0,0)),f,m)
    for name in list(parts):
        if name in ('Barrel','Broad rump','Shoulder ridge','Chest','Neck','Tail') or name.startswith(('Lfore','Rfore','Lhind','Rhind','Fore','Hind')):continue
        # The original rig's paws are named "L front..." and not head
        # geometry; explicitly select the head anatomy rather than all.
        if name.startswith(('Head','Muzzle','Nose','Lower jaw','Mouth','Ear','Small eye','Brow','Yawn')):
            edit(parts,name,lambda v:rotate(v,pivot,head_rotation)+head_shift)
    v,f,m=parts['Neck']; t=np.clip((v[:,1]-10.)/7.,0,1)*y
    parts['Neck']=(v+(rotate(v,pivot,rx(.33))+V((0,1.35,.5))-v)*t[:,None],f,m)
    return parts

def boar_root(i):
    parts=wood.rig('boar','Idle',0)
    down=smooth_keys(i,[(0,0.),(2,.35),(5,1.),(15,1.),(17,.55),(19,0.)])
    # Snout goes to earth, two short forward scooping motions and a
    # subtle lateral search. Feet stay rooted rather than moonwalking.
    scoop=sin((i-5)*pi/3.5)*down if 5<=i<=15 else 0.
    sway=sin((i-5)*pi/5.)*down if 5<=i<=15 else 0.
    pivot=V((0,10.8,11.0))
    rot=rz(.20*sway)@rx(-.53*down+.045*scoop)
    shift=V((.25*sway,.62*scoop+.2*down,-.20*down))
    names=[n for n in parts if n.startswith(('Wedge head','Sloping snout','Nasal disc','Lower jaw','Pointed ear','Ear hollow','Small eye','Upturned tusk'))]
    # The actual snout and whole upward tusk arc pitch together.
    transformed={n:rotate(parts[n][0],pivot,rot)+shift for n in names}
    minz=min(v[:,2].min() for v in transformed.values())
    if minz<.08:shift[2]+=.08-minz
    for n in names:edit(parts,n,lambda v:rotate(v,pivot,rot)+shift)
    # Gradually follow the head at the forward end of the muscular neck.
    v,f,m=parts['Neck'];t=np.clip((v[:,1]-9)/8,0,1)*down
    parts['Neck']=(v+(rotate(v,pivot,rot)+shift-v)*t[:,None],f,m)
    # Grounded rear body and shoulder unchanged; tail tip flicks little.
    for name in ('Tail root','Tail tip'):
        edit(parts,name,lambda v:v+V((.32*sway if name.endswith('tip') else .12*sway,0,0)))
    return parts

def rat_groom(i):
    parts=rat.pose('Idle',0)
    rise=smooth_keys(i,[(0,0.),(2,.28),(4,.9),(5,1.),(18,1.),(20,.64),(23,0.)])
    body_pitch=rise*1.11
    r=rx(body_pitch);pivot=V((0,-5.7,6.8))
    def body(v):return rotate(v,pivot,r)
    for name in ('Belly','Furred trunk','Shoulder','Neck'):
        edit(parts,name,body)
    head=V((0,9.3,9.))
    # The head stays forward with a slight bow to meet paws rather than
    # pointing skyward along the upright chest.
    center=body(head[None,:])[0]+V((0,.30*rise,-.28*rise))
    hr=rx(-.16*rise)
    for name in list(parts):
        if name.startswith(('Skull','Cheek','Rounded ear','Ear hollow','Dark eye','Eye gleam','Long taper muzzle','Nose','Lower jaw','Open mouth','Incisor','Whisker')):
            edit(parts,name,lambda v:(v-head)@hr.T+center)
    # Sequence: lick both forepaws, sweep right then left cheek, then
    # bilateral forehead wash. Smooth each physically attached wrist.
    phases=[(0,0.,0.),(5,.12,.12),(7,.02,.02),(9,.86,.10),(11,.14,.12),(13,.08,.91),(15,.10,.10),(17,1.,1.),(19,.12,.12),(23,0.,0.)]
    for s in (-1,1):
        side_index=1 if s==-1 else 2
        wipe=smooth_keys(i,[(f,row[side_index-1]) for f,*row in phases])
        label='Fore'+str(s)
        hip0=V((s*3.05,4.6,7.0))
        elbow0=V((s*3.37,3.6,3.6));paw0=V((s*3.44,5.6,.9))
        hip=body(hip0[None,:])[0]
        # At the nose, paws form a close pair; on the head wash the paw
        # travels backwards/upwards across the same cheek/ear.
        mouth=V((s*(.95+1.18*wipe),4.8-3.4*wipe,-1.55+3.45*wipe))
        target=center+hr@mouth
        paw=(1.-rise)*paw0+rise*target
        elbow_pose=hip*.56+paw*.44+V((s*1.08,-1.14,-.50))
        elbow=(1.-rise)*elbow0+rise*elbow_pose
        edit(parts,label+' shoulder/haunch',body)
        add(parts,label+' thigh',rat.tube(hip,elbow,1.25,.91),'fur')
        add(parts,label+' shank',rat.tube(elbow,paw,.79,.53),'paw')
        # Palms/digits turn up and meet the muzzle; do not stretch the
        # foot into the body or clip it through the eye from behind.
        foot0=paw0+V((0,.63,-.15))
        v,f,m=parts[label+' foot'];footrot=rx((.70+wipe*.72)*rise)
        parts[label+' foot']=((v-foot0)@footrot.T+paw+footrot@V((0,.63,-.15)),f,m)
    # Broad hind haunch and its feet/tail remain planted; chest rotates
    # anatomically above the same rear support rather than rising as a
    # whole pasted sprite.
    return parts

def pose(kind,i):
    if kind in ('wolf','dog'):return canine_yawn(kind,i)
    if kind=='bear':return bear_yawn(i)
    if kind=='boar':return boar_root(i)
    return rat_groom(i)

def variants(kind):
    if kind in ('wolf','dog'):return [n for n in can.COLORS if n.startswith(kind)]
    if kind=='giant_rat':return ['giant_rat','giant_rat_grey','giant_rat_black','giant_rat_white']
    return [kind]
def raster(kind,parts,h):
    if kind in ('wolf','dog'):
        mask,shade=can.raster(parts,h,0.)
        spec=can.material(mask);tags=np.zeros_like(spec);keep=mask>=0
        tags[keep,0]=1;tags[mask==5,0]=2;tags[mask==6,0]=3;tags[keep,3]=255
        return {n:can.color(mask,shade,can.COLORS[n]) for n in variants(kind)},spec,tags
    if kind in ('bear','boar'):
        _,_,_,wood.S,wood.AX,wood.AY,_=DATA[kind]
        c,m,p=wood.raster(parts,h);return {kind:c},m,p
    c,m,p=rat.raster(parts,h);colors={kind:c}
    source=[((5,47,10),(101,85,69)),((6,50,10),(82,75,66)),((5,43,9),(137,118,92)),((8,56,11),(121,99,81))]
    ramps={'grey':[(75,74,67),(62,61,57),(115,110,97),(89,83,74)],'black':[(40,39,35),(32,31,28),(76,72,65),(55,50,45)],'white':[(164,157,137),(145,141,127),(176,168,146),(160,149,130)]}
    for fur,targets in ramps.items():
        out=c.copy()
        for (response,base),target in zip(source,targets):
            mask=(m[:,:,:3]==response).all(axis=2)&(m[:,:,3]>0)
            shade=np.mean(c[mask,:3].astype(float)/base,axis=1)
            out[mask,:3]=np.clip(np.round(shade[:,None]*target/7)*7,8,232).astype(np.uint8)
        colors[kind+'_'+fur]=out
    return colors,m,p

def voxel(kind,parts):
    return can.voxel(parts) if kind in ('wolf','dog') else wood.voxel(wood.geo(parts)) if kind in ('bear','boar') else rat.voxel_tile(parts)

def old_shadow(kind):
    path=ROOT/'asset_sources'/('canine' if kind in ('wolf','dog') else 'woodland_beasts' if kind in ('bear','boar') else 'beasts')
    stem=path/(kind+'_shadow' if kind=='giant_rat' else kind+'-shadow')
    return stem.with_suffix('.bin').read_bytes()[:9216],json.loads(stem.with_suffix('.json').read_text())['bounds'][0]

def make_models(kind,poses):
    import bpy
    from mathutils import Vector
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for m in list(bpy.data.materials):bpy.data.materials.remove(m)
    if kind in ('wolf','dog'):mats=dict(enumerate(can.COLORS[kind]))
    elif kind in ('bear','boar'):mats=wood.MATS
    else:mats={k:rgb for k,(rgb,_) in rat.MATS.items()}
    materials={}
    for k,rgb in mats.items():
        m=bpy.data.materials.new(str(k));m.diffuse_color=tuple(c/255 for c in rgb)+(1,);m.use_nodes=True
        m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=m.diffuse_color;materials[k]=m
    objects={}
    for name,(v,f,m) in poses[0].items():
        mesh=bpy.data.meshes.new(name);mesh.from_pydata((v*.05).tolist(),[],f);mesh.update()
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
        obj.data.materials.append(materials[m]);obj.shape_key_add(name='Basis');objects[name]=obj
    for index,parts in enumerate(poses):
        if index==0:continue
        assert set(parts)==set(objects)
        for name,(v,f,m) in parts.items():
            obj=objects[name];key=obj.shape_key_add(name=f'{DATA[kind][0]}.{index:02d}')
            assert len(key.data)==len(v)
            for x,p in zip(key.data,v*.05):x.co=p
            for time,value in ((index,0.),(index+1,1.),(index+2,0.)):
                key.value=value;key.keyframe_insert(data_path='value',frame=time)
    scene=bpy.context.scene
    for marker in list(scene.timeline_markers):scene.timeline_markers.remove(marker)
    scene.timeline_markers.new(DATA[kind][0],frame=1);scene.frame_start=1;scene.frame_end=len(poses)
    scene.render.fps=round(len(poses)/DATA[kind][-1]);scene.frame_set(1)
    bpy.ops.object.camera_add(location=(3.6,3.8,3.2));camera=bpy.context.object
    camera.rotation_euler=(Vector((0,0,.45))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO';camera.data.ortho_scale=3.0;scene.camera=camera
    bpy.ops.object.light_add(type='AREA',location=(-2,-1,3));light=bpy.context.object
    light.data.energy=170;light.data.size=2.;light.rotation_euler=(Vector((0,0,.4))-light.location).to_track_quat('-Z','Y').to_euler()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(kind+'-idle.blend')),compress=True)

def append(kind,poses):
    from PIL import Image
    clip,count,offset,s,ax,ay,duration=DATA[kind];cols=16;rows=math.ceil((offset+count)*8/cols)
    stems={name:ART/(name+'_turn') for name in variants(kind)}
    # Append idempotently: take only the existing canonical cells when
    # regenerating this action (the atlas metadata's old index stays).
    ext=['.png','_spec.png','_palette.png']
    old={}
    for n,stem in stems.items():
        old[n]=[np.asarray(Image.open(str(stem)+e).convert('RGBA')).copy() for e in ext]
    canvases={}
    for n,images in old.items():
        bank=[np.zeros((rows*s,cols*s,4),np.uint8) for _ in ext]
        for j,c in enumerate(bank):
            for idx in range(offset*8):
                y,x=divmod(idx,cols);y*=s;x*=s;c[y:y+s,x:x+s]=images[j][y:y+s,x:x+s]
        canvases[n]=bank
    tiles=[];bounds=[];audit=[];snap=[]
    endpoint_tile,endpoint_bounds=old_shadow(kind)
    for i,parts in enumerate(poses):
        zmin=min(v[:,2].min() for v,_,_ in parts.values())
        if i in (0,count-1):tile,b=endpoint_tile,endpoint_bounds
        else:v,b=voxel(kind,parts);tile=v.tobytes()
        tiles.append(tile);bounds.append(b)
        for h in range(8):
            idx=(offset+i)*8+h;y,x=divmod(idx,cols);y*=s;x*=s
            if i in (0,count-1):
                # Exact accepted standing first/last cells, including
                # any platform-dependent native shade tie-breaks.
                yy,xx=divmod(h,cols);yy*=s;xx*=s
                for n,bank in canvases.items():
                    for j,c in enumerate(bank):c[y:y+s,x:x+s]=old[n][j][yy:yy+s,xx:xx+s]
            else:
                colors,m,p=raster(kind,parts,h)
                for n,bank in canvases.items():
                    for c,img in zip(bank,(colors[n],m,p)):c[y:y+s,x:x+s]=img
            c,m,p=(bank[y:y+s,x:x+s] for bank in canvases[kind])
            yy,xx=np.where(c[:,:,3]>0)
            assert len(xx)>0 and min(xx.min(),yy.min(),s-1-xx.max(),s-1-yy.max())>=1,(kind,i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            audit.append([i,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            snap.append(c.copy())
        print(kind,i,'floor',round(zmin,2),flush=True)
    for n,stem in stems.items():
        for e,c in zip(ext,canvases[n]):Image.fromarray(c).save(str(stem)+e,optimize=True)
        meta=Path(str(stem)+'.tres').read_text()
        # Explicit old clip orders, not dependent on dictionary iteration.
        spans=re.search(r'metadata/clips = \{(.*?)\}',meta,re.S).group(1).strip()
        spans=re.sub(r',?\s*"'+re.escape(clip)+r'":\s*Vector2i\([^)]*\)','',spans).strip()
        clipmeta='{'+spans+', "'+clip+'": Vector2i('+str(offset)+', '+str(count)+')}'
        cells=[];anchors=[]
        for idx in range((offset+count)*8):
            y,x=divmod(idx,cols);cells.append(f'Rect2i({x*s}, {y*s}, {s}, {s})');anchors.extend((str(ax),str(ay)))
        meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = '+clipmeta+'\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
        Path(str(stem)+'.tres').write_text(meta)
    (SRC/(kind+'-idle-shadow.bin')).write_bytes(b''.join(tiles))
    (SRC/(kind+'-idle-shadow.json')).write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bounds},separators=(',',':'))+'\n')
    # Compact 8 headings × all idle frames contact sheet, native pixels
    # presented against a neutral in-game-inspired brown.
    sheet=np.empty((8*s,count*s,3),np.uint8);sheet[:]=[65,59,48]
    for i in range(count):
        for h in range(8):
            c=snap[i*8+h];target=sheet[h*s:(h+1)*s,i*s:(i+1)*s];mask=c[:,:,3]!=0;target[mask]=c[:,:,:3][mask]
    Image.fromarray(sheet).save(SRC/(kind+'-idle-contacts.png'))
    (SRC/(kind+'-idle-audit.json')).write_text(json.dumps({'clip':clip,'count':count,'offset':offset,'pivot':[ax,ay],'duration':duration,'bounds':audit,'shadow_bounds':bounds},indent=2)+'\n')

def main():
    kinds=list(DATA)
    if '--kind' in sys.argv:kinds=[sys.argv[sys.argv.index('--kind')+1]]
    for kind in kinds:
        poses=[pose(kind,i) for i in range(DATA[kind][1])]
        if MODEL_ONLY:make_models(kind,poses)
        else:append(kind,poses)
if __name__=='__main__':main()
