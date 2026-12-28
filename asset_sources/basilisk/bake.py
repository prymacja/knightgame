"""Blender background bake. The serpent raster and packer share our native grid."""
import sys
from pathlib import Path
from math import sin, cos, pi
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'snakes'))
sys.argv = [sys.argv[0], '--', str(HERE)]
import bake as b
import pack_atlases as pack
from bake import V, ell, tube, unit, smooth, lerp

b.SRC = pack.SRC = HERE
b.S = pack.S = 128
b.AX = pack.AX = 64
b.AY = pack.AY = 78
b.KINDS = ('basilisk',)
b.PAL['basilisk'] = dict(hide=(93,100,64),side=(125,118,71),saddle=(56,65,46),
    ridge=(147,137,87),belly=(173,139,84),belly_dark=(125,92,55),cheek=(111,83,60))
b.COMMON.update(web=(136,45,33),web_light=(174,65,40),web_dark=(87,31,29),
    bone=(201,161,91),talon=(157,123,71),eye=(244,192,65),socket=(36,27,23),
    pupil=(18,16,12),mouth=(154,51,43),wing_rib=(75,77,51))

def pose(kind,clip,i):
    p={}
    phase=2*pi*i/b.CLIPS[clip]
    walk=clip=='Walk'
    attack=clip=='Strike'
    flinch=clip=='Recoil'
    dying=clip=='Fall'
    if dying:i=min(i,6) # two identical settled frames
    fall=[0,.18,.46,.74,.96,1.,1.,1.][i] if dying else 0
    # Basilisk's last motion: recoil with one desperate wingbeat, left
    # tarsus gives way, chest falls, neck trails into a hooked curve,
    # opposite wing and long tongue follow through after impact.
    hip_z=(16,16.5,13.8,9.3,6.6,6.1,6.8,6.8)
    hip_x=(0,-.8,-1.7,-2.7,-3.0,-2.5,-2.7,-2.7)
    chest_z=(5,6.5,6.4,4.1,2.0,1.3,1.2,1.2)
    head_z=(42,45,36,22,10.5,6.6,4.9,4.9)
    head_x=(0,1.2,4.1,5.6,5.8,7.6,8.2,8.2)
    head_y=(10,5.2,7.1,13.2,21.5,23.5,24.3,24.3)
    neck_bend=(0,.7,1.0,1.0,.6,.35,.30,.30)
    head_pitch=(0,.14,-.12,-.36,-.30,-.10,.04,.04)
    head_roll=(0,-.04,.22,.46,.78,1.12,1.30,1.30)
    head_yaw=(0,-.12,-.28,-.45,-.66,-.83,-.90,-.90)
    wing_states={-1:(0,.7,.98,.90,.63,.54,.48,.48),1:(0,.42,.80,.98,.78,.6,.54,.54)}
    wing_limp={-1:(0,0,.12,.58,.94,1,1,1),1:(0,0,0,.3,.74,.93,1,1)}
    reach=[0,0,0,0,0,0,.14,.67,1,.91,.62,.34,.15,.06,.02,0][i] if attack else 0
    wind=sin(pi*i/8)**2 if attack and i<8 else 0
    kick=[0,.75,1,.68,.22,0][i] if flinch else 0
    flare=([0,.09,.28,.58,.85,1,1,.94,.82,.76,.71,.58,.4,.21,.06,0][i]
           if attack else kick*.93)
    gape=([0,.04,.16,.34,.61,.8,.93,1,.19,.04,.09,.16,.12,.08,.03,0][i]
          if attack else .35*kick)
    wave=phase if walk or clip=='Idle' else 0
    bob=(1-cos(2*wave))*.52 if walk else .48*sin(wave)
    lift=bob+1.6*wind-3*reach-2*kick-7*fall
    if dying:
        flare=0.;gape=(0,.51,1,.71,.40,.23,.17,.17)[i]
    sway=1.1*sin(wave) if walk else 0
    def pipe(name,pts,r,mat,n=7,ratio=1):
        p[name]=tube(V(pts),r,np.array(r)*ratio,mat,n)
    def plume(name,a,end,width,mat,axis):
        along=unit(end-a)
        wide=unit(np.cross(along,np.cross(axis,along)))
        thin=unit(np.cross(along,wide))
        verts=[]
        for t,w in [(0,.32),(.46,1),(.8,.68),(1,.035)]:
            center=lerp(a,end,t)+wide*(.5*sin(t*pi))
            for j in range(6):
                verts.append(center+w*(wide*width*cos(j*pi/3)+thin*.64*sin(j*pi/3)))
        faces=[(j*6+k,j*6+(k+1)%6,j*6+(k+1)%6+6,j*6+k+6) for j in range(3) for k in range(6)]
        p[name]=b.part(verts,faces,mat)
    hip=V((sway,0,16+lift))
    chest=hip+V((0,5+3*reach,5))
    head=V((sway*.5,10+17*reach-5*wind-6*kick+(sin(2*wave)*1.3 if walk else 0),
            42+lift-19*reach+1.4*wind-2*kick-24*fall))
    # Separate masses descend with delayed contact. The pelvis never
    # rotates as a rigid unit together with the skull and wing feathers.
    if dying:
        hip=V((hip_x[i],0,hip_z[i]));chest=hip+V((.5 if i>=3 else 0,5+1.5*fall,chest_z[i]))
        head=V((head_x[i],head_y[i],head_z[i]))
    # Tail rings lead continuously into breast and recurved neck.
    spine=[]; widths=[]; heights=[]
    for j in range(32,-1,-1):
        t=j/32
        a=4.95*t**2.5
        tail=V((sway*(1-t)+sin(6*t-wave)*t*5+9*(1-cos(a)),
                      -33*(1-(1-t)**2)+8*sin(a)*t,16+lift*(1-t)-12*sin(pi*t*.78)+4*t**3))
        if dying:
            # Posterior recoil reaches the tail late; gradually ground
            # its weight before it relaxes in the final arc.
            ripple=(0,.05,.22,.78,1,.47,.12,.12)[i]
            tail[0]+=hip_x[i]*(1-t)+5.0*ripple*sin(4*pi*t-i*.85)*t
            tail[1]+=ripple*3.0*sin(2*pi*t-i*.6)*t
            tail[2]=max(.5+6.8*(1-t)**1.4,hip_z[i]*(1-t)+.55*t+2.6*ripple*sin(pi*t)**2)
            if i==0:tail[2]=16-12*sin(pi*t*.78)+4*t**3
        spine.append(tail)
        widths.append(.48+6*(1-t)**1.4)
        heights.append(.48+7*(1-t)**1.4)
    for t in np.linspace(.1,1,10):
        spine.append(lerp(hip,chest,t))
        widths.append(6.5+.72*sin(pi*t));heights.append(7.5)
    for t in np.linspace(.055,1,18):
        neck=lerp(chest,head,t)+V((0,3.8*sin(2*pi*t)*(1-reach),0))
        if dying:
            neck+=V((-5.1*sin(pi*t)*neck_bend[i],-2.6*sin(pi*t)*fall,4.6*sin(pi*t)*neck_bend[i]))
        spine.append(neck)
        widths.append(3.2+3.3*(1-t)**3);heights.append(3.4+4.1*(1-t)**3)
    # Continuous cross sections through vertical and backward bends.
    verts=[];faces=[];colors=[]
    for j,q in enumerate(V(spine)):
        f=unit(V(spine[min(j+1,len(spine)-1)])-V(spine[max(0,j-1)]))
        side=unit(np.cross(f,V((0,0,1)))) if j<30 else V((1,0,0))
        up=unit(np.cross(side,f))
        for k in range(16):
            a=pi*k/8
            verts.append(q+widths[j]*cos(a)*side+heights[j]*sin(a)*up)
            if j:
                x=(j-1)*16+k;y=(j-1)*16+(k+1)%16
                faces.append((x,y,y+16,x+16))
                m='belly' if 9<=k<=14 else ('side' if k in [0,7,8,15] else 'hide')
                if (j+k%2)%3==0:m={'belly':'belly_dark','side':'hide','hide':'saddle'}[m]
                colors.append(m)
    p['Scaled mantle']=b.part(verts,faces,colors)
    basis=None
    if dying:
        cp,sp=cos(head_pitch[i]),sin(head_pitch[i]);cr,sr=cos(head_roll[i]),sin(head_roll[i]);cy,sy=cos(head_yaw[i]),sin(head_yaw[i])
        basis=V([[cy,-sy,0],[sy,cy,0],[0,0,1]])@V([[cr,0,sr],[0,1,0],[-sr,0,cr]])@V([[1,0,0],[0,cp,-sp],[0,sp,cp]])
    p['Skull']=ell(head,(4.5,5,4.55),'side',12,7,basis)
    def H(y,z,x=0):
        if dying:return head+basis@V((x,y,z))
        angle=-.39*reach+.12*wind
        return head+V((x,y*cos(angle)-z*sin(angle),z*cos(angle)+y*sin(angle)))
    pipe('Hooked bill',[H(2,.1),H(5,.35),H(8,.32),H(10,-.3),H(10.55,-2.5)],
         [3.4,2.9,1.9,1,.15],'bone',10,.75)
    pipe('Lower bill',[H(1,-2),H(5,-3-1.6*gape),H(9-2*gape,-2.75-5*gape)],[2.5,1.95,.32],'talon',8,.55)
    pipe('Tongue',[H(3,-1.7),H(8,-1.8-2*gape),H(11,-2.8-1.5*gape),
        H(14+2*gape,-5+sin(wave)),H(16+2*gape,-4.4+sin(wave))],[1,1.03,.96,.78,.23],'mouth')
    for j in range(6):
        plume('Comb%d'%j,H(2-j,3),H(1-j*2.65,10+.9*sin(j)-.38*j),2.1,
              ['web','web_light','web_dark'][j%3],V((0,1,0)))
    for sign in (-1,1):
        key=str(sign)
        for label,x,y,z,r,mat in [('Orbit',3.65,2.1,1.25,2,'socket'),('Iris',4.28,2.6,1.65,1.34,'eye'),('Pupil',5.04,2.95,1.85,.56,'pupil'),('Nostril',2,6.45,.95,.56,'socket')]:
            eye_close=(1,1,1,1,.78,.49,.30,.30)[i] if dying and label in ('Iris','Pupil') else 1
            p[label+key]=ell(H(y,z,x*sign),(r*.7,r,r*eye_close),mat,8,4,basis)
        p['Wattle'+key]=ell(H(4,-5.1,sign*1.35),(1.2,1.5,3.2),'web',8,5,basis)
        step=wave+(pi if sign<0 else 0)
        foot=V((sign*(4+2*fall),1+(5*cos(step) if walk else sign*1.6)-4*fall,.95+(4*max(0,sin(step)) if walk else 0)))
        thigh=hip+V((sign*3.4,1,0))
        knee=lerp(thigh,foot,.32)+V((sign*.65,3,0))
        ankle=lerp(thigh,foot,.59)+V((0,-3.3,0))
        if dying:
            brace=((-1==sign and (0,.05,.61,.90,1,1,1,1)[i])
                   or (0,0,.03,.35,.86,.98,1,1)[i])
            # Feet slip forward/out at different times; lower and upper
            # segments fold independently and remain attached.
            foot=V((sign*(4+5.0*brace),1+sign*1.6+6.3*brace,.92))
            thigh=hip+V((sign*3.4,1,-.4*brace))
            knee=lerp(thigh,foot,.32)+V((sign*(.65+1.9*brace),3+2.3*brace,0))
            ankle=lerp(thigh,foot,.59)+V((sign*1.4*brace,-3.3-2.0*brace,0))
        else:
            knee+=V((sign*1.2*fall,3.8*fall,-.5*fall))
            ankle+=V((sign*1.3*fall,-2.0*fall,.9*fall))
        pipe('Haunch'+key,[thigh,knee,ankle],[3.3,2.45,1.25],'side',9)
        pipe('Shank'+key,[ankle,foot],[1.24,1],'talon')
        for j in [-1,0,1,2]:
            tip=foot+V((j*2.7 if j!=2 else 0,5-abs(j) if j!=2 else -3,-.17))
            pipe('Digit%d'%j+key,[foot,tip,tip+V((.4*j,1 if j!=2 else -1,-.59))],[.92,.56,.11],'bone',6)
        if dying:flare=wing_states[sign][i]
        limp=wing_limp[sign][i] if dying else 0
        root=chest+V((sign*4,0,1))
        def wing(x,y,z):
            return root+V((sign*x,y,z))
        elbow=wing(3+8*flare,-7+3*flare,1+6*flare)
        wrist=wing(4+16*flare,-4+1*flare,2+11*flare)
        if dying:
            # Free wrist lags behind the body: the impact collapses the
            # near wing, then the far wing sheds its lift and splays.
            elbow[2]=lerp(elbow[2],4.0,limp)
            wrist[2]=lerp(wrist[2],2.7,limp)
            elbow[1]-=4*limp;wrist[1]-=5.5*limp
        pipe('Wing'+key,[root,elbow,wrist],[2.65,2.4,1.55],'saddle')
        for row in range(3):
            for j in range(10):
                u=j/9
                a=lerp(elbow,wrist,u) if row==0 else lerp(root,wrist,u)
                closed=wing(2.4+3*u+.6*row,-20-6*u+row*6,-12+5*u+row*1.2)
                opened=wing(5+32*u+7*sin(pi*u)-row*5*u,-1-10*u+row*1.7,-11+30*u+row*3)
                end=lerp(closed,opened,flare)
                if dying:
                    end[2]=lerp(end[2],1.3+row*.36+.4*sin(pi*u),limp)
                    end[1]-=limp*2.7*u
                mat=[['saddle','wing_rib'],['hide','side'],['ridge','hide']][row][j%2]
                plume('Flight%d.%d.'%(row,j)+key,a,end,2+1.5*flare-row*.25,mat,V((sign*flare,.4,1)))
    if dying:
        # Planted contacts compress individually against the ground. No
        # whole-body correction can lift the pelvis or pivot the actor.
        for v,_,_ in p.values():v[:,2]=np.maximum(v[:,2],0.03)
    return p

b.pose=pose
if __name__=='__main__':b.main()
