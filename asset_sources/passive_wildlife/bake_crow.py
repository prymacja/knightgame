"""Model-derived black raven plumage: native 2-world-unit orthographic pixels.
Run blender -b --python asset_sources/passive_wildlife/bake_crow.py.
All pigment, finish, palette, masks and physical shadow poses share the
same original articulated mesh; no photographs or scaled sprites.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from math import sin, cos, pi
ROOT=Path(__file__).resolve().parents[2]
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT/'asset_sources'/'woodland_beasts'))
import bake as native

V=native.V
S,AX,AY=56,28,40
CLIPS={'Idle':6,'Peck':12,'Fly':16}
native.SRC=SRC
native.S,native.AX,native.AY=S,AX,AY
native.CLIPS=CLIPS
# Common ravens are black throughout, including bill, legs and eyes.
# Keep the tiny top-left covert/feather planes just visible as restrained
# charcoal, not blue-gray plumage. The underside is almost absorbing black.
# Anatomy references (no photo pixels used):
# https://www.allaboutbirds.org/guide/Common_Raven/id
# https://www.fws.gov/media/common-raven-sidejpg
# https://www.rspb.org.uk/birds-and-wildlife/raven
native.MATS={
 'back':(20,22,24),'breast':(13,14,15),'head':(19,20,22),
 'coverts':(31,33,35),'flight':(13,15,17),'secondary':(20,22,24),
 'shaft':(34,36,38),'bill':(22,24,25),'bill_lower':(16,18,19),
 'hoof':(21,20,19),'eye':(29,29,28),
}

def part(name,v,f,m,parts):parts[name]=(np.array(v),f,m)
def smooth(t):return t*t*(3-2*t)
def flight_pose(i):
    # Four takeoff, eight repeatable beats, four landing frames.
    # The repeat endpoints store the same fold/phase as their neighbors.
    if i<4:return smooth(i/4.),(i/4.)*2*pi
    if i<12:return 1.,((i-4)/8.)*2*pi
    return smooth((15-i)/4.),((i-12)/4.)*2*pi

def pose(clip,i):
    parts={}
    f,phase=flight_pose(i) if clip=='Fly' else (0.,0.)
    peck=([0,.12,.37,.73,.96,1.,.95,.68,.38,.16,.03,0][i] if clip=='Peck' else 0.)
    bob=.0 if clip!='Idle' else .22*sin(2*pi*i/6.)
    # Feathered hip, chest and body pitch; a resting raven's tail trails
    # low behind its shoulders, not a round pigeon silhouette.
    altitude=(7.1+.65*cos(phase))*f
    pitch=-.22*peck-.16*f
    def P(x,y,z):
        Y=y*cos(pitch)-z*sin(pitch)
        Z=y*sin(pitch)+z*cos(pitch)
        return V((x,Y,Z+altitude+bob))
    def E(name,center,scale,m,lat=7,n=12):
        v,faces=native.ellipsoid(center,scale,lat,n)
        part(name,v,faces,m,parts)
    def T(name,a,b,r1,r2,m,n=8):
        v,faces=native.tube(a,b,r1,r2,n)
        part(name,v,faces,m,parts)
    def feather(name,base,tip,width,m,up=None):
        # Tapered slightly cupped feather with a distinct narrow distal tip.
        axis=tip-base
        n=axis/np.linalg.norm(axis)
        ref=V((0,0,1)) if up is None else up
        side=np.cross(n,ref)
        if np.linalg.norm(side)<.05:side=np.cross(n,V((1,0,0)))
        side/=np.linalg.norm(side)
        normal=np.cross(side,n);normal/=np.linalg.norm(normal)
        q=base+axis*.22;r=base+axis*.75
        v=[base,q+side*width*.85,r+side*width,tip,r-side*width,q-side*width*.85,
           base+axis*.45+normal*.23]
        part(name,v,[(j,(j+1)%6,6) for j in range(6)],m,parts)
    E('Breast',P(0,1.3,4.0),(2.15,3.55,2.4),'breast',9,14)
    E('Back',P(0,-1.7,4.6),(2.12,3.55,1.95),'back',9,14)
    E('Rump',P(0,-3.3,3.65),(1.6,1.85,1.35),'back')
    # Neck compresses and reaches forward above the planted feet to peck.
    H=P(0,3.0+2.9*peck,8.1-4.9*peck)
    # The curved bill still pecks the ground: let the head stop just
    # above its contact plane rather than forcing the hooked tip through
    # the floor or straightening the bill at full contact.
    tip_z=-2.95-.24*peck
    H[2]+=max(0.,.08-(H[2]-.12+tip_z))
    T('Neck',P(0,1.7,5.0),H+V((0,-.52,-.30)),1.54,1.28,'breast')
    E('Head',H,(1.57,1.95,1.63),'head',9,14)
    # Raven's heavy knife-like bill: a substantial root, gently rounded
    # upper dorsal ridge and a curved distal third which droops into
    # the pointed tip, like the photographed common raven. The bill
    # is longer than the small cranium but not a raptor's hooked beak.
    # Closed upper and lower halves share a common bowed seam, avoiding
    # any detached one-pixel tip or gap between mandibles.
    base=H+V((0,1.06,-.12))
    length=5.15-.45*peck
    # Independent height progress bends progressively downward rather
    # than merely angling one straight bill. Maintain robust native
    # thickness around the descending upper ridge before the sharp tip.
    rings=[(0.,1.12,.78,.85,0.),(.30,1.02,.76,.66,.04),
           (.61,.78,.63,.40,.19),(.80,.58,.52,.33,.46),
           (.92,.44,.33,.24,.77)]
    verts=[]
    for t,width,top,bottom,drop in rings:
        center=base+V((0,length*t,tip_z*drop))
        verts.extend([center+V((-width,0,0)),center+V((0,0,top)),
                      center+V((width,0,0)),center+V((0,0,-bottom))])
    tip=base+V((0,length,tip_z))
    verts.append(tip)
    upper=[];lower=[]
    for j in range(len(rings)-1):
        a,b=j*4,(j+1)*4
        upper.extend([(a,a+1,b+1,b),(a+1,a+2,b+2,b+1)])
        lower.extend([(a+2,a+3,b+3,b+2),(a+3,a,b,b+3)])
    # Seal the posterior into the head and bring both jaws to a common
    # single pointed native tip. Opposed faces have a subdued black seam.
    a=(len(rings)-1)*4
    tip_idx=len(verts)-1
    upper.extend([(0,2,1),(a,a+1,tip_idx),(a+1,a+2,tip_idx)])
    lower.extend([(0,3,2),(a+2,a+3,tip_idx),(a+3,a,tip_idx)])
    part('Bill upper',verts,upper,'bill',parts)
    part('Bill lower',verts,lower,'bill_lower',parts)
    # A few long pointed throat hackles distinguish the Raven in profile
    # from the smoother crow silhouette, without enlarging the body.
    for j in range(3):
        q=H+V(((j-1)*.70,.30,-1.05))
        tip_hackle=P((j-1)*.73,2.0+1.6*peck,4.35-1.15*peck)
        feather('Throat hackle %d'%j,q,tip_hackle,.42,'breast',V((0,1,0)))
    for sign in (-1,1):
        # Natural muted black eye against feathered head.
        E('Eye '+str(sign),H+V((sign*1.35,.67,.40)),(.40,.48,.42),'eye',6,10)
    # Separate narrow tail feathers make its recognizable straight wedge.
    for j in range(7):
        a=(j-3)/3.
        base=P(a*.65,-3.2,3.8)
        tip=P(a*(1.16+.70*f),-8.6+1.38*abs(a),2.16+.72*f)
        feather('Tail %d'%j,base,tip,.45,'secondary' if j%2==0 else 'flight')
    for sign in (-1,1):
        # Clawed feet with three forward toes and one rear toe. Fold legs
        # and close the toes up against the belly in flight.
        hip=P(sign*.95,-.35,3.45)
        ankle=V((sign*1.03,-.08-.8*f,1.10+altitude+3.0*f))
        foot=V((sign*1.05,.55-1.25*f,.38+altitude+3.2*f))
        T('Thigh '+str(sign),hip,ankle,.65,.31,'breast')
        T('Shank '+str(sign),ankle,foot,.38,.31,'hoof')
        for j in range(4):
            x=(j-1)*.52 if j<3 else 0.
            length=1.48-.24*abs(j-1) if j<3 else -1.02
            toe=foot+V((x*(1.-.7*f),length*(1.-.5*f),-.12+.40*f))
            T('Toe '+str(sign)+str(j),foot,toe,.30,.20,'hoof',6)
        # Three jointed bird wing segments. Distal feathers make a ragged
        # fingered tip; at rest their roots/tips stack flush to the flank.
        flap=cos(phase)
        root=P(sign*1.42,.9,5.12)
        elbow_closed=P(sign*2.00,-.75,4.9)
        wrist_closed=P(sign*1.68,-3.55,4.16)
        elbow_open=P(sign*5.2,.35,5.05+3.8*flap)
        wrist_open=P(sign*8.15,.0,5.15+5.0*flap)
        mix=lambda a,b:a*(1.-f)+b*f
        elbow=mix(elbow_closed,elbow_open)
        wrist=mix(wrist_closed,wrist_open)
        T('Shoulder '+str(sign),root,elbow,.91,.69,'coverts')
        T('Wing wrist '+str(sign),elbow,wrist,.72,.44,'secondary')
        # Secondary feather fan trails from the ulna; primaries extend
        # independently from the wrist to the bird's pointed wingtip.
        wing_up=V((-sign*flap*.48*f,.06,1.))
        for j in range(6):
            t=j/5.
            a=mix(root+(elbow-root)*(.25+.75*t),root+(wrist-root)*(.16+.48*t))
            closed=P(sign*(1.72+.35*sin(t*pi)),-5.45-.9*t,3.00+.36*t)
            spread=P(sign*(3.25+5.05*t),-3.45-.70*t,4.5+(2.1+2.9*t)*flap)
            tip=mix(closed,spread)
            feather('Secondary '+str(sign)+str(j),a,tip,.9,'secondary' if j%2 else 'flight',wing_up)
        for j in range(7):
            t=j/6.
            a=elbow+(wrist-elbow)*(.36+.64*t)
            closed=P(sign*(1.35+.43*sin(t*pi)),-6.5+.37*t,2.58+.45*t)
            spread=P(sign*(8.1+4.1*t),-4.1+3.55*t,5.0+(4.5+2.2*t)*flap)
            tip=mix(closed,spread)
            feather('Primary '+str(sign)+str(j),a,tip,.98-.20*t,'flight' if j%3!=1 else 'secondary',wing_up)
        for j in range(4):
            t=j/3.
            a=root+(elbow-root)*(.25+.70*t)
            tip=mix(P(sign*2.04,-3.3-1.08*t,4.06-.18*t),
                    P(sign*(3.1+4.7*t),-1.65,5.9+(2.+3.0*t)*flap))
            # Upper wing covert geometry gives distinct stepped feathers.
            feather('Covert '+str(sign)+str(j),a,tip,.58,'coverts',wing_up)
    return {name:(v*1.10,faces,mat) for name,(v,faces,mat) in parts.items()}

def bake():
    poses=[(clip,i,pose(clip,i)) for clip,count in CLIPS.items() for i in range(count)]
    native.make_blend(poses,'crow')
    cols=16;rows=math.ceil(len(poses)*8/cols)
    pigment=np.zeros((rows*S,cols*S,4),np.uint8);spec=pigment.copy();palette=pigment.copy()
    cells=[];anchors=[];tiles=[];bounds=[];audit=[];frames=[];solar_frames=[]
    for clip,frame,parts in poses:
        triangles=native.geo(parts)
        tile,box=native.voxel(triangles);tiles.append(tile.tobytes());bounds.append(box)
        # Native-scale solar projection, not the coarser lamp voxel cells.
        # Sample each triangle at half-texel spacing from the same model.
        points=triangles*.5
        steps=np.maximum(1,np.ceil(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2).max(1)/.5).astype(int))
        cells3=[]
        for n in np.unique(steps):
            tris=points[steps==n]
            uv=np.array([(u/n,v/n) for u in range(n+1) for v in range(n+1-u)],np.float32)
            sample=tris[:,0,None,:]+uv[None,:,0,None]*(tris[:,1,None,:]-tris[:,0,None,:])+uv[None,:,1,None]*(tris[:,2,None,:]-tris[:,0,None,:])
            cells3.append(np.floor(sample.reshape(-1,3)+.5).astype(np.int16))
        cells3=np.unique(np.concatenate(cells3),axis=0)
        assert np.all(cells3>=-128) and np.all(cells3<128)
        solar_frames.append((cells3+128).astype(np.uint8).tobytes())
        for heading in range(8):
            c,m,p=native.raster(parts,heading)
            j=len(cells);x,y=j%cols*S,j//cols*S
            pigment[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
            cells.append(f"Rect2i({x}, {y}, {S}, {S})");anchors.extend((str(AX),str(AY)))
            yy,xx=np.where(c[:,:,3]>0)
            assert len(xx)>20 and min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(clip,frame,heading)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            audit.append([clip,frame,heading,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            frames.append(c)
    for suffix,data in [('',pigment),('_spec',spec),('_palette',palette)]:native.png(native.ART/f'crow_turn{suffix}.png',data)
    start=0;spans=[]
    for name,n in CLIPS.items():spans.append(f'"{name}": Vector2i({start}, {n})');start+=n
    (native.ART/'crow_turn.tres').write_text('[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(spans)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n')
    (SRC/'crow-shadow.bin').write_bytes(b''.join(tiles))
    (SRC/'crow-shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bounds},indent=2))
    (SRC/'crow-solar.bin').write_bytes(b''.join(solar_frames))
    (SRC/'crow-solar.json').write_text(json.dumps([len(f) for f in solar_frames]))
    (SRC/'crow-shadow-manifest.json').write_text(json.dumps([{'id':'crow','tiles':'crow-shadow.bin','bounds':'crow-shadow.json'}],indent=2))
    (SRC/'crow-audit.json').write_text(json.dumps({'cells':len(cells),'clips':CLIPS,'pivot':[AX,AY],'bounds':audit},indent=2))
    bg=np.array([85,80,65],np.uint8)
    preview=np.zeros((len(poses)*S,8*S,3),np.uint8);preview[:]=bg
    for j,c in enumerate(frames):
        x,y=j%8*S,j//8*S;mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    native.png(SRC/'crow-all-poses.png',preview)
    print('Crow',len(cells),'connected native eight-heading cells',audit[:8],flush=True)

if __name__=='__main__':bake()
