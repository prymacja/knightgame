"""Original Tranes geometry from the medieval bestiary description and approved hare rig.
Re-rasterizes enlarged meshes at the fixed 2-world-unit native pitch, not enlarged pixels.
blender -b --python asset_sources/passive_wildlife/bake_tranes.py
"""
import importlib.util, math, pathlib, json, numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'passive_wildlife'
spec=importlib.util.spec_from_file_location('killer_source',SRC/'bake_killer_hare.py')
killer=importlib.util.module_from_spec(spec);spec.loader.exec_module(killer)
native=killer.native;V=killer.V;CLIPS=killer.CLIPS
# Red in the manuscript description: warmer fox-russet fur with a shaded
# dark haunch, ochre throat, swept-back ears, and contrasting old steel.
native.MATS={
 'fur':(144,70,43),'side':(155,76,45),'rump':(121,53,35),'chest':(155,80,50),
 'belly':(177,113,70),'inner':(118,62,47),'hoof':(67,42,33),'nose':(61,38,27),
 'eye':(151,113,52),'tusk':(201,176,132),'ear_tip':(79,44,32),'mane':(120,58,37),
 'tail':(170,108,66),'mouth':(66,31,25),
 'helmet':(103,107,101),'helmet_rim':(159,157,142),'helmet_slit':(39,35,29),'helmet_rivet':(184,158,113)
}
HELM={mat:([26,107,11,255],4) for mat in ['helmet','helmet_rim','helmet_rivet']}
HELM['helmet_slit']=([6,36,11,255],4)
SCALE=V((1.88,1.58,1.58))
N=12
ANGLES=[math.tau*i/N+math.pi/N for i in range(N)]

def attach_helmet(parts,head,clip,i):
    # Existing ear roots are moved with the actual posed skull. The ears
    # sweep backward beneath the open back edge, per the manuscript silhouette.
    angle=math.radians(53 if clip in ('Run','Strike') and 2<=i<=8 else 67)
    c,s=math.cos(angle),math.sin(angle)
    R=np.array([[1.,0.,0.],[0.,c,-s],[0.,s,c]])
    for name,(v,f,m) in list(parts.items()):
        if name.startswith(('Ear ','Dark ear tip ')):
            side=int(name.split()[-1]);root=head+V((side*.95,-1.05,1.18))
            parts[name]=((v-root)@R.T*.88+root,f,m)
    center=head+V((0,.24,0))
    # Short bucket helmet with a chamfered nearly flat crown and slightly
    # tapering sides. The jaw and red muzzle remain visible underneath.
    def ring_part(name,rings,mat,cap=True):
        verts=[]
        for z,rx,ry in rings:
            verts.extend(center+V((rx*math.cos(a),ry*math.sin(a),z)) for a in ANGLES)
        faces=[]
        if cap:faces.extend([tuple(range(N-1,-1,-1)),tuple(range((len(rings)-1)*N,len(rings)*N))])
        for j in range(len(rings)-1):
            for k in range(N):faces.append((j*N+k,j*N+(k+1)%N,(j+1)*N+(k+1)%N,(j+1)*N+k))
        parts[name]=(np.array(verts),faces,mat)
    ring_part('Bucket helmet', [(-.98,2.23,2.66),(.35,2.26,2.63),(3.36,2.09,2.39),(3.80,1.92,2.16)],'helmet')
    ring_part('Lower helmet brim',[(-1.04,2.26,2.69),(-.70,2.30,2.71)],'helmet_rim',False)
    ring_part('Crown bevel',[(3.35,2.11,2.41),(3.79,1.93,2.17)],'helmet_rim',False)
    # Two distinct, shallow, dark viewport panels at the forward face.
    # The parts follow the bucket through every physical 3D orientation.
    for side in (-1,1):
        def point(x,z):
            # Approximate the faceted front plane, not a floating eye.
            y=2.64 if abs(x)<.7 else 2.64-(abs(x)-.7)*.30
            return center+V((x,y+.035,z))
        aa,bb=sorted((side*.23,side*1.52))
        parts['Visor slit '+str(side)]=(np.array([point(aa,.16),point(bb,.16),point(bb,1.00),point(aa,1.00)]),[(0,1,2,3)],'helmet_slit')
        for n,z in enumerate([-.26,1.46]):
            v,f=native.ellipsoid(point(side*1.36,z),(.20,.20,.19),5,8)
            parts[f'Rivet {side} {n}']=(v,f,'helmet_rivet')

def rig(clip,i):
    return {name:(v* SCALE,f,m) for name,(v,f,m) in killer.rig(clip,i,attach_helmet).items()}

def bake():
    S=64;AX,AY=32,46
    native.S,native.AX,native.AY=S,AX,AY;native.CLIPS=CLIPS
    poses=[(clip,i,rig(clip,i)) for clip,n in CLIPS.items() for i in range(n)]
    native.make_blend(poses,'tranes')
    cols=16;rows=math.ceil(len(poses)*8/cols)
    atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
    cells=[];anchors=[];bounds=[];tiles=[];bboxes=[];images=[];heads=[]
    for clip,frame,parts in poses:
        tile,bb=native.voxel(native.geo(parts));tiles.append(tile.tobytes());bboxes.append(bb)
        if clip=='Strike':heads.append((parts['Bucket helmet'][0].mean(axis=0)*2).tolist())
        for h in range(8):
            c,m,p=native.raster(parts,h,HELM);j=len(cells);x=j%cols*S;y=j//cols*S
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
            cells.append(f'Rect2i({x}, {y}, {S}, {S})');anchors.extend([str(AX),str(AY)])
            yy,xx=np.where(c[:,:,3]>0);bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            assert min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(clip,frame,h,bounds[-1])
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            assert np.count_nonzero(p[:,:,0]==4)>2,(clip,frame,h,'helmet absent')
            images.append(c)
    for suffix,data in [('',atlas),('_spec',spec),('_palette',palette)]:native.png(native.ART/f'tranes_turn{suffix}.png',data)
    start=0;spans=[]
    for name,count in CLIPS.items():spans.append(f'"{name}": Vector2i({start}, {count})');start+=count
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(spans)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (native.ART/'tranes_turn.tres').write_text(meta)
    (SRC/'tranes-shadow.bin').write_bytes(b''.join(tiles))
    (SRC/'tranes-shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bboxes},indent=2))
    (SRC/'tranes-shadow-manifest.json').write_text(json.dumps([{'id':'tranes','tiles':'tranes-shadow.bin','bounds':'tranes-shadow.json'}],indent=2))
    (SRC/'tranes-audit.json').write_text(json.dumps({'cells':len(cells),'pivot':[AX,AY],'clips':CLIPS,'bounds':bounds,'strike_helmet_centres':heads},indent=2))
    preview=np.zeros((len(poses)*S,8*S,3),np.uint8);preview[:]=[65,60,47]
    for j,c in enumerate(images):x=j%8*S;y=j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    native.png(SRC/'tranes-all-poses.png',preview)
    print('Tranes',len(cells),'registered native cells',flush=True)

if __name__=='__main__':bake()
