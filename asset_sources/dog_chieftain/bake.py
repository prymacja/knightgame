"""Original hand-authored articulated Dog-Headed Chieftain geometry.
blender -b --python asset_sources/dog_chieftain/bake.py
Native texel = 2 world units. Shadow occupancy is half geometry, queried at 2x.
"""
import sys, pathlib, importlib.util, math, json, numpy as np
from math import sin,cos,pi
ROOT=pathlib.Path(__file__).resolve().parents[2]; SRC=pathlib.Path(__file__).parent
SPEC=importlib.util.spec_from_file_location('native',ROOT/'asset_sources/woodland_beasts/bake.py')
native=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(native)
V=native.V
native.SRC=SRC
# A coherent coarse material palette. Mineral and cloth planes keep different
# reflectance even when the dungeon illumination crushes their colour.
native.MATS={
 'skin':(103,75,52),'fur':(113,91,67),'cheek':(139,112,81),'mane':(58,48,38),'ear':(89,65,51),'mouth':(43,29,25),'nose':(40,34,29),'eye':(188,42,37),'tooth':(174,157,120),
 'cloth':(73,98,57),'fold':(64,84,48),'fade':(91,106,65),'cloth_dark':(49,62,40),'patch':(104,100,62),'thread':(130,123,83),
 'cloak':(57,77,52),'cloak_fold':(47,64,43),'cloak_fade':(75,90,58),'cloak_liner':(38,48,34),
 'boot':(63,49,35),'leather':(88,65,42),'strap':(111,82,49), 'iron':(112,111,100),'edge':(161,157,137),'rust':(105,79,51),'dark_iron':(72,73,67), 'wood':(91,69,44),'shield_wood':(87,91,61),'shield_dark':(63,69,47),'shield_paint':(121,118,74),'brass':(143,116,70)
}
MAT={}
for name in native.MATS:
    if name in ['iron','edge','dark_iron','rust']: MAT[name]=([63,147,10,255],4)
    elif name in ['brass']: MAT[name]=([46,125,18,255],4)
    elif name in ['cloth','fold','fade','cloth_dark','patch','thread','cloak','cloak_fold','cloak_fade','cloak_liner']:MAT[name]=([5,45,11,255],5)
    elif name in ['wood','shield_wood','shield_dark','shield_paint','boot','leather','strap']:MAT[name]=([11,61,11,255],3)
    elif name=='eye':MAT[name]=([33,158,9,255],2)
    elif name in ['nose','tooth']:MAT[name]=([19,89,11,255],1)
    else:MAT[name]=([6,48,11,255],1)
CLIPS={'Idle':6,'Walk':8,'Stalk':8,'Smash':10,'Stab':10,'Dash':8,'Recoil':6,'Fall':10}
S=192; AX=96; AY=132
native.S,native.AX,native.AY=S,AX,AY;native.CLIPS=CLIPS
# Every clip starts/finishes in the same planted, ready posture, excluding
# the intentionally terminal Fall; rig landmarks drive draped cloth too.
MOTION={
 'Smash':{
  'lean':[0,-.8,-2.5,-4.,-3.,1.,7.,6.,2.,0], 'crouch':[0,1.3,1.8,2.2,1.1,0,6.8,6.2,2.,0],
  'step':[0,0,-1,-2,-1,3,11,11,5,0], 'arm':[(13,7,37),(14,7,43),(14,1,55),(11,-4,63),(10,-2,65),(14,14,57),(13,22,25),(13,20,27),(13,13,35),(13,7,37)],
  'axis':[(.13,.45,.88),(.16,.18,.97),(.12,-.20,.97),(.08,-.65,.76),(.03,-.39,.92),(.04,.55,.83),(.07,.87,-.49),(.06,.79,-.62),(.08,.72,.69),(.13,.45,.88)],
  'shield':[0,.2,.4,.7,.9,1,1,.6,.3,0], 'twist':[0,-.12,-.25,-.36,-.37,-.13,.2,.17,.07,0]},
 'Stab':{
  'lean':[0,-.5,-2.5,-4,-3.3,-1.7,7.8,5.9,1.6,0], 'crouch':[0,.5,1.5,2.5,3.,2.8,5.5,4.6,1.7,0],
  'step':[0,0,-1,-1,0,2,12,10,5,0], 'arm':[(13,7,37),(13,6,36),(13,2,33),(14,-6,32),(13,-7,31),(11,-2,32),(8,29,33),(9,25,33),(11,12,36),(13,7,37)],
  'axis':[(.13,.45,.88),(.1,.73,.68),(.07,.94,.33),(0,.99,.09),(.0,1.,.04),(.0,1.,.02),(.0,1.,.00),(.02,.99,.10),(.1,.70,.70),(.13,.45,.88)],
  'shield':[0,.2,.45,.7,.9,1,.7,.45,.2,0], 'twist':[0,-.08,-.16,-.31,-.42,-.22,.25,.25,.1,0]},
 'Dash':{
  'lean':[0,-2,-5,-7,-7,-4,-1,0], 'crouch':[0,4,6,2,0,1,2,0], 'step':[0,-1,-6,-10,-14,-8,-2,0],
  'arm':[(13,7,37),(13,9,32),(12,9,31),(13,12,34),(13,10,35),(13,8,36),(13,7,36),(13,7,37)],
  'axis':[(.13,.45,.88),(.05,.70,.71),(.02,.82,.57),(.05,.75,.66),(.09,.60,.79),(.10,.51,.85),(.13,.45,.88),(.13,.45,.88)],'shield':[0,.6,1,1,1,.8,.4,0], 'twist':[0,0,.10,.08,.08,.04,0,0]},
 'Recoil':{'lean':[0,-4,-5,-3,-1,0],'crouch':[0,2,3,1,0,0], 'step':[0,-1,-2,-1,0,0],
  'arm':[(13,7,37),(14,1,41),(15,-1,39),(14,2,38),(13,5,38),(13,7,37)], 'axis':[(.13,.45,.88),(.18,.25,.95),(.19,.16,.96),(.15,.26,.95),(.12,.38,.91),(.13,.45,.88)],'shield':[0,.4,.8,.6,.3,0], 'twist':[0,-.15,-.24,-.12,-.04,0]}}

def unit(a):return V(a)/max(1e-8,np.linalg.norm(a))
def orient_yz(ang):
 c,s=cos(ang),sin(ang);return np.array([[1.,0.,0.],[0.,c,-s],[0.,s,c]])
def turnz(a):
 c,s=cos(a),sin(a);return np.array([[c,-s,0.],[s,c,0.],[0.,0.,1.]])
def rig(clip,i):
    p=i/CLIPS[clip];t=p*2*pi;motion=MOTION.get(clip); parts={}
    sway=0.;lean=0.;crouch=0.;step=0.;shield=0.;twist=0.;bob=0.;fall=0.;dash=0.
    arm=V((13,7,37));axis=V((.13,.45,.88));jaw=.3
    if clip=='Idle':bob=.5*sin(t);jaw=.3+.3*max(0,sin(t+.3))
    if clip in ('Walk','Stalk'):
        # Heavy stalking gait: shield remains high, crouched knees,
        # tracking head and weight transfer below a steady upper guard.
        crouch=2.3;lean=2.1;shield=1.;bob=.9*cos(2*t);sway=.7*sin(t);twist=.045*sin(t)
        arm=V((13,9+.6*cos(t),34+.5*sin(t)));axis=V((.08,.72,.69));jaw=.38
        if clip=='Walk':shield=.12;crouch=.6;lean=1.0;arm=V((13,6+2.6*cos(t),36+1.6*sin(t)));axis=V((.1,.38,.92))
    if motion:
        lean=motion['lean'][i];crouch=motion['crouch'][i];step=motion['step'][i];arm=V(motion['arm'][i]);axis=V(motion['axis'][i]);shield=motion['shield'][i];twist=motion['twist'][i]
        if clip=='Smash':jaw=[.3,.3,1.,1.4,2.,2.,2.5,1.2,.7,.3][i]
        elif clip=='Stab':jaw=[.3,.3,.5,.75,1.1,1.4,1.9,1.4,.7,.3][i]
        elif clip=='Dash':dash=[0,0,2,4,4,1,0,0][i]
    if clip=='Fall':
        crouch=[0,4,7,14,20,23,24,24,24,24][i]
        lean=[0,-3,-4,-1,3,5,5,5,5,5][i]
        fall=[0,0,.07,.17,.37,.64,.91,1.,1.,1.][i]
        shield=[0,.2,0,0,0,0,0,0,0,0][i]
        arm=V((13,7+2*fall,37-5*fall));axis=V((.13,.45,.88));jaw=.5+fall
    hip=V((sway,lean*.32,30.-crouch*.76+bob+dash))
    chest=hip+V((0,lean*.73,15.-crouch*.16))
    shoulder=chest+V((0,lean*.08,6.1))
    head=shoulder+V((0,lean*.23+1.1,9.3))
    torso_rot=turnz(twist)
    def P(x,y,z):return chest+torso_rot@V((x,y,z))
    def add(n,v,f,m):parts[n]=(np.asarray(v),f,m)
    def E(n,pos,s,m,lat=7,nseg=12):add(n,*native.ellipsoid(pos,s,lat,nseg),m)
    def T(n,a,b,r1,r2,m,nseg=10):add(n,*native.tube(a,b,r1,r2,nseg),m)
    def F(n,a,b,c,d,m):add(n,[a,b,c,d],[(0,1,2,3)],m)
    def ring(n,center,rings,mat,segments=12):
        verts=[]
        for z,rx,ry in rings:
            verts.extend(center+torso_rot@V((rx*cos(j*2*pi/segments),ry*sin(j*2*pi/segments),z)) for j in range(segments))
        faces=[tuple(range(segments-1,-1,-1)),tuple(range((len(rings)-1)*segments,len(rings)*segments))]
        for j in range(len(rings)-1):
            for k in range(segments):faces.append((j*segments+k,j*segments+(k+1)%segments,(j+1)*segments+(k+1)%segments,(j+1)*segments+k))
        add(n,verts,faces,mat)
    # Broad shoulder to narrow waist; cloth dominates the silhouette.
    E('torso under tunic',P(0,0,-2),(10.7,6.3,12.4),'cloth',8,14)
    E('shoulders',P(0,-.6,5),(12.3,5.9,6.8),'fade',7,14)
    E('waist',hip+V((0,0,2)),(8.7,5.4,4.5),'fold')
    # Long worn tunic, arranged into individual deep wool pleats. Rather
    # than a rigid cylinder, lower panels respond to knees and lunge.
    for k in range(12):
        a=(k-.5)*2*pi/12;b=(k+.5)*2*pi/12
        def cloth(a,layer):
            # Three rings from girdled waist to torn hem.
            rx=[8.5,11.1,13.2][layer];ry=[5.7,7.6,9.2][layer];z=[2,-4.8,-11.9][layer]
            nz=(.6*sin(k*2.7)+1.4*sin(k*1.35)) if layer==2 else 0
            # The front skirt panel opens between the advancing legs.
            y=sin(a)*ry + (max(0,sin(a))*step*.32 if layer==2 else 0.)
            z+=nz+(max(0,sin(a))*max(0,step)*.13 if layer==2 else 0.)
            return hip+V((cos(a)*rx,y,z))
        for j in (0,1):F(f'tunic pleat {k} {j}',cloth(a,j),cloth(b,j),cloth(b,j+1),cloth(a,j+1),('cloth','fold','fade','cloth','cloth_dark','cloth','fade','fold','cloth','fade','fold','cloth')[k])
    # Belt, dark edges, dull metal buckle, small fastening loops.
    ring('waist belt',hip,[(-.3,8.9,6.0),(2.6,8.9,6.0)],'leather')
    E('square buckle',hip+V((1.,6.05,1.1)),(2.45,.65,1.65),'brass',4,8)
    E('buckle inset',hip+V((1.,6.6,1.1)),(1.34,.27,.87),'dark_iron',4,8)
    # Weathered repair over right front panel: coherent patches + seam.
    F('old wool repair',hip+V((-6.6,6.6,-4)),hip+V((-2.5,8.5,-3.8)),hip+V((-1.4,10.3,-10.4)),hip+V((-6.8,8.8,-10.3)),'patch')
    T('stitch seam left',hip+V((-6.7,6.8,-4)),hip+V((-6.9,9.,-10.4)),.32,.32,'thread',5)
    for k in range(4):
        T('patch stitch '+str(k),hip+V((-6.7+k*1.1,7.2+k*.45,-3.9)),hip+V((-6.5+k*1.1,7.3+k*.45,-4.65)),.24,.24,'thread',5)
    # Two booted legs, distinct bent knees and hard ankle anchors.
    feet=[]
    for side in (-1,1):
        if clip in ('Walk','Stalk'):
            c=(p+(0.5 if side>0 else 0))%1.;fwd=7.6*(1-2*c/.65) if c<.65 else -7.6+15.2*(c-.65)/.35;lift=0 if c<.65 else 3.2*sin(pi*(c-.65)/.35)
        else:fwd=step*(.77 if side==-1 else -.57);lift=max(0.,step*.11) if side==-1 and i in (5,8) else max(0.,-step*.15) if side>0 and clip=='Dash' else 0.
        # End the fall with both legs bent under cloth; no hover.
        foot=V((side*(5.6+max(crouch,0)*.10),fwd+(.8 if side>0 else 0),2.+lift+dash))
        knee=V((side*6.4,foot[1]*.48+4.+crouch*.55, max(5.8,16.-crouch*.49+bob/2+dash)))
        root=hip+V((side*5.2,0,-.5));ank=foot+V((0,-.8,3.8))
        T(f'thigh {side}',root,knee,4.3,3.1,'cloth_dark')
        E(f'knee {side}',knee,(3.4,3.,3.3),'leather',6,10)
        T(f'boot calf {side}',knee+V((0,0,-1.8)),ank,3.,2.1,'boot')
        T(f'boot cuff {side}',knee+V((0,0,-2.1)),knee+V((0,-.3,-4.1)),3.45,3.27,'strap')
        E(f'boot toe {side}',foot+V((0,1.8,-.25)),(2.85,4.1,1.9),'boot',6,10)
        feet.append(foot)
    # Hood worn down: a folded olive collar hangs round the back of neck,
    # its empty pouch is separate from the cloak and cannot hide the face.
    E('neck',shoulder+V((0,.2,3.5)),(5.3,4.2,5.9),'mane')
    E('hood down',P(0,-5.7,5.4),(7.7,4.6,8.3),'cloak',7,12)
    E('hood opening fold',P(0,-8.2,7.5),(5.4,2.3,4.7),'cloak_liner',6,12)
    for side in (-1,1):
        T('hood drape '+str(side),P(side*6.8,2.5,7.5),P(side*8,-3.5,2.9),2.6,2.,'cloak_fade')
    # Cloak: anchored from shoulders, segmented rear curtain with folds
    # and individually tattered points. Motion deforms the lower hems.
    angles=np.linspace(pi,2*pi,9)
    wind=(abs(lean)*.5+dash*.7+max(0.,step)*.28)+(1.8*cos(t) if clip in ('Walk','Stalk') else 0.)
    for k in range(8):
        a,b=angles[k:k+2]
        def cape(a,layer):
            rx=[12.1,13.5,15.2,16.9][layer]; ry=[5.2,8.4,11.7,14.2][layer]
            z=[5.2,-4.5,-16.3,-31.5][layer]
            pleat=(.9*cos(k*2.4)+.65*sin(a*8))*(layer/3)
            if layer==3:z+=2.6*cos(k*2.06)+1.3*sin(k*4.12)
            z+=max(0,lean)*.32*layer+crouch*.38*layer
            return P(cos(a)*(rx+pleat)+(.8*layer*sin(t) if clip in ('Walk','Stalk') else 0),sin(a)*(ry+wind*layer/3.)-1.6,z)
        for j in range(3):F(f'cloak fold {k} {j}',cape(a,j),cape(b,j),cape(b,j+1),cape(a,j+1),('cloak','cloak_fold','cloak_fade','cloak','cloak_fold','cloak_fade','cloak_fold','cloak')[k])
    # Small worn cloak clasp, a leather cross strap on chest.
    T('chest strap',P(-9,4.5,5.1),P(4.2,6.8,-8.3),1.15,.88,'strap')
    E('clasp',P(-7.3,5.8,5.8),(1.6,1.1,1.55),'brass',5,9)
    # Dog skull (upright ears, forward long taper, real cheek and jaw). The
    # actual head rotates independently with the aggressive downward lean.
    hrot=orient_yz(math.radians(-max(0,lean)*1.5+max(0,-lean)*1.7))@turnz(twist*.4)
    def H(x,y,z):return head+hrot@V((x,y,z))
    E('occiput',H(0,-.7,.3),(5.7,5.65,5.6),'mane',8,14)
    E('skull',H(0,1.15,.35),(5.65,5.6,5.35),'fur',8,14)
    E('jaw cheek',H(0,2.0,-3.8),(4.5,4.15,3.4),'cheek',7,14)
    T('muzzle bridge',H(0,3.0,-.5),H(0,10.0,-2.05),4.15,2.35,'fur',12)
    E('nose',H(0,10.7,-2.0),(2.5,1.10,1.3),'nose',6,12)
    T('lower jaw',H(0,2.0,-3.6),H(0,9.1,-4.3-jaw),3.,1.7,'cheek',10)
    T('jaw opening',H(0,3.3,-3.5),H(0,9.7,-3.45-jaw*.55),2.75,1.55,'mouth',10)
    for side in (-1,1):
        E(f'cheek side {side}',H(side*3.6,3.0,-2.3),(2.1,3.35,2.8),'cheek',6,10)
        E(f'orbital dark {side}',H(side*4.97,5.25,1.45),(1.55,1.88,1.5),'mane',6,10)
        E(f'red eye {side}',H(side*5.35,6.12,1.55),(.78,1.18,1.02),'eye',5,10)
        T(f'brow ridge {side}',H(side*4.75,2.6,3.15),H(side*4.77,5.85,3.28),.92,.55,'fur',8)
        T(f'fang {side}',H(side*1.65,7.65,-3.35),H(side*1.58,7.9,-4.85-jaw*.25),.67,.11,'tooth',6)
        # Tapered, asymmetric erect ears. Connected lower rims but open
        # negative space between tips gives unmistakable Cynocephaly.
        root=H(side*3.7,-2.4,3.7);tip=H(side*5.35,-3.0,12.0-(.8 if side<0 else 0))
        ear_v,ear_f=native.swept_tube([root,root+(tip-root)*.40,root+(tip-root)*.68,tip],[2.5,2.0,1.18,.32],8);add(f'ear {side}',ear_v,ear_f,'mane')
        T(f'ear face {side}',H(side*4.0,-.7,4.9),H(side*5.25,-1.7,10.4-(.7 if side<0 else 0)),1.65,.21,'ear',8)
        # A few stiff neck tufts, not arbitrary disconnected spikes.
        for k in range(2):T(f'mane tuft {side} {k}',H(side*4.0,-3.6,-1.4-k*1.55),H(side*(5.6-.3*k),-5.3,-3.7-k*1.25),1.35,.2,'mane',6)
    # Two articulated arms, with near/far equipment determined by z-buffer.
    r_sh=P(11.25,.25,5.0); l_sh=P(-11.25,.25,5.0)
    grip=arm+V((sway,lean*.08,-crouch*.19+bob+dash));grip=V((grip[0],grip[1],grip[2]))
    # Elbow lies on the outer side of a plausible 2-bone chain. IK is
    # solved in the vertical fore/aft plane; guards and overhead arc both
    # have a distinct folded elbow instead of an extended straight rod.
    def elbow(sh,w,side,flex=1.):
        d=w-sh;dn=unit(d);mid=(sh+w)/2.;pole=V((side, -.25, -.2));pole=unit(pole-dn*np.dot(pole,dn));bend=max(2.1,math.sqrt(max(0,14.1**2-(np.linalg.norm(d)*.5)**2))*.63)
        return mid+pole*bend*flex
    r_el=elbow(r_sh,grip,1)
    l_hand=P(-11.9,-.3+shield*8.,-10.5+shield*5.0)
    l_el=elbow(l_sh,l_hand,-1,.87)
    for side,sh,el,w in [(1,r_sh,r_el,grip),(-1,l_sh,l_el,l_hand)]:
        T(f'sleeve upper {side}',sh,el,4.8,3.1,'cloth')
        E(f'elbow {side}',el,(3.5,3.4,3.1),'fold',6,10)
        cuff=el+(w-el)*.55
        T(f'sleeve lower {side}',el,cuff,3.1,2.85,'fade')
        T(f'sleeve edge {side}',cuff-(w-el)*.045,cuff+(w-el)*.045,2.98,2.92,'cloth_dark')
        T(f'exposed forearm {side}',cuff,w,2.65,2.2,'skin')
        T(f'leather bracer {side}',cuff+(w-cuff)*.25,w-(w-cuff)*.15,2.75,2.5,'leather')
        E(f'fist {side}',w,(2.75,2.5,2.6),'skin',6,10)
    # Voulge/bardiche on single stout ash shaft; grip distinctly inserted
    # into the hand. Also a spear-like point for the full-extension stab.
    u=unit(axis); lateral=unit(np.cross(u,V((1.,0.,0.))))
    blade_normal=unit(np.cross(u,lateral)); # across the direction of the haft
    # The long convex blade lies in the same forward/back plane as the
    # haft, not a detached rectangle. Crescent point and heel join socket.
    v=unit(np.cross(blade_normal,u))
    if v[1]<0:v=-v
    butt=grip-u*16.5; upper=grip+u*27.;tip=grip+u*34.
    T('ash haft',butt,upper,1.27,1.14,'wood',9)
    T('iron butt',butt-u*.8,butt+u*3.,1.42,1.41,'dark_iron',9)
    T('haft socket',grip+u*17.,grip+u*26.8,1.65,1.43,'iron',10)
    T('binding bands',grip-u*4.2,grip-u*2.8,1.42,1.43,'rust',8)
    # Bardiche outline along the pole (deep edge, swept heel). Build convex
    # sharpened perimeter strip and broad faceted plate with wear spots.
    outline=[(34,0.2),(32,4.0),(28,8.1),(22.5,9.7),(17.1,7.7),(13.5,4.2),(13,1.1),(18.0,1.0),(25.,.85)]
    blade=[grip+u*a+v*b for a,b in outline]
    thick=blade_normal*.62;outer=[pt+thick for pt in blade];inner=[pt-thick for pt in blade]
    add('voulge blade',outer+inner,[tuple(range(len(blade))),tuple(range(len(blade)*2-1,len(blade)-1,-1))]+[(k,(k+1)%len(blade),(k+1)%len(blade)+len(blade),k+len(blade)) for k in range(len(blade))],'iron')
    # Independent bevel strip in the silhouette, thin but broad enough to
    # read at native side/front/diagonals.
    for k in range(6):
        a,b=blade[k],blade[k+1];mid=grip+u*25.+v*2.7
        for side in (-1,1):
            F(f'edge bevel {k} {side}',a+thick*side*1.03,b+thick*side*1.03,b+(mid-b)*.15+thick*side*1.18,a+(mid-a)*.15+thick*side*1.18,'edge')
    # Old blade discolouration near socket by a few embedded planes.
    for k in range(3):
        pos=grip+u*(17.5+3.1*k)+v*(2.1+.2*k)
        for side in (-1,1):F(f'blade patina {k} {side}',pos+thick*side*1.24,pos+u*.85+thick*side*1.24,pos+u*.4+v*.85+thick*side*1.24,pos+v*.55+thick*side*1.24,'rust')
    # Shield on the other forearm: chamfered, bent heater wood, iron rim,
    # shallow convex face and faded single painted device. Front is +Y.
    shield_center=l_hand+V((-1.4,3.4,0.4+shield*1.4))
    srot=turnz(.42*(1-shield)-.12*shield)@orient_yz(math.radians(7.-shield*5))
    def Q(x,y,z):return shield_center+srot@V((x,y,z))
    hexagon=[(-10.2,12.8),(10.2,12.8),(10.7,1.0),(7.9,-8.5),(0,-15.0),(-7.9,-8.5),(-10.7,1.)]
    for k,(a,b) in enumerate(zip(hexagon,hexagon[1:]+hexagon[:1])):
        F(f'shield edge {k}',Q(a[0],-1.,a[1]),Q(b[0],-1.,b[1]),Q(b[0],1.2,b[1]),Q(a[0],1.2,a[1]),'dark_iron')
        F(f'shield front {k}',Q(a[0],1.2,a[1]),Q(b[0],1.2,b[1]),Q(b[0]*.84,1.6,b[1]*.84),Q(a[0]*.84,1.6,a[1]*.84),'iron' if k%3 else 'edge')
        add(f'shield panel {k}',[Q(a[0]*.84,1.6,a[1]*.84),Q(b[0]*.84,1.6,b[1]*.84),Q(0,3.3,1)],[(0,1,2)],'shield_wood' if k%2 else 'shield_dark')
        add(f'shield reverse {k}',[Q(a[0],-1.,a[1]),Q(b[0],-1.,b[1]),Q(0,-1.8,0)],[(0,1,2)],'wood')
    # Worn cross painted on faceted exterior; not perfectly bright gold.
    # Two strips and a boss over the convex center.
    F('shield paint upright',Q(-.8,3.2,10.),Q(.8,3.2,10.),Q(.8,3.2,-10.),Q(-.8,3.2,-10.),'shield_paint')
    F('shield paint across',Q(-7.3,3.2,3.),Q(7.3,3.2,3.),Q(7.3,3.2,1.45),Q(-7.3,3.2,1.45),'shield_paint')
    E('shield central rivet boss',Q(0,3.7,1.),(2.85,1.65,2.85),'iron',6,12)
    for k,(x,z) in enumerate(hexagon):E(f'shield rivet {k}',Q(x*.92,1.6,z*.92),(.62,.54,.62),'brass',5,8)
    T('shield grip',Q(-4.4,-2.,.7),Q(4.2,-2.,.7),1.1,1.1,'strap')
    T('shield forearm strap',Q(-6.4,-1.8,5.),Q(-6.4,-2.,-3.),1.,1.,'leather')
    # Terminal collapse uses actual posed joints before tipping the upper
    # mass around a low hip. Last frames remain one coherent grounded body.
    if fall>0:
        pivot=hip.copy();R=orient_yz(-fall*pi*.46)
        for n,(verts,faces,m) in list(parts.items()):
            if n.startswith(('thigh','knee','boot')):continue
            tv=(verts-pivot)@R.T+pivot+V((0,fall*2.5,-fall*1.9))
            parts[n]=(tv,faces,m)
        # The lowest hand/weapon cannot sink underground. Small lateral
        # stretch yields a heavy slumped final torso with spread feet.
        minz=min(vs[:,2].min() for n,(vs,_,__) in parts.items() if not n.startswith(('thigh','knee','boot')))
        if minz<.25:
            for n,(verts,faces,m) in list(parts.items()):
                if not n.startswith(('thigh','knee','boot')):parts[n]=(verts+V((0,0,.25-minz)),faces,m)
        tip=(tip-pivot)@R.T+pivot+V((0,fall*2.5,-fall*1.9+max(0,.25-minz)))
        grip=(grip-pivot)@R.T+pivot+V((0,fall*2.5,-fall*1.9+max(0,.25-minz)))
        settle=1.-.56*max(0.,(fall-.40)/.6)
        for n,(verts,faces,m) in list(parts.items()):
            parts[n]=(verts*V((1.,1.,settle)),faces,m)
        tip[2]*=settle;grip[2]*=settle
    return parts,tip,grip,feet

def raster(parts,h,material_registration=None):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
    rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
    out=np.zeros((S,S,4),dtype=np.uint8); spec=out.copy(); palette=out.copy()
    height=np.zeros((S,S,4),np.uint8); body=np.zeros((S,S),bool); Z=np.full((S,S),-1e9); light=V((-.42,-.30,.855)); light/=np.linalg.norm(light)
    for name,(verts,faces,mat) in parts.items():
        v=verts@rot.T
        # Camera elevation 30 degrees. This is the game's 2:1 floor
        # plane projection. Ground-plane origin remains the fixed anchor.
        xy=np.stack((AX+v[:,0],AY+v[:,1]-v[:,2]),axis=1)
        depth=v[:,1]+v[:,2]
        # Vectorize face rasterization over the tiny bounding rectangle
        # of each mesh part, not over the entire 48x48 cell per triangle.
        ids=np.asarray([(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)])
        p=xy[ids]; d=depth[ids]
        x0=max(0,int(np.floor(p[:,:,0].min()))); x1=min(S,int(np.ceil(p[:,:,0].max()))+1)
        y0=max(0,int(np.floor(p[:,:,1].min()))); y1=min(S,int(np.ceil(p[:,:,1].max()))+1)
        if x0>=x1 or y0>=y1: continue
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5)
        X=X[None,:,:];Y=Y[None,:,:]
        n=np.cross(v[ids[:,1]]-v[ids[:,0]],v[ids[:,2]]-v[ids[:,0]])
        n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8)
        view=V((0,.7071068,.7071068)); face_visible=n@view>0; n[n@view<0]*=-1
        # Ivory remains a warm subdued material, but the narrow shaded hook
        # must not disappear against the adjacent brown snout.
        lo, span=(.70,.70) if mat=='tusk' else (.57,.83)
        shade=lo+np.maximum(0,n@light)*span + .035*np.sin(np.arange(len(ids))*2.39996)
        # The rear-facing crown never shows red eyes; lateral views retain
        # only the anatomically visible lens (the far lens is covered by fur).
        visible_eye=mat=='eye' and h!=6 and not ((h in (0,7) and name.endswith(' 1')) or (h in (4,5) and name.endswith(' -1')))
        pal=np.array(native.MATS['mane' if mat=='eye' and not visible_eye else mat]); rgb=np.tile(pal,(len(ids),1)) if visible_eye else np.clip(np.round(pal[None,:]*shade[:,None]/6)*6,12,190)
        px=p[:,:,0][:,:,None,None];py=p[:,:,1][:,:,None,None]
        den=(py[:,1]-py[:,2])*(px[:,0]-px[:,2])+(px[:,2]-px[:,1])*(py[:,0]-py[:,2])
        valid=np.abs(den)>1e-8
        if mat=='eye': valid &= face_visible[:,None,None]
        den=np.where(valid,den,1.)
        a=((py[:,1]-py[:,2])*(X-px[:,2])+(px[:,2]-px[:,1])*(Y-py[:,2]))/den
        b=((py[:,2]-py[:,0])*(X-px[:,2])+(px[:,0]-px[:,2])*(Y-py[:,2]))/den
        c=1-a-b;zz=a*d[:,0,None,None]+b*d[:,1,None,None]+c*d[:,2,None,None]
        zz=np.where(valid&(a>=-1e-5)&(b>=-1e-5)&(c>=-1e-5),zz,-1e9)
        winners=np.argmax(zz,axis=0);best=np.max(zz,axis=0)
        z=Z[y0:y1,x0:x1]; keep=best>z
        z[keep]=best[keep]
        # depth = camera-ground-y + physical-z; projected y = ground-y - z.
        # Thus height in world units is depth minus native projected y.
        physical=np.clip(np.rint(best-(Y[0]-AY)),0,255).astype(np.uint8)
        height[y0:y1,x0:x1][keep]=np.stack((physical[keep],np.zeros(keep.sum(),np.uint8),np.zeros(keep.sum(),np.uint8),np.full(keep.sum(),255,np.uint8)),axis=-1)
        if not name.startswith(('ash haft','iron butt','haft socket','binding bands','voulge blade','edge bevel','blade patina')):
            body[y0:y1,x0:x1]|=best>-1e8
        slab=out[y0:y1,x0:x1]; slab[keep,:3]=rgb[winners[keep]];slab[keep,3]=255
        default_spec=[16,78,11,255] if mat in ('nose','hoof','tusk') else [6,43,11,255]
        default_id=2 if mat=='eye' else 3 if mat in ('tusk','claw','hoof') else 1
        finish,group=(material_registration or {}).get(mat,(default_spec,default_id))
        spec[y0:y1,x0:x1][keep]=finish
        palette[y0:y1,x0:x1][keep]=[group,0,0,255]
    # Remove subtexel isolated fragments only, not the connected silhouette.
    # This makes occasional near-edge claw tips robust at a native pixel.
    occupied=out[:,:,3]>0
    yy,xx=np.where(occupied)
    if not len(xx): raise RuntimeError("empty")
    todo=[(int(yy[len(yy)//2]),int(xx[len(xx)//2]))]; seen=set()
    # Find all connected components; keep the body's largest.
    left=set(zip(yy.tolist(),xx.tolist())); components=[]
    while left:
        todo=[left.pop()]; component=set(todo)
        while todo:
            y,x=todo.pop()
            for dy in [-1,0,1]:
                for dx in [-1,0,1]:
                    p=(y+dy,x+dx)
                    if p in left: left.remove(p);component.add(p);todo.append(p)
        components.append(component)
    main=max(components,key=len)
    for component in components:
        if component is main: continue
        for y,x in component: out[y,x]=0; spec[y,x]=0;palette[y,x]=0;height[y,x]=0;body[y,x]=False
    body &= out[:,:,3]>0
    mask=np.zeros((S,S,4),np.uint8);mask[body]=255
    return out,spec,palette,height,mask


def main():
    poses=[];landmarks=[]
    for name,n in CLIPS.items():
        for i in range(n):
            parts,tip,grip,feet=rig(name,i);poses.append((name,i,parts));landmarks.append((tip,grip,feet))
    # Save editable shape-key source optionally; the deterministic procedural
    # script is authoritative and can reproduce every frame independently.
    if '--blend' in sys.argv:native.make_blend(poses,'Dog_Headed_Chieftain')
    images=[];bounds=[];tiles=[];bboxes=[];tips=[];grips=[];cells=[];anchors=[];occupied=[]
    for j,(clip,frame,parts) in enumerate(poses):
        tile,bb=native.voxel(native.geo(parts)*.5);tiles.append(tile.tobytes());bboxes.append(bb)
        tip,grip,feet=landmarks[j]
        for h in range(8):
            c,m,p,receiver,body=raster(parts,h,MAT)
            # restrained coarse grain inside cloth/fur only. Stipple density
            # derives from material and palette, never alpha/outline noise.
            yy,xx=np.indices((S,S));noise=((xx*13+yy*23+(xx*yy)%17)^((xx//3)*11+(yy//4)*29))%23
            textile=(p[:,:,0]==5)&(c[:,:,3]>0);flesh=(p[:,:,0]==1)&(c[:,:,3]>0)
            grain=np.where((noise==0)|(noise==3),-12,np.where(noise==5,9,0))
            ordered=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])[yy%4,xx%4]
            grain+=np.where(ordered<5,-7,np.where(ordered>10,6,0))
            rgb=c[:,:,:3].astype(np.int16);rgb[textile]=np.clip(rgb[textile]+grain[textile,None],0,255);rgb[flesh]=np.clip(rgb[flesh]+(grain[flesh,None]//2),0,255);c[:,:,:3]=rgb
            y,x=np.where(c[:,:,3]>0);assert x.min()>1 and y.min()>1 and x.max()<S-2 and y.max()<S-2,(clip,frame,h,x.min(),x.max(),y.min(),y.max())
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3]) and np.array_equal(c[:,:,3],receiver[:,:,3]);bounds.append([clip,frame,h,int(x.min()),int(y.min()),int(x.max()),int(y.max())]);
            # Crop tightly for compact native asset; keep exact ground pivot.
            x0,x1,y0,y1=int(x.min())-1,int(x.max())+2,int(y.min())-1,int(y.max())+2
            images.append((c[y0:y1,x0:x1],m[y0:y1,x0:x1],p[y0:y1,x0:x1],receiver[y0:y1,x0:x1],body[y0:y1,x0:x1]));anchors.extend([AX-x0,AY-y0]);occupied.append(int(len(x)))
            r=turnz(h*pi/4-pi/2);pt=r@tip;gp=r@grip
            tips.append([float(pt[0]),float(pt[1]-pt[2])]);grips.append([float(gp[0]),float(gp[1]-gp[2])])
        print(clip,frame,'bbox',bb,flush=True)
    # Lossless shelf pack, preserving integer source rectangles and pivots.
    W=1024; rows=[]; cursor=[0,0,0];loc=[None]*len(images)
    for j in sorted(range(len(images)),key=lambda i:(-images[i][0].shape[0],-images[i][0].shape[1],i)):
        h,w=images[j][0].shape[:2]
        for row in rows:
            if row[2]>=h and row[0]+w<=W:
                x,y=row[:2];row[0]+=w;break
        else:
            y=sum(row[2] for row in rows);x=0;rows.append([w,y,h]);
        loc[j]=(x,y,w,h)
    height=sum(row[2] for row in rows);print('atlas',W,height,flush=True)
    canvas=[np.zeros((height,W,4),np.uint8) for i in range(5)]
    for j,(x,y,w,h) in enumerate(loc):
        cells.append(f'Rect2i({x}, {y}, {w}, {h})')
        for k in range(5):canvas[k][y:y+h,x:x+w]=images[j][k]
    for suffix,data in zip(['','_spec','_palette','_receiver'],canvas[:4]):native.png(native.ART/f'dog_chieftain_turn{suffix}.png',data)
    native.png(SRC/'body_hit_mask.png',canvas[4])
    start=0;span={}
    for name,count in CLIPS.items():span[name]=(start,count);start+=count
    span.update({'Strike':span['Smash'],'Guard':span['Stalk']})
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {'+', '.join(f'"{n}": Vector2i({v[0]}, {v[1]})' for n,v in span.items())+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(map(str,anchors))+')\nmetadata/directions = 8\nmetadata/weapon_tips = PackedVector2Array('+', '.join(str(round(x,4)) for p in tips for x in p)+')\nmetadata/grips = PackedVector2Array('+', '.join(str(round(x,4)) for p in grips for x in p)+')\n'
    (native.ART/'dog_chieftain_turn.tres').write_text(meta)
    (SRC/'shadow.bin').write_bytes(b''.join(tiles));(SRC/'shadow.json').write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':bboxes},indent=2));(SRC/'shadow-manifest.json').write_text(json.dumps([{'id':'dog_chieftain','tiles':'shadow.bin','bounds':'shadow.json'}],indent=2))
    (SRC/'audit.json').write_text(json.dumps({'clips':span,'count':len(images),'bounds':bounds,'opaque_pixels':occupied,'tip_contact_native':{name:landmarks[span[name][0]+6][0].tolist() for name in ['Smash','Stab']},'shadow_query_scale':2},indent=2))
    print('Complete',len(images),'registered poses',flush=True)

if __name__=='__main__':main()
