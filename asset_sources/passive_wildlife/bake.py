"""Original model-derived European hare and red deer native wildlife.
Run blender -b --python asset_sources/passive_wildlife/bake.py.
"""
import math, pathlib, sys, json, importlib.util, numpy as np
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'passive_wildlife'
sys.path.insert(0,str(ROOT/'asset_sources'/'woodland_beasts'))
import bake as native
# Reuse the authored equine four-beat hoof trajectory and fixed-length
# two-bone IK, not the horse mesh or pixels. The hind joint retains the
# cervid haunch/stifle/hock geometry and proportions.
_horse_spec=importlib.util.spec_from_file_location('horse_kinematics',ROOT/'asset_sources'/'horse'/'bake.py')
horse=importlib.util.module_from_spec(_horse_spec)
_horse_spec.loader.exec_module(horse)
V=native.V
CLIPS={'Idle':6,'Run':12}
def clips(kind):
    return {**CLIPS,**({"Charge":18} if kind=="stag" else {}),
            **({"Idle Dig":10,"Idle Alert":10} if kind=="hare" else {"Idle Paw":10})}
def base_count(kind):return 36 if kind=="stag" else 18
native.SRC=SRC
native.MATS={
 'fur':(121,94,65),'side':(127,101,70),'rump':(115,91,67),'chest':(106,83,59),
 'belly':(166,143,111),'inner':(118,81,59),'hoof':(48,42,37),
 'nose':(52,43,35),'eye':(38,28,21),'tusk':(160,139,103),
 'ear_tip':(46,39,33),'mane':(89,68,46), 'tail':(175,153,119)
}
def rig(kind,clip,i):
    hare=kind=='hare'; stag=kind=='stag'; running=clip=='Run'
    charging=clip=='Charge'
    t=i/clips(kind)[clip]; a=t*2*pi
    # Brief planted warning, then a four-beat gallop cycle beneath a
    # head-down rack, followed by a planted brake and head recovery.
    attack_run=charging and 4<=i<=12
    if charging:
        t=((i-4)/8.)%1. if attack_run else 0.
        a=t*2*pi
    gait=running or attack_run
    b=.22*sin(a)
    if running:b=(1.1 if hare else .7)*sin(a-0.8)+(1.9 if hare else 1.2)
    if not hare and gait:b=.35+.55*sin(a+1.1)+1.2*max(0.,cos(a+.52))**8
    if hare and running:b=[0,.2,.4,1.9,3.8,4.2,3.6,2.4,1.0,.2,0.,0.][i]
    alert=clip=='Idle Alert'
    dig=clip=='Idle Dig'
    paw=clip=='Idle Paw'
    # Begin and end each idle variation in its ordinary planted stance.
    envelope=[0.,.32,.82,1.,1.,1.,1.,.82,.32,0.][i] if alert or dig or paw else 0.
    if alert or dig or paw:b=0.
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
        E('Torso',P(0,-.5,6.6),(2.15,5.5+stretch,2.48),'fur',8,14)
        E('Haunch',P(0,-4.1,5.5),(2.45,3.8,2.9),'rump',8,14)
        E('Breast',P(0,3.25,6.8),(1.85,2.4,2.30),'side')
        E('Belly',P(0,.15,5.05),(1.6,4.3,1.1),'belly')
        head=P(0,5.6+stretch*.8,9.4)
        T('Neck',P(0,2.9,6.8),head+V((0,-.8,-.4)),1.78,1.22,'side',10)
        E('Head',head,(1.68,2.6,1.74),'side',8,14)
        E('Muzzle',head+V((0,1.72,-.63)),(1.20,1.68,.94),'belly')
        E('Nose',head+V((0,3.0,-.45)),(.64,.44,.48),'nose',5,9)
        E('Short tail',P(0,-7.0,4.8),(.75,1.7,.9),'tail')
        E('Tail top',P(0,-7.1,5.25),(.75,1.60,.56),'ear_tip')
        for s in (-1,1):
            E('Eye '+str(s),head+V((s*1.5,.75,.30)),(.62,.69,.65),'eye',6,10)
            root=head+V((s*.95,-1.05,1.18))
            tilt=(-5.0 if running and 2<=i<=8 else -2.0+1.6*envelope if alert else -1.6)
            tip=root+V((s*(1.55 if alert else 1.20),tilt,8.5 if tilt> -2 else 7.0))
            mid=root.lerp(tip,.64) if hasattr(root,'lerp') else root+(tip-root)*.64
            S('Ear '+str(s),[root,root+(tip-root)*.38,mid,tip],[.84,1.15,.88,.40],'side')
            T('Dark ear tip '+str(s),tip-(tip-root)*.29,tip+V((0,-.1,.18)),.73,.36,'ear_tip')
            T('Ear inside '+str(s),root+V((0,.48,.72)),mid+V((0,.43,.33)),.38,.29,'inner',6)
        for s in (-1,1):
            # Strong long hind feet propel the entire body; fore feet
            # reach first then fold beneath the breast during landing.
            for fore in (False,True):
                key=('fore' if fore else 'hind')+str(s)
                x=s*(1.43 if fore else 1.75); y=3.45 if fore else -4.
                hip=P(x,y,6.8 if fore else 6.0)
                reach=(sin(a+(.7 if fore else -1.6)+s*.23)*4.1 if running else 0.)
                if dig and fore:
                    # Alternating one planted paw, one scraping paw. The
                    # claw reaches then rakes backwards along the ground.
                    reach=envelope*[0.,2.8,1.7,-.9,-1.6,0.,2.8,1.7,-.9,0.][(i+(0 if s==1 else 4))%10]
                lift=max(0.,b*.7+sin(a+(1.3 if fore else -.8))*1.6) if running else 0.
                if dig and fore:lift=envelope*([0.,1.4,.15,0.,0.,0.,1.4,.15,0.,0.][(i+(0 if s==1 else 4))%10])
                foot=V((x,y+reach+(.7 if fore else 1.4),.58+lift))
                if alert and fore:
                    # Tuck paws under chest before the body is raised;
                    # articulated upper body rotates as one posture.
                    foot=foot*(1.-envelope)+P(x,y+1.2,4.1)*envelope
                knee=(hip+foot)*.5+V((s*.20,-1.15 if fore else 1.25,1.0 if not fore else .15))
                hock=knee*.3+foot*.7+V((0,-.7 if not fore else 0,.2))
                E(key+' joint',hip,(.93 if fore else 1.55,1.15 if fore else 2.15,1.25 if fore else 1.7),'fur',7,10)
                T(key+' thigh',hip,knee,.65 if fore else 1.25,.55 if fore else .82,'fur')
                T(key+' shin',knee,hock,.53 if fore else .80,.45 if fore else .53,'side')
                T(key+' ankle',hock,foot,.43,.49,'side')
                E(key+' foot',foot+V((0,.66 if fore else .95,0)),(.54,1.15 if fore else 2.45,.60),'side',6,10)
        if alert:
            # Sit up over the long, planted hind feet (do not rotate
            # whole sprite or raise it off the ground). Head stays looking
            # forward; tall ears keep their upright world orientation.
            pivot=P(0,-4.,5.55)
            theta=math.radians(65)*envelope
            c,ss=cos(theta),sin(theta)
            mat=np.array([[1.,0.,0.],[0.,c,-ss],[0.,ss,c]])
            lifted=(head-pivot)@mat.T+pivot
            head_diff=lifted-head
            for name,(v,f,m) in list(parts.items()):
                if name.startswith(('Head','Muzzle','Nose','Eye','Ear','Dark ear tip')):
                    parts[name]=(v+head_diff,f,m)
                elif name.startswith(('Torso','Breast','Belly','Neck','fore')):
                    parts[name]=((v-pivot)@mat.T+pivot,f,m)
        if dig:
            # Lower chest/head toward the scrape, preserving the hind
            # foot ground plane and moving only the forward silhouette.
            for name,(v,f,m) in list(parts.items()):
                if name.startswith(('Head','Muzzle','Nose','Eye','Ear','Dark ear tip','Breast','Neck')):
                    parts[name]=(v+V((0,0,-1.8*envelope)),f,m)
    else:
        size=1.10 if stag else 1.
        pitch=.055*sin(a+1.) if gait else 0.
        def D(x,y,z):return P(x*size,y*size,(z+pitch*y)*size)
        def DE(name,x,y,z,scale,mat,lat=8,n=14):
            E(name,D(x,y,z),tuple(c*size for c in scale),mat,lat,n)
        DE('Body',0,-1.,18.5,(4.15,10.6,5.05),'fur',10,20)
        DE('Rump',0,-8.4,18.3,(4.25,5.8,5.2),'rump')
        DE('Chest',0,7.1,18.7,(4.05,5.65,5.6),'chest')
        DE('Belly',0,-2.,15.4,(3.4,6.1,1.8),'belly')
        DE('Pale rump patch',0,-12.1,18.1,(2.75,1.65,2.95),'tail')
        DE('Short tail',0,-13.6,19.5,(1.0,1.5,1.22),'rump')
        nod=-.85*sin(a+.7) if gait else .35*sin(a)
        neck_base=D(0,7.5,21)
        head=D(0,12.7+nod+(1.0 if gait else 0.),28.5+nod*.55-(.6 if gait else 0.))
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
        if charging:
            # Neck/head/ear/antler geometry is reoriented together around
            # the shoulder, not flattened into a sprite rotation. The
            # tip of the rack now points forward and down the charge ray.
            dip=[0,.18,.48,.83,1.,1.,1.,1.,1.,1.,1.,1.,1.,.90,.64,.34,.12,0.][i]
            theta=-math.radians(103)*dip
            c,ss=cos(theta),sin(theta)
            transform=np.array([[1.,0.,0.],[0.,c,-ss],[0.,ss,c]])
            for name in tuple(parts):
                if name.startswith(('Neck','Throat','Head','Long muzzle','Nose','Lower lip','Eye','Ear','Antler')):
                    v,f,m=parts[name]
                    parts[name]=((v-neck_base)@transform.T+neck_base,f,m)
        for s in (-1,1):
            for fore in (False,True):
                key=('fore' if fore else 'hind')+str(s)
                x=s*(2.45 if fore else 2.65)*size;y=(6.8 if fore else -8.5)*size
                hip=V((x,y,19.1*size+b+pitch*y))
                if gait:
                    delay=(.36 if s==-1 else .50) if fore else (0. if s==-1 else .14)
                    reach,lift,_=horse.stride(t,delay,True,fore)
                    # Cervids have a shorter torso but equivalent long
                    # slender distal limbs. Reuse the four-beat timing;
                    # tune length/reach to this model's actual joints.
                    # Match the ordinary run's planted hoof sweep to
                    # actual travel distance over its stance fraction.
                    # A full ±reach excursion is four world units per
                    # native model unit (two texels, two world units each).
                    # Charge uses its faster actual drive cycle instead.
                    speed=185. if attack_run else 143. if stag else 146.
                    period=(.70*8/12.) if attack_run else 2*pi/(8.4*1.5)
                    span=.33 if fore else .35
                    reach*=speed*period*span/4./(6.9 if fore else 7.6)
                    lift*=.88*size
                    foot=V((x,y+reach,.74*size+lift))
                    if fore:
                        k,foot=horse.ik(hip,foot,10.05*size,10.15*size,1)
                        # Short fetlock between narrow fore cannon and hoof.
                        hock=foot*.88+k*.12
                    else:
                        k=hip+V((0,3.8*size+reach*.28,-6.8*size))
                        hock,foot=horse.ik(k,foot,6.6*size,8.5*size,-1)
                    if lift==0.:assert abs(foot[2]-.74*size)<.08,(kind,clip,i,key,foot)
                else:
                    # Preserve the accepted Idle silhouette. During the
                    # planted charge windup and brake, the feet remain
                    # anchored while the neck lowers physically.
                    foot=V((x,y,.74*size))
                    k=hip*.47+foot*.53+V((0,-1.05 if fore else 3.2,1.0 if not fore else .4))*size
                    hock=k*.33+foot*.67+V((0,.55 if fore else -2.35,.35))*size
                if paw and fore and s==1:
                    # Single forehoof, with all other feet anchored.
                    reach=[0.,1.8,4.4,5.5,1.4,-2.6,-4.0,-2.4,-.8,0.][i]*size
                    lift=[0.,3.4,5.8,2.1,.25,.0,.0,1.4,.6,0.][i]*size
                    foot=V((x,y+reach,.74*size+lift))
                    solved,foot=horse.ik(hip,foot,10.05*size,10.15*size,1)
                    k=k*(1.-envelope)+solved*envelope
                    hock=hock*(1.-envelope)+(foot*.88+solved*.12)*envelope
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
    native.MATS['eye']=(113,77,39) if kind=='hare' else (38,28,21)
    motion=clips(kind);native.CLIPS=motion
    poses=[(clip,i,rig(kind,clip,i)) for clip,n in motion.items() for i in range(n)]
    native.make_blend(poses,kind)
    cols=16;rows=math.ceil(len(poses)*8/cols)
    atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
    # The approved rest geometry is unchanged. Preserve existing rest
    # pigment/finish/palette exactly where cross-platform roundoff occurs.
    old_idle={}
    for suffix in ('','_spec','_palette'):
        path=native.ART/f"{kind}_turn{suffix}.png"
        if kind!='hare' and path.exists():old_idle[suffix]=native.authored_png(path)[:(base_count(kind)//2)*S].copy()
    old_shadow=SRC/f"{kind}-shadow.bin"
    old_idle_tiles=old_shadow.read_bytes()[:base_count(kind)*48*48*4] if kind!='hare' and old_shadow.exists() else None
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
    for suffix,data in [("",atlas),("_spec",spec),("_palette",palette)]:
        if suffix in old_idle:data[:(base_count(kind)//2)*S]=old_idle[suffix]
        native.png(native.ART/f"{kind}_turn{suffix}.png",data)
    if old_idle_tiles is not None:
        for i in range(base_count(kind)):tiles[i]=old_idle_tiles[i*48*48*4:(i+1)*48*48*4]
    for j in range(base_count(kind)*8):images[j]=atlas[j//cols*S:(j//cols+1)*S,j%cols*S:(j%cols+1)*S]
    start=0; spans=[]
    for name,count in motion.items():
        spans.append(f'"{name}": Vector2i({start}, {count})');start+=count
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(spans)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (native.ART/f"{kind}_turn.tres").write_text(meta)
    (SRC/f"{kind}-shadow.bin").write_bytes(b"".join(tiles[:base_count(kind)]))
    (SRC/f"{kind}-idle-shadow.bin").write_bytes(b"".join(tiles[base_count(kind):]))
    (SRC/f"{kind}-shadow.json").write_text(json.dumps({"grid":48,"cell":4,"zmin":-16,"bounds":bboxes[:base_count(kind)]},indent=2))
    (SRC/f"{kind}-idle-shadow.json").write_text(json.dumps({"grid":48,"cell":4,"zmin":-16,"bounds":bboxes[base_count(kind):]},indent=2))
    (SRC/f"{kind}-audit.json").write_text(json.dumps({"cells":len(cells),"pivot":[AX,AY],"clips":motion,"bounds":bounds},indent=2))
    bg=np.array([65,60,47],np.uint8)
    preview=np.zeros((len(poses)*S,8*S,3),np.uint8);preview[:]=bg
    for j,c in enumerate(images):x=j%8*S;y=j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    native.png(SRC/f"{kind}-all-poses.png",preview)
    print(kind,len(cells),"registered cells",bounds[:8],flush=True)

if __name__=="__main__":
    for kind in (("doe","stag") if "--deer-only" in sys.argv else ("hare",) if "--hare-only" in sys.argv else ("hare","doe","stag")):
        bake(kind)
    (SRC/"shadow-manifest.json").write_text(json.dumps(
        [{"id":k,"tiles":f"{k}-shadow.bin","bounds":f"{k}-shadow.json"} for k in ("hare","doe","stag")]+
        [{"id":f"{k}_idle","tiles":f"{k}-idle-shadow.bin","bounds":f"{k}-idle-shadow.json"} for k in ("hare","doe","stag")],indent=2))
