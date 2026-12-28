"""Procedural animated low-poly beasts; Blender 5.3, background Python.
Forward +Y; one unit = native texel. Mesh shape keys and native atlas derive
from the same geometry; no resized art. Mesh/raster helpers derived from
asset_sources/small_demon/bake.py (original project-owned source).
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json, sys
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'beasts'; ART=ROOT/'abbey4'/'art'
S=64; AX=32; AY=34
CLIPS={'Idle':8,'Walk':8,'Strike':10,'Recoil':4,'Fall':8}
MATS={
 'fur':((101,85,69),(5,47,10)), 'back':((82,75,66),(6,50,10)),
 'belly':((137,118,92),(5,43,9)), 'muzzle':((121,99,81),(8,56,11)),
 'paw':((105,69,58),(8,58,11)), 'ear':((128,85,74),(8,54,10)),
 'earinside':((80,45,42),(6,46,9)), 'tail':((120,82,66),(12,75,12)),
 'rings':((83,55,47),(8,62,11)), 'nose':((57,39,34),(15,95,13)),
 'eye':((63,37,29),(19,110,15)), 'glint':((171,104,55),(26,150,15)),
 'tooth':((181,164,119),(12,76,15)), 'whisker':((154,136,107),(5,43,10)),
 'skin':((97,110,67),(15,90,12)), 'olive':((73,85,49),(15,85,12)),
 'throat':((152,135,86),(11,69,11)), 'wart':((111,112,62),(15,93,13)),
 'wartdark':((73,77,43),(12,75,10)), 'eye_gold':((174,137,61),(27,150,18)),
 'pupil':((35,30,22),(18,100,14)), 'mouth':((69,45,39),(10,75,10)),
}
V=lambda a: np.array(a,dtype=float)
def ellipsoid(center,scale,lat=7,n=12):
    center=V(center); scale=V(scale)
    verts=[center+scale*V((0,0,-1))]
    for j in range(1,lat):
        t=-pi/2+pi*j/lat
        for k in range(n):
            a=2*pi*k/n
            verts.append(center+scale*V((cos(t)*cos(a),cos(t)*sin(a),sin(t))))
    verts.append(center+scale*V((0,0,1))); faces=[]
    for k in range(n): faces.append((0,1+(k+1)%n,1+k))
    for j in range(lat-2):
        a,b=1+j*n,1+(j+1)*n
        for k in range(n): faces.append((a+k,a+(k+1)%n,b+(k+1)%n,b+k))
    top=len(verts)-1; start=top-n
    for k in range(n): faces.append((top,start+k,start+(k+1)%n))
    return np.array(verts),faces
def tube(a,b,r1,r2,n=8):
    a,b=V(a),V(b); axis=(b-a); axis/=np.linalg.norm(axis)
    ref=V((0,0,1)) if abs(axis[2])<.9 else V((0,1,0))
    u=np.cross(ref,axis); u/=np.linalg.norm(u); v=np.cross(axis,u)
    # overlap the caps into neighboring anatomy; no floating limbs
    rings=[a,b]; verts=[]
    for p,r in zip(rings,[r1,r2]):
        for k in range(n):
            ang=2*pi*k/n
            verts.append(p+r*(cos(ang)*u+sin(ang)*v))
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for k in range(n): faces.append((k,(k+1)%n,(k+1)%n+n,k+n))
    return np.array(verts),faces
def iris_lens(center, normal, width=.86, height=.71):
    # A true curved front-facing iris surface: no red-painted backside.
    n=V(normal);n/=np.linalg.norm(n);u=np.cross(V((0,0,1)),n);u/=np.linalg.norm(u)
    v=np.cross(n,u); center=V(center); verts=[center+n*.16]
    for k in range(10):
        a=2*pi*k/10
        verts.append(center+width*cos(a)*u+height*sin(a)*v)
    return np.array(verts),[(0,k+1,(k+1)%10+1) for k in range(10)]
def loft(rings,n=12):
    verts=[]
    for x,y,z,rx,ry in rings:
        for i in range(n):
            ang=2*pi*i/n
            verts.append((x+rx*cos(ang),y+ry*sin(ang),z))
    faces=[tuple(range(n-1,-1,-1))]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    faces.append(tuple(range(len(verts)-n,len(verts))))
    return np.asarray(verts),faces
def lerp(a,b,t): return V(a)*(1-t)+V(b)*t
def png(path,im):
    h,w=im.shape[:2]; ct=6 if im.shape[2]==4 else 2
    def chunk(t,data): return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    data=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,ct,0,0,0))+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b''))
def raster(parts,h):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
    rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
    out=np.zeros((S,S,4),dtype=np.uint8); spec=out.copy(); palette=out.copy()
    Z=np.full((S,S),-1e9); light=V((-.42,-.30,.855)); light/=np.linalg.norm(light)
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
        view=V((0,.707,.707)); face_visible=n@view>0; n[n@view<0]*=-1
        shade=.56+np.maximum(0,n@light)*.85
        pal=np.array(MATS[mat][0]); rgb=pal[None,:]*shade[:,None]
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
        slab=out[y0:y1,x0:x1]; yy,xx=np.where(keep); level=rgb[winners[keep]]; pattern=((xx+x0)%2)*2+((yy+y0)%2); level=np.clip(np.floor((level+pattern[:,None]*2)/7)*7,8,232); slab[keep,:3]=level;slab[keep,3]=255
        spec[y0:y1,x0:x1][keep]=[*MATS[mat][1],255]
        region=2 if mat in ('eye','glint','eye_gold','pupil') else 3 if mat in ('belly','throat','paw','ear','earinside','tail','rings','muzzle','mouth') else 4 if mat in ('tooth','whisker') else 1
        palette[y0:y1,x0:x1][keep]=[region,0,0,255]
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
        for y,x in component: out[y,x]=0; spec[y,x]=0; palette[y,x]=0
    return out,spec,palette

def make_blend(allposes):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials): bpy.data.materials.remove(mat)
    materials={}
    for name,(rgb,spec) in MATS.items():
        m=bpy.data.materials.new(name); m.diffuse_color=tuple(c/255 for c in rgb)+(1,)
        m.use_nodes=True; bs=m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=m.diffuse_color
        bs.inputs['Roughness'].default_value=.82
        if name=='eye':
            m.use_backface_culling=True
            bs.inputs['Emission Color'].default_value=m.diffuse_color
            bs.inputs['Emission Strength'].default_value=.4
        materials[name]=m
    objects={}
    for name,(verts,faces,mat) in allposes[0][2].items():
        mesh=bpy.data.meshes.new(name); mesh.from_pydata((verts*.05).tolist(),[],faces); mesh.update()
        obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
        obj.data.materials.append(materials[mat]); obj.shape_key_add(name='Basis')
        objects[name]=obj
    for index,(clip,frame,parts) in enumerate(allposes):
        if index==0: continue
        for name,(verts,faces,mat) in parts.items():
            obj=objects[name]; key=obj.shape_key_add(name=f'{clip}.{frame:02d}')
            for v,new in zip(key.data,verts*.05): v.co=new
            for time,value in [(index,0.),(index+1,1.),(index+2,0.)]:
                key.value=value;key.keyframe_insert(data_path='value',frame=time)
    scene=bpy.context.scene
    scene.frame_start=1; scene.frame_end=len(allposes); scene.render.fps=10
    offset=1
    for clip,frames in CLIPS.items():
        scene.timeline_markers.new(clip,frame=offset); offset+=frames
    scene.frame_set(1)
    # Simple studio camera and lights, not baked or scaled into native art.
    bpy.ops.object.camera_add(location=(2.8,3.4,2.5))
    camera=bpy.context.object; from mathutils import Vector
    camera.rotation_euler=(Vector((0,0,.52))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO'; camera.data.ortho_scale=1.65; scene.camera=camera
    bpy.ops.object.light_add(type='AREA',location=(-2,-1,3))
    light=bpy.context.object;light.data.energy=170;light.data.shape='DISK';light.data.size=2.2
    light.rotation_euler=(Vector((0,0,.5))-light.location).to_track_quat('-Z','Y').to_euler()
    scene.world.color=(.12,.12,.12)
    scene.render.resolution_x=512;scene.render.resolution_y=512;scene.render.resolution_percentage=100
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/(KIND+'.blend')),compress=True)



def shifted(p,delta): return V(p)+V(delta)

def pose(clip,i):
    parts={}
    t=i/CLIPS[clip]; a=2*pi*t
    def add(name,mesh,mat): parts[name]=(*mesh,mat)
    def ell(name,p,s,mat,lat=7,n=12): add(name,ellipsoid(p,s,lat,n),mat)
    def limb(name,p,q,r1,r2,mat,n=8): add(name,tube(p,q,r1,r2,n),mat)
    fall=[0,.18,.4,.65,.87,1,1,1][i] if clip=='Fall' else 0
    recoil=[.0,1,.6,0][i] if clip=='Recoil' else 0
    strike=[0,-.3,-.7,-1,.0,1,.65,.3,.1,0][i] if clip=='Strike' else 0
    jaw=[0,.1,.25,.5,.75,1,.6,.35,.1,0][i] if clip=='Strike' else 0
    if KIND=='giant_rat':
        bob=.22*sin(a) if clip=='Idle' else .45*cos(2*a) if clip=='Walk' else 0
        z=bob-.8*max(0,-strike)+.6*max(0,strike)+recoil*.35
        hy=2.2*strike-1.6*recoil
        ell('Belly',(0,-.5,6.45+z),(4.5,8,4.7),'belly')
        ell('Furred trunk',(0,-1.7,7.8+z),(4.9,8.4,4.4),'fur')
        ell('Rump',(0,-5.7,7.4+z),(4.6,4.4,4.9),'back')
        ell('Shoulder',(0,4.2,8.1+z),(3.8,4.7,4.4),'fur')
        ell('Neck',(0,7.1+hy*.5,8.8+z),(3.0,3.8,3.5),'fur')
        head=V((0,9.3+hy,9.0+z))
        ell('Skull',head,(3.1,3.8,3.2),'fur')
        for s in [-1,1]:
            ell('Cheek '+str(s),head+V((s*1.6,2.1,-.8)),(1.7,2.2,1.9),'muzzle')
            ep=head+V((s*2.35,-1.4,3.0))
            ell('Rounded ear '+str(s),ep,(1.76,1.05,2.02),'ear')
            ell('Ear hollow '+str(s),ep+V((s*.18,.71,.13)),(1.3,.46,1.47),'earinside')
            eye=head+V((s*2.4,1.5,.75))
            ell('Dark eye '+str(s),eye,(.74,.81,.76),'eye',6,10)
            ell('Eye gleam '+str(s),eye+V((s*.55,.18,.26)),(.31,.38,.31),'glint',5,8)
        ell('Long taper muzzle',head+V((0,3.4,-.78)),(2.0,3.4,1.57),'muzzle')
        ell('Nose',head+V((0,6.0,-.8)),(.94,.69,.79),'nose',6,10)
        ell('Lower jaw',head+V((0,3.4,-2.15-jaw*1.4)),(1.62,2.6,.89),'belly')
        ell('Open mouth',head+V((0,3.7,-1.65-jaw*.8)),(1.25,1.95,.32+.64*jaw),'mouth')
        for s in [-1,1]:
            ell('Incisor '+str(s),head+V((s*.48,5.1,-1.65-jaw*.28)),(.43,.47,.85),'tooth',5,8)
            # Attached whiskers are thin tapered bristles; never painted loose.
            for k in range(3):
                limb('Whisker '+str(s)+' '+str(k),head+V((s*1.35,3.9+k*.38,-.75+k*.14)),head+V((s*(3.25+k*.37),3.3+k*1.3,-1.5+k*.65)),.24,.12,'whisker',5)
        for s in [-1,1]:
            for fore in [False,True]:
                # Alternating diagonal pairs, feet have true swing/stance.
                phi=a+(pi if (s==1)==fore else 0)
                offset=2.8*sin(phi) if clip=='Walk' else (strike*1.8 if fore else -.6*strike)
                lift=max(0,cos(phi))*2 if clip=='Walk' else (max(0,strike)*.85 if fore else 0)
                label=('Fore' if fore else 'Hind')+str(s)
                hip=V((s*(3.05 if fore else 3.25),4.6 if fore else -6.0,7.0+z))
                knee=V((s*(3.37 if fore else 4.12),hip[1]+(-1.0 if fore else 2.25)+offset*.48,3.6+lift*.5+z*.4))
                ankle=V((s*(3.44 if fore else 3.9),hip[1]+offset+(1.0 if fore else -1.0),.9+lift))
                ell(label+' shoulder/haunch',hip,(1.8,2.45,3.1) if fore else (2.1,3.3,3.8),'fur' if fore else 'back')
                limb(label+' thigh',hip,knee,1.25 if fore else 1.65,.91,'fur')
                limb(label+' shank',knee,ankle,.79,.53,'paw')
                ell(label+' foot',ankle+V((0,.63,-.15)),(.79,1.66,.68),'paw',6,10)
        # Angled sine-tapered continuous series of scaly tail segments. All
        # segment caps overlap; scale bands have real volume, not detached dots.
        for k in range(16):
            def P(j):
                u=j/16
                return V((3.5*sin(u*3.1+a*.25*(clip=='Walk'))*u+7.0*u*u, -8.7-u*16.8, 3.75*(1-u)**3+.5+.55*sin(pi*u)))
            p,q=P(k),P(k+1); r1=1.38*(1-k/17)+.13; r2=1.38*(1-(k+1)/17)+.13
            limb('Tail '+str(k),p,q,r1,r2,'tail' if k%3 else 'rings',9)
            ell('Tail joint '+str(k),q,(r2,r2,r2),'tail' if k%3 else 'rings',5,8)
    else:
        # A toad's distinct squat trunk, broad head, muscular folded thighs,
        # four-digit forefeet and splayed long hind feet. Whole-body hop.
        hop=[0,0,.7,3.8,5.8,4.0,1.0,0][i] if clip=='Walk' else 0
        fold=[0,-1.2,-.7,.3,.55,.3,-1.35,-.65][i] if clip=='Walk' else 0
        extend=[0,-.45,.0,.95,1,.5,-.3,0][i] if clip=='Walk' else 0
        z=hop+fold*.75+.18*sin(a)*(clip=='Idle')-.95*max(0,-strike)+.45*recoil
        hy=strike*1.45-1.2*recoil
        ell('Lower abdomen',(0,-2.6,4.0+z),(7.5,6.65,3.45),'throat')
        ell('Broad warty body',(0,-3.0,7.3+z),(7.8,7.5,4.9),'skin')
        ell('Shoulders',(0,3.4+hy*.3,7.3+z),(6.7,5.35,4.0),'skin')
        head=V((0,6.3+hy,7.9+z))
        ell('Wide flat skull',head,(6.65,4.5,3.45),'olive')
        ell('Snout',head+V((0,3.05,-.65)),(5.6,2.38,1.92),'skin')
        ell('Gular sac',head+V((0,2.05,-2.42-jaw*.57)),(5.17,3.05,1.8+.38*(clip=='Idle')*sin(a)),'throat')
        ell('Mouth line',head+V((0,3.85,-1.55-jaw*.22)),(5.28,1.57,.36+jaw*.64),'mouth',6,16)
        # Keep the tongue root inside the mouth. The distance-aware
        # native tongue ribbon is a separate runtime sprite, not baked
        # into the body or shadow pose. Its origin follows this jaw.
        mouth=head+V((0,4.0,-1.42))
        limb('Tongue root',mouth,mouth+V((0,.3,-.2)),.94,.76,'ear',8)
        ell('Tongue root tip',mouth+V((0,.3,-.2)),(.82,.55,.51),'ear',6,10)
        for s in [-1,1]:
            eye=head+V((s*4.65,.78,2.65))
            ell('Brow dome '+str(s),eye,(2.40,2.1,2.0),'skin')
            ell('Amber eye '+str(s),eye+V((s*.67,1.24,.64)),(1.43,1.16,1.08),'eye_gold',7,12)
            ell('Horizontal pupil '+str(s),eye+V((s*.83,2.02,.68)),(.92,.44,.40),'pupil',6,10)
            ell('Eye catch '+str(s),eye+V((s*.97,2.2,1.02)),(.27,.28,.31),'tooth',5,8)
            ell('Nostril '+str(s),head+V((s*2.05,4.95,.06)),(.40,.39,.33),'mouth',5,8)
            # Forefeet splay forward; hind thighs are visibly folded and
            # extend back during thrust, then tuck for landing.
            hip=V((s*7.0,-4.4,4.6+z))
            knee=V((s*(9.6+extend*.7),-1.1-extend*3.6,3.4+hop+fold*.35))
            ankle=V((s*(8.8+extend*.75),-6.0-extend*4.5,.85+hop))
            ell('Hind thigh '+str(s),hip,(3.55,4.3,3.2),'skin')
            limb('Hind thigh shaft '+str(s),hip,knee,2.1,1.35,'skin')
            limb('Hind shank '+str(s),knee,ankle,1.36,.74,'olive')
            ell('Hind ankle '+str(s),ankle,(1.25,1.36,.7),'skin')
            sh=V((s*5.15,3.6+hy*.25,6.0+z))
            el=V((s*(6.85-extend*.3),3.1+hy*.35,3.0+hop+fold*.5))
            wr=V((s*6.2,6.25+extend*1.7+hy,.8+hop))
            limb('Fore upper '+str(s),sh,el,1.48,.96,'skin')
            limb('Fore forearm '+str(s),el,wr,.91,.64,'throat')
            ell('Fore palm '+str(s),wr,(1.1,1.1,.62),'skin')
            for k in range(4):
                p=wr+V(((k-1.5)*.49,.42,-.05)); q=p+V((s*(.12+k*.14),1.38-abs(k-1.5)*.25,-.28))
                limb('Fore digit '+str(s)+' '+str(k),p,q,.33,.2,'throat',6)
                p=ankle+V(((k-1.5)*.57,.1,-.07)); q=p+V((s*(.12+k*.18),-1.73+abs(k-1.5)*.24,-.25))
                limb('Hind digit '+str(s)+' '+str(k),p,q,.35,.19,'skin',6)
        # Seed-fixed anatomical warts are attached to trunk (not screen noise).
        rng=np.random.default_rng(42)
        for k in range(31):
            u=rng.uniform(-1,1); phi=rng.uniform(0,2*pi)
            v=V((7.65*cos(phi)*math.sqrt(1-u*u),-3+7.35*u,7.25+z+4.85*abs(sin(phi))*math.sqrt(1-u*u)))
            r=rng.uniform(.36,.86)
            ell('Wart '+str(k),v,(r,r*.87,r*.68),'wart' if k%4 else 'wartdark',5,8)
    if fall and KIND=='giant_toad':
        # The abdomen sinks; a final small breath expands then escapes,
        # feet extend independently and eyes close without turning the body.
        low=[0.,.20,.69,.88,1.0,.90,1.,1.][i]
        splay=[0.,.10,.42,.80,.95,1.,1.,1.][i]
        for name,(v,f,m) in list(parts.items()):
            v=v.copy()
            if name.startswith(('Fore','Hind')):
                sign=-1. if ' -1' in name else 1.
                fore=name.startswith('Fore')
                u=np.clip(v[:,2]/(6. if fore else 5.),0.,1.)
                release=min(1.,splay*(1.15 if sign<0 else .87)+(.13 if i>=6 else 0))
                v[:,2]-=low*3.1*u
                v[:,0]+=sign*release*3.8*(1-u)**1.2
                v[:,1]+=release*(4.8 if fore else -5.7)*(1-u)**1.2
                v[:,2]+=max(0.,[0,.1,.7,.25,0,.35,0,0][i])*(1-u)
            else:
                # Broad wet belly flattens under its own mass and widens;
                # features and warts move with the skin instead of sliding.
                v[:,2]*=1.-.40*low
                v[:,0]*=1.+.11*low
                if name.startswith(('Wide flat skull','Snout','Gular sac','Mouth line','Tongue root','Brow dome','Amber eye','Horizontal pupil','Eye catch','Nostril')):
                    v[:,2]-=1.15*low;v[:,1]+=1.7*low
                    if i>=4 and m in ('eye_gold','pupil','tooth'):m='olive'
            parts[name]=(v,f,m)
        floor=min(v[:,2].min() for v,_,_ in parts.values())
        for v,_,_ in parts.values():v[:,2]-=min(0.,floor)
    elif fall:
        # Rat convulses into a tight uneven curl. Its spine curves in the
        # ground plane; alternating feet kick and the tail follows late.
        crouch=[0,.18,.52,.73,.60,.92,1.,1.][i]
        curl=[0,.15,.46,.74,.87,.94,1.,1.][i]
        kick=[0,.2,1.,-.7,.45,-.18,0,0][i]
        tail_lag=[0,.00,.16,.42,.63,.88,1.,1.][i]
        flank=[0,0,.03,.35,.60,.83,1.,1.][i]
        for name,(v,f,m) in list(parts.items()):
            v=v.copy()
            if name.startswith('Tail'):
                u=np.clip((-v[:,1]-8.7)/16.8,0.,1.)
                # Tail reels inward behind the folded hindquarter.
                v[:,0]+=tail_lag*(9.0*np.sin(pi*u)-7.2*u*u)
                v[:,1]+=tail_lag*9.5*u*u
                v[:,2]*=1.-.45*tail_lag
            elif name.startswith(('Fore','Hind')):
                fore=name.startswith('Fore');sign=-1 if name.split(' ')[0].endswith('-1') else 1
                u=np.clip(v[:,2]/7.,0.,1.)
                v[:,2]-=crouch*4.3*u
                v[:,0]+=sign*(2.0+sign*.7)*curl*(1-u)+curl*(1.2 if fore else .6)
                v[:,1]+=curl*(-3.0 if fore else 3.6)*(1-u)
                v[:,1]+=kick*sign*(1-u)*(1.8 if fore else -2.0)
                v[:,2]+=max(0.,kick*sign)*(1-u)*2.
                v[:,0]+=flank*(3.3 if fore else 2.8)*(1-u)
                v[:,2]+=flank*(1.9 if sign>0 else .7)*(1-u)
            else:
                forward=np.clip((v[:,1]+3.)/12.,0.,1.)
                rear=np.clip((-v[:,1]-2.)/8.,0.,1.)
                v[:,2]*=1.-.62*crouch
                # Curled torso tips just enough to expose the belly, but
                # paw/tail/neck motions retain their independent timing.
                v[:,2]-=v[:,0]*.37*flank
                v[:,0]+=flank*.40*v[:,2]
                v[:,2]-=1.5*forward*flank
                v[:,0]+=curl*(5.2*forward**2-1.6*rear)+curl*.16*v[:,2]
                v[:,1]-=curl*3.4*forward**1.5
                v[:,1]+=curl*1.1*rear
                if i>=5 and m in ('eye','glint'):m='nose'
            parts[name]=(v,f,m)
        floor=min(v[:,2].min() for v,_,_ in parts.values())
        for v,_,_ in parts.values():v[:,2]=np.maximum(v[:,2],0.)
    return parts

def voxel_tile(parts):
    # Canonical east-facing triangles, units exactly twice native art.
    tris=[]
    for v,faces,_ in parts.values():
        u=np.stack([v[:,1],-v[:,0],v[:,2]],axis=1)*2.
        tris.extend(u[[f[0],f[j],f[j+1]]] for f in faces for j in range(1,len(f)-1))
    points=np.array(tris)
    delta=np.array([96.,96.,16.])
    edge=np.max(np.linalg.norm(points-np.roll(points,1,axis=1),axis=2),axis=1)
    steps=np.maximum(1,np.ceil(edge).astype(int))
    occupied=np.zeros((48,48,32),bool)
    for k in np.unique(steps):
        p=points[steps==k]
        uv=np.array([(u/k,v/k) for u in range(k+1) for v in range(k+1-u)],np.float32)
        sample=p[:,0,None,:]+uv[None,:,0,None]*(p[:,1,None,:]-p[:,0,None,:])+uv[None,:,1,None]*(p[:,2,None,:]-p[:,0,None,:])
        ij=np.floor((sample+delta)/4.).astype(int).reshape(-1,3)
        assert np.all(ij>=0) and np.all(ij<np.array([48,48,32]))
        occupied[ij[:,1],ij[:,0],ij[:,2]]=True
    q=np.argwhere(occupied); low=q.min(axis=0);high=q.max(axis=0)+1
    bounds=[int(low[1]*4-96),int(low[0]*4-96),int(low[2]*4-16),int(high[1]*4-96),int(high[0]*4-96),int(high[2]*4-16)]
    return np.packbits(occupied,axis=2,bitorder='little'),bounds

def main():
    allposes=[(clip,i,pose(clip,i)) for clip,count in CLIPS.items() for i in range(count)]
    make_blend(allposes)
    count=len(allposes)*8; cols=16;rows=math.ceil(count/cols)
    atlas=np.zeros((rows*S,cols*S,4),np.uint8);spec=atlas.copy();pal=atlas.copy()
    cells=[]; anchors=[]; clipmeta=[]; bounds=[]; images=[]; vtiles=[]; vbounds=[]; offset=0
    for clip,num in CLIPS.items():
        clipmeta.append(f'"{clip}": Vector2i({offset}, {num})'); offset+=num
    for index,(clip,frame,parts) in enumerate(allposes):
        tile,b=voxel_tile(parts);vtiles.append(tile);vbounds.append(b)
        for h in range(8):
            idx=index*8+h; c,m,p=raster(parts,h); x=(idx%cols)*S;y=(idx//cols)*S
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;pal[y:y+S,x:x+S]=p
            cells.append(f'Rect2i({x}, {y}, {S}, {S})'); anchors.extend([str(AX),str(AY)])
            yy,xx=np.where(c[:,:,3]>0)
            bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            assert xx.min()>0 and yy.min()>0 and xx.max()<S-1 and yy.max()<S-1,(clip,frame,h,bounds[-1])
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            images.append(c)
    png(ART/(KIND+'_turn.png'),atlas);png(ART/(KIND+'_turn_spec.png'),spec);png(ART/(KIND+'_turn_palette.png'),pal)
    metadata='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {\n'+',\n'.join(clipmeta)+'\n}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (ART/(KIND+'_turn.tres')).write_text(metadata,encoding='utf-8')
    (SRC/(KIND+'_shadow.bin')).write_bytes(b''.join(t.tobytes() for t in vtiles))
    (SRC/(KIND+'_shadow.json')).write_text(json.dumps({'grid':48,'cell':4,'zmin':-16,'bounds':vbounds,'clips':CLIPS},separators=(',',':'))+'\n')
    # Native-grid directional contact sheet, each row a heading and each
    # column a frame. Previews never enter the game atlas.
    bg=np.array([54,53,43],np.uint8); offset=0
    for clip,num in CLIPS.items():
        preview=np.zeros((8*S,num*S,3),np.uint8);preview[:]=bg
        for f in range(num):
            for h in range(8):
                c=images[(offset+f)*8+h]; x=f*S;y=h*S
                mask=c[:,:,3]!=0; preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
        png(SRC/(KIND+'_'+clip+'.png'),np.repeat(np.repeat(preview,2,axis=0),2,axis=1))
        offset+=num
    (SRC/(KIND+'_audit.json')).write_text(json.dumps({'cells':count,'pivot':[AX,AY],'clips':CLIPS,'bounds':bounds,'shadow_bounds':vbounds},indent=2))
    print(KIND,'atlas',atlas.shape,'frames',count,'Idle bbox',bounds[:8],flush=True)

if __name__=="__main__":
    for KIND in ('giant_rat','giant_toad'):
        if '--' in sys.argv and KIND not in sys.argv[sys.argv.index('--')+1:]: continue
        main()
