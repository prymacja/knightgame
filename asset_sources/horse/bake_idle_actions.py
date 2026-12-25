"""One-off standing equine gestures, 8 headings at exact native pitch.
Reference: Merck Veterinary Manual, Behavior Problems of Horses; UMN
Extension, Fly control around horses. No reference pixels included.
Build: blender -b --python asset_sources/horse/bake_idle_actions.py
"""
import pathlib,sys,math,json
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake as B
import bake_grazing as G
import bake_coats as C
import numpy as np
from math import sin,cos,pi
V=B.V
CLIPS={'Paw':16,'Head shake':12,'Tail flick':10,'Raise':7}

def paw(parts,t):
    # One forehoof lifts, reaches, lands, scrapes back, then repeats.
    # Other three legs remain exactly planted. Shoulder is not translated.
    seq=[(0,0.),(-.8,2.1),(2.3,4.),(5.1,2.3),(5.4,.15),(3.3,0.),(.8,0.),(-.5,0.),(-.7,1.9),(2.3,3.8),(5.1,2.1),(5.4,.1),(3.2,0.),(.7,0.),(-.2,.25),(0.,0.)]
    shift,lift=seq[t]; s=1
    reach=max(0.,shift-2.)/3.4
    root=V((s*3.5,9.4+.6*reach,19.2-.6*reach)); hoof=V((s*3.5,10.75+shift,1.+lift))
    knee,ankle=B.ik(root,hoof,9.55,9.4,1)
    if lift<=.15:assert abs(ankle[2]-hoof[2])<.15
    G.limb(parts,'Fore upper1',root,knee,1.95,1.1,'coat',10)
    G.ell(parts,'Fore carpus1',knee,(1.18,1.3,1.3),'leg',5,9)
    G.limb(parts,'Fore cannon1',knee,ankle,1.03,.72,'darkleg',8)
    G.ell(parts,'Fore fetlock1',ankle,(.85,.85,.85),'darkleg',5,8)
    G.ell(parts,'Fore hoof1',ankle+V((0,.42,-.22)),(1.09,1.58,.87),'hoof',5,9)
    # Lower the poll toward the working hoof as the scrape progresses.
    # This transfers intention even in true rear view, where the paw is
    # naturally hidden by the barrel and planted hind legs.
    strength=sin(pi*t/(CLIPS['Paw']-1))*(.45+.55*max(0.,shift)/5.4)
    pivot=V((0.,20.5,34.2)); rot=rotate(-10*strength,0,-12*strength); offset=V((1.6*strength,.2*strength,-3.0*strength))
    attached=('Head','Soft muzzle','Eye','Nostril','Ear','Forelock','Cheek leather','Bit ring','Brow rivet','Brow band','Nose band')
    for key,(verts,faces,mat) in list(parts.items()):
        if key.startswith(attached):v=(verts-pivot)@rot.T+pivot+offset
        elif key=='Neck' or key.startswith(('Mane','Rein')):
            weight=np.clip((verts[:,1]-8.2)/13.,0,1)**1.4
            if key.startswith('Rein'):weight=np.clip((verts[:,1]-4.8)/21.,0,1)**1.8
            v=verts+((verts-pivot)@rot.T+pivot+offset-verts)*weight[:,None]
        else:continue
        parts[key]=(v,faces,mat)

def rotate(rx,ry,rz):
    a,b,c=np.radians([rx,ry,rz]); return np.array([[cos(c),-sin(c),0],[sin(c),cos(c),0],[0,0,1.]])@np.array([[cos(b),0,sin(b)],[0,1,0],[-sin(b),0,cos(b)]])@np.array([[1.,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]])

def shake(parts,i):
    t=i/(CLIPS['Head shake']-1); envelope=sin(pi*t)**.75
    wave=sin(t*4*pi); yaw=27*envelope*wave; roll=18*envelope*sin(t*4*pi-.55); pitch=6*envelope*cos(t*4*pi)
    pivot=V((0.,20.5,34.2)); shift=V((1.1*envelope*wave,0.,.6*envelope*sin(t*2*pi)))
    rot=rotate(pitch,roll,yaw)
    attached=('Head','Soft muzzle','Eye','Nostril','Ear','Forelock','Cheek leather','Bit ring','Brow rivet','Brow band','Nose band')
    for key,(verts,faces,mat) in list(parts.items()):
        if key.startswith(attached):
            v=(verts-pivot)@rot.T+pivot+shift
            # Forelock follows the skull, loose tip lags the shake.
            if key=='Forelock':v[:,0]+=.75*envelope*sin(t*4*pi-1.0)*np.clip((verts[:,1]-20.5)/2.5,0,1)
        elif key=='Neck' or key.startswith(('Mane','Rein')):
            # Neck flex starts at the withers; all saddle-side rein ends stay fixed.
            w=np.clip((verts[:,1]-9.)/13.,0,1)**1.4
            if key.startswith('Rein'):w=np.clip((verts[:,1]-4.8)/21.,0,1)**1.8
            if key.startswith('Mane'):w=np.clip((verts[:,1]-8.2)/11.5,0,1)**1.3
            moved=(verts-pivot)@rot.T+pivot+shift
            v=verts+(moved-verts)*w[:,None]
            if key.startswith('Mane strand'):
                # Free locks whip after the poll changes direction; roots remain connected.
                weight=np.clip((verts[:,2].max()-verts[:,2])/2.3,0,1)
                v[:,0]+=1.7*envelope*sin(t*4*pi-1.15)*weight
        else:continue
        parts[key]=(v,faces,mat)

def flick(parts,i):
    t=i/(CLIPS['Tail flick']-1); env=sin(pi*t)**.9
    # Rise at dock, swing side to side once, settle; hairs trail with a phase lag.
    dock=V((0,-15.2,24.4))
    for key,(verts,faces,mat) in list(parts.items()):
        if not key.startswith('Tail'):continue
        d=verts-dock
        dist=np.linalg.norm(d,axis=1); w=np.clip(dist/14.,0,1)
        v=verts.copy()
        for n in range(len(verts)):
            a=env*(25+25*w[n]); yaw=env*(45+25*w[n])*sin(t*2*pi-w[n]*.7)
            # Pitch the trailing hanging hair away from rump and up; swish laterally.
            rot=rotate(-a,0,yaw)
            v[n]=dock+rot@d[n]
        parts[key]=(v,faces,mat)

def pose(clip,frame):
    parts,front,rider=B.pose('Idle',0)
    if clip=='Raise':
        low,_,_=G.grazing(0); t=frame/(CLIPS[clip]-1); t=t*t*(3-2*t)
        for key,(v,faces,mat) in list(parts.items()):
            if low[key][0].shape==v.shape:parts[key]=(low[key][0]*(1-t)+v*t,faces,mat)
    elif clip=='Paw':paw(parts,frame)
    elif clip=='Head shake':shake(parts,frame)
    elif clip=='Tail flick':flick(parts,frame)
    return parts,front,rider

def main():
    poses=[]; bounds=[]
    for clip,count in CLIPS.items():
        for f in range(count):
            parts,front,rider=pose(clip,f)
            # Exactly three or more supported hooves every frame, no body displacement.
            assert sum(parts[(leg+' hoof'+str(side))][0][:,2].min()<.9 for leg in ('Fore','Hind') for side in (-1,1))>=3
            poses.append((clip,f,parts,front,rider))
    B.make_blend(poses,'Horse-idle-actions.blend',CLIPS)
    W,H=B.W,B.H;sheets=[np.zeros((len(poses)*H,8*W,4),dtype=np.uint8) for _ in range(2)]
    for row,(clip,f,parts,front,rider) in enumerate(poses):
        for h in range(8):
            c,m,*_=B.raster(parts,front,rider,h)
            yy,xx=np.where(c[:,:,3]>0); assert len(xx)>250 and xx.min()>0 and yy.min()>0 and xx.max()<W-1 and yy.max()<H-1,(clip,f,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]);bounds.append([clip,f,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            sheets[0][row*H:(row+1)*H,h*W:(h+1)*W]=c;sheets[1][row*H:(row+1)*H,h*W:(h+1)*W]=m
    B.png(B.ART/'horse_idle_actions.png',sheets[0]);B.png(B.ART/'horse_idle_actions_spec.png',sheets[1])
    for name,palette in C.COATS.items():B.png(B.ART/('horse_idle_actions_'+name+'.png'),C.recolor(*sheets,palette))
    selected=[0,2,4,6,9,16+2,16+4,16+7,28+2,28+4,28+6,38,41,44]
    contact=np.tile(np.array([77,73,53],dtype=np.uint8),(H*len(selected),W*8,1))
    for i,row in enumerate(selected):
        color=sheets[0][row*H:(row+1)*H];cell=contact[i*H:(i+1)*H]; mask=color[:,:,3]!=0;cell[mask]=color[:,:,:3][mask]
    B.png(B.SRC/'horse-idle-actions-poses.png',np.repeat(np.repeat(contact,2,axis=0),2,axis=1))
    (B.SRC/'idle-actions-audit.json').write_text(json.dumps({'cells':len(bounds),'canvas':[W,H],'anchor':[B.AX,B.AY],'clips':CLIPS,'bounds':bounds},indent=2))
    print('Horse idle gestures:',len(bounds),'native poses, all five coats, matched material, 3+ ground support')
if __name__=='__main__':main()
