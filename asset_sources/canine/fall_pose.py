"""Articulated canine defeat keys in anatomical coordinates (pre-breed scale).

The feet/forelimbs, ribcage, pelvis, muzzle, ears and tail are independently
posed. A wolf loses the supporting forelimbs before rolling over its shoulder;
a domestic dog first folds its haunches and then sinks sternally, curling its
head and rear limbs. The final body has no active muscle support.
"""
import numpy as np
from math import sin, cos, pi
V=lambda a: np.array(a,dtype=float)

def rx(a): return V(((1,0,0),(0,cos(a),-sin(a)),(0,sin(a),cos(a))))
def ry(a): return V(((cos(a),0,sin(a)),(0,1,0),(-sin(a),0,cos(a))))
def rz(a): return V(((cos(a),-sin(a),0),(sin(a),cos(a),0),(0,0,1)))
def endpoint(mesh,n):return (mesh[0][:n].mean(axis=0),mesh[0][n:2*n].mean(axis=0))

def stretch_segment(v,a,b,c,d):
    """Rigid radial section, axial length adjusted to the connected joints."""
    old=b-a; new=d-c
    lo=np.linalg.norm(old); ln=np.linalg.norm(new)
    u=old/max(lo,1e-8); w=new/max(ln,1e-8)
    cross=np.cross(u,w); s=np.linalg.norm(cross); dot=u@w
    if s<1e-7:
        R=np.eye(3) if dot>0 else 2*np.outer(V((1,0,0)),V((1,0,0)))-np.eye(3)
    else:
        x,y,z=cross; K=V(((0,-z,y),(z,0,-x),(-y,x,0)))
        R=np.eye(3)+K+K@K*((1-dot)/(s*s))
    t=(v-a)@u
    return (v-a-np.outer(t,u))@R.T+np.outer(t/lo,new)+c

def pose(parts,i,dog):
    if i==0:return parts
    if dog:
        # Rear gives way first; chest supported by extended front paws until
        # key 3. As the dog settles, the head turns and the ears/tail lag.
        front=[0,.6,1.9,5.9,9.3,10.2,10.55,10.55][i]
        rear=[0,3.9,7.8,9.9,10.65,10.8,10.8,10.8][i]
        roll=[0,.05,.12,.14,.26,.39,.45,.45][i]
        sway=[0,-.9,-1.3,-1.1,-.8,.1,.4,.4][i]
        lurch=[0,-.6,-.9,-.35,.8,1.1,1.2,1.2][i]
        droop=[0,-.12,-.20,-.44,-.58,-.38,-.16,-.16][i]
        yaw=[0,.08,.20,.25,.42,.65,.69,.69][i]
        h_lift=[0,1.0,1.2,.6,-1.8,-3.0,-3.7,-3.7][i]
        front_fold=[0,.06,.12,.46,.85,.98,1,1][i]
        hind_fold=[0,.40,.80,.98,1,1,1,1][i]
        tail_drop=[0,.10,.35,.60,.82,1,1,1][i]
    else:
        # Wolf stumbles on one forepaw, drops his muzzle and finally rolls
        # over a shoulder. The outboard legs kick once, then relax.
        front=[0,1.3,4.7,8.9,10.25,10.8,10.7,10.8][i]
        rear=[0,.15,1.3,3.8,8.5,10.1,10.0,10.1][i]
        roll=[0,.06,.17,.29,.62,1.10,1.23,1.23][i]
        sway=[0,.7,1.4,1.7,2.1,3.5,3.8,3.8][i]
        lurch=[0,.65,1.6,2.4,2.6,2.6,2.6,2.6][i]
        droop=[0,.18,-.21,-.65,-.78,-.60,-.28,-.28][i]
        yaw=[0,-.1,-.13,-.08,-.13,-.30,-.33,-.33][i]
        h_lift=[0,1.0,.4,-.9,-2.2,-4.0,-4.8,-4.8][i]
        front_fold=[0,.18,.58,.90,1,1,1,1][i]
        hind_fold=[0,.04,.16,.34,.81,.95,1,1][i]
        tail_drop=[0,.08,.27,.54,.79,.92,1,1][i]
    # The torso bends between two weight-bearing girdles. Roll is centred
    # at the ribcage, not the sprite origin; the floor is a separate concern.
    def trunk(v):
        v=np.asarray(v)
        w=np.clip((v[...,1]+8.)/15.,0.,1.)
        p=v-V((0,0,15.2))
        r=p@ry(roll).T+V((sway,lurch,15.2))
        r[...,2]-=(rear*(1-w)+front*w)
        return r
    def move(n,verts):parts[n]=(verts,parts[n][1],parts[n][2])
    old={n:p for n,p in parts.items()}
    for n in ('body','saddle','belly'):
        move(n,trunk(old[n][0]))
    # Explicit anatomical chains: adjoining segments share endpoints,
    # shaft thickness stays constant, paw and skull rotate at their joints.
    for side in (-1,1):
        for fore in (False,True):
            key=('L' if side<0 else 'R')+('fore' if fore else 'hind')
            segs=[' upper',' lower',' pastern'] if fore else [' thigh',' shin',' metatarsal']
            a,b=endpoint(old[key+segs[0]],8)
            _,c=endpoint(old[key+segs[1]],8)
            _,d=endpoint(old[key+segs[2]],8)
            A=trunk(a)
            f=front_fold if fore else hind_fold
            # One wolf forepaw slips forward before the chest hits. Dog
            # carpi instead stretch out in its initial supported sprawl.
            slip=(1.9*(1 if side<0 else .30)*sin(pi*min(1,i/4))) if not dog and fore else (.8*sin(pi*min(1,i/5)) if fore else 0)
            if dog:
                if fore: target=[side*4.0,12.7,1.0]
                else: target=[side*4.2,-5.7,1.0]
            else:
                if fore:target=[sway-3.1+(side+1)*1.6,7.1+side*.65,1.0+(side<0 and i==5)*1.65]
                else:target=[sway-3.9+(side+1)*1.6,-10.9+side*.85,1.0+(side<0 and i==6)*1.2]
            D=d*(1-f)+V(target)*f;D[1]+=slip
            # Elbow/humerus bend rearward; carpus then bends frontward.
            # Hind stifle bends forward and hock folds back. Distal toes
            # arrive at their resting position later than the shoulder.
            if fore:
                B=A+V(((D[0]-A[0])*.25,-3.9*f-1.42*(1-f),-(6.4*(1-f)+.95*f)))
                C=D+V(((A[0]-D[0])*.20,-.7*(1-f)-2.9*f,1.95*(1-f)+1.4*f))
            else:
                B=A+V(((D[0]-A[0])*.32,3.0*(1-f)+3.6*f,-(4.85*(1-f)+1.0*f)))
                C=D+V(((A[0]-D[0])*.38,-2.9*(1-f)-3.4*f,4.6*(1-f)+1.5*f))
            # The near-side elbow contacts the ground before the far limb.
            B[2]=max(1.05,B[2]);C[2]=max(1.1,C[2])
            for n,p,q,r,s in zip(segs,[a,b,c],[b,c,d],[A,B,C],[B,C,D]):
                move(key+n,stretch_segment(old[key+n][0],p,q,r,s))
            # Relaxed paws tip onto their side, toes curling at the final
            # joint rather than moving as a disconnected sprite stamp.
            paw=old[key+' paw'][0]
            bend=rx((-.25 if fore else .48)*f)@ry((roll*.6 if not dog else side*.22*f))
            move(key+' paw',(paw-d)@bend.T+D)
    # Head pitches at the cervical joint. Its trajectory is not bound to
    # the roll of the barrel: it continues downward after chest contact.
    head=V((0,11.9,21.0)); neck=V((0,7.3,17.8))
    N=trunk(neck)
    H=trunk(head)+V(((-.6 if dog else -1.65)*front_fold,1.2*front_fold,h_lift))
    H[2]=max(3.4 if dog else 3.7,H[2])
    headR=rz(yaw)@rx(droop)@ry(roll*.52)
    # Place the nose above the ground independently of the ears/poll.
    head_names=[n for n in old if n not in ('body','saddle','belly','neck') and not n.startswith(('Lfore','Rfore','Lhind','Rhind','tail','ruff tuft'))]
    trial=[(old[n][0]-head)@headR.T+H for n in head_names]
    H[2]+=max(0.,.20-min(v[:,2].min() for v in trial))
    a,b=endpoint(old['neck'],12)
    B=(b-head)@headR.T+H
    move('neck',stretch_segment(old['neck'][0],a,b,N,B))
    for n in head_names:
        v=old[n][0]
        if n.startswith('ear'):
            # Fold each ear back progressively as the head relaxes.
            center=v[:len(v)//2].mean(axis=0)
            v=(v-center)@rx((.35 if dog else -.62)*front_fold).T+center
        if n.startswith('eye') and i>=5:
            center=v.mean(axis=0);v=center+(v-center)*V((.15,.15,.1));v[:,0]-=.75*np.sign(center[0])
        move(n,(v-head)@headR.T+H)
    for n in old:
        if n.startswith('ruff tuft'):move(n,trunk(old[n][0]))
    # Flexible distal tail keeps segments tapered and joined, settles last.
    tail=[endpoint(old['tail0'],8)[0]]
    tail.extend(endpoint(old['tail'+str(j)],8)[1] for j in range(3))
    transformed=[trunk(tail[0])]
    for j in range(1,4):
        p=trunk(tail[j]); p[0]+=(-j*1.7 if dog else -j*.9)*tail_drop
        p[1]+=((.8*j*j) if dog else -.15*j)*tail_drop
        p[2]=(1-tail_drop)*p[2]+tail_drop*(1.9 if j<3 else .65)
        if i==6 and not dog:p[2]+=.35*j
        transformed.append(p)
    for j in range(3):
        n='tail'+str(j);move(n,stretch_segment(old[n][0],tail[j],tail[j+1],transformed[j],transformed[j+1]))
    # Preserve planted feet across the sequence; only settle penetrations,
    # never lift the animal by forcing the longest relaxed toe to origin.
    low=min(p[0][:,2].min() for p in parts.values())
    if low<0:
        for n,(v,f,m) in list(parts.items()):parts[n]=(v+V((0,0,-low)),f,m)
    return parts
