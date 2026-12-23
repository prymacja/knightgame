"""Rebuild the recovered 2-D black demon as a native low-poly animated model.
Blender 5.3: blender -b --python asset_sources/small_demon/bake.py
The mesh shapes used in the editable blend are exactly those rasterized here.
No original pixels are copied. Forward is +Y, Z up; one model unit = one texel.
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'small_demon'; ART=ROOT/'abbey4'/'art'
SRC.mkdir(exist_ok=True)
CLIPS={'Idle':8,'Walk':8,'Strike':10,'Recoil':4,'Fall':8}
S=48; AX,AY=24,35
MATS={'hide':(25,24,24),'shade':(19,18,19),'ridge':(34,30,29),'claw':(29,25,24),'eye':(194,16,13)}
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
def pose(clip,i):
    parts={}
    def add(name,mesh,mat): parts[name]=(mesh[0],mesh[1],mat)
    def ell(name,p,s,mat='hide',lat=7,n=12): add(name,ellipsoid(p,s,lat,n),mat)
    def limb(name,a,b,r1,r2,mat='hide'): add(name,tube(a,b,r1,r2),mat)
    p=i/CLIPS[clip]; cyc=2*pi*p
    bob=.28*sin(cyc) if clip=='Idle' else (.52*abs(sin(cyc)) if clip=='Walk' else 0)
    crouch=0.; hforward=0.; twist=0; strike=0.; phase=0.; fallen=0.
    if clip=='Strike':
        crouch=[0,.35,.85,.98,.2,-.12,.1,.4,.35,0][i]
        hforward=[0,-.35,-.65,-.45,.65,1.3,1,.6,.25,0][i]
        # Drawn back across the chest, then extend and sweep through
        # the target at frame 5, followed by distinct folded recovery.
        phase=[0,-.2,-.6,-1,.3,1,.8,.42,.12,0][i]
        twist=[0,-.1,-.28,-.35,.04,.32,.4,.22,.1,0][i]
    elif clip=='Recoil':
        crouch=[.1,.55,.3,0][i]; hforward=[-.5,-1.2,-.7,0][i]; twist=[-.08,-.24,-.1,0][i]
    elif clip=='Fall':
        fallen=[0,.12,.36,.65,.88,1,1,1][i]
        crouch=.5*sin(fallen*pi)
        hforward=-.5*fallen
    z=bob-crouch
    # Short rounded haunch and forward-hooked upper trunk, no horns,
    # fingers rather than spikes, as in the original silhouette.
    hip=V((0,-.6,7.1+z)); shoulder=V((0,.5+hforward*.6,14.4+z))
    head=V((0,2.1+hforward,18.3+z))
    add('Hunched torso',loft([(0,-.4,6.0+z,2.1,1.55),(0,-.95,7.8+z,3.35,2.95),
        (0,-.8,10.1+z,2.8,2.45),(0,.1+hforward*.4,12.9+z,3.1,2.0),
        (0,.55+hforward*.6,14.6+z,2.7,1.75),(0,1.1+hforward*.7,15.9+z,1.65,1.35)]),'hide')
    ell('Bent nape',head+V((0,-.7,-2.2)),(1.95,1.75,2.15),'shade')
    ell('Rounded head',head,(2.75,2.55,3.05),'hide')
    # Slight lower face and eyebrow planes; bright eyes sit inside
    # the outer shell and project correctly from quarter/profile views.
    ell('Lower jaw',head+V((0,1.1,-1.55)),(2.07,1.65,1.22),'shade')
    for s in [-1,1]:
        ell('Brow '+str(s),head+V((s*1.2,1.80,1.36)),(1.08,.72,.48),'ridge',5,8)
        eye= head+V((s*1.77,2.02,.66))
        ell('Dark socket '+str(s),eye,(.77,.76,.68),'shade',5,8)
        normal=V((s*.64,.77,.04));normal/=np.linalg.norm(normal)
        # Withdraw the iris below the socket as the demon collapses.
        add('Red eye '+str(s),iris_lens(eye+normal*(.74-1.6*max(0,fallen-.05)),normal),'eye')
    for s in [-1,1]:
        legphase=sin(cyc+(0 if s==1 else pi)) if clip=='Walk' else 0
        footlift=max(0,cos(cyc+(0 if s==1 else pi)))*1.5 if clip=='Walk' else 0
        if clip=='Strike': legphase=(.7 if s==1 else -.25)*max(phase,0)
        thigh=hip+V((s*1.6,0,-1.1)); knee=V((s*2.35,1.1+legphase*1.65,3.5+z*.3+footlift*.6))
        ankle=V((s*2.5,-.4+legphase*2.0,1.12+footlift))
        ell('Haunch '+str(s),thigh,(1.6,1.75,1.9))
        limb('Thigh '+str(s),thigh,knee,1.3,1.0)
        ell('Knee '+str(s),knee,(1.04,1.04,1.04),'shade')
        limb('Shin '+str(s),knee,ankle,.9,.72,'shade')
        ell('Stub foot '+str(s),ankle+V((0,.65,-.23)),(1.12,1.65,.85),'hide',6,10)
        # One arm normally rises, the other curls nearer the chest.
        # Legs and free arm counter-swing during the quick walk.
        g=-legphase if clip=='Walk' else 0
        sh=shoulder+V((s*2.35,-s*twist,0))
        elbow=sh+V((s*1.2,1.15+g*.8,-2.95 if s<0 else -2.0))
        wrist=elbow+V((s*.12,2.45+g*.8,1.8 if s>0 else -.1))
        if clip=='Strike' and s==1:
            targets=[(3.9,3.4,13.8),(3.8,2.3,13.9),(3.0,-.8,16.0),(1.4,-2.7,16.9),(5.5,4.0,15.8),(1.7,9.3,14.4),(-2.2,7.3,13.5),(-1.6,5.3,12.8),(2.3,4,13.2),(3.9,3.4,13.8)]
            wrist=V(targets[i])+V((0,hforward*.6,z))
            elbow=lerp(sh,wrist,.48)+V((s*1.0,-.5,-1.25))
        elif clip=='Strike':
            wrist+=V((-.35,-.6,.4))*max(phase,0)
        if clip=='Recoil': wrist+=V((s*.8,-.4,.7))*abs(hforward)
        ell('Shoulder '+str(s),sh,(1.15,1.25,1.35))
        limb('Upper arm '+str(s),sh,elbow,1.05,.72)
        ell('Elbow '+str(s),elbow,(.78,.78,.78),'shade')
        limb('Forearm '+str(s),elbow,wrist,.76,.53)
        palm=wrist+V((0,.45,.05)); ell('Palm '+str(s),palm,(.78,.89,.6),'hide',6,8)
        for f in [-1,1]:
            k1=palm+V((f*.42,.63,.03)); k2=k1+V((f*.22,.95,.1)); tip=k2+V((f*.14,.25,-.61))
            limb('Finger '+str(s)+' '+str(f),k1,k2,.38,.28,'claw')
            limb('Hook '+str(s)+' '+str(f),k2,tip,.27,.11,'claw')
    if fallen:
        # Fixed death pivot: rotate whole body backward and settle at
        # exactly the ground plane without moving the game-space anchor.
        angle=-fallen*pi*.49; ct,st=cos(angle),sin(angle)
        mat=np.array([[1,0,0],[0,ct,-st],[0,st,ct]])
        for name,(v,f,m) in list(parts.items()):
            v=(v-hip)@mat.T+hip
            parts[name]=(v,f,m)
        floor=min(v[:,2].min() for v,_,_ in parts.values())
        for name,(v,f,m) in list(parts.items()):
            v[:,2]-=floor; v[:,1]-=fallen*4
            parts[name]=(v,f,m)
    return parts

def png(path,im):
    h,w=im.shape[:2]; ct=6 if im.shape[2]==4 else 2
    def chunk(t,data): return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    data=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,ct,0,0,0))+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b''))
def raster(parts,h):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta)
    rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
    out=np.zeros((S,S,4),dtype=np.uint8); spec=out.copy()
    Z=np.full((S,S),-1e9); light=V((-.42,-.30,.855)); light/=np.linalg.norm(light)
    for name,(verts,faces,mat) in parts.items():
        v=verts@rot.T
        # Camera elevation 30 degrees. This is the game's 2:1 floor
        # plane projection. Ground-plane origin remains the fixed anchor.
        xy=np.stack((AX+v[:,0],AY+.5*v[:,1]-.8660254*v[:,2]),axis=1)
        depth=.8660254*v[:,1]+.5*v[:,2]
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
        view=V((0,.8660254,.5)); face_visible=n@view>0; n[n@view<0]*=-1
        shade=.68+np.maximum(0,n@light)*.94
        pal=np.array(MATS[mat]); rgb=np.tile(pal,(len(ids),1)) if mat=='eye' else np.clip(np.round(pal[None,:]*shade[:,None]/4)*4,10,64)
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
        slab=out[y0:y1,x0:x1]; slab[keep,:3]=rgb[winners[keep]];slab[keep,3]=255
        spec[y0:y1,x0:x1][keep]=[6,83,10,255] if mat!='eye' else [8,45,20,255]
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
        for y,x in component: out[y,x]=0; spec[y,x]=0
    return out,spec

def make_blend(allposes):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials): bpy.data.materials.remove(mat)
    materials={}
    for name,rgb in MATS.items():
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
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'Small Demon.blend'),compress=True)

def main():
    allposes=[(clip,i,pose(clip,i)) for clip,count in CLIPS.items() for i in range(count)]
    make_blend(allposes)
    # Fixed 48x48 cells, 8 headings per pose. Pack 16 columns to limit atlas.
    count=len(allposes)*8; cols=16; rows=math.ceil(count/cols)
    atlas=np.zeros((rows*S,cols*S,4),dtype=np.uint8); spec=atlas.copy()
    cells=[]; anchors=[]; clipmeta=[]; bounds=[]; eyes=[]; images=[]
    idx=0; offsets=0
    for clip,num in CLIPS.items():
        clipmeta.append(f'"{clip}": Vector2i({offsets}, {num})'); offsets+=num
    for clip,frame,parts in allposes:
        for h in range(8):
            c,m=raster(parts,h); x=(idx%cols)*S;y=(idx//cols)*S
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m
            cells.append(f'Rect2i({x}, {y}, {S}, {S})'); anchors.extend([str(AX),str(AY)])
            yy,xx=np.where(c[:,:,3]>0)
            bounds.append([clip,frame,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())])
            assert xx.min()>0 and yy.min()>0 and xx.max()<S-1 and yy.max()<S-1,(clip,frame,h)
            assert np.array_equal(c[:,:,3],m[:,:,3])
            eyes.append([clip,frame,h,int(np.count_nonzero(c[:,:,0]>150))])
            images.append(c); idx+=1
    png(ART/'small_demon_turn.png',atlas); png(ART/'small_demon_turn_spec.png',spec)
    metadata='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/clips = {\n'+',\n'.join(clipmeta)+'\n}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (ART/'small_demon_turn.tres').write_text(metadata,encoding='utf-8')
    # Actual native raster contact sheet: all frames all directions.
    bg=np.array([86,78,66],dtype=np.uint8)
    preview=np.zeros((len(allposes)*S,8*S,3),dtype=np.uint8);preview[:]=bg
    for i,c in enumerate(images):
        x=i%8*S;y=i//8*S
        mask=c[:,:,3]!=0; preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
    png(SRC/'small-demon-all-poses.png', np.repeat(np.repeat(preview,2,axis=0),2,axis=1))
    # Compact inspection sheet for each clip: south-east, south, and west.
    preview=np.zeros((len(CLIPS)*3*S,10*S,3),dtype=np.uint8);preview[:]=bg
    offset=0
    for j,(clip,num) in enumerate(CLIPS.items()):
        for k,h in enumerate([1,2,4]):
            for f in range(num):
                c=images[(offset+f)*8+h]; x=f*S;y=(j*3+k)*S
                mask=c[:,:,3]!=0;preview[y:y+S,x:x+S][mask]=c[:,:,:3][mask]
        offset+=num
    png(SRC/'small-demon-animation-preview.png',np.repeat(np.repeat(preview,2,axis=0),2,axis=1))
    stats={'atlas':[cols*S,rows*S],'cells':count,'pivot':[AX,AY],'clips':CLIPS,'bounds':bounds,'eyes':eyes}
    (SRC/'audit.json').write_text(json.dumps(stats,indent=2))
    print('SMALL DEMON atlas',atlas.shape,'frames',count,'Idle bbox',bounds[:8],'Idle eyes',eyes[:8])
main()
