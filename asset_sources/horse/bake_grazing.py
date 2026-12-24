"""Parked bay horse: realistic grazing and slow four-beat walking.

Reuses the original horse's editable geometry, palette, native renderer,
saddle, 30-degree projection and pixel anchor. Rebuild only these additive
unmounted atlases: blender -b --python asset_sources/horse/bake_grazing.py
"""
import math, pathlib, sys, json
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake as B
import numpy as np
from math import sin,cos,pi
V=B.V
CLIPS={'Graze':4,'Walk':8}
X_WIDEN=1.075

def put(parts,name,part,mat):
    verts=part[0].copy(); verts[:,0]*=X_WIDEN
    parts[name]=(verts,part[1],mat)

def ell(parts,name,c,s,mat='coat',lat=7,n=12):
    put(parts,name,B.ellipsoid(c,s,lat,n),mat)

def limb(parts,name,a,b,r1,r2,mat='coat',n=8,oval=1.):
    put(parts,name,B.tube(a,b,r1,r2,n,oval),mat)

def chain(parts,name,points,widths,mat):
    for i in range(len(points)-1):
        limb(parts,name+str(i),points[i],points[i+1],widths[i],widths[i+1],mat,6)

def grazing(frame):
    parts,front,rider=B.pose('Idle',frame)
    t=frame*2*pi/CLIPS['Graze']; bob=.20*cos(t)
    old_poll=V((0,20.5,34+bob+.22*sin(t)))
    # Pivot the actual complete skull, eyes, ears, bridle and bits. A mobile
    # poll and naturally curved neck reach the ground without elongating the
    # skull, or altering either the barrel, saddle, or the limbs.
    angle=math.radians(-32+2.2*sin(t))
    rot=np.array([[1.,0.,0.],[0.,cos(angle),-sin(angle)],[0.,sin(angle),cos(angle)]])
    new_poll=V((.28*sin(t),19.6+.32*cos(t),1.85-(rot@V((0,8.4,-7.0)))[2]+.45*(1+cos(t))))
    attached=('Head','Soft muzzle','Eye','Nostril','Ear','Forelock','Cheek leather','Bit ring','Brow rivet','Brow band','Nose band')
    for name in list(parts):
        if name.startswith(attached):
            verts,faces,mat=parts[name]
            parts[name]=((verts-old_poll)@rot.T+new_poll,faces,mat)
    def move_head(local):return new_poll+rot@V(local)
    muzzle=move_head((0,8.4,-7.0)); crest=V((0,16.3,17.4+bob))
    sections=[(V((0,9.3,23.5+bob)),3.7,5.2),(V((0,12.7,22.0+bob)),3.2,4.7),
              (crest,2.4,3.6),(move_head((0,-1.7,-1.2)),1.85,2.2)]
    put(parts,'Neck',B.oriented_loft(sections,12),'coat')
    # Rebuild the flowing mane crest and reins on the lowered curved neck,
    # maintaining original strand counts, thicknesses and tack attachments.
    mane_points=[move_head((0,-1.22,1.25)),move_head((0,-2.4,-.9)),crest+V((0,-1.6,2.15)),
                 V((0,11.3,26.6+bob)),V((0,8.2,28.2+bob))]
    chain(parts,'Mane ridge',mane_points,[.92,1.2,1.45,1.25,.48],'mane')
    for k in range(8):
        a=k/7.; at=mane_points[0]*(1-a)+mane_points[-1]*a
        at[1]-=.75*sin(pi*a); at[2]+=.75*sin(pi*a)
        side=1 if k%2 else -1
        end=at+V((side*(.8+1.05*sin(pi*a)),-1.3,-2.25))
        limb(parts,f'Mane strand{k}',at,end,.8,.24,'mane_lit' if k%3==0 else 'mane',7)
    for s in [-1,1]:
        bit=move_head((s*1.53,7.55,-6.77))
        rein=[bit,V((s*2.9,19.1,10.7+bob)),V((s*3.0,12.7,23.5+bob)),V((s*2.3,4.8,29.3+bob))]
        chain(parts,'Rein'+str(s),rein,[.23,.27,.25,.24],'strap')
    return parts,front,rider

def walking(frame):
    # The walking gait has a four-beat sequence with at least two feet
    # supported throughout. No gallop suspension for the grazing horse.
    i=frame%4; parts,front,rider=B.pose('Idle',i); bob=.20*cos(i*pi/2.)
    t=frame/CLIPS['Walk']
    def stride(delay,fore):
        phase=(t-delay)%1.; stance=.67; reach=3.0 if fore else 2.8
        if phase<=stance:return reach*(1-2*phase/stance),0.
        frac=(phase-stance)/(1-stance)
        return -reach*cos(pi*frac), (2.35 if fore else 2.)*sin(pi*frac)**1.4
    for s in [-1,1]:
        suf=str(s)
        root=V((s*3.5,9.4,19.+bob)); step,up=stride(.25 if s==-1 else .75,True)
        hoof=V((s*3.5,9.4+step,1.+up)); knee,ankle=B.ik(root,hoof,9.55,9.4,1)
        limb(parts,'Fore upper'+suf,root,knee,1.95,1.1,'coat',10)
        ell(parts,'Fore carpus'+suf,knee,(1.18,1.3,1.3),'leg',5,9)
        limb(parts,'Fore cannon'+suf,knee,ankle,1.03,.72,'darkleg',8)
        ell(parts,'Fore fetlock'+suf,ankle,(.85,.85,.85),'darkleg',5,8)
        ell(parts,'Fore hoof'+suf,ankle+V((0,.42,-.22)),(1.09,1.58,.87),'hoof',5,9)
        hip=V((s*3.85,-10.9,21.1+bob)); step,up=stride(0. if s==-1 else .50,False)
        stifle=hip+V((0,3.9+step*.28,-7.5))
        hoof=V((s*3.85,-10.7+step,1.+up)); hock,ankle=B.ik(stifle,hoof,6.4,8.8,-1)
        limb(parts,'Hind thigh'+suf,hip,stifle,2.5,1.65,'flank',10)
        ell(parts,'Hind stifle'+suf,stifle,(1.45,1.4,1.5),'coat',5,9)
        limb(parts,'Hind gaskin'+suf,stifle,hock,1.65,1.04,'leg',9)
        ell(parts,'Hind hock'+suf,hock,(1.05,1.,1.2),'darkleg',5,9)
        limb(parts,'Hind cannon'+suf,hock,ankle,1.,.72,'darkleg',8)
        ell(parts,'Hind fetlock'+suf,ankle,(.85,.83,.83),'darkleg',5,8)
        ell(parts,'Hind hoof'+suf,ankle+V((0,.42,-.22)),(1.08,1.52,.87),'hoof',5,9)
    return parts,front,rider

def main():
    poses=[]
    for clip,count in CLIPS.items():
        for f in range(count):
            parts,front,rider=grazing(f) if clip=='Graze' else walking(f)
            if clip=='Graze':
                assert parts['Soft muzzle'][0][:,2].min()>=-.1
                assert parts['Soft muzzle'][0][:,2].min()<2.5
            assert sum(parts[(leg+' hoof'+str(side))][0][:,2].min()<.9 for leg in ('Fore','Hind') for side in (-1,1))>=2
            poses.append((clip,f,parts,front,rider))
    B.make_blend(poses,'Horse-grazing.blend',CLIPS)
    W,H=B.W,B.H; sheets=[np.zeros((len(poses)*H,8*W,4),dtype=np.uint8) for _ in range(2)]
    bounds=[]; frames=[]
    for j,(clip,f,parts,front,rider) in enumerate(poses):
        for heading in range(8):
            c,m,*_=B.raster(parts,front,rider,heading)
            yy,xx=np.where(c[:,:,3]>0)
            assert xx.min()>0 and yy.min()>0 and xx.max()<W-1 and yy.max()<H-1
            assert np.array_equal(c[:,:,3],m[:,:,3]);assert set(np.unique(c[:,:,3]))=={0,255}
            assert len(xx)>250
            bounds.append([clip,f,heading,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            sheets[0][j*H:(j+1)*H,heading*W:(heading+1)*W]=c
            sheets[1][j*H:(j+1)*H,heading*W:(heading+1)*W]=m
            frames.append(c)
    B.png(B.ART/'horse_grazing.png',sheets[0]);B.png(B.ART/'horse_grazing_spec.png',sheets[1])
    # Native-pitch contact sheet on the same soil-like backdrop as mounted art.
    contact=np.tile(np.array([77,73,53],dtype=np.uint8),(H*4,W*8,1))
    for row,j in enumerate([0,2,4,8]):
        for h in range(8):
            c=frames[j*8+h]; cell=contact[row*H:(row+1)*H,h*W:(h+1)*W]; mask=c[:,:,3]!=0;cell[mask]=c[:,:,:3][mask]
    B.png(B.SRC/'horse-grazing-poses.png',np.repeat(np.repeat(contact,3,axis=0),3,axis=1))
    (B.SRC/'grazing-audit.json').write_text(json.dumps({'cells':len(frames),'canvas':[W,H],'anchor':[B.AX,B.AY],'clips':CLIPS,'bounds':bounds},indent=2))
    print('Grazing and walking horse:',len(frames),'native frames, registered pigment/material transparency, ground contacts and bounds verified')

if __name__=='__main__':main()
