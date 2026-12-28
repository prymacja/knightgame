"""Reproducible, native-resolution orthographic articulated leper figures.

Run with Python 3, numpy, Pillow; no downloaded model or artwork.  Geometry
is in native texel units, x anatomical right, y forward, z height.  Draw
triangles into an orthographic depth buffer, with material IDs and matching
Vermis-style stepped pigment rather than postprocessed/scaled silhouettes.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'abbey4/art/lepers'
CELL=(42,48)
ANCHOR=(21,40)
FALL_CELL=(52,60)
FALL_ANCHOR=(26,42)
COLS=32
MATERIAL={
    'wool':(5,71,0,255),'patch':(6,76,0,255),'linen':(5,76,8,255),
    'skin':(6,110,0,255),'leather':(8,102,0,255),'wood':(9,97,0,255),
    'hair':(5,55,0,255),'dark':(4,70,0,255),
}
# Muted bark and old wool dyed with bog, ochre, earth or undyed linen.
DYES=['79604a','a28a69','63503e','786348','af956f','554639','8b7056','b29b7a','675644']
SKINS=['b5987e','b8a18e','9a7f69','b89881','c0a993','9b8371','ba9b85','a78f78','b29983']
BANDAGES=['b5a68c','c7bea5','9f967f']
BOOTS='534636'
HAIR='615047'
def v(*p): return np.array(p,dtype=float)
def unit(p):
    norm=np.linalg.norm(p)
    return p/max(norm,1e-8)
def lerp(a,b,t):return a+(b-a)*t
def rgb(h):return np.array(tuple(bytes.fromhex(h)),dtype=float)
class Mesh:
    def __init__(self):self.tris=[]
    def face(self,a,b,c,mat,base,shade=0):
        self.tris.append((np.array([a,b,c]),mat,base,shade))
    def quad(self,a,b,c,d,mat,base,shade=0):
        self.face(a,b,c,mat,base,shade)
        self.face(a,c,d,mat,base,shade)
    def tube(self,a,b,ra,rb,mat,base,sides=8):
        a,b=v(*a),v(*b); axis=unit(b-a)
        if np.linalg.norm(axis)<.01:return
        e=unit(np.cross(axis,v(0,0,1) if abs(axis[2])<.9 else v(0,1,0)))
        f=np.cross(axis,e)
        aa=[];bb=[]
        for i in range(sides):
            ang=math.tau*i/sides
            d=e*math.cos(ang)+f*math.sin(ang)
            aa.append(a+d*ra);bb.append(b+d*rb)
        for i in range(sides):
            j=(i+1)%sides
            self.quad(aa[i],aa[j],bb[j],bb[i],mat,base)
            self.face(a,aa[j],aa[i],mat,base)
            self.face(b,bb[i],bb[j],mat,base)
    def ellipsoid(self,c,r,mat,base,seg=10,rings=7,style=None):
        c,r=v(*c),v(*r)
        rows=[]
        for j in range(rings+1):
            t=math.pi*j/rings
            rows.append([c+r*v(math.sin(t)*math.cos(math.tau*i/seg),math.sin(t)*math.sin(math.tau*i/seg),math.cos(t)) for i in range(seg)])
        for j in range(rings):
            for i in range(seg):
                k=(i+1)%seg
                m,col,shade=style(j,i,seg,rings) if style else (mat,base,0)
                self.quad(rows[j][i],rows[j+1][i],rows[j+1][k],rows[j][k],m,col,shade)
    def garment(self,shoulder,hip,hem,base,variant,width=1.,axis=None):
        # The roughed skirt has a fixed ankle/ground pivot, not a rescaled
        # standing robe. Eight broad textile panels and diagonal fold planes.
        sections=[(shoulder+v(0,0,.4),4.1*width,2.65),(lerp(hip,shoulder,.52),4.6*width,3.05),(hip,4.0*width,2.85),(hem,4.9*width,3.3)]
        rows=[]; n=12
        for ri,(at,rx,ry) in enumerate(sections):
            points=[]
            for i in range(n):
                t=math.tau*i/n
                # Fixed alternating ripped points; retain cloth connectivity.
                tear=((i*5+variant*3)%7)*.48 if ri==3 else 0
                fold=1.+(.05 if i%2==0 else -.04)
                if axis is None:points.append(at+v(math.cos(t)*rx*fold, math.sin(t)*ry*fold,tear))
                else:
                    axial=unit(axis)
                    across=unit(np.cross(axial,v(1,0,0)))
                    points.append(at+v(math.cos(t)*rx*fold,0,0)+across*math.sin(t)*ry*fold+axial*tear)
            rows.append(points)
        for z in range(len(rows)-1):
            for i in range(n):
                j=(i+1)%n
                self.quad(rows[z][i],rows[z+1][i],rows[z+1][j],rows[z][j],'wool',base,(-.08 if i%3==2 else .045 if i%4==0 else 0) )
                if z in (1,2) and (i+variant+z)%5==1:
                    # Worn sewn patch, on one physical face so it will
                    # occlude consistently through a full turnaround.
                    p,q=rows[z][i],rows[z+1][i]
                    r,s=rows[z][j],rows[z+1][j]
                    off=unit((p+q+r+s)/4-lerp(hip,hem,.5))*0.10
                    a=lerp(lerp(p,r,.15),lerp(q,s,.15),.20)+off
                    b=lerp(lerp(p,r,.72),lerp(q,s,.72),.24)+off
                    c=lerp(lerp(p,r,.68),lerp(q,s,.68),.65)+off
                    d=lerp(lerp(p,r,.12),lerp(q,s,.12),.72)+off
                    self.quad(a,d,c,b,'patch',base+(-23 if (variant+z)%2==0 else 23),0)
        # Close shoulder and skirt openings without floating patches.
        for i in range(n):
            self.face(shoulder,rows[0][i],rows[0][(i+1)%n],'wool',base)
            self.face(hem,rows[-1][(i+1)%n],rows[-1][i],'wool',base,-.12)
def build(variant,missing,walking,frame,death=False):
    m=Mesh(); style=variant%3; family=variant//3
    wool=rgb(DYES[variant]); skin=rgb(SKINS[variant]); band=rgb(BANDAGES[style]) + 13; boot=rgb(BOOTS)
    phase=math.tau*frame/8 if walking else math.tau*frame/4
    swing=math.sin(phase) if walking else 0
    breath=.45*math.sin(phase) if not walking else 0
    def arm(sh,el,hand,stump=False):
        if stump:
            end=lerp(sh,el,.70)
            m.tube(sh,end,1.9,1.5,'wool',wool)
            cap=lerp(sh,el,.92)
            m.tube(end,cap,1.65,1.35,'linen',band)
            m.ellipsoid(cap,(1.35,1.35,1.12),'linen',band)
            return
        m.tube(sh,el,1.95,1.56,'wool',wool)
        cuff=lerp(el,hand,.62 if style!=2 else .72)
        m.tube(el,cuff,1.52,1.19,'wool',wool)
        m.tube(cuff,hand,1.05,.82,'skin',skin)
        m.ellipsoid(hand,(1.05,1.05,1.04),'skin',skin)
        if style in (1,2):
            q=lerp(cuff,hand,.55)
            m.tube(cuff,q,1.12,1.01,'linen',band)
    def leg(side,at,knee,foot,stump):
        m.tube(at,knee,1.85,1.38,'wool',wool*.72)
        if stump:
            q=lerp(at,knee,.70)
            m.tube(q,knee,1.63,1.50,'linen',band)
            m.ellipsoid(knee,(1.52,1.52,1.40),'linen',band)
        else:
            ankle=foot+v(0,0,1.4)
            m.tube(knee,ankle,1.3,1.02,'wool',wool*.65)
            m.ellipsoid(foot+v(0,.8,1.08),(1.4,2.15,1.11),'leather',boot)
    # Coordinates are native physical units. A 41-unit adult projects to
    # 36 native pixels, close to the ordinary Wardrobe standing height.
    if death:
        # Distinct staged contacts for each disability. The single-leg
        # figure lands on the stump first; the one-arm figure cannot
        # brace on its missing forearm; the crawler's supported torso
        # falls only after the remaining arm gives way.
        k=[0.,.08,.40,.73,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.][frame]
        b=[0.,0.,0.,0.,0.,0.,0.,0.,0.,.12,.34,.58,.82,.92,1.,1.][frame]
        strain=[0.,-1.,1.9,-.9,1.3,3.8,-1.9,1.9,3.9,2.2,1.4,.7,0.,-.5,0.,0.][frame]
        lean=[0.,-.3,.5,1.4,1.5,1.2,-.8,1.7,2.0,2.8,4.2,5.6,6.6,6.8,6.9,6.9][frame]
        head_pitch=[.03,-.21,.18,.47,.35,.72,-.41,.2,.77,.95,.89,1.13,1.29,.96,1.4,1.4][frame]
        fall_side=missing if family<2 else (-1 if style==1 else 1)
        if family==2:
            b=[.0,.07,.08,.14,.12,.25,.02,.22,.38,.45,.57,.72,.90,.96,1.,1.][frame]
            hip=lerp(v(0,-3.3,5.1),v(fall_side*1.6,-2.,3.1),b)
            shoulder=lerp(v(fall_side*lean*.26,6.2+lean*.12,12.6-strain),v(fall_side*2.7,8.5,3.7),b)
            neck=lerp(v(fall_side*lean*.3,7.1+lean*.1,14.2-strain),v(fall_side*2.6,10.4,3.9),b)
            head=lerp(v(fall_side*lean*.51,8.2,17.1-strain*1.35),v(fall_side*3.1,13.,3.65),b)
            hem=lerp(v(0,-5.7,3.1),v(fall_side,-6.8,2.8),b)
            for s in (-1,1):
                knee=lerp(v(s*2.45,-9.6,1.65),v(fall_side*.8+s*2.65,-9.5+(.7 if s==fall_side else 0),1.6),b)
                leg(s,hip+v(s*2.1,-.6,0),knee,None,True)
                sh=shoulder+v(s*3.,0,-.6)
                hand=v(s*5.5,9.3,1.05) if s==fall_side else shoulder+v(.5,2.9,-2.1)
                if frame in (1,2,6,7) and s!=fall_side:hand+=v(s*1.4,-1.2,2.1)
                if frame>=9:hand=lerp(hand,v(s*5.6,10.6 if s==fall_side else 4.2,1.05),b)
                el=lerp(shoulder+v(s*4.9,1.1,-5.4),v(s*5.8,7.6 if s==fall_side else 5.2,1.8),b)
                arm(sh,el,hand)
        else:
            start_hip=v(.6*missing,-.8,18.) if family==0 else v(0,0,18.)
            start_sh=v(0,2.9,28.) if family==0 else v(0,.4,29.)
            start_neck=v(0,4.3,31.) if family==0 else v(0,.7,32.2)
            start_head=v(0,5.4,35.) if family==0 else v(0,1.1,36.3)
            hip=lerp(lerp(start_hip,v(fall_side*.7,-1.2,7.4),k),v(fall_side*2.7,4.8,3.),b)
            shoulder=lerp(lerp(start_sh,v(fall_side*lean*.35,1.6+strain*.45,17.5-strain),k),v(fall_side*3.6,13.,3.7),b)
            neck=lerp(lerp(start_neck,v(fall_side*lean*.4,3.4+strain*.55,20.5-strain*1.25),k),v(fall_side*3.7,15.2,3.8),b)
            head=lerp(lerp(start_head,v(fall_side*lean*.6,4.4+strain*.65,24.3-strain*1.6),k),v(fall_side*4.4,18.1,3.65),b)
            hem=lerp(lerp(v(0,-.2,13.2 if family==0 else 9.1),v(0,-2.8,3.3),k),v(fall_side*1.6,-5.9,2.9),b)
            for s in (-1,1):
                stump=family==0 and s==missing
                contact=min(1.,k*(1.24 if s==fall_side else .83))
                if frame>=4:contact=1.
                knee=lerp(v(s*2.65,1.3,10.),v(s*(3.3 if s==fall_side else 3.8),3.4,1.65),contact)
                knee=lerp(knee,v(fall_side*1.6+s*2.8,-5.6 if s==fall_side else -3.4,1.7),b)
                foot=lerp(v(s*2.7,0.,0.),v(s*2.65,-7.,0.),contact)
                if frame==2 and s!=fall_side:foot=v(s*3.5,3.6,0.)
                foot=lerp(foot,v(fall_side*.2+s*3.7,-14.5 if s==fall_side else -12.3,0.),b)
                if frame==13 and s!=fall_side:foot[2]=1.8
                leg(s,hip+v(s*2.2,-.25,0),knee,foot,stump)
                sh=shoulder+v(s*3.45,0,-.65)
                surviving=family!=1 or s!=missing
                clutch=(s==-missing if family==1 else s==1)
                hand=shoulder+v(-.35 if clutch else s*3.4,2.65,-2.5 if clutch else -4.8)
                if not clutch and frame<=2:hand+=v(s*2.3,-1.2,1.5)
                if clutch and frame==6:hand+=v(0,1.0,2.0)
                reach=(0. if frame<9 else [.22,.68,1.,1.,1.,1.,1.][frame-9])
                support=v(s*6.9,11.6,1.05) if surviving else shoulder+v(s*4.2,0,-1.)
                if clutch and frame<12:reach*=.26
                hand=lerp(hand,support,reach)
                if frame>=12:hand=lerp(hand,v(s*6.6+fall_side,13.4 if clutch else 7.0,1.05),b)
                el=shoulder+v(s*5.3,1.2,-5.3)
                el=lerp(el,v(s*6.3+fall_side,11.9 if clutch else 7.5,1.7),max(b,reach*.68))
                arm(sh,el,hand,not surviving)
        axis=lerp(v(0,0,1),unit(shoulder-hip),b)
        m.garment(shoulder,hip,hem,wool,variant,.98 if family==2 else 1.,axis)
    elif family==2:
        # Both knees rest behind the lowered pelvis, not invisible feet.
        # Alternate planted arms to drag the body. Upper body is braced up
        # off the ground; the neck counter-rotates so the face aims forward.
        hip=v(0,-3.3,5.1+breath*.35)
        shoulder=v(0,6.2,12.6+breath+abs(swing)*.8)
        head=v(0,8.2,17.1+breath+abs(swing)*.8)
        neck=v(0,7.1,14.2+breath)
        hem=v(0,-5.7,3.1)
        for s in (-1,1):
            stretch=math.sin(phase+(0 if s==1 else math.pi)) if walking else 0.
            knee=v(2.45*s,-9.6+.6*stretch,1.65)
            leg(s,hip+v(2.1*s,-.6,0),knee,None,True)
            hand=v(s*5.5,9.3+2.7*stretch,1.05+(.7*max(0.,-math.cos(phase+(0 if s==1 else math.pi)))) if walking else 1.05)
            elbow=v(s*4.9,7.3+stretch,6.3+1.4*max(0,stretch))
            arm(shoulder+v(s*3.0,0,-.6),elbow,hand)
        m.garment(shoulder,hip,hem,wool,variant,.98)
    elif family==0:
        # Support stick plants during compression, then advances with
        # both hands still wrapped around it. Intact foot is the only boot.
        bob=1.3*abs(math.sin(phase)) if walking else 0.
        hip=v(.60*missing,-.8,18.-bob+breath)
        shoulder=v(0,2.9,28.-bob+breath)
        neck=v(0,4.3,31.0-bob+breath)
        head=v(0,5.4,35.-bob+breath)
        hem=v(0,-.4,13.2-bob)
        intact=-missing
        plant_step=3.0*swing if walking else 0.
        lift=1.7*max(0,math.cos(phase)) if walking else 0.
        foot=v(intact*2.7,-plant_step*.85,lift)
        knee=v(intact*2.75,1.35-plant_step*.4,9.9+breath*.2)
        leg(intact,hip+v(intact*2.15,0,0),knee,foot,False)
        knee=v(missing*2.75,1.6+plant_step*.14,10.1-bob+breath*.3)
        leg(missing,hip+v(missing*2.2,0,0),knee,None,True)
        m.garment(shoulder,hip,hem,wool,variant)
        tip=v(.60*missing,9.1+plant_step,0.+(max(0,-math.cos(phase))*1.65 if walking else 0.))
        grip=v(.55*missing,6.9+plant_step*.44,24.5-bob+breath)
        m.tube(tip,grip+v(0,-.35,2.3),.82,.82,'wood',rgb('82613c'),8)
        m.ellipsoid(grip+v(0,-.35,2.3),(.77,.77,.85),'wood',rgb('927249'))
        for s in (-1,1):
            hand=grip+v(.72*s,.15,1.4 if s==missing else -1.6)
            # Each bent elbow routes forward outside the ribcage.
            el=lerp(shoulder+v(3.55*s,0,0),hand,.48)+v(2.5*s,-.5,-2.7)
            arm(shoulder+v(3.45*s,0,-.7),el,hand)
    else:
        bob=.75*abs(swing) if walking else 0
        hip=v(0,0,18.+bob+breath)
        shoulder=v(0,.4,29.+bob+breath)
        neck=v(0,.7,32.2+bob+breath)
        head=v(0,1.1,36.3+bob+breath)
        hem=v(0,-.2,9.1+bob)
        for s in (-1,1):
            stride=3.7*swing*s
            lift=max(0.,math.cos(phase)*s)*1.5 if walking else 0
            knee=v(s*2.4,.95+stride*.42,9.9+lift*.4)
            foot=v(s*2.7,stride,lift)
            leg(s,hip+v(s*2.15,0,0),knee,foot,False)
            sh=shoulder+v(s*3.5,0,-.6)
            el=v(s*5.0,-.85-stride*.22,22.+bob)
            hand=v(s*4.8,-stride*.62,17.+bob)
            arm(sh,el,hand,s==missing)
        m.garment(shoulder,hip,hem,wool,variant)
    # Restrained face anatomy at the existing seven-texel adult scale.
    m.tube(shoulder+v(0,.27,.15),neck,1.75,1.60,'wool',wool)
    m.tube(neck-v(0,0,.7),head-v(0,0,1.8),1.52,1.57,'skin',skin)
    def head_style(j,i,seg,rings):
        ang=math.tau*(i+.5)/seg
        front=math.sin(ang)>.30
        # broad crown linen strips, all three wear treatments differ.
        if style==0 and (j<=2 or j==3 and not front): return 'linen',band,(-.09 if j==1 else .05 if j==2 else 0)
        if style==1 and j<=1:return 'hair',rgb(HAIR),0
        if style==1 and not front and j==2:return 'dark',rgb('6d5747'),0
        if style==2 and (j<=1 or j==3 or j==4 and not front):return 'linen',band,(-.08 if j==3 else .07)
        return 'skin',skin,(-.09 if j>=4 else 0)
    head_start=len(m.tris)
    m.ellipsoid(head,(3.0,2.6,3.65),'skin',skin,seg=12,rings=8,style=head_style)
    # Nose sticks forward, but the mouth and eyelids remain very small.
    m.ellipsoid(head+v(0,2.55,-.45),(.66,.65,.82),'skin',skin*1.07,8,5)
    for s in (-1,1):
        p=head+v(s*1.29,2.3,.33)
        if style==1 and s==missing:
            m.ellipsoid(p,(1.11,.45,.87),'dark',rgb('4e4033'),8,5)
            # Cloth-strap traces around the head: physically occluded.
            for k in range(12):
                aa=math.tau*k/12;bb=math.tau*(k+1)/12
                m.tube(head+v(3.02*math.cos(aa),2.65*math.sin(aa),.3),head+v(3.02*math.cos(bb),2.65*math.sin(bb),.3),.24,.24,'dark',rgb('5b4b3b'),5)
        elif style!=2:
            m.ellipsoid(p,(.48,.26,.38),'dark',rgb('634e42'),8,5)
    if death:
        # Pitch actual face geometry toward the floor as the spine yields;
        # use one shallow whole-body yaw on impact, leaving intact and
        # amputated limbs exactly the same lengths.
        pitch=-head_pitch
        X=np.array([[1,0,0],[0,math.cos(pitch),-math.sin(pitch)],[0,math.sin(pitch),math.cos(pitch)]])
        a=fall_side*.17*math.sin(frame*1.8)*(1.-b)-fall_side*.35*b
        Z=np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
        for i,(tri,mat,base,shade) in enumerate(m.tris):
            if i>=head_start:tri=((tri-head)@X.T)@Z.T+head
            tri[:,2]=np.maximum(tri[:,2],0.)
            m.tris[i]=(tri,mat,base,shade)
    # Thin faded parallel wraps on exposed knee and arm already follow
    # their solid linen cuff geometry. Surface marking is part of shading.
    return m

LIGHT=unit(v(-.66,-.32,.81))
def raster(mesh,heading,fall=False):
    angle=heading*math.tau/8; f=v(math.cos(angle),math.sin(angle),0); r=v(-math.sin(angle),math.cos(angle),0)
    M=np.array([[r[0],f[0],0],[r[1],f[1],0],[0,0,1]])
    C=np.array([[1,0,0],[0,.51,-.86],[0,.86,.51]])
    w,h=FALL_CELL if fall else CELL
    pivot=FALL_ANCHOR if fall else ANCHOR
    img=np.zeros((h,w,4),dtype=np.uint8); spec=img.copy(); dep=np.full((h,w),-999.)
    for tri,mat,base,shift in mesh.tris:
        world=tri@M.T
        n=unit(np.cross(world[1]-world[0],world[2]-world[0]))
        if n[0]==n[1]==n[2]==0:continue
        pos=world@C.T
        pos[:,:2]+=pivot
        # Palette quantization leaves broad, stepped upper-left values.
        # Face entries are wound outward, but two-sided caps use facing normal.
        view=v(0,.86,.51)
        if np.dot(n,view)<0:n=-n
        reflect=.65+.53*max(-.35,np.dot(n,LIGHT))
        levels=np.array([.48,.65,.82,1.,1.22])
        lev=int(np.argmin(abs(levels-(reflect+shift+.10))))
        p0,p1,p2=pos
        d=(p1[1]-p2[1])*(p0[0]-p2[0])+(p2[0]-p1[0])*(p0[1]-p2[1])
        if abs(d)<1e-8:continue
        x0=max(0,int(np.floor(pos[:,0].min())));x1=min(w-1,int(np.ceil(pos[:,0].max())))
        y0=max(0,int(np.floor(pos[:,1].min())));y1=min(h-1,int(np.ceil(pos[:,1].max())))
        if x1<x0 or y1<y0:continue
        yy,xx=np.mgrid[y0:y1+1,x0:x1+1];x=xx+.5;y=yy+.5
        a=((p1[1]-p2[1])*(x-p2[0])+(p2[0]-p1[0])*(y-p2[1]))/d
        b=((p2[1]-p0[1])*(x-p2[0])+(p0[0]-p2[0])*(y-p2[1]))/d
        c=1-a-b;z=a*p0[2]+b*p1[2]+c*p2[2]
        sl=(slice(y0,y1+1),slice(x0,x1+1))
        mask=(a>=-1e-6)&(b>=-1e-6)&(c>=-1e-6)&(z>dep[sl])
        if not mask.any():continue
        # Mesh-local grime: wraps and worn folds retain texture as the
        # figure turns. Avoid unstable free-floating random noise.
        local=a[...,None]*tri[0]+b[...,None]*tri[1]+c[...,None]*tri[2]
        ixyz=np.floor(local*1.22).astype(int)
        grain=(ixyz[:,:,0]*31+ixyz[:,:,1]*17+ixyz[:,:,2]*13)%29
        wear=(grain==3)|(grain==4)|(grain==5)
        if mat in ('wool','patch'):
            fold=(ixyz[:,:,0]*7+ixyz[:,:,1]*11)%31==0
            wear|=fold
        if mat=='linen':
            wrap=abs(local[:,:,2]*1.18-np.round(local[:,:,2]*1.18))<.13
            wear|=wrap
        if mat=='skin':
            wear=(grain==8)|(grain==9)
        tones=np.clip(lev-wear.astype(int),0,4)
        shade=levels[tones]
        colors=np.clip(base[None,None,:]*shade[...,None],0,255).astype(np.uint8)
        dep[sl][mask]=z[mask];img[sl][mask,:3]=colors[mask];img[sl][mask,3]=255;spec[sl][mask]=MATERIAL[mat]
    return img,spec
def bake_group(args):
    variant,side=args
    group=variant*2+(side==1) if variant<6 else 12+variant-6
    print('Baking',variant,side,flush=True)
    atlas=np.zeros((CELL[1]*12,CELL[0]*8,4),dtype=np.uint8)
    material=atlas.copy()
    for i in range(12):
        mesh=build(variant,side,i>=4,i-4 if i>=4 else i)
        for h in range(8):
            ink,mask=raster(mesh,h)
            y=i*CELL[1];x=h*CELL[0]
            atlas[y:y+CELL[1],x:x+CELL[0]]=ink;material[y:y+CELL[1],x:x+CELL[0]]=mask
    return group,atlas,material
def draw_sheet():
    atlas=np.zeros((CELL[1]*48,CELL[0]*32,4),dtype=np.uint8);material=atlas.copy()
    # Six variants have independently authored left/right missing limbs.
    # Crawlers use one atlas group each, giving 15 groups, not mirrored
    # sprites. Every heading shades upper-left independently.
    from concurrent.futures import ProcessPoolExecutor
    jobs=[(variant,side) for variant in range(9) for side in ((-1,1) if variant<6 else (1,))]
    with ProcessPoolExecutor(max_workers=3) as executor:
        for group,ink,mask in executor.map(bake_group,jobs):
            y=(group//4)*CELL[1]*12;x=(group%4)*CELL[0]*8
            atlas[y:y+CELL[1]*12,x:x+CELL[0]*8]=ink;material[y:y+CELL[1]*12,x:x+CELL[0]*8]=mask
    OUT.mkdir(exist_ok=True,parents=True)
    Image.fromarray(atlas).save(OUT/'leper.png');Image.fromarray(material).save(OUT/'leper_spec.png')
    # Native audit sheet: one idle and one motion frame of each body
    # variation through all 8 headings, plus reversed amputation sides.
    for side in (-1,1):
        preview=Image.new('RGB',(42*8,48*9*2),'#454237')
        for variant in range(9):
            group=variant*2+(side==1) if variant<6 else 12+variant-6
            for k,frame in enumerate((0,6)):
                for h in range(8):
                    x=((group%4)*8+h)*42;y=((group//4)*12+frame)*48
                    cell=Image.fromarray(atlas[y:y+48,x:x+42])
                    preview.paste(cell,(h*42,(variant*2+k)*48),cell)
        preview.resize((preview.width*3,preview.height*3),Image.Resampling.NEAREST).save('/tmp/lepers-preview-%s.png'%side)
def bake_fall_group(args):
    variant,side=args
    group=variant*2+(side==1) if variant<6 else 12+variant-6
    print('Baking death',variant,side,flush=True)
    w,h=FALL_CELL
    atlas=np.zeros((h*16,w*8,4),dtype=np.uint8)
    material=atlas.copy()
    for i in range(16):
        mesh=build(variant,side,False,i,True)
        for heading in range(8):
            ink,mask=raster(mesh,heading,True)
            y=i*h;x=heading*w
            atlas[y:y+h,x:x+w]=ink
            material[y:y+h,x:x+w]=mask
    return group,atlas,material

def draw_fall_sheet():
    from concurrent.futures import ProcessPoolExecutor
    import os
    w,h=FALL_CELL
    atlas=np.zeros((h*64,w*32,4),dtype=np.uint8)
    material=atlas.copy()
    jobs=[(variant,side) for variant in range(9) for side in ((-1,1) if variant<6 else (1,))]
    with ProcessPoolExecutor(max_workers=int(os.environ.get('LEPER_BAKE_WORKERS','3'))) as executor:
        for group,ink,mask in executor.map(bake_fall_group,jobs):
            y=(group//4)*h*16;x=(group%4)*w*8
            atlas[y:y+h*16,x:x+w*8]=ink
            material[y:y+h*16,x:x+w*8]=mask
    OUT.mkdir(exist_ok=True,parents=True)
    Image.fromarray(atlas).save(OUT/'leper_fall.png')
    Image.fromarray(material).save(OUT/'leper_fall_spec.png')

if __name__=='__main__':
    import sys
    if '--fall-only' in sys.argv:draw_fall_sheet()
    else:draw_sheet();draw_fall_sheet()
