"""Original model-derived European hare and red deer native wildlife.
Run blender -b --python asset_sources/passive_wildlife/bake.py.
"""
import math, pathlib, sys, json, numpy as np
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'passive_wildlife'
sys.path.insert(0,str(ROOT/'asset_sources'/'woodland_beasts'))
import bake as native
V=native.V
CLIPS={'Idle':6,'Run':12}
native.CLIPS=CLIPS
native.SRC=SRC
native.MATS={
 'fur':(121,94,65),'side':(127,101,70),'rump':(115,91,67),'chest':(106,83,59),
 'belly':(166,143,111),'inner':(118,81,59),'hoof':(48,42,37),
 'nose':(52,43,35),'eye':(38,28,21),'tusk':(160,139,103),
 'ear_tip':(61,50,43),'mane':(89,68,46), 'tail':(175,153,119)
}
def rig(kind,clip,i):
    hare=kind=='hare'; stag=kind=='stag'; running=clip=='Run'
    t=i/CLIPS[clip]; a=t*2*pi
    b=.22*sin(a)
    if running:b=(1.1 if hare else .7)*sin(a-0.8)+(1.9 if hare else 1.2)
    if hare and running:b=[0,.2,.4,1.9,3.8,4.2,3.6,2.4,1.0,.2,0.,0.][i]
    parts={}
    def E(name,center,scale,mat,lat=7,n=12):
        v,f=native.ellipsoid(center,scale,lat,n); parts[name]=(v,f,mat)
    def T(name,p,q,r1,r2,mat,n=8):
        v,f=native.tube(p,q,r1,r2,n);parts[name]=(v,f,mat)
    def S(name,points,radii,mat,n=8):
        v,f=native.swept_tube(points,radii,n);parts[name]=(v,f,mat)
    def P(x,y,z):return V((x,y,z+b))
    if hare:
        stretch=(.8 if running else 0)*sin(a)
        E('Torso',P(0,-.7,5.1),(2.55,4.5+stretch,2.65),'fur',8,14)
        E('Haunch',P(0,-3.5,4.55),(2.75,2.95,2.6),'rump',8,14)
        E('Breast',P(0,2.6,5.3),(2.1,2.2,2.55),'side')
        E('Belly',P(0,.15,3.85),(1.85,3.5,1.12),'belly')
        head=P(0,4.6+stretch*.8,7.3)
        E('Head',head,(1.86,2.35,1.98),'side',8,14)
        E('Muzzle',head+V((0,1.45,-.58)),(1.40,1.42,.97),'belly')
        E('Nose',head+V((0,2.46,-.35)),(.78,.44,.53),'nose',5,9)
        E('Short tail',P(0,-6.0,4.4),(.95,1.55,1.15),'tail')
        E('Tail top',P(0,-6.05,5.15),(.81,1.35,.56),'ear_tip')
        for s in (-1,1):
            E('Eye '+str(s),head+V((s*1.72,.8,.42)),(.68,.77,.71),'eye',6,10)
            root=head+V((s*.88,-.75,1.3))
            tilt=(-2.8 if running and 2<=i<=8 else -.95)
            tip=root+V((s*.85,tilt,5.8 if tilt> -2 else 5.0))
            mid=root.lerp(tip,.64) if hasattr(root,'lerp') else root+(tip-root)*.64
            S('Ear '+str(s),[root,root+(tip-root)*.38,mid,tip],[.87,1.08,.85,.39],'side')
            T('Dark ear tip '+str(s),tip-(tip-root)*.22,tip+V((0,-.1,.18)),.61,.25,'ear_tip')
            T('Ear inside '+str(s),root+V((0,.48,.72)),mid+V((0,.43,.33)),.38,.29,'inner',6)
        for s in (-1,1):
            # Strong long hind feet propel the entire body; fore feet
            # reach first then fold beneath the breast during landing.
            for fore in (False,True):
                key=('fore' if fore else 'hind')+str(s)
                x=s*(1.55 if fore else 1.8); y=2.7 if fore else -3.4
                hip=P(x,y,5.3 if fore else 5.0)
                reach=(sin(a+(.7 if fore else -1.6)+s*.23)*3.2 if running else 0.)
                lift=max(0.,b*.7+sin(a+(1.3 if fore else -.8))*1.6) if running else 0.
                foot=V((x,y+reach+(.7 if fore else 1.4),.58+lift))
                knee=(hip+foot)*.5+V((s*.20,-1.15 if fore else 1.25,1.0 if not fore else .15))
                hock=knee*.3+foot*.7+V((0,-.7 if not fore else 0,.2))
                E(key+' joint',hip,(.93 if fore else 1.55,1.15 if fore else 2.15,1.25 if fore else 1.7),'fur',7,10)
                T(key+' thigh',hip,knee,.65 if fore else 1.25,.55 if fore else .82,'fur')
                T(key+' shin',knee,hock,.53 if fore else .80,.45 if fore else .53,'side')
                T(key+' ankle',hock,foot,.43,.49,'side')
                E(key+' foot',foot+V((0,.66 if fore else .95,0)),(.63,1.0 if fore else 1.8,.60),'side',6,10)
    else:
        size=1.10 if stag else 1.
        def D(x,y,z):return P(x*size,y*size,z*size)
        def DE(name,x,y,z,scale,mat,lat=8,n=14):
            E(name,D(x,y,z),tuple(c*size for c in scale),mat,lat,n)
        DE('Body',0,-1.,18.5,(4.15,10.6,5.05),'fur',10,20)
        DE('Rump',0,-8.4,18.3,(4.25,5.8,5.2),'rump')
        DE('Chest',0,7.1,18.7,(4.05,5.65,5.6),'chest')
        DE('Belly',0,-2.,15.4,(3.4,6.1,1.8),'belly')
        DE('Pale rump patch',0,-12.1,18.1,(2.75,1.65,2.95),'tail')
        DE('Short tail',0,-13.6,19.5,(1.0,1.5,1.22),'rump')
        nod=.35*sin(a+(1.2 if running else 0))
        neck_base=D(0,7.5,21)
        head=D(0,12.7+nod,28.5+nod*.5)
        T('Neck',neck_base,head+V((0,-.9,-1.4)),(3.75 if stag else 3.1)*size,(2.45 if stag else 2.05)*size,'mane' if stag else 'side',12)
        E('Throat',D(0,10.5,23.2), (1.95*size,2.8*size,3.5*size),'chest')
        E('Head',head,(2.25*size,3.2*size,2.6*size),'side',8,16)
        E('Long muzzle',head+V((0,2.55,-.9))*size,(1.58*size,2.2*size,1.40*size),'side')
        E('Nose',head+V((0,4.05,-.75))*size,(1.43*size,.86*size,.75*size),'nose',5,10)
        E('Lower lip',head+V((0,3,-1.55))*size,(1.2*size,1.67*size,.68*size),'belly')
        for s in (-1,1):
            E('Eye '+str(s),head+V((s*1.98,1.0,.40))*size,(.65,.71,.67),'eye',6,10)
            root=head+V((s*1.55,-.75,1.15))*size
            tip=root+V((s*3.1,-1.45,2.8))*size
            S('Ear '+str(s),[root,root+(tip-root)*.45,tip],[.65,1.08,.29],'side',8)
            T('Ear lining '+str(s),root+V((0,.28,.3)),root+(tip-root)*.68+V((0,.34,.15)),.41,.56,'inner')
            if stag:
                # The red-deer rack sweeps out and back from the brow,
                # with brow tine and distinct branching upper crown.
                r=head+V((s*1.25,-.2,2.18))*size
                main=[r,r+V((s*.75,-.7,2.85)),r+V((s*2.7,-1.85,5.25)),r+V((s*4.6,-3.4,7.85)),r+V((s*6.6,-4.95,10.65))]
                S('Antler beam '+str(s),main,[1.13,.97,.87,.75,.32],'tusk',8)
                for k,root_idx,off in [(0,1,(s*.75,3.4,3.5)),(1,2,(s*2.10,1.7,3.65)),(2,3,(s*2.35,-.3,3.2))]:
                    q=main[root_idx];end=q+V(off)
                    S('Antler tine '+str(s)+' '+str(k),[q,q+(end-q)*.56,end],[.80,.65,.26],'tusk',8)
        for s in (-1,1):
            for fore in (False,True):
                key=('fore' if fore else 'hind')+str(s)
                x=s*(2.45 if fore else 2.65)*size;y=(6.8 if fore else -8.5)*size
                hip=V((x,y,19.1*size+b))
                angle=a+(0 if fore else pi*.95)+s*.47
                reach=6.*sin(angle)*size if running else 0.
                lift=max(0.,(-cos(angle)-.1)*5.1)*size if running else 0.
                foot=V((x,y+reach,(.74+lift)*size))
                # True ungulate leg silhouette: large hind haunch and
                # forward stifle/backward hock, narrower fore cannon.
                k=hip*.47+foot*.53+V((0,-1.05 if fore else 3.2,1.0 if not fore else .4))*size
                hock=k*.33+foot*.67+V((0,.55 if fore else -2.35,.35))*size
                thickness=1.35 if fore else 2.0
                E(key+' joint',hip,(thickness*size,thickness*1.45*size,thickness*1.9*size),'fur',7,12)
                T(key+' thigh',hip,k,thickness*size,.91*size,'fur')
                E(key+' joint knee',k,(.9*size,.94*size,.99*size),'side',6,10)
                T(key+' shin',k,hock,.92*size,.70*size,'side')
                T(key+' cannon',hock,foot,.71*size,.68*size,'chest')
                for ix in (-1,1):
                    E(key+' cloven '+str(ix),foot+V((ix*.36,.36,0))*size,(.49*size,.91*size,.72*size),'hoof',6,10)
    return parts

def bake(kind):
    S=56 if kind=="hare" else 96 if kind=="stag" else 80
    AX,AY=S//2,40 if kind=="hare" else 72 if kind=="stag" else 57
    native.S,native.AX,native.AY=S,AX,AY
    poses=[(clip,i,rig(kind,clip,i)) for clip,n in CLIPS.items() for i in range(n)]
    native.make_blend(poses,kind)
    cols=16;rows=math.ceil(len(poses)*8/cols)
    atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
    cells=[]; anchors=[]; bounds=[];tiles=[];bboxes=[];images=[]
    for clip,frame,parts in poses:
        tile,bb=native.voxel(native.geo(parts));tiles.append(tile.tobytes());bboxes.append(bb)
        for h in range(8):
            c,m,p=native.raster(parts,h);j=len(cells);x=j%cols*S;y=j//cols*S
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
            cells.append(f"Rect2i({x}, {y}, {S}, {S})");anchors.extend([str(AX),str(AY)])
            yy,xx=np.where(c[:,:,3]>0);bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            assert min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(kind,bounds[-1])
            assert np.array_equal(c[:,:,3],m[:,:,3])
            images.append(c)
    for suffix,data in [("",atlas),("_spec",spec),("_palette",palette)]:native.png(native.ART/f"{kind}_turn{suffix}.png",data)
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {"Idle": Vector2i(0, 6), "Run": Vector2i(6, 12)}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (native.ART/f"{kind}_turn.tres").write_text(meta)
    (SRC/f"{kind}-shadow.bin").write_bytes(b"".join(tiles))
    (SRC/f"{kind}-shadow.json").write_text(json.dumps({"grid":48,"cell":4,"zmin":-16,"bounds":bboxes},indent=2))
    (SRC/f"{kind}-audit.json").write_text(json.dumps({"cells":len(cells),"pivot":[AX,AY],"clips":CLIPS,"bounds":bounds},indent=2))
    bg=np.array([65,60,47],np.uint8)
    preview=np.zeros((len(poses)*S,8*S,3),np.uint8);preview[:]=bg
    for j,c in enumerate(images):x=j%8*S;y=j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    native.png(SRC/f"{kind}-all-poses.png",preview)
    print(kind,len(cells),"registered cells",bounds[:8],flush=True)

if __name__=="__main__":
    for kind in ("hare","doe","stag"):
        bake(kind)
    (SRC/"shadow-manifest.json").write_text(json.dumps([{"id":k,"tiles":f"{k}-shadow.bin","bounds":f"{k}-shadow.json"} for k in ("hare","doe","stag")],indent=2))
