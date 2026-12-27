"""Original geometrical white hare using the existing European hare anatomy.
Render native pigment, material, contact geometry and voxel poses together.
blender -b --python asset_sources/passive_wildlife/bake_killer_hare.py
"""
import importlib.util, math, pathlib, json, numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'passive_wildlife'
spec=importlib.util.spec_from_file_location('wildlife_source',SRC/'bake.py')
base=importlib.util.module_from_spec(spec);spec.loader.exec_module(base)
native=base.native
V=base.V
CLIPS={'Idle':6,'Run':12,'Strike':12,'Recoil':6,'Fall':10}
# Neutral ivory fur retains the actual three-dimensional jaw, limbs,
# ear shadow and folded fur volume. No white contour or recolour of pixels.
native.MATS={
 'fur':(233,228,214),'side':(232,227,214),'rump':(228,223,210),'chest':(234,229,214),
 'belly':(242,236,222),'inner':(167,125,124),'hoof':(185,178,164),
 'nose':(102,76,71),'eye':(207,34,32),'tusk':(227,222,199),
 'ear_tip':(228,220,207),'mane':(204,199,184),'tail':(234,229,215),'mouth':(70,30,28),
}

def rig(clip,i,decorate=None):
    is_strike=clip=='Strike'
    gait=[0,0,1,1,2,4,5,7,9,10,11,0][i] if is_strike else i
    native_clip='Run' if clip=='Run' or is_strike and 1<=i<=10 else 'Idle'
    parts=base.rig('hare',native_clip,gait if native_clip=='Run' else 0 if clip!='Idle' else i)
    head=parts['Head'][0].mean(axis=0)
    # Widen the iris slightly, in native geometry, preserving the hare's
    # existing lateral orbital placement and physically occluded rear eyes.
    for s in (-1,1):
        n='Eye '+str(s);v,f,m=parts[n];c=v.mean(axis=0)
        parts[n]=((v-c)*V((1.08,1.08,1.11))+c+V((s*.07,.07,0.)),f,m)
    # The jaw is closed inside the muzzle in every neutral/run pose. On
    # the pounce it hinges downward from the rear of the muzzle and shows
    # the mouth cavity and two short incisors, not fantasy fangs.
    mouth=[0,.10,.26,.45,.82,1.,.80,.36,.15,.04,0,0][i] if is_strike else 0.
    if is_strike:
        # Planted haunch compression, explosive hindleg extension and
        # head-leading pounce followed by forefoot landing. The source
        # run pose supplies physically connected long hare limbs.
        chest_shift=[0.,-.7,-1.2,-1.4,.4,1.5,2.1,1.55,.7,.25,0.,0.][i]
        chest_drop=[0.,-.45,-.75,-1.,-.7,-.3,-1.15,-.7,-.25,-.2,0.,0.][i]
        for name,(v,f,m) in list(parts.items()):
            if name.startswith(('Head','Muzzle','Nose','Eye','Ear','Dark ear tip')):
                parts[name]=(v+V((0,chest_shift,chest_drop)),f,m)
            elif name.startswith(('Neck','Breast','Torso','Belly','fore')):
                # Shift the connected upper limbs progressively, holding
                # lower fore paws during the grounded windup frames.
                weight=np.clip((v[:,2]-1.)/8.,0.,1.) if i<4 or i>7 else np.clip((v[:,1]+5.)/8.,0.,1.)
                parts[name]=(v+weight[:,None]*V((0,chest_shift,chest_drop)),f,m)
        head+=V((0,chest_shift,chest_drop))
        # During the contact leap, rebuild the actual long paws and limb
        # chains so they lead the chest and trail the haunch respectively.
        # Do not let the generic running tuck disguise the bite as a hop.
        leap_blend=[0.,0.,0.,0.,.40,.80,1.,.72,.25,0.,0.,0.][i]
        if leap_blend>0.:
            for side in (-1,1):
                for fore in (False,True):
                    key=('fore' if fore else 'hind')+str(side)
                    hip=parts[key+' joint'][0].mean(axis=0)
                    foot=parts[key+' foot'][0].mean(axis=0)-V((0,.66 if fore else .95,0))
                    target=hip+V((side*.15,4.0 if fore else -4.8,-4.2 if fore else -3.4))
                    target[2]=max(.58,target[2])
                    foot=foot*(1.-leap_blend)+target*leap_blend
                    knee=(hip+foot)*.5+V((side*.2,-1.05 if fore else 1.15,.15 if fore else 1.0))
                    hock=knee*.3+foot*.7+V((0,0 if fore else -.7,.2))
                    for n,a,b,r1,r2,mat in [(' thigh',hip,knee,.65 if fore else 1.25,.55 if fore else .82,'fur'),(' shin',knee,hock,.53 if fore else .80,.45 if fore else .53,'side'),(' ankle',hock,foot,.43,.49,'side')]:
                        v,f=native.tube(a,b,r1,r2,8);parts[key+n]=(v,f,mat)
                    v,f=native.ellipsoid(foot+V((0,.66 if fore else .95,0)),(.54,1.15 if fore else 2.45,.60),6,10)
                    parts[key+' foot']=(v,f,'side')

    def E(name,center,scale,mat,lat=6,n=10):
        v,f=native.ellipsoid(center,scale,lat,n);parts[name]=(v,f,mat)
    # Upper muzzle stays partly overlapped by its head; opening the
    # lower jaw around the actual oral hinge keeps the chin attached.
    muzzle=parts['Muzzle'][0].mean(axis=0)
    if mouth>0.:
        v,f,m=parts['Muzzle']; c=v.mean(axis=0)
        parts['Muzzle']=((v-c)*V((.98,1.,1.-mouth*.36))+c+V((0,.15*mouth,.34*mouth)),f,m)
    E('Oral cavity',muzzle+V((0,.16+.78*mouth,-.32-.46*mouth)),(.90,1.05,.30+.65*mouth),'mouth')
    hinge=muzzle+V((0,-.7,-.38)); angle=-math.radians(57)*mouth
    c,ss=math.cos(angle),math.sin(angle); R=np.array([[1.,0.,0.],[0.,c,-ss],[0.,ss,c]])
    E('Lower jaw',muzzle+V((0,.32,-.46)),(.93,1.38,.49),'belly')
    v,f,m=parts['Lower jaw'];parts['Lower jaw']=((v-hinge)@R.T+hinge,f,m)
    for s in (-1,1):
        E('Incisor '+str(s),muzzle+V((s*.28,1.33,-.10-.51*mouth)),(.24,.25,.31+.53*mouth),'tusk',5,8)
    # Optional independent derived creature geometry is attached before
    # recoil and fall so its accessories follow the same articulated pose.
    if decorate is not None:decorate(parts,head,clip,i)
    if clip=='Recoil':
        envelope=[0,.8,1.,.65,.25,0.][i]
        for name,(v,f,m) in list(parts.items()):
            weight=np.clip(v[:,2]/8.,0.,1.)
            parts[name]=(v+weight[:,None]*V((0,-1.6*envelope,-.9*envelope)),f,m)
    if clip=='Fall':
        # Tip onto its flank around the longitudinal axis and settle
        # the remaining native geometry onto the ground plane.
        e=[0,.08,.23,.47,.71,.90,1.,1.,1.,1.][i]; a=math.radians(87.)*e
        c,ss=math.cos(a),math.sin(a); R=np.array([[c,0.,ss],[0.,1.,0.],[-ss,0.,c]])
        pivot=V((0,0,5.)); rotated={n:((v-pivot)@R.T+pivot,f,m) for n,(v,f,m) in parts.items()}
        floor=min(v[:,2].min() for v,_,_ in rotated.values())
        parts={n:(v-V((0,0,floor)),f,m) for n,(v,f,m) in rotated.items()}
    return parts

def bake():
    S=56; AX,AY=28,40
    native.S,native.AX,native.AY=S,AX,AY;native.CLIPS=CLIPS
    poses=[(clip,i,rig(clip,i)) for clip,n in CLIPS.items() for i in range(n)]
    native.make_blend(poses,'killer_hare')
    cols=16;rows=math.ceil(len(poses)*8/cols)
    atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
    cells=[]; anchors=[]; bounds=[];tiles=[];bboxes=[];images=[]
    for clip,frame,parts in poses:
        tile,bb=native.voxel(native.geo(parts));tiles.append(tile.tobytes());bboxes.append(bb)
        for h in range(8):
            c,m,p=native.raster(parts,h);j=len(cells);x=j%cols*S;y=j//cols*S
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
            cells.append(f'Rect2i({x}, {y}, {S}, {S})');anchors.extend([str(AX),str(AY)])
            yy,xx=np.where(c[:,:,3]>0);bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            assert min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(clip,frame,h,bounds[-1])
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            images.append(c)
    for suffix,data in [('',atlas),('_spec',spec),('_palette',palette)]:native.png(native.ART/f'killer_hare_turn{suffix}.png',data)
    start=0;spans=[]
    for name,count in CLIPS.items():spans.append(f'"{name}": Vector2i({start}, {count})');start+=count
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(spans)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (native.ART/'killer_hare_turn.tres').write_text(meta)
    (SRC/'killer_hare-shadow.bin').write_bytes(b''.join(tiles))
    (SRC/'killer_hare-shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bboxes},indent=2))
    (SRC/'killer_hare-shadow-manifest.json').write_text(json.dumps([{'id':'killer_hare','tiles':'killer_hare-shadow.bin','bounds':'killer_hare-shadow.json'}],indent=2))
    (SRC/'killer_hare-audit.json').write_text(json.dumps({'cells':len(cells),'pivot':[AX,AY],'clips':CLIPS,'bounds':bounds},indent=2))
    preview=np.zeros((len(poses)*S,8*S,3),np.uint8);preview[:]=[65,60,47]
    for j,c in enumerate(images):x=j%8*S;y=j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    native.png(SRC/'killer_hare-all-poses.png',preview)
    print('Killer Hare',len(cells),'registered cells',flush=True)

if __name__=='__main__':bake()
