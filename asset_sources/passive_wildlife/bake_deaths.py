"""Append native Fall clips; all original atlas texels and caster IDs remain intact.

Run Blender: blender -b --python asset_sources/passive_wildlife/bake_deaths.py.
The original per-species articulated meshes are posed at the native ground
pivot. No raster is rotated or scaled. Additional lamp and solar casters use
exactly the same pose geometry as pigment/material/palette.
"""
import importlib.util, json, math, re, sys
from pathlib import Path
import numpy as np
from math import sin, cos, pi

SRC=Path(__file__).resolve().parent
ROOT=SRC.parents[1]
ART=ROOT/'abbey4'/'art'

def load_module(name,path):
    spec=importlib.util.spec_from_file_location(name,path); module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module

# The source modules both use a shared raster module with mutable palettes.
# Retain a copy and explicitly restore it before each bake.
animals=load_module('wildlife_source',SRC/'bake.py')
native=animals.native
mammal_mats=native.MATS.copy()
raven=load_module('raven_source',SRC/'bake_crow.py')
bird_mats=native.MATS.copy()

N=12
FOLD=[0.,.20,.57,.91,1.,1.,1.,1.,1.,1.,1.,1.]
ROLL=[0.,.00,.03,.13,.36,.67,.91,1.02,1.0,1.0,1.,1.]
TWITCH=[0.,0.,0.,.0,.07,-.04,.02,.025,-.018,.0,0.,0.]

def rx(a):return np.array([[1.,0.,0.],[0.,cos(a),-sin(a)],[0.,sin(a),cos(a)]])
def ry(a):return np.array([[cos(a),0.,sin(a)],[0.,1.,0.],[-sin(a),0.,cos(a)]])

def mammal_fall(kind,i):
    # Forelegs fold first; the chest drops, neck bends forward and the
    # hindquarters yield only afterwards. The body then rolls onto its
    # flank. A damped recoil moves the raised legs, followed by rest.
    parts=animals.rig(kind,'Idle',0)
    if i==0:return parts
    hare=kind=='hare'; size=1.1 if kind=='stag' else 1.
    fold=FOLD[i]; roll=ROLL[i]; twitch=TWITCH[i]
    foredrop=(2.0 if hare else 7.5*size)*fold
    hinddrop=(1.65 if hare else 5.3*size)*fold
    transformed={}
    for key,(v,faces,mat) in parts.items():
        vv=v.copy()
        if key.startswith(('fore','hind')):
            # Bend the chain rather than shrinking the animal. This
            # continuous displacement follows the leg's hip and folds
            # the lower leg towards its own body; all mesh joints and
            # overlap remain connected.
            fore=key.startswith('fore'); sign=1 if key.split(' ')[0].endswith('1') and not key.split(' ')[0].endswith('-1') else -1
            h=6.8 if hare and fore else 6.0 if hare else 19.1*size
            u=np.clip(vv[:,2]/h,0.,1.)
            vv[:,2]-=(foredrop if fore else hinddrop)*u
            shift=(-1.8 if hare else -5.8*size) if fore else (2.1 if hare else 5.6*size)
            vv[:,1]+=(1.-u)**1.35*shift*fold
            vv[:,0]+=(1.-u)*sign*(.55 if hare else 1.65*size)*fold
            vv[:,1]+=(1.-u)*twitch*(1 if fore else -1)*(2. if hare else 5.)
        else:
            # Smooth through shoulders and hips without breaking the
            # existing torso pieces or changing the ground registration.
            q=np.clip((vv[:,1]+(4. if hare else 8.5*size))/(8. if hare else 15.3*size),0,1)
            vv[:,2]-=hinddrop+(foredrop-hinddrop)*q
            if key.startswith(('Head','Muzzle','Long muzzle','Nose','Lower lip','Eye','Ear','Dark ear tip','Antler','Neck','Throat')):
                origin=np.array([0.,3.0,6.8-foredrop]) if hare else np.array([0.,7.5*size,21.*size-foredrop])
                theta=(-.47 if hare else -.76)*fold
                # The rack and skin follow the real head/neck bend, not
                # independent sprite stretching. Long antlers therefore
                # do not prop the fallen deer upright.
                mapped=(vv-origin)@rx(theta).T+origin
                if hare and key.startswith(('Ear','Dark ear tip')):
                    # Fold the long ears against the crown as the
                    # muscles release. Keep their root attached at the
                    # native skull joint, not the ear tip.
                    ep=np.array([0.,4.55,10.58-foredrop])
                    ep=(ep-origin)@rx(theta).T+origin
                    mapped=(mapped-ep)@rx(.85*fold).T+ep
                w=np.clip((v[:,1]-origin[1]+1.)/(3. if hare else 6.),0.,1.) if key.startswith(('Neck','Throat')) else 1.
                vv=vv*(1.-np.asarray(w)[...,None])+mapped*np.asarray(w)[...,None]
        transformed[key]=(vv,faces,mat)
    # Roll around the chest/hip centre. Shift laterally just a few model
    # units, not an entire body length; collision/loot stays at the pivot.
    center=np.array([0.,0.,(5.5 if hare else 17.8*size)-(foredrop+hinddrop)*.5])
    theta=roll*pi*.48
    for key,(v,f,m) in transformed.items():
        transformed[key]=((v-center)@ry(theta).T+center,f,m)
    floor=min(v[:,2].min() for v,_,_ in transformed.values())
    for key,(v,f,m) in transformed.items():
        v[:,2]-=floor;v[:,0]+=roll*(1.7 if hare else 4.*size)
        # A dead eye retains shape/shading but no living bright gleam.
        if i>=6 and m=='eye':m='nose'
        transformed[key]=(v,f,m)
    return transformed

def bird_fall(i):
    # A last asymmetric wing flutter catches the fall; the feet fold,
    # the head droops, and the wings settle partly open against ground.
    parts=raven.pose('Idle',0)
    if i==0:return parts
    extended=raven.pose('Fly',6)
    flight,phase=raven.flight_pose(6)
    altitude=(7.1+.65*cos(phase))*flight*1.1
    stage=FOLD[i];roll=ROLL[i]
    for key,(v,f,m) in parts.items():
        if key.startswith(('Head','Bill','Neck','Throat','Eye')):
            p=np.array([0.,1.7,5.0])*1.1
            q=(v-p)@rx(-.68*stage).T+p
            w=np.clip((v[:,2]-p[2])*.7,0.,1.) if key.startswith('Neck') else np.ones(len(v))
            v=v*(1.-w[:,None])+q*w[:,None]
        elif key.startswith(('Shoulder','Wing wrist','Primary','Secondary','Covert')):
            # Wing roots remain glued to shoulders. Opposed hinges open
            # unevenly and relax as the body rolls onto its right flank.
            sign=1 if ' 1' in key else -1
            p=np.array([sign*1.42,.9,5.12])*1.1
            flap=[0.,.25,.78,.95,.56,.27,.12,.04,0.,0.,0.,0.][i]
            spread=[0.,.22,.45,.6,.70,.60,.38,.16,0.,0.,0.,0.][i]
            target=extended[key][0].copy();target[:,2]-=altitude
            mix=spread*(1.0 if sign==1 else .58)
            v=v*(1.-mix)+target*mix
            v=(v-p)@rx(sign*.18*flap).T+p
        elif key.startswith(('Thigh','Shank','Toe')):
            # Claw tips draw toward the belly while the femur stays
            # attached, then relax on the side. No isolated talon pixels.
            u=np.clip((3.45*1.1-v[:,2])/(3.45*1.1),0.,1.)
            v=v+np.stack((np.zeros(len(v)), -u*1.6*stage, u*1.5*stage),axis=1)
        v=(v-np.array([0.,0.,4.0]))@ry(roll*pi*.49).T+np.array([0.,0.,4.0])
        parts[key]=(v,f,'hoof' if i>=6 and m=='eye' else m)
    floor=min(v[:,2].min() for v,_,_ in parts.values())
    for v,_,_ in parts.values():v[:,2]-=floor
    return parts

def solar(tris):
    points=tris*.5
    steps=np.maximum(1,np.ceil(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2).max(1)/.5).astype(int))
    cells=[]
    for n in np.unique(steps):
        faces=points[steps==n];uv=np.array([(u/n,v/n) for u in range(n+1) for v in range(n+1-u)],np.float32)
        sample=faces[:,0,None,:]+uv[None,:,0,None]*(faces[:,1,None,:]-faces[:,0,None,:])+uv[None,:,1,None]*(faces[:,2,None,:]-faces[:,0,None,:])
        cells.append(np.floor(sample.reshape(-1,3)+.5).astype(np.int16))
    cells=np.unique(np.concatenate(cells),axis=0);assert np.all(cells>=-128) and np.all(cells<128)
    return (cells+128).astype(np.uint8).tobytes()

def bake(kind):
    S,AX,AY={'hare':(56,28,40),'doe':(80,40,57),'stag':(96,48,72),'crow':(56,28,40)}[kind]
    fall_ay=AY-12 if kind=='stag' else AY
    native.S,native.AX,native.AY=S,AX,fall_ay
    native.MATS=bird_mats.copy() if kind=='crow' else mammal_mats.copy()
    if kind=='crow':
        # The newly visible underside of the closed wing and breast has
        # discrete subdued black material ramps, never a flat silhouette.
        native.MATS.update(breast=(16,18,19),flight=(15,17,20),back=(22,23,26),head=(21,23,25),secondary=(21,23,26),bill=(22,23,25),bill_lower=(17,19,21),coverts=(30,33,36),hoof=(20,21,23))
    if kind=='hare':native.MATS['eye']=(113,77,39)
    stem=ART/f'{kind}_turn'
    metadata=stem.with_suffix('.tres').read_text()
    old_cells=re.findall(r'Rect2i\(\d+, \d+, \d+, \d+\)',metadata)
    start={'hare':38,'doe':28,'stag':46,'crow':34}[kind]
    assert len(old_cells) in (start*8,(start+N)*8)
    old_cells=old_cells[:start*8]
    pages=[];old_rows=(start//2)*S
    for suffix in ('','_spec','_palette'):
        data=native.authored_png(Path(str(stem)+suffix+'.png'))
        original=data[:old_rows].copy()
        new=np.zeros((old_rows+N//2*S,16*S,4),np.uint8);new[:old_rows]=original;pages.append(new)
    cells=old_cells[:];bounds=[];audit=[];tiles=[];solars=[]
    poses=[]
    for i in range(N):
        p=bird_fall(i) if kind=='crow' else mammal_fall(kind,i)
        poses.append(('Fall',i,p))
        tri=native.geo(p);tile,bb=native.voxel(tri);tiles.append(tile.tobytes());bounds.append(bb)
        if kind=='crow':solars.append(solar(tri))
        for h in range(8):
            c,m,pal=native.raster(p,h);j=len(cells);x,y=j%16*S,j//16*S
            if kind=='crow' and i>0:
                # Restrained one-/two-value ordered native feather grain
                # keeps folded underwings readable in the small corpse.
                yy,xx=np.indices(c.shape[:2]);occupied=c[:,:,3]>0
                delta=((xx+2*yy)%3)[occupied].astype(np.uint8)
                c[:,:,:3][occupied]=np.minimum(c[:,:,:3][occupied]+delta[:,None],47)
            if i==0:
                # Preserve the accepted initial standing pigment exactly.
                # Stag's larger fall cell needs only an integer-pixel
                # anchor translation, not a resampling or scaling.
                first=[]
                for layer in pages:
                    source=layer[:S,h*S:(h+1)*S]
                    aligned=np.zeros_like(source)
                    if fall_ay==AY:aligned[:]=source
                    else:aligned[:S-(AY-fall_ay)]=source[AY-fall_ay:]
                    first.append(aligned)
                c,m,pal=first
            for layer,arr in zip(pages,(c,m,pal)):layer[y:y+S,x:x+S]=arr
            cells.append(f'Rect2i({x}, {y}, {S}, {S})')
            yy,xx=np.where(c[:,:,3]);assert min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(kind,i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],pal[:,:,3])
            audit.append([i,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
    metadata=re.sub(r', "Fall": Vector2i\(\d+, \d+\)','',metadata)
    metadata=metadata.replace('}\nmetadata/cells',f', "Fall": Vector2i({start}, {N})}}\nmetadata/cells')
    metadata=re.sub(r'metadata/cells = [^\n]+','metadata/cells = Array[Rect2i](['+', '.join(cells)+'])',metadata)
    metadata=re.sub(r'metadata/anchors = [^\n]+','metadata/anchors = PackedVector2Array('+', '.join([str(AX),str(AY)]*(start*8)+[str(AX),str(fall_ay)]*(N*8))+')',metadata)
    stem.with_suffix('.tres').write_text(metadata)
    for suffix,arr in zip(('','_spec','_palette'),pages):native.png(Path(str(stem)+suffix+'.png'),arr)
    (SRC/f'{kind}-fall-shadow.bin').write_bytes(b''.join(tiles))
    (SRC/f'{kind}-fall-shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bounds},indent=2))
    (SRC/f'{kind}-fall-audit.json').write_text(json.dumps({'cells':len(audit),'pivot':[AX,fall_ay],'bounds':audit},indent=2))
    if kind=='crow':
        lengths=json.loads((SRC/'crow-solar.json').read_text())[:start];data=(SRC/'crow-solar.bin').read_bytes()[:sum(lengths)]
        (SRC/'crow-solar.bin').write_bytes(data+b''.join(solars));(SRC/'crow-solar.json').write_text(json.dumps(lengths+[len(x) for x in solars]))
    # Retain all original live source assets; these poses are
    # reproducible from this script and the original editable rigs.
    print(kind,'added',len(audit),'connected pose cells and',len(bounds),'casters',flush=True)

if __name__=='__main__':
    for kind in ('hare','doe','stag','crow'):bake(kind)
    manifest=[{'id':k+'_fall','tiles':f'{k}-fall-shadow.bin','bounds':f'{k}-fall-shadow.json'} for k in ('hare','doe','stag','crow')]
    (SRC/'fall-shadow-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
