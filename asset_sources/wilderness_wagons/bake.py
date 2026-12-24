"""Rebuild the two native orthographic wagon atlases and editable Blender models.
blender -b -t 1 --python asset_sources/wilderness_wagons/bake.py
"""
from pathlib import Path
import math, json, os
import numpy as np
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'abbey4/art/wilderness_props'
SRC=Path(__file__).parent
W,H,AX,AY=112,110,56,60
MAT={'oak':(117,94,58),'oak2':(100,82,52),'end':(139,112,69),'split':(156,126,82),
     'iron':(89,88,76),'rust':(105,79,51),'darkwood':(80,67,43)}
METAL={'iron','rust'}
parts=[]
def add(name, vs, faces, mat, grain=(1,0,0), transform=None):
    v=np.asarray(vs,dtype=float)
    if transform is not None: v=np.array([transform(p) for p in v])
    parts.append((name,v,[tuple(f) for f in faces],mat,np.array(grain,dtype=float)))
def beam(name,a,b,width,depth,mat='oak',transform=None):
    a,b=np.array(a,float),np.array(b,float); d=(b-a); u=d/np.linalg.norm(d)
    s=np.cross(u,(0,0,1.))
    if np.linalg.norm(s)<.001: s=np.array([1.,0.,0.])
    s=s/np.linalg.norm(s)*width/2
    t=np.cross(u,s); t=t/np.linalg.norm(t)*depth/2
    vs=[a-s-t,a+s-t,a+s+t,a-s+t,b-s-t,b+s-t,b+s+t,b-s+t]
    faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    add(name,vs,faces,mat,u,transform)
def cylinder(name,a,b,r,mat='iron',n=12,transform=None):
    a,b=np.array(a,float),np.array(b,float); u=b-a; u/=np.linalg.norm(u)
    s=np.cross(u,(0,0,1.))
    if np.linalg.norm(s)<.001: s=np.array([1.,0.,0.])
    s/=np.linalg.norm(s); t=np.cross(u,s)
    vs=[p+r*(s*math.cos(i*2*math.pi/n)+t*math.sin(i*2*math.pi/n)) for p in [a,b] for i in range(n)]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    add(name,vs,faces,mat,u,transform)
def wheel(x,y,z,ruined=False,lean=0.0,phase=0.):
    # Real wheel in XZ plane, rotating about canonical axle y.
    # A hoop segmented by eight oak felloes; narrow forged iron tire.
    r=8.5
    def tr(p):
        a,b,c=p
        return np.array([a+x,b*math.cos(lean)-c*math.sin(lean)+y,b*math.sin(lean)+c*math.cos(lean)+z])
    def ring(name,inner,outer,thickness,mat):
        n=32; vs=[]
        for i in range(n+1):
            t=phase+i*2*math.pi/n
            vs.extend([(rr*math.cos(t),yy,rr*math.sin(t)) for rr,yy in ((inner,-thickness/2),(outer,-thickness/2),(outer,thickness/2),(inner,thickness/2))])
        faces=[]
        for i in range(n):
            if ruined and i in range(2,13): continue
            j=i*4; k=(i+1)*4
            faces += [(j,k,k+1,j+1),(j+1,k+1,k+2,j+2),(j+2,k+2,k+3,j+3),(j+3,k+3,k,j)]
            if ruined and i in (1,13): faces.append((j,j+1,j+2,j+3))
        add(name,vs,faces,mat,(0,0,1),tr)
    ring('Oak felloes',r-1.6,r,2.0,'oak')
    ring('Iron tyre',r-.28,r+.05,2.15,'iron')
    for i in range(8):
        if ruined and i in (1,2,3): continue
        t=phase+i*math.pi/4
        d=np.array([math.cos(t),0,math.sin(t)])
        beam('Oak spoke',d*1.6,d*(r-1.25),.95,1.15,'oak2' if i%3==0 else 'oak',tr)
    cylinder('Turned hub', (0,-2.0,0),(0,2.0,0),2.1,'end',12,tr)
    cylinder('Forged hub pin',(0,-2.3,0),(0,2.3,0),.9,'iron',10,tr)
def wagon(ruin):
    parts.clear()
    def chassis(p):
        x,y,z=p
        if not ruin: return p
        return (x,y,z-2.0+x*.09-y*.20)
    # Open load bed / ladderwork. Long sill and cross rungs visible in daylight.
    for side in (-1,1):
        a=(-20,side*9.0,10.6); b=(20 if not ruin or side<0 else 6,side*9.0,10.6)
        beam('Long sill',a,b,2.3,2.8,'oak',chassis)
        if ruin and side>0:
            beam('Splintered sill', (5,9,10.6),(14,12,4),2.3,1.9,'split',chassis)
        for k,x in enumerate((-19,-6,7,19)):
            if ruin and side>0 and x>=7: continue
            beam('Upright stake',(x,side*9.4,11.5),(x+.5,side*11,18.3),1.45,1.4,'oak2',chassis)
        beam('Top rail',(-21,side*11,18),(21 if not ruin or side<0 else 1,side*11,18),1.9,1.8,'oak',chassis)
        if ruin and side>0: beam('Collapsed top rail',(5,12,12),(17,14,7),1.8,1.9,'split',chassis)
    for i,x in enumerate((-19,-14,-8,-2,4,10,16,19)):
        if ruin and x in (4,10): continue
        a=(x,-9.6,12.0); b=(x,9.6 if not ruin or x<4 else 3,12.0 if not ruin or x<4 else 9.)
        beam('Load bed rung',a,b,2.45,1.25,'oak2' if i%3==1 else 'oak',chassis)
    if ruin:
        beam('Broken bed rung',(4,-9,12),(3,3,9),2.1,1.15,'split',chassis)
        beam('Hanging bed rung',(11,9,10),(10,1,6),1.7,1.2,'oak',chassis)
    beam('Back end ladder',(-20,-10.9,17.8),(-20,10.9,17.8),1.8,1.65,'oak2',chassis)
    if not ruin: beam('Front end ladder',(20,-10.9,17.8),(20,10.9,17.8),1.8,1.65,'oak2',chassis)
    # Axles, kingpin and double drawbar; no horse or cover.
    for x in (-13,13):
        y2=12.4 if not (ruin and x==13) else 5.5
        cylinder('Axle',(x,-12.4,8.5),(x,y2,8.5 if y2>10 else 4.5),1.15,'darkwood')
    for y in (-1,1):
        beam('Drawbar',(17,y*4,9),(30 if ruin else 38,y*(.8 if ruin else 1.25),1.9 if ruin else 6),1.65,1.65,'oak2',chassis)
    if not ruin: beam('Tongue end',(38,-1.7,6),(38,1.7,6),1.3,1.3,'iron',chassis)
    for x in (-13,13):
        for y in (-12.7,12.7):
            if ruin and x>0 and y>0:
                wheel(9.8,15.2,4.35,True,math.radians(67),phase=-.15)
            else: wheel(x,y,8.55,False,phase=.18 + x*.025+y*.013)
    # Iron corner angles and pins reinforce the wood rather than ornament it.
    for x in (-19,19):
        for y in (-9.8,9.8):
            if ruin and x>0 and y>0: continue
            beam('Forged bracket',(x-1.3,y,10),(x+1.3,y,10),.4,2.7,'iron',chassis)
    if ruin:
        # Loose pieces are physically grounded and touch the failed wheel frame.
        beam('Broken axle end',(13,5.5,4.5),(14,11,1.),1.8,1.8,'split')
def triangles():
    for idx,(name,vs,faces,mat,grain) in enumerate(parts):
        for fi,face in enumerate(faces):
            for i in range(1,len(face)-1):
                yield idx,fi,vs[[face[0],face[i],face[i+1]]],mat,grain
def save_blend(path):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    mats={}
    for name,color in MAT.items():
        m=bpy.data.materials.new(name); m.diffuse_color=tuple(c/255 for c in color)+(1.,); mats[name]=m
    for name,v,faces,mat,grain in parts:
        mesh=bpy.data.meshes.new(name); mesh.from_pydata(v.tolist(),[],faces); mesh.update()
        obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
        obj.data.materials.append(mats[mat])
    bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)
def write_png(path, pixels):
    hh,ww,_=pixels.shape
    im=bpy.data.images.new(path.stem,ww,hh,alpha=True)
    im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set((pixels[::-1].astype(np.float32)/255).ravel())
    im.filepath_raw=str(path); im.file_format='PNG'; im.save(); bpy.data.images.remove(im)
def bake(h):
    a=h*math.pi/4; R=np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
    rgba=np.zeros((H,W,4),np.uint8); spec=rgba.copy(); depth=np.full((H,W),-1e9)
    light=np.array([-.45,-.3,.84]); light/=np.linalg.norm(light)
    for idx,fi,v0,mat,grain in triangles():
        v=v0@R.T; n=np.cross(v[1]-v[0],v[2]-v[0]); n/=max(np.linalg.norm(n),1e-8)
        # Double-sided triangle raster handles split wood ends reliably.
        if n[1]+n[2]<0: n=-n
        x=v[:,0]+AX; y=v[:,1]-v[:,2]+AY; d=v[:,1]+v[:,2]
        p=np.array([x,y]).T
        den=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2])
        if abs(den)<1e-10: continue
        minx=max(0,math.floor(min(x))); maxx=min(W-1,math.ceil(max(x))); miny=max(0,math.floor(min(y))); maxy=min(H-1,math.ceil(max(y)))
        if minx>maxx or miny>maxy: continue
        yy,xx=np.mgrid[miny:maxy+1,minx:maxx+1]; fx=xx+.5; fy=yy+.5
        b0=((y[1]-y[2])*(fx-x[2])+(x[2]-x[1])*(fy-y[2]))/den
        b1=((y[2]-y[0])*(fx-x[2])+(x[0]-x[2])*(fy-y[2]))/den; b2=1-b0-b1
        z=b0*d[0]+b1*d[1]+b2*d[2]
        accept=(b0>=-1e-6)&(b1>=-1e-6)&(b2>=-1e-6)&(z>depth[yy,xx])
        if not np.any(accept): continue
        rx=xx[accept]; ry=yy[accept]; depth[ry,rx]=z[accept]
        raw=b0[accept,None]*v0[0]+b1[accept,None]*v0[1]+b2[accept,None]*v0[2]
        # Wood grain follows the timber's local axis, not screen space.
        along=raw@grain; across=raw@np.array([grain[1],-grain[0],.46])
        g=np.sin(across*2.7+np.sin(along*.2)*.7+idx*.73)*.055
        if mat in METAL: g=np.sin(raw[:,0]*8+raw[:,1]*3+raw[:,2]*7)*.035
        weather=np.sin(raw[:,0]*2.4+raw[:,1]*1.3+raw[:,2]*4.4+idx)*.035
        lit=.51+.57*max(0.,float(n@light))
        # Fine native ordered dither, coarse 7-step material ramps. No black contour.
        vshade=np.round((lit+g+weather+np.where((rx+ry)%2==0,.025,-.025))*12)/12
        rgba[ry,rx,:3]=np.clip(np.asarray(MAT[mat])[None,:]*vshade[:,None],0,255).astype(np.uint8)
        rgba[ry,rx,3]=255
        height=raw[:,2]
        spec[ry,rx,0]=round(127+127*n[0]); spec[ry,rx,1]=round(127+127*(n[1]-n[2])*.7071)
        spec[ry,rx,2]=np.clip(np.round(height*2*255/128),0,255).astype(np.uint8); spec[ry,rx,3]=255
    return rgba,spec
def shadow_samples():
    # Sample actual triangulated surfaces, with a triangular lattice whose
    # edge spacing is at most 0.85 native texel. Keep holes in spokes and rails.
    points=set()
    for _,_,v,_,_ in triangles():
        n=max(1,math.ceil(max(np.linalg.norm(v[1]-v[0]),np.linalg.norm(v[2]-v[1]),np.linalg.norm(v[2]-v[0]))/.8))
        for i in range(n+1):
            for j in range(n+1-i):
                p=v[0]+(v[1]-v[0])*i/n+(v[2]-v[0])*j/n
                points.add(tuple((np.round(p*2)/2).tolist()))
    return sorted(points)
def main():
    OUT.mkdir(exist_ok=True,parents=True)
    for ruin,name in ((False,'wagon'),(True,'wagon_ruined')):
        wagon(ruin)
        save_blend(SRC/('Wagon Ruined.blend' if ruin else 'Wagon.blend'))
        frames=[bake(h) for h in range(8)]
        write_png(OUT/(name+'.png'),np.concatenate([x[0] for x in frames],axis=1))
        write_png(OUT/(name+'_spec.png'),np.concatenate([x[1] for x in frames],axis=1))
        capsules=[[-12,0,12,0,8.8],[-19,-12.7,-7,-12.7,1.3],[7,-12.7,19,-12.7,1.3],[-19,12.7,-7,12.7,1.3]]
        capsules += [[10,15,10,15,5.5],[20,0,29,0,1.8]] if ruin else [[7,12.7,19,12.7,1.3],[21,0,38,0,1.8]]
        md={'cell':[W,H],'anchor':[AX,AY],'directions':8,'capsules':capsules,'shadow_points':shadow_samples(),'height':round(max(v[:,2].max() for _,v,_,_,_ in parts),2)}
        (OUT/(name+'.json')).write_text(json.dumps(md,separators=(',',':'))+'\n')
        for h,(c,s) in enumerate(frames):
            ys,xs=np.where(c[:,:,3]>0)
            assert np.array_equal(c[:,:,3],s[:,:,3]) and min(xs)>1 and max(xs)<W-2 and min(ys)>1 and max(ys)<H-2,(name,h)
        print(name,len(md['shadow_points']),'surface samples; all 8 poses fit and match material alpha')
if __name__=='__main__': main()
