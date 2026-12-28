"""Pose-to-pose death choreography for the original jointed wildlife meshes.

Each timeline specifies supported and failing limbs, a separate torso and
head trajectory, and distal follow-through. No whole-sprite rotation is
used. Limb meshes retain their joint-chain lengths and skin radii.
"""
import math
import numpy as np
from math import sin,cos,pi

def V(*a):return np.array(a,dtype=float)
def rx(a):return np.array([[1.,0.,0.],[0.,cos(a),-sin(a)],[0.,sin(a),cos(a)]])
def ry(a):return np.array([[cos(a),0.,sin(a)],[0.,1.,0.],[-sin(a),0.,cos(a)]])
def rz(a):return np.array([[cos(a),-sin(a),0.],[sin(a),cos(a),0.],[0.,0.,1.]])
def rot(x=0.,y=0.,z=0.):return rz(z)@ry(y)@rx(x)
def at(v,p,R):return (v-p)@R.T+p

def endpoints(part):
    v=part[0]; n=len(v)//2
    return v[:n].mean(axis=0),v[n:].mean(axis=0)

def orient(a,b,c,d):
    A=b-a; B=d-c; an=np.linalg.norm(A); bn=np.linalg.norm(B)
    u=A/an; w=B/bn
    axis=np.cross(u,w); s=np.linalg.norm(axis); co=np.dot(u,w)
    if s<1e-8:
        if co>0:return np.eye(3)
        axis=np.cross(u,V(1,0,0) if abs(u[0])<.9 else V(0,1,0));axis/=np.linalg.norm(axis)
        return 2*np.outer(axis,axis)-np.eye(3)
    axis/=s; x,y,z=axis; K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
    return np.eye(3)+K*s+(K@K)*(1-co)

def limb_chain(old,hip,foot,fold,side,front,hare,kick):
    """Length-conserving chain solve, initialized with real joint bend.
    Front wrists rotate into a tuck; hind stifles fold forward over hocks.
    Distal feet have their own hinge and can extend during a final kick.
    """
    lengths=np.linalg.norm(np.diff(old,axis=0),axis=1)
    diff=foot-hip; dist=np.linalg.norm(diff)
    if dist>sum(lengths)-.015:foot=hip+diff*((sum(lengths)-.015)/dist)
    delta=(foot-old[-1]); hd=hip-old[0]
    scale=.40 if hare else 1.
    b=old.copy(); b[0]=hip; b[-1]=foot
    b[1]+=hd*.70+delta*.30+V(side*1.35, (5.1 if front else 6.7),-1.6)*scale*fold
    b[2]+=hd*.30+delta*.70+V(side*1.0, (-2.4 if front else -6.0),.55)*scale*fold
    # FABRIK's bend seed is the art-directed posture. During the final
    # contraction keep knees clear of the belly and prevent a floor clip.
    floor=.24 if hare else .42
    for _ in range(50):
        b[-1]=foot
        for k in (2,1,0):
            v=b[k]-b[k+1]; b[k]=b[k+1]+v*lengths[k]/max(np.linalg.norm(v),1e-9)
        b[0]=hip
        for k in (1,2,3):
            v=b[k]-b[k-1];b[k]=b[k-1]+v*lengths[k-1]/max(np.linalg.norm(v),1e-9)
        if max(np.linalg.norm(b[-1]-foot),0)<.025:break
        # Ground-aware bend proposal; feet are not allowed to sink while
        # searching a valid fold. A tiny later floor correction handles skin.
        for k in (1,2):b[k,2]=max(b[k,2],floor)
    return b

def remap_leg(parts, source, key, hip, foot, fold, side, front, hare, kick=0.,settle=0.,kind="hare",roll=0.):
    lower=' shin'; distal=' ankle' if hare else ' cannon'
    names=[key+' thigh',key+lower,key+distal]
    a,b=endpoints(source[names[0]]);c=endpoints(source[names[1]])[1];d=endpoints(source[names[2]])[1]
    original=np.array([a,b,c,d]); new=limb_chain(original,hip,foot,fold,side,front,hare,kick)
    if settle>0.:
        # Terminal limbs settle onto the ground independently, taking real
        # joint arcs rather than being rigidly held under the body. The
        # forelegs fold back at the carpus; hocks point behind the stifle.
        lens=np.linalg.norm(np.diff(original,axis=0),axis=1)
        zfoot=.65 if hare else .95
        side_sign=(-1 if roll>0 else 1)
        if kind in ('hare','killer_hare'):
            # Legs relax longitudinally alongside the ribcage. Tucked
            # forepaws overlap the chest, long hind feet trail aft, not
            # toward the camera like the feet of a standing animal.
            kshift=.12 if side==1 else .27
            knee_dir=V(side_sign*kshift,(-1.0 if front else .95),0.)
            lower_dir=V(side_sign*kshift,(.72 if front else -.98),0.)
            tip_dir=V(side_sign*kshift,(-.80 if front else -.70),0.)
        elif hare:
            knee_dir=V(side_sign*.7,(-1.0 if front else 1.1),0.)
            lower_dir=V(side_sign*.35,(.2 if front else -.85),0.)
            tip_dir=V(side_sign*.38,(1.0 if front else -.4),0.)
        elif kind=='stag':
            # A stag's long cannon bones lie nearly lengthwise on
            # the ground, folded from elbow/stifle to hoof.
            width=.20 if side==1 else .35
            knee_dir=V(side_sign*width,(1.0 if front else .96),0.)
            lower_dir=V(side_sign*width,(-1.0 if front else -1.0),0.)
            tip_dir=V(side_sign*width,(-.9 if front else -.95),0.)
        else:
            width=.14 if side==-1 else .29
            knee_dir=V(side_sign*width,(1.1 if front else .8),0.)
            lower_dir=V(side_sign*width,(-.9 if front else -1.1),0.)
            tip_dir=V(side_sign*width,(-.9 if front else .8),0.)
        # A knee on its side bears weight a little higher than the hoof;
        # use its actual remaining vertical allowance in the segment.
        zjoint=(1.00 if hare else 1.45)+(0.40 if side*roll<0 else 0.)
        terminal=[hip]
        for k,direction in enumerate((knee_dir,lower_dir,tip_dir)):
            target_z=zjoint if k==0 else zfoot
            dz=np.clip(target_z-terminal[-1][2],-.97*lens[k],.97*lens[k]);d=direction/np.linalg.norm(direction)
            terminal.append(terminal[-1]+d*math.sqrt(max(.0,lens[k]**2-dz**2))+V(0,0,dz))
        # Interpolate segment directions (not end positions, maintaining
        # actual bone lengths). Contact-constrained terminal endpoints
        # follow the falling pelvis/shoulder and relax onto their side.
        result=[hip]
        for k in range(3):
            vec=(new[k+1]-new[k])*(1.-settle)+(terminal[k+1]-terminal[k])*settle
            result.append(result[-1]+vec*lens[k]/max(np.linalg.norm(vec),1e-8))
        new=np.array(result)
    for i,name in enumerate(names):
        v,f,m=source[name];R=orient(original[i],original[i+1],new[i],new[i+1]);parts[name]=((v-original[i])@R.T+new[i],f,m)
    # The limb caps are rounded overlap; knee/hip do not stretch and the
    # paw/toes incline separately so the toes do not stick upward rigidly.
    for name in source:
        if name==key+' joint':
            v,f,m=source[name];R=orient(original[0],original[1],new[0],new[1]);parts[name]=((v-original[0])@R.T+new[0],f,m)
        elif name==key+' joint knee':
            v,f,m=source[name];R=orient(original[1],original[2],new[1],new[2]);parts[name]=((v-original[1])@R.T+new[1],f,m)
        elif name==key+' foot' or name.startswith(key+' cloven'):
            v,f,m=source[name];a=new[-1]-new[-2];foot_yaw=math.atan2(-a[0],a[1]);R=rz(foot_yaw*settle)@rx(((-.34 if front else -.58)*fold+kick*.22)*(1.-settle))
            parts[name]=((v-original[-1])@R.T+new[-1],f,m)

def ground(parts,x=0.,y=0.):
    floor=min(v[:,2].min() for v,_,_ in parts.values())
    # All times retain the collision pivot. A centimeter-like contact
    # correction registers the lowest actual geometry, never a fixed image.
    for k,(v,f,m) in parts.items():parts[k]=(v+V(x,y,-floor+.002),f,m)
    return parts

# Tracks: shoulder drop, hip drop, body axial tilt, neck nod, head roll,
# forward shift, first fore support loss, opposite fore, first hind, other,
# distal kick (positive stretches hind limbs), head yaw. Their key poses
# are deliberately not shared among species. Units are native model texels.
HARE=[
(0,0,0,0,0,0,0,0,0,0,0,0),(.3,.1,-.05,-.2,.1,-.15,.10,.03,.0,.0,0,-.12),
(1.0,.2,-.12,-.45,.16,.28,.7,.25,.02,.1,0,-.18),
(2.7,.6,-.18,-.78,.42,.55,1,.74,.15,.4,.15,-.20),
(3.2,1.8,-.25,-.92,.56,.45,1,1,.65,.85,.82,-.08),
(3.35,2.1,-.48,-.78,.82,.38,1,1,.85,1.,-.28,.14),
(3.5,2.35,-.65,-.83,1.05,.26,1,1,1,1,.48,.20),
(3.4,2.5,-.75,-.92,1.18,.15,1,1,1,1,-.12,.24),
(3.5,2.55,-.77,-.98,1.18,.15,1,1,1,1,.04,.24),
(3.5,2.6,-.78,-1.0,1.2,.15,1,1,1,1,0,.24),
(3.5,2.6,-.78,-1.0,1.2,.15,1,1,1,1,0,.24),
(3.5,2.6,-.78,-1.0,1.2,.15,1,1,1,1,0,.24)]
KILLER=[
(0,0,0,0,0,0,0,0,0,0,0,0),(-.4,.15,.08,.28,-.05,-.5,.25,.12,.1,.0,.1,.22),
(1.3,-.25,-.18,-.62,.35,.30,.9,.45,.0,.05,.6,-.22),
(3.0,.6,-.45,-.94,.55,.72,1,.95,.50,.30,1.,-.18),
(2.7,1.65,-.72,-.70,.96,.46,1,1,.88,.86,-.35,.35),
(3.3,1.85,-1.02,-.94,1.22,.3,1,1,.92,1,.85,.32),
(3.45,2.6,-1.1,-1.05,1.38,.26,1,1,1,1,-.20,.32),
(3.45,2.65,-1.12,-1.08,1.45,.26,1,1,1,1,.13,.31),
(3.45,2.65,-1.12,-1.08,1.45,.26,1,1,1,1,0,.31),
(3.45,2.65,-1.12,-1.08,1.45,.26,1,1,1,1,0,.31)]
TRANES=[
(0,0,0,0,0,0,0,0,0,0,0,0),(.4,-.15,.02,-.42,-.07,.42,.35,.10,0,0,0,.08),
(2.4,-.65,.18,-1.12,-.24,.90,1,.68,.0,.0,.15,.08),
(3.4,-.45,.30,-1.45,-.42,1.3,1,1,.1,.1,.54,.12),
(3.4,.8,.42,-1.48,-.5,1.4,1,1,.7,.25,.76,.14),
(3.5,2.65,.54,-1.40,.64,1.1,1,1,1,.85,-.22,.19),
(3.5,2.55,.79,-1.44,.72,1.0,1,1,1,1,.12,.24),
(3.5,2.65,1.02,-1.48,.90,1.0,1,1,1,1,0,.25),
(3.5,2.65,1.02,-1.48,.90,1.0,1,1,1,1,0,.25),
(3.5,2.65,1.02,-1.48,.90,1.0,1,1,1,1,0,.25)]
DOE=[
(0,0,0,0,0,0,0,0,0,0,0,0),(.55,.15,.02,.15,.03,-.4,.08,.0,.0,.0,0,.13),
(2.8,.7,.06,-.22,.1,.3,.58,.08,.0,.0,0,.15),
(6.7,1.7,.10,-.58,.22,.85,1,.55,.10,.03,0,.11),
(10.2,4.0,.13,-.86,.31,1.3,1,1,.46,.17,0,.12),
(12.1,8.4,.18,-1.0,.40,1.4,1,1,.76,.55,.05,.17),
(13.6,11.8,.40,-.88,.75,1.5,1,1,.99,.86,.12,.25),
(13.9,13.4,.64,-1.02,1.05,1.5,1,1,1,1,-.04,.28),
(14.2,13.6,.85,-1.05,1.14,1.5,1,1,1,1,.03,.31),
(14.2,13.7,.95,-1.06,1.16,1.5,1,1,1,1,0,.31),
(14.2,13.7,.95,-1.06,1.16,1.5,1,1,1,1,0,.31),
(14.2,13.7,.95,-1.06,1.16,1.5,1,1,1,1,0,.31)]
STAG=[
(0,0,0,0,0,0,0,0,0,0,0,0),(-.65,.15,-.04,.12,.02,-.9,.05,.10,.0,.03,0,-.22),
(1.5,.5,-.11,-.33,.21,.3,.42,.22,.0,.06,0,.29),
(5.5,1.1,-.16,-.72,.38,1.2,.9,.64,.04,.1,.1,.4),
(10.0,2.8,-.26,-1.08,.64,2.1,1,.93,.12,.38,.32,.5),
(12.7,5.2,-.50,-1.16,.94,2.6,1,1,.55,.78,.85,.6),
(13.1,9.2,-.80,-1.05,1.25,2.3,1,1,.84,1.,-.22,.68),
(13.6,12.0,-.92,-1.11,1.39,2.1,1,1,1,1,.26,.7),
(13.9,13.05,-.98,-1.14,1.45,2.0,1,1,1,1,-.09,.72),
(14.0,13.1,-1.0,-1.15,1.48,2.0,1,1,1,1,0,.72),
(14.0,13.1,-1.0,-1.15,1.48,2.0,1,1,1,1,0,.72),
(14.0,13.1,-1.0,-1.15,1.48,2.0,1,1,1,1,0,.72)]
TRACKS=dict(hare=HARE,killer_hare=KILLER,tranes=TRANES,doe=DOE,stag=STAG)

def mammal(parts,kind,i):
    if i==0:return parts
    hare=kind in ('hare','killer_hare','tranes'); size=1.1 if kind=='stag' else 1.
    drop_f,drop_h,roll,nod,tilt,advance,ff,fo,hf,ho,kick,yaw=TRACKS[kind][i]
    drop_f*=size;drop_h*=size; advance*=size
    body_z=(6.1 if hare else 18.5)*size
    body_anchor=V(0.,0.,body_z)
    # The trunk yields laterally after the independent joints have folded.
    # Its last two key poses have an actual flank/breast ground contact.
    settle=[0.,0.,0.,0.,.10,.18,.38,.68,.90,1.,1.,1.][i] if len(TRACKS[kind])==12 else [0.,0.,0.,.06,.28,.52,.78,1.,1.,1.][i]
    if kind!='tranes':
        # The final flank lies flat after the limb-specific collapse. This
        # does NOT rotate the limb, skull, ears or antler geometry with it.
        side_roll={'hare':-1.48,'killer_hare':-1.65,'doe':1.48,'stag':-1.54}[kind]
        roll=roll*(1.-settle)+side_roll*settle
    bodyR=rot(y=roll)
    lift=0.
    # Lower the shoulders and hips at different times. The independent
    # roll never exceeds its own small rotation of the torso. Knees remain
    # governed by the explicit gravity/contact solve, not the body matrix.
    def body_map(v):
        q=np.clip((v[...,1]+(4.0 if hare else 8.5)*size)/((7.45 if hare else 15.3)*size),0,1)
        w=at(v,body_anchor,bodyR)
        w[...,2]-=drop_h+(drop_f-drop_h)*q
        w[...,1]+=advance
        w[...,2]+=lift
        return w
    trunk_names=('Torso','Haunch','Breast','Belly','Body','Chest','Rump')
    minbody=min(body_map(v)[:,2].min() for key,(v,_,_) in parts.items() if key in trunk_names)
    # By the final pose the breast/flank is on the floor, not perched
    # on bent knees. Use the actual skin contact, before solving limbs.
    lift=(.18-minbody)*settle
    shoulder=V(0,2.9,6.8) if hare else V(0,7.5,21)*size
    skull=parts['Head'][0].mean(axis=0)
    neckR=rot(x=nod,y=tilt*.46,z=yaw*.34)
    neckroot=body_map(shoulder); skullbase=body_map(skull)
    skull_new=at(skullbase,neckroot,neckR)
    # Independent head roll avoids canceling the falling torso roll.
    # A stag pitches the enormous rack almost flat into the floor plane;
    # a hind and hares lay their cheek against the floor instead.
    if kind=='stag':
        # The antler fan lives in its own best-fit plane. At rest its
        # normal points up/down, so the horns cannot prop the head into
        # the air. Head pivots relative to neck before touching dirt.
        rack=np.concatenate([v for k,(v,_,_) in parts.items() if k.startswith('Antler')])
        _,_,axes=np.linalg.svd(rack-rack.mean(axis=0),full_matrices=False)
        n=axes[-1];n=n if n[1]>0 else -n
        # atan2 form: y cos - z sin == 0; choose negative pitch.
        theta=math.atan2(n[1],n[2])-math.pi
        headR=rot(x=(nod*.55)*(1.-settle)+theta*settle,y=roll*.4*(1.-settle),z=yaw*(1.-settle)+.15*settle)
    elif kind=='tranes':headR=rot(x=nod*.55,y=roll*.45+(1 if roll>=0 else -1)*tilt*.80,z=yaw)
    else:
        a=(roll*.45+(1 if roll>=0 else -1)*tilt*.8)
        final_roll=(1 if roll>=0 else -1)*1.48
        headR=rot(x=nod*.55*(1.-settle)-.08*settle,y=a*(1.-settle)+final_roll*settle,z=yaw*(1.-settle)+.14*settle)
    if kind!='tranes':
        # Extend the relaxed neck ahead of the chest at ground level;
        # no upright cervical support or backward-folded head atop body.
        axis=skull-shoulder; length=np.linalg.norm(axis)
        wanted=neckroot+V((.28 if roll>0 else -.30)*length,.90*length,0.)
        skull_new=skull_new*(1.-settle)+wanted*settle
    # Flexible head/neck: cervical attachment stays on chest while ears
    # and antlers receive their own late motion, not a rigid body tip.
    transformed={}
    head_names=('Head','Muzzle','Long muzzle','Nose','Lower lip','Eye','Ear','Dark ear tip','Antler','Oral cavity','Lower jaw','Incisor','Bucket helmet','Lower helmet brim','Crown bevel','Visor slit','Rivet')
    head_surface=[((v-skull)@headR.T+skull_new)[:,2].min() for key,(v,_,_) in parts.items() if key.startswith(head_names) and not key.startswith(('Ear','Dark ear tip'))]
    skull_new[2]+=(.20-min(head_surface))*settle
    for key,(v,f,m) in parts.items():
        if key.startswith(('fore','hind')):continue
        vv=body_map(v)
        if key.startswith(('Neck','Throat')):
            # Bend continuously into the new skull while root stays put.
            axis=skull-shoulder
            q=np.clip((v-shoulder)@axis/np.dot(axis,axis),0.,1.)
            vv+=((v-skull)@headR.T+skull_new-vv)*q[:,None]
        elif key.startswith(head_names):
            vv=(v-skull)@headR.T+skull_new
            if hare and key.startswith(('Ear','Dark ear tip')):
                s=int(key.split()[-1]); ear_root=skull+V(s*.95,-1.05,1.18)
                er=(ear_root-skull)@headR.T+skull_new
                # The long pinnae articulate at their own roots, not the
                # head center. Their final direction is physically back
                # along the floor; a kick briefly raises just one ear.
                ear=parts['Ear '+str(s)][0]; tip=ear[np.argmax(np.linalg.norm(ear-ear_root,axis=1))]
                live_vec=(tip-ear_root)@headR.T
                fl=[0,.1,.22,.52,.70,.70,.92,1.,1.,1.,1.,1.][i]
                if kind=='tranes':fl=min(1.,fl+.15)
                if kind=='killer_hare':fl=np.clip(fl-kick*.15,0,1)
                target=V(s*.30-.15,-1.,.04+(0.10 if s==1 else 0.))
                target=target/np.linalg.norm(target)*np.linalg.norm(live_vec)
                vector=(1.-fl)*live_vec+fl*target
                E=orient(ear_root,tip,er,er+vector)
                vv=(v-ear_root)@E.T+er
            if key=='Lower jaw' and kind=='killer_hare':
                hinge=skull_new+V(0,1.0,-.6)@headR.T
                jaw=[0,.35,.90,.48,.20,.63,.40,.25,.25,.25][i]
                vv=at(vv,hinge,rot(x=-jaw))
            if m=='eye' and i>=len(TRACKS[kind])-3:m='nose'
        elif key.startswith(('Short tail','Tail top')):
            # Loose short tails react one key pose after the hips fall.
            t=body_map(V(0,-6.8,5.0) if hare else V(0,-12.1,19.5)*size)
            vv=at(vv,t,rx((.35 if hare else .20)*kick))
        transformed[key]=(vv,f,m)
    for s in (-1,1):
        for fore in (False,True):
            key=('fore' if fore else 'hind')+str(s)
            hip=endpoints(parts[key+' thigh'])[0]
            distal=key+(' ankle' if hare else ' cannon');foot=endpoints(parts[distal])[1]
            nh=body_map(hip)
            fold=(ff if s==1 else fo) if fore else (hf if s==1 else ho)
            # A planted hoof/paw waits for its own loss-of-support key.
            # The near fore foot catches a lurch then tucks underneath;
            # the hind foot extends in its last contraction (hare/stag).
            nf=foot.copy()
            if hare:
                nf[0]+=s*fold*(.8 if fore else 1.65)+roll*.30
                nf[1]+=fold*(-2.3 if fore else 1.1)+(0.65 if fore else -2.9)*kick*(1. if s==1 else -.52)+advance*.35
                nf[2]+=fold*(.18 if fore else .27)+(0. if fore else max(0.,kick*(1. if s==1 else -.52))*1.6)
            else:
                nf[0]+=s*size*fold*(1.3 if fore else 2.)+roll*1.4
                nf[1]+=size*(fold*(-4.5 if fore else 2.7)+(0.8 if fore else -3.1)*kick*(1 if s==1 else -.48))+advance*.28
                nf[2]+=size*(.35*fold+(0. if fore else max(0,kick*(1 if s==1 else -.48))*3.8))
            # Near-side torso already slumped. Far-side feet are drawn
            # up during lateral settlement instead of protruding rigidly.
            if s*roll<0:nf[2]+=abs(roll)*fold*(1.1 if hare else 3.)
            remap_leg(transformed,parts,key,nh,nf,fold,s,fore,hare,kick,settle,kind,roll)
    if kind!='tranes' and settle>0.:
        # On contact, distal soft surfaces yield slightly to the floor.
        # Never lift the torso because of a hoof or ear touching it; each
        # offending extremity is registered at the physical contact first.
        # On final poses this leaves flank, cheek and limbs contacting the
        # ground instead of perching on a long pinna or a cannon bone.
        for name,(v,f,m) in transformed.items():
            if name.startswith(('fore','hind','Ear','Dark ear tip','Antler')):
                q=v.copy(); q[:,2]+=np.maximum(0.,.045-q[:,2])*settle
                transformed[name]=(q,f,m)
    return ground(transformed,roll*(1.4 if hare else 2.5))

def bird(rest,fly,i):
    if i==0:return rest
    # The bird flinches into its shoulders, loses the right leg and
    # scrabbles left, flutters on one wing, then drops its breast and beak.
    # The far wing flicks once more while the near one remains grounded.
    drop=[0,.10,.55,.95,1.35,1.85,2.1,2.35,2.5,2.6,2.6,2.6][i]
    roll=[0,.03,.20,.31,.52,.62,.56,.63,.61,.62,.62,.62][i]
    pitch=[0,.04,-.10,-.25,-.34,-.36,-.31,-.27,-.23,-.22,-.22,-.22][i]
    advance=[0,-.12,-.1,.35,.55,.65,.70,.70,.70,.70,.70,.70][i]
    nod=[0,.15,-.25,-.50,-.76,-.88,-1.0,-.98,-1.05,-1.1,-1.1,-1.1][i]
    face_roll=[0,-.10,.10,.30,.45,.60,.63,.75,.80,.83,.83,.83][i]
    lwing=[0,.16,.76,.98,.53,.27,.12,.17,.10,.08,.08,.08][i]
    rwing=[0,.03,.36,.78,.96,.80,.54,.42,.49,.45,.45,.45][i]
    flap_phase=[0,5,4,5,10,10,11,5,10,10,10,10][i]
    extended,altitude=fly(flap_phase)
    center=V(0.,-.6,4.6);bodyR=rot(pitch,roll)
    def body(v):return at(v,center,bodyR)+V(0,advance,-drop)
    skull=rest['Head'][0].mean(axis=0);neck=V(0,1.7*1.1,5.0*1.1)
    skullnew=at(body(skull),body(neck),rot(x=nod,y=face_roll*.26,z=-.14*face_roll))
    headR=rot(x=-.25*face_roll,y=face_roll*1.35,z=-.55*face_roll)@rot(x=.1*face_roll)
    posed={}
    for key,(v,f,m) in rest.items():
        vv=body(v)
        if key.startswith(('Head','Bill','Eye','Throat')):
            vv=(v-skull)@headR.T+skullnew
            if key.startswith('Throat'):
                q=np.clip((v[:,2]-neck[2]+.3)/2.5,0,1)
                vv=body(v)*(1-q[:,None])+vv*q[:,None]
        elif key=='Neck':
            q=np.clip((v[:,2]-neck[2]+.30)/2.8,0,1)
            vv+=(at(vv,body(neck),rot(x=nod,y=face_roll*.26))-vv)*q[:,None]
        elif key.startswith(('Shoulder','Wing wrist','Primary','Secondary','Covert')):
            sign=1 if ' 1' in key else -1
            a=rwing if sign==1 else lwing
            # Two independent shoulder and wrist trajectories with an
            # asymmetric splayed, partially open final wing; each feather
            # has true closed/open geometry from the existing feather rig.
            target=extended[key][0].copy();target[:,2]-=altitude
            root=V(sign*1.42,.9,5.12)*1.1
            mix=v*(1-a)+target*a
            late=[0,0,.0,.08,.28,.45,.58,.68,.73,.75,.75,.75][i]
            # Once wing has landed, tip droops along ground rather than
            # sustaining a flight pose. Opposite wing remains tucked.
            mix=at(mix,root,ry(sign*(.15 if sign==1 else .10)*late))
            vv=body(mix)
            # Keep each feather fan flush with the ground once the breast
            # drops. A momentary downward flight key never props the bird
            # up on an absurd wingtip. Distal bending follows the fan.
            if i>=3:
                root_z=body(root)[2];dst=np.clip(np.abs(vv[:,0]-body(root)[0])/6.,0.,1.)
                vv[:,2]=np.maximum(vv[:,2]-(.65*late*dst),.22+dst*.08)
        elif key.startswith(('Thigh','Shank','Toe')):
            sign=1 if ' 1' in key else -1
            p=V(sign*.95,-.35,3.45)*1.1
            t=[0,.12,.55,.40,.80,.95,1.,1.,1.,1.,1.,1.][i] if sign==1 else [0,.03,.1,.4,.65,.83,.95,1.,1.,1.,1.,1.][i]
            # Distinct tucked hock and gripping/releasing claws; leg root
            # tracks body but toes flex toward the belly on their own arc.
            vv=body(at(v,p,rot(x=-1.05*t,y=sign*.25*t)))
            if key.startswith('Toe'):
                q=vv.mean(axis=0);vv=at(vv,q,rx(.5*t))
        elif key.startswith('Tail'):
            p=body(V(0,-3.2,3.8)*1.1);vlate=[0,.08,.22,.52,.36,.70,.50,.40,.36,.35,.35,.35][i]
            vv=at(vv,p,rot(x=.32*vlate,y=-.24*vlate))
        if m=='eye' and i>=8:m='hoof'
        posed[key]=(vv,f,m)
    return ground(posed,.5*roll)
