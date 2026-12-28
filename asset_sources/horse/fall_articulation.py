"""Weighted equine collapse keyed in original 3D anatomical coordinates.

Horse loses lower-foreleg support, carpi strike first, heavy shoulder/neck fall,
then rump and limbs yield. There is a last small outboard hoof kick and the
mane, tail, bridle and textile settle separately. Body roll is late, around
the barrel at ground height, not a rotation of the standing figure.
"""
import numpy as np
from math import sin,cos,pi
V=lambda a:np.array(a,dtype=float)

def rx(a):return V(((1,0,0),(0,cos(a),-sin(a)),(0,sin(a),cos(a))))
def ry(a):return V(((cos(a),0,sin(a)),(0,1,0),(-sin(a),0,cos(a))))
def rz(a):return V(((cos(a),-sin(a),0),(sin(a),cos(a),0),(0,0,1)))
def endpoint(mesh):
    v=mesh[0]; n=len(v)//2;return v[:n].mean(axis=0),v[n:].mean(axis=0)
def segment(v,a,b,c,d):
    old=b-a;new=d-c;lo=np.linalg.norm(old); ln=np.linalg.norm(new)
    u=old/max(lo,1e-8);w=new/max(ln,1e-8);cross=np.cross(u,w);s=np.linalg.norm(cross);dot=u@w
    if s<1e-7:R=np.eye(3) if dot>0 else 2*np.outer(V((1,0,0)),V((1,0,0)))-np.eye(3)
    else:
        x,y,z=cross;K=V(((0,-z,y),(z,0,-x),(-y,x,0)))
        R=np.eye(3)+K+K@K*((1-dot)/(s*s))
    t=(v-a)@u
    return (v-a-np.outer(t,u))@R.T+np.outer(t/lo,new)+c

class Death:
    def __init__(self,i):
        self.i=i
        # The horse braces at first, then the shoulder loses height
        # sharply, followed a few keys later by the heavy haunches.
        self.front=[0,1.05,3.8,8.4,11.9,13.8,14.4,14.7,14.4,14.8,14.8,14.8][i]
        self.rear=[0,.1,.2,1.4,3.5,6.6,10.3,13.5,14.5,14.7,14.7,14.7][i]
        self.roll=[0,.02,.08,.12,.19,.38,.72,1.11,1.28,1.30,1.30,1.30][i]
        self.shift=[0,.65,1.0,1.4,1.95,2.4,3.3,4.7,5.4,5.5,5.5,5.5][i]
        self.lurch=[0,.5,1.25,2.2,3.3,4.2,4.4,4.5,4.5,4.5,4.5,4.5][i]
        self.fore=[0,.13,.34,.72,.92,1.,1.,1.,1.,1.,1.,1.][i]
        self.hind=[0,0,.03,.13,.34,.61,.8,.93,.97,1.,1.,1.][i]
        self.neck=[0,.1,.2,.39,.61,.85,.96,1.,1.,1.,1.,1.][i]
        self.tail=[0,.06,.12,.23,.38,.53,.78,.9,.98,1.,1.,1.][i]
        # Neck's poll travels on a broad arc down towards the ground.
        # The skull pitches with inertia, then straightens on cheek contact.
        self.head_pitch=[0,.10,-.04,-.30,-.60,-.76,-.88,-1.03,-.74,-.45,-.26,-.26][i]
        self.head_yaw=[0,.03,.10,.12,.15,.18,.22,.33,.40,.44,.44,.44][i]
        self.headR=rz(self.head_yaw)@rx(self.head_pitch)@ry(self.roll*.86)
        self.P=V((0,20.5,34.2));self.N=V((0,9.3,23.7))
        self.N1=self.trunk(self.N)
        # Neck is flexed at its base and poll using ordered key positions.
        # Its lower joint remains on the chest while the muzzle drags later.
        h=V((-.9,13.3,-3.0))
        self.P1=self.trunk(self.P)*(1-self.neck)+(self.N1+h)*self.neck
        self.P1[2]=max(4.5,self.P1[2])
        # Skull and its gear occupy coherent rigid reference transforms.
        self.P1[1]-=1.2*self.neck
        self.P1[2]+=([0,0,0,0,0,0,0,.9,.4,0,0,0][i])
        # Keep the sleeping cheek and muzzle above ground. Head height
        # correction only changes poll; its neck curve follows it.
        muzzle=(V((0,8.4,-7.0)))@self.headR.T+self.P1
        self.P1[2]+=max(0.,2.15-muzzle[2])
    def trunk(self,v):
        v=np.asarray(v);w=np.clip((v[...,1]+12.)/23.,0.,1.)
        p=(v-V((0,0,20.4)))@ry(self.roll).T+V((self.shift,self.lurch,20.4))
        p[...,2]-=self.front*w+self.rear*(1-w)
        return p
    def head(self,v):return (v-self.P)@self.headR.T+self.P1
    def neckmap(self,v):
        v=np.asarray(v)
        w=np.clip(((v[...,1]-9.3)*.07+(v[...,2]-23.7)*.035),0,1)
        w=w*w*(3-2*w)
        trunk=self.trunk(v)
        return trunk*(1-w[...,None])+self.head(v)*w[...,None]
    def tailmap(self,v):
        v=np.asarray(v);p=self.trunk(v)
        w=np.clip((-v[...,1]-15.2)/7.,0,1)
        # Root fixed to rump, tip falls and curves outward.
        p[...,0]-=w*4.7*self.tail
        p[...,1]-=w*1.6*self.tail
        p[...,2]=p[...,2]*(1-w*self.tail)+.55*w*self.tail
        p[...,2]=np.maximum(p[...,2],.1)
        return p
    def bend(self,v,name,gear=False):
        if self.i==0:return v.copy()
        if name.startswith(('Head','Soft muzzle','Eye','Nostril','Ear','Forelock','Cheek leather','Bit ring','Brow rivet','Brow band','Nose band','Hood Head','Shaffron')):
            return self.head(v)
        if name.startswith(('Neck','Mane','Rein','Hood Neck','Crinet')):
            return self.neckmap(v)
        if name.startswith('Tail'):
            return self.tailmap(v)
        p=self.trunk(v)
        if name.startswith(('Cloth','Hem','Stirrup','Pad')):
            # Loose fabric/straps settle against the ground rather than
            # propping up a fallen horse. Preserve their original UVs.
            p[:,2]=np.maximum(p[:,2],.12)
        return p
    def limbs(self,parts):
        old={n:p for n,p in parts.items()}
        def move(n,v):parts[n]=(v,old[n][1],old[n][2])
        for side in (-1,1):
            for fore in (True,False):
                key=('Fore ' if fore else 'Hind ')
                suf=str(side)
                segs=['upper','cannon'] if fore else ['thigh','gaskin','cannon']
                J=[endpoint(old[key+segs[0]+suf])[0]]
                for s in segs:J.append(endpoint(old[key+s+suf])[1])
                A=self.trunk(J[0])
                f=self.fore if fore else self.hind
                root=A
                # Foot remains on the floor, then the free legs fold
                # away from the heavy barrel as it rolls. The upper leg
                # is never transformed with the horse's trunk pixels.
                if fore:
                    target=V((self.shift-(11.6 if side<0 else 7.6),13.1 if side<0 else 6.7,1.05))
                else:target=V((self.shift-(13.1 if side<0 else 8.3),-15.2 if side<0 else -8.7,1.05))
                # One far hoof kicks involuntarily during the impact.
                if side<0 and self.i in (7,8,9):
                    target[2]+={7:1.75,8:2.9,9:.55}[self.i]
                    target[1]+=(1.1 if fore else -1.6)
                D=J[-1]*(1-f)+target*f
                D[1]+=(1.8*sin(pi*min(1,self.i/6)) if fore else 0)
                if fore:
                    # Carpus lands on the ground ahead of the chest while
                    # the cannon folds back underneath; use the actual IK
                    # bend direction early, then allow sideways relaxation.
                    C=A+V(((D[0]-A[0])*.57,6.2*f,-(9.2*(1-f)+3.2*f)))
                    C[2]=max(1.25,C[2])
                    out=[A,C,D]
                    joints=['carpus','fetlock','hoof']
                else:
                    S=A+V(((D[0]-A[0])*.38,3.9*(1-f)+4.8*f,-(7.5*(1-f)+1.4*f)))
                    H=D+V(((A[0]-D[0])*.48,-3.6*(1-f)-6.4*f,6.1*(1-f)+1.65*f))
                    S[2]=max(1.6,S[2]);H[2]=max(1.16,H[2])
                    out=[A,S,H,D];joints=['stifle','hock','fetlock','hoof']
                # Exact shared endpoints keep all lower leg plates joined.
                for k,s in enumerate(segs):
                    n=key+s+suf;move(n,segment(old[n][0],J[k],J[k+1],out[k],out[k+1]))
                for k,s in enumerate(joints):
                    n=key+s+suf;v=old[n][0]
                    j=min(k+1,len(J)-1);p=out[j]
                    R=rx((-.65 if fore else .56)*f)@ry(self.roll*.7)
                    move(n,(v-J[j])@R.T+p)
        return parts
