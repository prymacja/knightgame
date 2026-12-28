"""Native model-driven serpent family. Blender 5.3: blender -b --python bake.py -- <shadow_output>.
Coordinates: model units = native texels, forward +Y, Z up; runtime east heading is 0.
The exact same fixed-topology posed meshes are used for sprites, editable shape keys, and
conservative shadow surface voxels. Offline software raster, no GPU/render dependencies.
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json, sys, time
from math import sin, cos, pi
from mathutils import Vector
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'snakes'; ART=ROOT/'abbey4'/'art'
SHADOW=pathlib.Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else SRC/'shadow_output'
SHADOW.mkdir(parents=True,exist_ok=True)
CLIPS={'Idle':8,'Walk':12,'Strike':16,'Recoil':6,'Fall':8}
KINDS=('giant_snake','two_legged_snake','winged_snake')
S=112; AX,AY=56,63; SS=2
V=lambda x:np.asarray(x,dtype=np.float32)
def unit(v):
    v=V(v);return v/max(float(np.linalg.norm(v)),1e-8)
def lerp(a,b,t):return V(a)*(1-t)+V(b)*t
def smooth(t):t=max(0.,min(1.,t));return t*t*(3-2*t)
PAL={
'giant_snake':{'hide':(101,108,66),'side':(130,126,78),'saddle':(63,73,43),'ridge':(133,138,84),'belly':(179,151,98),'belly_dark':(139,113,74),'cheek':(88,94,58)},
'two_legged_snake':{'hide':(90,106,74),'side':(118,127,83),'saddle':(54,73,50),'ridge':(137,148,91),'belly':(173,146,91),'belly_dark':(135,112,75),'cheek':(80,96,63)},
'winged_snake':{'hide':(97,100,66),'side':(127,120,75),'saddle':(62,68,44),'ridge':(142,135,84),'belly':(174,142,91),'belly_dark':(134,104,69),'cheek':(83,89,55)}}
COMMON={'bone':(187,167,119),'mouth':(93,39,34),'eye':(213,148,37),'pupil':(44,30,22),'socket':(51,49,32),
        'talon':(155,137,93),'web':(125,80,61),'web_dark':(87,51,43),'web_light':(151,101,70),'wing_rib':(117,104,68)}
CATEGORY={m:2 for m in ('eye','pupil','socket')}
CATEGORY.update({m:3 for m in ('belly','belly_dark','mouth')})
CATEGORY.update({m:4 for m in ('bone','talon')})
CATEGORY.update({m:5 for m in ('web','web_dark','web_light')})
GLOSS={'hide':.16,'side':.15,'saddle':.15,'ridge':.22,'cheek':.17,'belly':.11,'belly_dark':.1,'bone':.35,'mouth':.18,'eye':.62,'pupil':.25,'socket':.08,'talon':.26,'web':.07,'web_dark':.06,'web_light':.08,'wing_rib':.17}
def part(verts,faces,mat):
    return V(verts),list(faces),[mat]*len(faces) if isinstance(mat,str) else mat

# Elliptical sections of a fixed-topology swept tube, with true face materials.
def tube(points,rxs,rzs,mats='hide',n=10,roll=0.):
    verts=[];faces=[];colors=[]
    for j,p in enumerate(points):
        tangent=unit(points[min(j+1,len(points)-1)]-points[max(0,j-1)])
        lat=unit(np.cross(tangent,V((0,0,1)))) if abs(tangent[2])<.98 else unit((1,0,0))
        up=unit(np.cross(lat,tangent))
        for k in range(n):
            angle=2*pi*k/n+(roll(j) if callable(roll) else roll)
            verts.append(p+rxs[j]*cos(angle)*lat+rzs[j]*sin(angle)*up)
    faces.append(tuple(range(n-1,-1,-1)));colors.append('hide' if callable(mats) else mats)
    for j in range(len(points)-1):
        for k in range(n):
            a=j*n+k;b=j*n+(k+1)%n
            faces.append((a,b,b+n,a+n));colors.append(mats(j,k,n) if callable(mats) else mats)
    faces.append(tuple(range(len(verts)-n,len(verts))));colors.append('hide' if callable(mats) else mats)
    return part(verts,faces,colors)

def ell(center,size,mat,n=10,lat=5,basis=None):
    verts=[V((0,0,-1))]
    for j in range(1,lat):
        pitch=-pi/2+pi*j/lat
        for k in range(n):
            a=2*pi*k/n;verts.append(V((cos(pitch)*cos(a),cos(pitch)*sin(a),sin(pitch))))
    verts.append(V((0,0,1)));v=V(verts)*V(size)
    if basis is not None:v=v@basis.T
    v+=V(center);faces=[]
    for k in range(n):faces.append((0,1+(k+1)%n,1+k))
    for j in range(lat-2):
        a,b=1+j*n,1+(j+1)*n
        for k in range(n):faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
    start=len(verts)-1-n;top=len(verts)-1
    for k in range(n):faces.append((top,start+k,start+(k+1)%n))
    return part(v,faces,mat)
def segment(a,b,r1,r2,mat='hide',n=7):
    return tube(V([a,b]),[r1,r2],[r1,r2],mat,n)
def head_loft(center,basis,rings,mat,n=10):
    pts=[];faces=[];colors=[]
    for y,z,rx,rz in rings:
        for k in range(n):
            a=2*pi*k/n
            pts.append(center+basis@V((rx*cos(a),y,z+rz*sin(a))))
    faces.append(tuple(range(n-1,-1,-1)));colors.append(mat)
    for j in range(len(rings)-1):
        for k in range(n):
            a=j*n+k;b=j*n+(k+1)%n
            faces.append((a,b,b+n,a+n))
            ang=2*pi*(k+.5)/n
            colors.append('cheek' if mat=='hide' and sin(ang)<-.24 else 'ridge' if mat=='hide' and sin(ang)>.72 else mat)
    faces.append(tuple(range(len(pts)-n,len(pts))));colors.append(mat)
    return part(pts,faces,colors)
def states(clip,i):
    cycle=2*pi*i/CLIPS[clip]
    rise=0.; snap=0.; gape=0.; flare=0.; fall=0.; shift=0.
    if clip=='Idle':rise=.03+.035*(.5+.5*sin(cycle));gape=.012
    if clip=='Walk':rise=.04+.035*sin(cycle);shift=cycle
    if clip=='Strike':
        rise=[.07,.20,.43,.70,.91,1.,1.,.86,.52,.52,.67,.59,.42,.26,.12,.07][i]
        snap=[0,0,0,0,-.08,-.14,-.2,.35,1.,.8,.18,0,0,0,0,0][i]
        gape=[0,.03,.10,.26,.55,.72,.92,1.,.86,.42,.22,.12,.05,0,0,0][i]
        flare=[0,.12,.4,.72,.94,1.,1.,1.,.94,.76,.53,.42,.27,.15,.06,0][i]
    if clip=='Recoil':
        rise=[.15,.42,.35,.21,.10,.05][i];snap=[-.2,-.55,-.33,-.18,-.05,0][i];gape=[.2,.37,.24,.1,0,0][i];flare=[.2,.48,.35,.20,.05,0][i]
    if clip=='Fall':
        fall=[0,.13,.34,.63,.86,1.,1.,1.][i];rise=.08*(1-fall);gape=.08+.2*fall;flare=.25*sin(pi*fall)
    return cycle,rise,snap,gape,flare,fall,shift

# Fall is a deliberately staggered pose-to-pose action, not a rotation of
# the living silhouette. Each species reacts to the hit with its own
# cervical arch, loss of tone, traveling trunk wave and final head settle.
# Indices: initial read, recoil, failed brace, impact, follow-through,
# terminal twitch, then two held corpse poses.
DEATH_KEYS={
    'giant_snake':dict(rise=(.0475,.59,.30,.02,0,.03,0,0),
        gape=(.012,.72,.90,.63,.24,.14,.12,.12),
        wave=(0,.48,.97,.56,.26,.12,0,0),
        curl=(0,.02,.22,.52,.79,1,1,1),
        head=(0,.18,-.34,-.67,-.76,-.70,-.74,-.74),
        roll=(0,.13,.36,.78,1.05,1.00,1.10,1.10)),
    'two_legged_snake':dict(rise=(.0475,.27,.25,.13,.01,0,0,0),
        gape=(.012,.59,.78,.62,.32,.25,.24,.24),
        wave=(0,.28,.59,.74,.36,.16,0,0),
        curl=(0,.05,.18,.38,.60,.82,1,1),
        head=(0,.12,.28,.45,.90,1.04,1.02,1.02),
        roll=(0,.05,.18,.30,.68,.75,.86,.86)),
    'winged_snake':dict(rise=(.0475,.50,.35,.13,.02,0,0,0),
        gape=(.012,.64,.78,.51,.20,.14,.12,.12),
        wave=(0,.32,.71,.83,.40,.16,0,0),
        curl=(0,.04,.16,.50,.75,.92,1,1),
        head=(0,-.12,-.36,-.62,-.91,-.98,-.95,-.95),
        roll=(0,.07,.29,.67,.91,.95,1,1)),
    'king_cobra':dict(rise=(.0475,.84,.72,.26,.04,0,0,0),
        gape=(.012,.44,.74,.90,.47,.20,.16,.16),
        wave=(0,.29,.62,.91,.50,.26,0,0),
        curl=(0,.06,.24,.49,.79,.97,1,1),
        head=(0,-.05,-.28,-.43,-.82,-.99,-1.02,-1.02),
        roll=(0,.07,.32,.59,.94,1.18,1.24,1.24)),
}
DEATH_HOOD=(0,.92,1,.81,.45,.22,.07,.07)
DEATH_WINGS={-1:(0,.83,1,.65,.52,.43,.42,.42),1:(0,.48,.87,.80,.64,.53,.49,.49)}

def pose(kind,clip,i):
    cyc,rise,snap,gape,flare,fall,shift=states(clip,i)
    death=DEATH_KEYS[kind] if clip=='Fall' else None
    if death:
        rise=death['rise'][i];gape=death['gape'][i]
    parts={}
    # A true slithering centreline: integrate unit tangents along fixed arc
    # steps. Raising uses pitch (not stretching the neck or filling a blob).
    # Preserve the original neck, shoulder, and body pivot samples. Only
    # the grounded posterior is elongated: 40% extra total arc length,
    # smoothly tapering to the original length before the pivot. Double
    # the posterior ring density so the additional length is actual model
    # geometry, not stretched or scaled sprite pixels.
    base_ss=np.linspace(0,1,38)
    tail_samples=18
    ss=np.concatenate((np.linspace(0,base_ss[tail_samples],tail_samples*2+1),base_ss[tail_samples+1:]))
    count=len(ss);length=54.
    def extension(s):
        return 1.+.95*(1-smooth((s-.37)/.10))
    def radius(s):
        return float(np.interp(s,[0,.06,.22,.42,.60,.73,.86,1.],[.12,.76,1.95,2.95,3.5,3.15,2.4,2.05]))
    def r(s):
        return radius(s)*(1.+(.16*math.exp(-((s-.72)/.16)**2) if kind=='two_legged_snake' else 0))
    def direction(s):
        tail=1-smooth((s-.58)/.40)
        # A little more posterior curvature for the longer slithering
        # tail; anterior gait and bite direction remain unchanged.
        rear_phase=.7*pi*(1-smooth(s/.47))
        wave=1.16*sin(3.55*pi*s-shift+.38-rear_phase)
        # Lateral undulation travels back from the leading head: s is
        # tail->head, so positive time phase moves a bend toward smaller s.
        # The more modest tangent amplitude limits lateral thrashing.
        # Integrate physical arc coordinate (including extended posterior)
        # so successive body sections follow the same traveling curve.
        if clip=='Walk':
            arc_u=float(np.interp(s,[0,.37,.47,1.],[0,.49,.59,1.]))
            envelope=.64*(1-smooth((arc_u-.71)/.29))+.16
            wave=envelope*sin(4*pi*arc_u+shift+.38)
            tail=1.

        yaw=(wave*tail + .14*sin(cyc)*(1-tail)*(clip in ('Idle','Walk')))*(1-.70*rise*(1-tail))
        yaw*=1-0.18*fall
        if death:
            # The first contraction is cervical, then travels towards the
            # tail. As the wave dies the tail relaxes into a broad ground
            # curve while the head and neck kink independently.
            q=death['curl'][i];amp=death['wave'][i]
            posterior=1-smooth((s-.46)/.33)
            kink=smooth((s-.68)/.31)
            locked=1.28*sin(3.2*pi*s+.52)*posterior
            if kind=='two_legged_snake':locked=.95*sin(3.25*pi*s-.9)*posterior
            if kind=='winged_snake':locked=1.30*sin(3.1*pi*s+1.15)*posterior
            if kind=='king_cobra':locked=1.48*sin(3.65*pi*s-.48)*posterior
            wavephase=4.8*pi*s + i*.98
            yaw=(1-q)*yaw+q*locked+amp*.79*sin(wavephase)*posterior
            yaw+=death['head'][i]*kink+amp*.25*sin(wavephase+.6)*kink

        # The lower trunk remains on the ground, the upper 45% arches.
        raised=smooth((s-.48)/.16)*(1-smooth((s-.87)/.13))
        pitch=(.13+.16*smooth((s-.69)/.27))*(1-rise)*(1-fall)*smooth((s-.60)/.4)
        pitch+=rise*1.52*raised
        if death:
            # A temporary neck arch is followed by a descending cervical
            # tip, not a body-wide tilt. The rear remains planted except
            # for a passing tiny contraction ripple.
            tip=smooth((s-.85)/.15)
            pitch-=tip*(.65*rise + .27*death['curl'][i])
            pitch+=.085*death['wave'][i]*sin(4.5*pi*s+i*.98)*(1-smooth((s-.55)/.27))
        pitch-=.23*max(0,snap)*smooth((s-.82)/.18)
        # Recoil draws the head back rather than changing the tail length.
        yaw+=.23*snap*smooth((s-.8)/.2) if snap<0 else 0
        return V((sin(yaw)*cos(pitch),cos(yaw)*cos(pitch),sin(pitch)))
    path=[V((0,0,0))]
    for j in range(1,count):
        mid=float((ss[j-1]+ss[j])*.5)
        arc=length*float(ss[j]-ss[j-1])*extension(mid)
        path.append(path[-1]+direction(mid)*arc)
    path=V(path);anchor=path[19+tail_samples,:2].copy()
    path[:,:2]-=anchor
    rx=np.array([r(float(s)) for s in ss],np.float32)
    rz=rx*.88
    # Belly on the floor, stable pivot at the middle trunk, real clearance.
    path[:,2]+=rz+.12
    if fall and not death:
        path[:,0]+=fall*2.7*np.sin(ss*pi*.96)
        path[:,2]*=1-.17*fall
        path[:,2]=np.maximum(path[:,2],rz*.91)
    if death:
        # Integrate the same arc length but keep belly scutes above the
        # floor; no disconnected lift/tipping of the posterior.
        neck_weight=np.array([smooth((s-.55)/.27) for s in ss])
        path[:,2]=np.maximum(path[:,2],rz+.12)
        if i>=4:
            path[:,2]=(path[:,2]*(1-neck_weight*.70*death['curl'][i])
                        +(rz+.12)*neck_weight*.70*death['curl'][i])
    # Dorsal chevrons, paler edge of the saddles, and belly scutes. Stable
    # polygon pigment moves with the skin instead of screen-space noise.
    def markings(j,k,n):
        s=(ss[j]+ss[j+1])*.5;a=2*pi*(k+.5)/n
        j-=tail_samples  # preserve the original forebody material markings
        bottom=sin(a)
        if bottom<-.28:
            return 'belly_dark' if j%3==0 else 'belly'
        stripe=(j+int(abs(cos(a))*2.5)+int(j//8))%8
        if bottom>.26 and stripe in (1,2) and s<.92:return 'saddle'
        if bottom>.62 and stripe in (0,5,6):return 'ridge'
        if abs(bottom)<.38 and j%5 not in (1,2):return 'side'
        return 'hide'
    parts['Serpentine hide and scutes']=tube(path,rx,rz,markings,n=12,
        roll=(lambda j:death['roll'][i]*smooth((ss[j]-.57)/.43)) if death else fall*.50)
    H=path[-1].copy()
    fwd=unit(direction(.999))
    if fall and not death:fwd=unit(lerp(fwd,(.35,.93,-.13),fall))
    if death:
        fwd=unit(path[-1]-path[-2])
    lateral=unit(np.cross(fwd,(0,0,1)));up=unit(np.cross(lateral,fwd))
    if fall:
        lat0=lateral.copy();up0=up.copy()
        roll=death['roll'][i] if death else fall*1.12
        lateral=lat0*cos(roll)+up0*sin(roll)
        up=up0*cos(roll)-lat0*sin(roll)
    B=np.stack((lateral,fwd,up),axis=1)
    local=lambda x:H+B@V(x)
    dragon=kind=='two_legged_snake'
    muzzle=6.6 if dragon else 5.35
    cheek=3.45 if dragon else 3.10
    # Wedge-shaped skull, narrow muzzle, pronounced side brow. Head itself
    # does not change size when the neck arches or the jaws articulate.
    parts['Crown and muzzle']=head_loft(H,B,[(-2.2,.1,1.85,1.65),(-.8,.55,cheek,2.24),(1.5,.42,cheek*.93,1.93),(muzzle-1.0,.17,2.05,1.29),(muzzle,.0,1.45,.84)],'hide',10)
    pivot=local((0,-.65,-.95))
    ang=-(.09+.77*gape)
    jf=fwd*cos(ang)+up*sin(ang);ju=up*cos(ang)-fwd*sin(ang)
    JB=np.stack((lateral,jf,ju),axis=1)
    parts['Articulated lower jaw']=head_loft(pivot,JB,[(-.3,-.25,1.6,.6),(1.,-.12,cheek*.82,.64),(muzzle-.55,-.05,1.4,.55),(muzzle+.30,-.02,.92,.35)],'belly_dark',10)
    # Oral cavity is bounded by the jaw. Teeth are deliberately tiny and
    # only emerge from behind the lips as the mouth opens.
    parts['Inner mouth']=head_loft(pivot,JB,[(.25,.25,1.45,.24),(1.8,.25,1.9,.27),(muzzle-.1,.22,.99,.17)],'mouth',8)
    for side in (-1,1):
        E=local((side*(cheek-.28),1.45,1.13))
        parts[f'Brow {side}']=ell(local((side*(cheek-.65),1.12,1.82)),(.87,1.45,.59),'ridge',8,4,B)
        parts[f'Eye socket {side}']=ell(E,(.66,.93,.79),'socket',8,4,B)
        lens=E+B@V((side*.40,.16,.03))
        eye_slump=(1,1,1,1,.75,.50,.30,.30)[i] if death else 1
        parts[f'Amber eye {side}']=ell(lens,(.43,.81,.62*eye_slump),'eye',8,4,B)
        parts[f'Vertical pupil {side}']=ell(lens+B@V((side*.30,.20,0)),(.13,.19,.53*eye_slump),'pupil',6,4,B)
        parts[f'Nostril {side}']=ell(local((side*1.23,muzzle-.30,.41)),(.38,.38,.27),'socket',6,3,B)
        fang_root=local((side*1.38,muzzle-1.15,-.88))
        fang_tip=local((side*1.20,muzzle-1.02,-.88-1.8*gape))
        # Keep a nonzero tooth segment even while hidden under the closed jaw.
        if gape<.05:fang_tip=local((side*1.20,muzzle-1.02,-.98))
        parts[f'Fang {side}']=segment(fang_root,fang_tip,.33,.06,'bone',6)
        if dragon:
            # Compact dragon-like cheek horn, not a long separate antler.
            root=local((side*2.65,-1.00,1.68)); tip=local((side*3.25,-3.15,3.55))
            parts[f'Cheek horn {side}']=segment(root,tip,.82,.08,'talon',7)
    if dragon:
        # Distinct raised nasal crest, then two small front legs, with all
        # three claw tips attached continuously to the planted forefoot.
        parts['Nasal ridge']=head_loft(H,B,[(.1,1.88,.8,.42),(2.3,1.45,.64,.40),(4.9,.9,.42,.24)],'ridge',8)
        shoulder_index=26+tail_samples;P=path[shoulder_index];t=unit(path[shoulder_index+1]-path[shoulder_index-1])
        lat=unit(np.cross(t,(0,0,1)))
        for side in (-1,1):
            gait=sin(cyc+(pi if side<0 else 0)) if clip=='Walk' else 0.
            lift=.7*max(0,cos(cyc+(pi if side<0 else 0))) if clip=='Walk' else 0.
            A=P+lat*side*rx[shoulder_index]*.72+V((0,.15,-.15))
            El=A+lat*side*3.15+V((.15,1.35,-1.55-rise*1.2))
            footz=max(.75+lift,float(P[2])-5.1)
            F=A+lat*side*4.65+V((0,3.2+gait*1.8+1.15*rise,footz-A[2]))
            if fall and not death:F=lerp(F,A+lat*side*4.4+V((0,-1.3,.25-A[2])),fall)
            if death:
                # Near foreleg buckles early; the other braces, drags and
                # folds later. These trajectories keep paws grounded while
                # shoulder follows the shifting serpentine trunk.
                buckle=((-1==side and (0,.05,.60,.92,1,1,1,1)[i])
                        or (0,0,.08,.28,.72,.95,1,1)[i])
                scrape=((0,0,.15,.65,.95,1,1,1) if side<0 else (0,0,0,.3,.5,.89,1,1))[i]
                El=lerp(El,A+lat*side*3.0+V((0,-1.8,.85-A[2])),buckle)
                F=lerp(F,A+lat*side*(5.2 if side<0 else 4.1)+V((0,-3.15,.74-A[2])),scrape)
            parts[f'Forelimb shoulder {side}']=ell(A,(1.6,1.65,1.5),'hide',8,5)
            parts[f'Upper forelimb {side}']=segment(A,El,1.45,.98,'hide',8)
            parts[f'Forelimb elbow {side}']=ell(El,(.92,.93,.95),'cheek',8,5)
            parts[f'Lower forelimb {side}']=segment(El,F,.98,.70,'cheek',8)
            parts[f'Forepaw {side}']=ell(F,(1.48,1.56,.74),'hide',8,4)
            for claw in (-1,0,1):
                start=F+lat*claw*.68+V((0,.72,-.06));tip=start+V((claw*.18,1.55,-.35))
                parts[f'Foreclaw {side}.{claw}']=segment(start,tip,.35,.06,'talon',6)
    if kind=='winged_snake':
        # Two miniature bat-like membranes. Folds have the same topology
        # as open wings and attach to the same chest ring throughout motion.
        j=25+tail_samples;P=path[j];t=unit(path[j+1]-path[j-1]);forward=unit((t[0],t[1],0));lat=unit(np.cross(forward,(0,0,1)))
        # Fold along the slithering back; flare rotates the ribs outward
        # and upward from the wing shoulder on both sides.
        for side in (-1,1):
            if death:flare=DEATH_WINGS[side][i]
            A=P+lat*side*rx[j]*.66+V((0,0,.70))
            # Frontal raised wing fan: anatomical lateral axis is fixed
            # to the creature heading (+Y), independent of a passing
            # trunk wave. The fan plane is near perpendicular to +Y.
            # Small depth offsets give the membrane physical cupping.
            opened=[(6.6,.9,6.2),(14.6,1.7,12.4),(20.0,.2,7.6),(14.9,-2.8,-1.3),(5.9,-3.6,-4.1)]
            root=P+V((side*rx[j]*.66,0,.70))
            A=lerp(A,root,flare)
            # In the closed pose the elbow and folded finger bundle lie
            # almost flush to the slithering upper flank. Follow the actual
            # flexed body at each attachment (a straight folded panel would
            # float away from it as the snake bends). The membrane folds
            # into the narrow space underneath the stacked fingers rather
            # than remaining a visible miniature spread wing.
            folded_rings=(j-2,j-5,j-7,j-8,j-6)
            fold=[];tucked=[]
            for k,ring in enumerate(folded_rings):
                tang=unit(path[ring+1]-path[ring-1]);slat=unit(np.cross(tang,(0,0,1)))
                # Slight alternating overlap makes the folded spars read as
                # a rib bundle. Tucked web lies just on its inner surface.
                offset=.66+.035*(k%2)
                surface=slat*side*rx[ring]*offset+V((0,0,rz[ring]*.80))
                fold.append(path[ring]+surface)
                tucked.append(path[ring]+surface*.38)
            spread=[root+V((side*x,y,z)) for x,y,z in opened]
            if death:
                # The free wing catches air first then the far wing lags;
                # tips droop independently as spars collapse at impact.
                droop=((0,.05,.14,.72,.93,1,1,1) if side<0 else (0,.02,.08,.40,.74,.97,1,1))[i]
                spread=[V((v[0],v[1]-droop*(k+1)*.52,max(.28,v[2]*(1-.93*droop)))) for k,v in enumerate(spread)]
                # Last exposed web lies flat beside the torso, not above it.

            W=[lerp(a,b,flare) for a,b in zip(fold,spread)]
            web=[lerp(a,b,flare) for a,b in zip(tucked,spread)]
            # Rear membrane attachment lies directly on the same trunk.
            rear_index=20+tail_samples
            rear=path[rear_index]+lat*side*rx[rear_index]*.53+V((0,0,.48))
            # The fully deployed trailing edge joins the lower flank,
            # rather than stretching far down the curved tail.
            rear=lerp(rear,P+V((side*rx[j]*.53,-2.6,-.65)),flare)
            # Triangulated membrane panels with a subtle scalloped free
            # edge. At full spread the web and actual spars align exactly.
            vertices=[A,web[0],web[1],web[2],web[3],web[4],rear]
            for a,b in ((web[1],web[2]),(web[2],web[3]),(web[3],web[4]),(web[4],rear)):
                vertices.append(lerp(lerp(a,b,.5),web[0],.17))
            faces=[(0,1,5),(0,5,6),(1,2,7),(1,7,3),(1,3,8),(1,8,4),(1,4,9),(1,9,5),(5,10,6)]
            cols=['web_dark','web_dark','web_light','web','web','web_dark','web_light','web','web_dark']
            parts[f'Flight membrane {side}']=part(vertices,faces,cols)
            parts[f'Wing shoulder {side}']=segment(A,W[0],.8,.60,'wing_rib',8)
            for k in (1,2,3,4):
                parts[f'Wing spar {side}.{k}']=segment(W[0],W[k],.49 if k==1 else .38,.12,'wing_rib',7)
    if death:
        for v,_,_ in parts.values():v[:,2]=np.maximum(v[:,2],0.025)
    return parts

def png(path,im):
    h,w=im.shape[:2]
    def chunk(t,x):return struct.pack('>I',len(x))+t+x+struct.pack('>I',zlib.crc32(t+x)&0xffffffff)
    data=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(data,7))+chunk(b'IEND',b''))
def triangles(parts):
    points=[];mats=[]
    for _,(verts,faces,colors) in parts.items():
        for f,mat in zip(faces,colors):
            for j in range(1,len(f)-1):
                points.append(verts[[f[0],f[j],f[j+1]]]);mats.append(mat)
    return V(points),mats
BAYER=V([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/15-.5
def raster(points,mats,kind,heading):
    theta=heading*pi/4-pi/2;c,s=cos(theta),sin(theta)
    rot=V([[c,-s,0],[s,c,0],[0,0,1]])
    world=points@rot.T
    # Identical orthographic projection and canonical east shadow coordinate
    # system: x, y-z with two world units per native sprite texel.
    xy=np.stack(((AX+world[:,:,0])*SS,(AY+world[:,:,1]-world[:,:,2])*SS),axis=2)
    depth=world[:,:,1]+world[:,:,2]
    norms=np.cross(world[:,1]-world[:,0],world[:,2]-world[:,0])
    norms/=np.maximum(1e-6,np.linalg.norm(norms,axis=1)[:,None])
    view=V((0,.7071068,.7071068));norms[norms@view<0]*=-1
    light=unit((-.52,-.30,.84))
    key=np.maximum(0,norms@light)
    rim=(1-np.abs(norms@view))**1.5
    # Broad, stepped facet shading with localized high lights and no black
    # contour stroke. Pigment remains muted so lantern highlights have room.
    value=(.63+np.floor(key*5)/5*.61)*(1-.22*rim)
    palette=PAL[kind]|COMMON
    rgb=np.array([palette[mat] for mat in mats],np.float32)*value[:,None]
    rgb+=np.maximum(0,key-.78)[:,None]*V((21,16,8))
    # Eye amber has tiny high-value accent not a luminous outline.
    eye=np.array([m=='eye' for m in mats]);rgb[eye]=V(COMMON['eye'])*(.83+.17*key[eye,None])
    rgb=np.clip(rgb,8,230)
    # Screen-projected upper/lateral normals in registered material page.
    screen_y=(norms[:,2]-norms[:,1])*.7071068
    surface=np.clip(np.column_stack((.5+.5*norms[:,0],.5+.5*screen_y,[GLOSS[m] for m in mats]))*255,0,255)
    dim=S*SS;grid=np.arange(dim,dtype=np.float32)+.5
    buf=np.full((dim,dim),-1e9,np.float32);col=np.zeros((dim,dim,3),np.float32);spec=np.zeros_like(col)
    tags=np.zeros((dim,dim),np.uint8);ids=np.array([CATEGORY.get(m,1) for m in mats],np.uint8)
    xx=xy[:,:,0];yy=xy[:,:,1]
    aa=np.clip(np.floor(xy.min(1)).astype(int),0,dim);bb=np.clip(np.ceil(xy.max(1)).astype(int)+1,0,dim)
    den=(yy[:,1]-yy[:,2])*(xx[:,0]-xx[:,2])+(xx[:,2]-xx[:,1])*(yy[:,0]-yy[:,2])
    for j in np.flatnonzero((np.abs(den)>1e-7)&(aa[:,0]<bb[:,0])&(aa[:,1]<bb[:,1])):
        x0,y0=aa[j];x1,y1=bb[j];X=grid[None,x0:x1];Y=grid[y0:y1,None]
        a=((yy[j,1]-yy[j,2])*(X-xx[j,2])+(xx[j,2]-xx[j,1])*(Y-yy[j,2]))/den[j]
        b=((yy[j,2]-yy[j,0])*(X-xx[j,2])+(xx[j,0]-xx[j,2])*(Y-yy[j,2]))/den[j];c=1-a-b
        z=a*depth[j,0]+b*depth[j,1]+c*depth[j,2]
        slab=buf[y0:y1,x0:x1];hit=(a>=-1e-6)&(b>=-1e-6)&(c>=-1e-6)&(z>slab)
        slab[hit]=z[hit];col[y0:y1,x0:x1][hit]=rgb[j];spec[y0:y1,x0:x1][hit]=surface[j];tags[y0:y1,x0:x1][hit]=ids[j]
    coverage=(buf>-1e8).reshape(S,SS,S,SS).sum((1,3));alpha=coverage>=2
    count=np.maximum(coverage,1)[:,:,None]
    rgba=np.zeros((S,S,4),np.uint8);sm=rgba.copy()
    dither=np.tile(BAYER,(S//4,S//4))[:S,:S,None]*3.6
    c=np.clip(np.round((col.reshape(S,SS,S,SS,3).sum((1,3))/count+dither)/4)*4,0,255)
    v=np.clip(np.round(spec.reshape(S,SS,S,SS,3).sum((1,3))/count),0,255)
    rgba[alpha,:3]=c[alpha];sm[alpha,:3]=v[alpha];rgba[alpha,3]=255;sm[alpha,3]=255
    # Category ID is the dominant visible supersample material, never
    # inferred from shaded pigment. Preserve exact registered alpha.
    tagged=tags.reshape(S,SS,S,SS)
    votes=np.stack([(tagged==k).sum((1,3)) for k in range(1,6)],axis=2)
    palette=np.zeros_like(rgba)
    palette[alpha,0]=(np.argmax(votes,axis=2)+1)[alpha];palette[alpha,3]=255
    # A single connected body is needed at native scale; remove only true
    # isolated coverage flecks from subpixel tips, not actual anatomy.
    yy,xx=np.where(alpha);left=set(zip(yy.tolist(),xx.tolist()));groups=[]
    while left:
        todo=[left.pop()];body=list(todo)
        while todo:
            y,x=todo.pop()
            for dy in (-1,0,1):
                for dx in (-1,0,1):
                    q=(y+dy,x+dx)
                    if q in left:left.remove(q);todo.append(q);body.append(q)
        groups.append(body)
    groups.sort(key=len,reverse=True)
    dropped=sum(map(len,groups[1:]))
    for g in groups[1:]:
        for y,x in g:rgba[y,x]=0;sm[y,x]=0;palette[y,x]=0
    return rgba,sm,palette,dropped
def shadow_tile(points):
    # Native canonical east projection, then convert to world units.
    r=V([[0,1,0],[-1,0,0],[0,0,1]])
    t=(points@r.T)*2
    mn=t.min((0,1));mx=t.max((0,1))
    assert np.all(mn[:2]>=-96) and np.all(mx[:2]<96) and mn[2]>=-16 and mx[2]<112,(mn,mx)
    steps=np.maximum(1,np.ceil(np.linalg.norm(t-np.roll(t,1,axis=1),axis=2).max(1)).astype(int))
    occupied=np.zeros((48,48,32),bool)
    for k in np.unique(steps):
        tri=t[steps==k];uv=V([(a/k,b/k) for a in range(k+1) for b in range(k+1-a)])
        pts=tri[:,0,None,:]+uv[None,:,0,None]*(tri[:,1,None,:]-tri[:,0,None,:])+uv[None,:,1,None]*(tri[:,2,None,:]-tri[:,0,None,:])
        ij=np.floor((pts+V((96,96,16)))/4).astype(int).reshape(-1,3)
        occupied[ij[:,1],ij[:,0],ij[:,2]]=True
    q=np.argwhere(occupied);lo=q.min(0);hi=q.max(0)+1
    return np.packbits(occupied,axis=2,bitorder='little'),[int(lo[1]*4-96),int(lo[0]*4-96),int(lo[2]*4-16),int(hi[1]*4-96),int(hi[0]*4-96),int(hi[2]*4-16)],mn.tolist(),mx.tolist()
def make_blend(kind,poses):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials):bpy.data.materials.remove(mat)
    palette=PAL[kind]|COMMON;names=list(palette);mats=[]
    for name in names:
        rgb=palette[name];m=bpy.data.materials.new(name);m.diffuse_color=tuple(c/255 for c in rgb)+(1.,)
        m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=m.diffuse_color;bs.inputs['Roughness'].default_value=1-GLOSS[name]*.72;mats.append(m)
    objects={}
    for name,(verts,faces,colors) in poses[0][2].items():
        mesh=bpy.data.meshes.new(name);mesh.from_pydata((verts*.05).tolist(),[],faces);mesh.update()
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
        for mat in mats:mesh.materials.append(mat)
        for poly,color in zip(mesh.polygons,colors):poly.material_index=names.index(color)
        obj.shape_key_add(name='Basis');objects[name]=obj
    for index,(clip,frame,parts) in enumerate(poses):
        if index==0:continue
        for name,(verts,faces,colors) in parts.items():
            obj=objects[name];key=obj.shape_key_add(name=f'{clip}.{frame:02d}')
            assert len(key.data)==len(verts)
            for q,v in zip(key.data,verts*.05):q.co=v
            for time,value in ((index,0.),(index+1,1.),(index+2,0.)):
                key.value=value;key.keyframe_insert(data_path='value',frame=time)
    scene=bpy.context.scene
    scene.timeline_markers.clear()
    scene.frame_start=1;scene.frame_end=len(poses);scene.render.fps=16
    offset=1
    for clip,count in CLIPS.items():scene.timeline_markers.new(clip,frame=offset);offset+=count
    scene.frame_set(1)
    bpy.ops.object.camera_add(location=(3.5,4.2,4.1));cam=bpy.context.object
    cam.rotation_euler=(Vector((0,0,.2))-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type='ORTHO';cam.data.ortho_scale=5.1;scene.camera=cam
    bpy.ops.object.light_add(type='AREA',location=(-3.,-2.,4.));light=bpy.context.object;light.data.energy=450;light.data.size=4
    light.rotation_euler=(Vector((0,0,.2))-light.location).to_track_quat('-Z','Y').to_euler()
    scene.world.color=(.10,.10,.10);scene.render.resolution_x=512;scene.render.resolution_y=512;scene.render.resolution_percentage=100
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(kind+'.blend')),compress=True)
def previews():
    keys=[('Idle',0),('Walk',3),('Strike',5),('Strike',8),('Fall',7)]
    for kind in KINDS:
        sheet=np.zeros((len(keys)*S,8*S,4),np.uint8)
        for j,(clip,i) in enumerate(keys):
            tri,mats=triangles(pose(kind,clip,i))
            for h in range(8):
                ink,_,_,_=raster(tri,mats,kind,h)
                sheet[j*S:(j+1)*S,h*S:(h+1)*S]=ink
        png(SHADOW/(kind+'_internal_review.png'),sheet)
        print(kind,'internal contact sheet done',flush=True)
def main():
    report={}
    selected=(sys.argv[sys.argv.index('--species')+1],) if '--species' in sys.argv else KINDS
    for kind in selected:
        t=time.time();poses=[(clip,i,pose(kind,clip,i)) for clip,count in CLIPS.items() for i in range(count)]
        make_blend(kind,poses)
        cols=16;rows=math.ceil(len(poses)*8/cols);atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();palette=atlas.copy()
        cells=[];anchors=[];clipmeta=[];bounds=[];shadows=[];shadow_bounds=[];vertex_bounds=[];dropped=[];errors=[];frames=[]
        idx=offset=0
        for clip,count in CLIPS.items():clipmeta.append(f'"{clip}": Vector2i({offset}, {count})');offset+=count
        for clip,i,parts in poses:
            tri,mats=triangles(parts)
            tile,bound,mn,mx=shadow_tile(tri);shadows.append(tile);shadow_bounds.append(bound);vertex_bounds.append([mn,mx])
            for h in range(8):
                ink,mat,tag,d=raster(tri,mats,kind,h);x=(idx%cols)*S;y=(idx//cols)*S
                yy,xx=np.where(ink[:,:,3]>0);assert len(xx)>20,(kind,clip,i,h)
                assert xx.min()>0 and yy.min()>0 and xx.max()<S-1 and yy.max()<S-1,(kind,clip,i,h,xx.min(),yy.min(),xx.max(),yy.max())
                assert np.array_equal(ink[:,:,3],mat[:,:,3]) and np.array_equal(ink[:,:,3],tag[:,:,3])
                atlas[y:y+S,x:x+S]=ink;spec[y:y+S,x:x+S]=mat;palette[y:y+S,x:x+S]=tag
                cells.append(f'Rect2i({x}, {y}, {S}, {S})');anchors.extend((str(AX),str(AY)))
                bounds.append([clip,i,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]);dropped.append(d);frames.append(ink);idx+=1
                angle=h*pi/4-pi/2;c,s=cos(angle),sin(angle);w=tri@V([[c,-s,0],[s,c,0],[0,0,1]]).T
                pred=V((w[:,:,0].min(),(w[:,:,1]-w[:,:,2]).min(),w[:,:,0].max(),(w[:,:,1]-w[:,:,2]).max()))
                actual=V((xx.min()-AX,yy.min()-AY,xx.max()+1-AX,yy.max()+1-AY));errors.append(float(np.max(np.abs(pred-actual))))
            if i==0:print(kind,clip,'rendered',round(time.time()-t,1),'sec',flush=True)
        png(ART/(kind+'_turn.png'),atlas);png(ART/(kind+'_turn_spec.png'),spec);png(ART/(kind+'_turn_palette.png'),palette)
        meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {\n'+',\n'.join(clipmeta)+'\n}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
        (ART/(kind+'_turn.tres')).write_text(meta,encoding='utf-8')
        (SHADOW/(kind+'_tiles.bin')).write_bytes(np.stack(shadows).tobytes())
        (SHADOW/(kind+'_bounds.json')).write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'count':len(shadows),'bounds':shadow_bounds},separators=(',',':'))+'\n')
        # Native contact sheets are exact cropped atlas content, no art-only
        # retouching or invented preview poses. Rows show key animation frames.
        keys=[('Idle',0),('Walk',3),('Strike',5),('Strike',8),('Strike',12),('Fall',7)]
        sheet=np.zeros((len(keys)*S,8*S,4),np.uint8)
        pkeys=[(clip,i) for clip,i,_ in poses]
        for j,key in enumerate(keys):
            p=pkeys.index(key)
            for h in range(8):sheet[j*S:(j+1)*S,h*S:(h+1)*S]=frames[p*8+h]
        png(SRC/(kind+'_turnaround.png'),sheet)
        # East/SE/S animation strips: all frames, with full anchor/padding.
        sheet=np.zeros((3*S,len(poses)*S,4),np.uint8)
        for h in range(3):
            for j in range(len(poses)):sheet[h*S:(h+1)*S,j*S:(j+1)*S]=frames[j*8+h]
        png(SRC/(kind+'_motion.png'),sheet)
        report[kind]={'frames':idx,'clips':CLIPS,'cell':[S,S],'anchor':[AX,AY],'bounds':bounds,'native_projection_error_max':round(max(errors),3),'native_projection_error_median':round(float(np.median(errors)),3),'discarded_isolated_texels_max':max(dropped),'discarded_isolated_texels_total':sum(dropped),'shadow_vertex_bounds':vertex_bounds,'seconds':round(time.time()-t,1)}
        print(kind,'finished',idx,'frames','projection max/median',max(errors),np.median(errors),'detached max',max(dropped),'seconds',round(time.time()-t,1),flush=True)
        sys.path.insert(0,str(SRC))
        from pack_atlases import pack
        report[kind]['packing']=pack(kind)
        (SRC/(('audit_'+kind+'.json') if '--species' in sys.argv else 'audit.json')).write_text(json.dumps(report,indent=2)+'\n')
if __name__=='__main__':
    previews() if "--preview-only" in sys.argv else main()
