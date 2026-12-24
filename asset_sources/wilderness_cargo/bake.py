"""Rebuild authored cargo and wagon variants, using the existing native wagon raster.
blender -b -t 1 --python asset_sources/wilderness_cargo/bake.py
"""
from pathlib import Path
import math, json, sys, random
import numpy as np
import bpy
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC.parent/'wilderness_wagons'))
import bake as native
OUT=native.OUT
PI=math.pi
MAT={'cloth':(147,129,94),'cloth_dark':(127,110,79),'cloth_light':(156,139,105),
     'rim':(169,146,109),'cord':(99,83,56),'grain':(171,141,81),
     'grain_light':(192,163,99),'grain_dark':(141,115,67),
     'hay':(149,126,69),'hay_dark':(121,102,57),'hay_light':(179,152,88),
     'straw':(183,153,87)}
native.MAT.update(MAT)
def transform(center=(0,0,0),heading=0,tilt=0):
    c=np.array(center,float); a=heading; t=tilt
    def tr(p):
        x,y,z=p
        u=x*math.cos(t)+z*math.sin(t)
        v=y
        w=z*math.cos(t)-x*math.sin(t)
        return c+np.array((u*math.cos(a)-v*math.sin(a),u*math.sin(a)+v*math.cos(a),w))
    return tr

def ring_mesh(name, rings, mat, tr, phase=0, seed=2, n=20, asym=.05, capbottom=True,captop=True):
    # ring row is (center x, center y, z, radius x, radius y)
    rng=random.Random(seed)
    jitter=[rng.uniform(-1,1) for i in range(n)]
    v=[]
    for j,(cx,cy,z,rx,ry) in enumerate(rings):
        for i in range(n):
            t=phase+i*2*PI/n
            # Repeated angular creases in the cloth and an uneven rim.
            ripple=1+asym*(.75*math.sin(t*5+.4*j)+.8*jitter[i])
            v.append((cx+rx*math.cos(t)*ripple,cy+ry*math.sin(t)*ripple,z+.18*math.sin(t*3+j*.9)))
    f=[]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n;f.append((a,b,b+n,a+n))
    if capbottom:f.append(tuple(range(n-1,-1,-1)))
    if captop:f.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    native.add(name,v,f,mat,(0,0,1),tr)
    return np.array(v,dtype=float)

def sack(center,rx,ry,height,heading=0,tilt=0,opened=False,mat='cloth',seed=1):
    tr=transform(center,heading,tilt); r=lambda z,x,y,cx=0,cy=0:(cx,cy,z*height,rx*x,ry*y)
    # A full sack has a relatively flat bottom, swollen belly, puckered neck,
    # and cloth gathered around its actual rope tie. Sitting on floor or on bed.
    rings=[r(.025,.69,.76),r(.09,.93,.91),r(.28,1,1),r(.50,.96,.96,.25,-.15),r(.70,.87,.88,.2,.1)]
    if opened:
        rings += [r(.84,.80,.83,.2,.1),r(.95,.83,.85,.25,.05),r(1,.79,.78,.28,.05),
                  r(.98,.65,.64,.28,.05),r(.88,.64,.63,.28,.05)]
        ring_mesh('Open burlap bag and folded lip',rings,mat,tr,seed=seed,captop=False,asym=.07)
        ring_mesh('Exposed wheat in open neck',[r(.87,.64,.63,.28,.05),r(.905,.69,.65,.28,.05),r(.945,.15,.13,.0,.05)],'grain',tr,seed=seed+1,n=20)
        ring_mesh('Folded rim seam',[r(.95,.84,.86,.25,.05),r(.99,.82,.83,.28,.05),r(.99,.67,.67,.28,.05)],'rim',tr,seed=seed,asym=.07,captop=False,capbottom=False)
    else:
        rings += [r(.82,.58,.57,.32,.1),r(.875,.36,.33,.32,.1),r(.925,.44,.40,.32,.1),r(.99,.33,.29,.3,.1)]
        ring_mesh('Gathered grain sack',rings,mat,tr,seed=seed,asym=.065)
        ring_mesh('Twine binding',[r(.86,.43,.39,.32,.1),r(.90,.43,.39,.32,.1),r(.91,.40,.36,.32,.1)],'cord',tr,seed=seed,n=16,asym=.018,captop=False,capbottom=False)
        native.beam('Short tie end',(.32+rx*.36,.15,height*.89),(.32+rx*.52,.5,height*.85),.5,.5,'cord',tr)

def hay_surface():
    # A hand-pitched loose mound extends inside the rails; it does not have
    # modern rectangular bales. Uneven bulk and compressed bed contact.
    rng=random.Random(511)
    n=48; v=[]; sec=[(12.65,18,8.7,0,0),(15.1,19.1,9.3,.1,-.2),
        (18.6,18.3,9.7,-.6,.3),(22.5,15.4,8,-2,-.12),
        (25.5,9.8,5.9,-4,0),(27.2,3.8,2.7,-6,-.5)]
    for j,(z,rx,ry,cx,cy) in enumerate(sec):
        for i in range(n):
            a=2*PI*i/n
            ripple=1+.035*math.sin(a*7+j*.8)+rng.uniform(-.045,.045)
            v.append((cx+rx*math.cos(a)*ripple,cy+ry*math.sin(a)*ripple,z+.55*math.sin(a*5+j*.7)+rng.uniform(-.24,.24)))
    v.append((-5.7,-.6,27.7))
    native.add('Loose hay bulk',v,[tuple(range(n-1,-1,-1))]+[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(sec)-1) for i in range(n)]+[(5*n+i,5*n+(i+1)%n,len(v)-1) for i in range(n)],'hay',(1,0,0))
    arr=np.array(v)
    # Actual overlapping straw strips, lying along the local surfaces rather
    # than a screen-space noise overlay. Short broken highlights are muted.
    for k in range(300):
        j=rng.randrange(1,len(sec)-1);i=rng.randrange(n)
        a,b,c,d=arr[j*n+i],arr[j*n+(i+1)%n],arr[(j+1)*n+(i+1)%n],arr[(j+1)*n+i]
        u=rng.uniform(.09,.91); t=rng.uniform(.05,.95)
        pos=(1-t)*(a*(1-u)+b*u)+t*(d*(1-u)+c*u)
        tang=(b-a); tang/=max(.001,np.linalg.norm(tang))
        rise=(d-a);rise/=max(.001,np.linalg.norm(rise))
        if rng.random()<.58: direct=tang+rise*rng.uniform(-.8,.9)
        else:direct=rise+tang*rng.uniform(-.7,.7)
        direct/=np.linalg.norm(direct)
        norm=np.cross(b-a,d-a);norm/=max(.001,np.linalg.norm(norm))
        if np.dot(norm,pos-np.array([0,0,18]))<0:norm=-norm
        pos+=norm*.20
        side=np.cross(norm,direct); length=rng.uniform(1,3.9)
        # Keep to the body: narrow strips cut through the mound at either end.
        pts=[pos-side*.28-direct*length*.4-norm*.10,pos+side*.28-direct*length*.4,
             pos+side*.14+direct*length*.6-norm*.12,pos-side*.14+direct*length*.6-norm*.12]
        native.add('Broken straw strip',pts,[(0,1,2,3)],rng.choice(['hay_dark','hay_light','straw','hay']),direct)

def ground_sacks():
    native.parts.clear()
    # Broad lying bags have a low ground contact, each slightly differently
    # turned; one vertical open sack spills over a low growing lip.
    sack((-7,-3,4.7),4.3,4.7,12.5,.12,PI/2,False,'cloth_dark',2)
    sack((-4,5,4.7),4.6,4.5,11.8,-.25,PI/2,False,'cloth_light',17)
    sack((-4,1,8.4),3.7,4.0,10.5,2.72,1.42,False,'cloth',11)
    sack((6.4,-3.6,.2),4.7,4.4,13.3,-.12,0,True,'cloth',9)
    # Wheat tumbling from the lip, following the outside of the open bag:
    # joined narrow curtain and an irregular low spread of kernels on ground.
    # Position on south-facing lip where it is visible in the cardinal view.
    path=[(6.7,.0,12.1,.8),(6.9,.85,10.9,.9),(7.15,.85,8.7,.72),
          (7.5,1.35,6.1,.57),(7.7,1.8,3.8,.72),(8,2.5,1.1,1.15)]
    v=[]
    for x,y,z,w in path:
        v.extend([(x-w,y,z),(x+w,y+.12,z)])
    native.add('Grain streaming down opened sack',v,[(i,i+1,i+3,i+2) for i in range(0,len(v)-2,2)],'grain',(0,0,1))
    # A small plausible irregular lenticular wheat spill, noncolliding.
    ring_mesh('Spilt wheat heap',[(8,4,.02,6.3,3.4),(7.8,3.5,.45,5.7,3.1),(7.5,2.9,1.05,3.7,2.25),(7.2,2.4,1.65,1.1,1.0)],'grain',transform(),n=24,asym=.12,seed=5)
    rng=random.Random(617)
    for k in range(55):
        a=rng.uniform(0,2*PI);s=rng.uniform(0,.82)
        x=7.8+5.7*math.cos(a)*s;y=3.5+3.1*math.sin(a)*s
        z=.45+.98*(1-s)
        # A few kernels on the wheat surface; no disconnected pixels off mound.
        native.beam('Wheat kernels',(x,y,z),(x+.54,y+.16,z+.13),.44,.34,rng.choice(['grain_light','grain_dark']))

def wagon_grain():
    native.wagon(False)
    # Several lying sacks oriented within narrow load bed, plus filled vertical
    # sacks leaning against each other; wheels and original drawbar unchanged.
    for k,(x,y,a,l,mat) in enumerate([(-17,-4,0,12.2,'cloth'),(-16,4,.05,12.2,'cloth_dark'),
            (0,-4,0,10.9,'cloth_light'),(0,4,.03,11.3,'cloth')]):
        sack((x,y,16.9),4.15,4.4,l,a,PI/2,False,mat,k+10)
    for k,(x,y,h,r,mat) in enumerate([(-12,0,12,4.2,'cloth_light'),(-3,0,13,4.6,'cloth_dark'),
            (11,-4,15,4.3,'cloth'),(13,4,13.5,4.3,'cloth_light'),(4,4,12.3,4.2,'cloth')]):
        sack((x,y,12.6 if k>=2 else 20.25),r,r*.94,h,0,.03*(k-2),False,mat,k+2)

def components(alpha):
    s=set(zip(*np.where(alpha!=0))); groups=[]
    while s:
        q=[s.pop()];count=0
        while q:
            y,x=q.pop();count+=1
            for yy in range(y-1,y+2):
                for xx in range(x-1,x+2):
                    if (yy,xx) in s:
                        s.remove((yy,xx));q.append((yy,xx))
        groups.append(count)
    return sorted(groups,reverse=True)

def main():
    native.W,native.H,native.AX,native.AY=112,110,56,60
    basecaps=json.loads((OUT/'wagon.json').read_text())['capsules']
    for name in ('wagon_hay','wagon_grain','grain_sacks'):
        if name=='wagon_hay': native.wagon(False);hay_surface()
        elif name=='wagon_grain':wagon_grain()
        else: ground_sacks()
        if name=='grain_sacks':
            native.W,native.H,native.AX,native.AY=56,56,28,34
            caps=[[-5,-3,4,-3,4.6],[-4,5,6,5,4.2],[6.4,-3.6,6.4,-3.6,4.5]]
        else:caps=basecaps
        native.save_blend(SRC/(' '.join(t.title() for t in name.split('_'))+'.blend'))
        frames=[native.bake(h) for h in range(8)]
        native.write_png(OUT/(name+'.png'),np.concatenate([x[0] for x in frames],axis=1))
        native.write_png(OUT/(name+'_spec.png'),np.concatenate([x[1] for x in frames],axis=1))
        pts=native.shadow_samples()
        md={'cell':[native.W,native.H],'anchor':[native.AX,native.AY],'directions':8,'capsules':caps,'shadow_points':pts,
            'height':round(max(v[:,2].max() for _,v,_,_,_ in native.parts),2)}
        (OUT/(name+'.json')).write_text(json.dumps(md,separators=(',',':'))+'\n')
        check=[]
        for h,(c,s) in enumerate(frames):
            ys,xs=np.where(c[:,:,3]>0); cc=components(c[:,:,3])
            assert np.array_equal(c[:,:,3],s[:,:,3]) and min(xs)>1 and max(xs)<native.W-2 and min(ys)>1 and max(ys)<native.H-2,(name,h)
            check.append({'heading':h,'alpha_pixels':len(xs),'components':cc,'margin':[int(min(xs)),int(min(ys)),int(native.W-1-max(xs)),int(native.H-1-max(ys))]})
        assert min(z for x,y,z in pts)>=-.5
        (SRC/(name+'-audit.json')).write_text(json.dumps({'asset':name,'surface_samples':len(pts),'z_range':[min(p[2] for p in pts),max(p[2] for p in pts)],'poses':check},indent=2)+'\n')
        print(name,len(pts),'shadow points',check,flush=True)
if __name__=='__main__':main()
