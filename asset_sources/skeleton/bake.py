"""Original jointed skeleton meshes, native orthographic 8-direction raster.
Blender 5.3: blender -b --python asset_sources/skeleton/bake.py
"""
import bpy, math, numpy as np, struct, zlib, pathlib, json, sys
from math import sin, cos, pi
ROOT=pathlib.Path(__file__).resolve().parents[2]
SRC=ROOT/'asset_sources'/'skeleton'; ART=ROOT/'abbey4'/'art'
CLIPS={'Idle':8,'Walk':8,'Strike':12,'Guard':6,'Recoil':4,'Fall':8,'Reanimate':14}
S=64; AX,AY=32,48
MATS={'bone':(166,151,117),'darkbone':(126,115,91),'cavity':(39,35,27),'wood':(96,65,41),'darkwood':(49,39,27),'steel':(112,115,110)}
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

def pose(clip,i):
    if clip in ('Reanimate','Fall'):
        p=i/(CLIPS[clip]-1)
        if clip=='Fall':p=1-p
        parts=pose('Idle',0)
        groups=list(dict.fromkeys(name.split('/')[0] for name in parts))
        for index,g in enumerate(groups):
            members=[name for name in parts if name.split('/')[0]==g]
            vv=np.concatenate([parts[n][0] for n in members]); center=vv.mean(axis=0)
            delay=.42*min(1,max(0,center[2]/43)); t=np.clip((p-delay)/(1-delay),0,1); t=t*t*(3-2*t)
            if p==1:continue
            angle=(1-t)*pi*.48
            az=index*2.399963
            if g=="sword":
                az=math.atan2(.79,-.54)+pi/2; angle=(1-t)*math.atan2(-.45,math.hypot(.79,-.54))
            elif g=="shield":
                az=math.atan2(1,.61)+pi/2; angle=(1-t)*pi*.44
            c,s=cos(angle),sin(angle); a,b=cos(az),sin(az)
            u=V((a,b,0)); K=np.array([[0,0,b],[0,0,-a],[-b,a,0]])
            R=c*np.eye(3)+(1-c)*np.outer(u,u)+s*K
            ground=(vv-center)@R.T; z=-ground[:,2].min()
            start=V((9*cos(az),9*sin(az),z))
            pos=start*(1-t)+center*t
            for n in members:
                verts,f,m=parts[n]; parts[n]=((verts-center)@R.T+pos,f,m)
        return parts
    parts={}
    def add(n,mesh,m):parts[n]=(mesh[0],mesh[1],m)
    def ell(n,p,s,m='bone'):add(n,ellipsoid(p,s,5,8),m)
    def line(n,a,b,r=.75,r2=None,m='bone'):add(n,tube(a,b,r,r if r2 is None else r2,6),m)
    def long(n,a,b,r):
        line(n+'/shaft',a,b,r,r*.79)
        for k,p in enumerate([a,b]):ell(n+'/joint'+str(k),p,(r*1.35,r*1.2,r*1.18))
    p=i/CLIPS[clip]
    stride=sin(2*pi*p)*3.2 if clip=='Walk' else 0
    bob=.36*abs(sin(2*pi*p)) if clip=='Walk' else .23*sin(2*pi*p)
    attack=0; guard=0; recoil=0
    if clip=='Strike': attack=[0,-.24,-.58,-.8,-1,-.8,.85,1,.65,.32,.12,0][i]
    if clip=='Guard':guard=[0,.65,1,1,.65,0][i]
    if clip=='Recoil':recoil=[.4,1,.55,0][i]
    off=attack*.75-recoil*1.4
    def P(x,y,z): return V((x,y+off,z+bob))
    for side in (-1,1):
        key='L' if side<0 else 'R'
        hip=P(side*2.45,0,20.8)
        ankle=V((side*2.6,.6+side*stride,1.3+(max(0,cos(2*pi*p)*side)*1.5 if clip=='Walk' else 0)))
        mid=(hip+ankle)/2; v=(hip-ankle); d=np.linalg.norm(v); normal=V((0,1,0))-v*(v[1]/(d*d));normal/=np.linalg.norm(normal)
        knee=mid+normal*math.sqrt(max(.08,10.15**2-(d/2)**2))
        long(key+' femur',hip,knee,1.04)
        long(key+' tibia',knee,ankle,.77)
        line(key+' tibia/fibula',knee+V((side*.87,0,-.45)),ankle+V((side*.54,0,.4)),.43,.34)
        ell(key+' foot/heel',ankle+V((0,.35,-.65)),(1.05,1.1,.65))
        ell(key+' foot/toes',ankle+V((0,1.95,-.75)),(1.13,1.45,.54))
        ell('pelvis/'+key+' ilium',P(side*2.55,-.15,23.1),(1.85,1.55,2.1))
        line('pelvis/'+key+' pubis',P(side*3.1,.3,22.4),P(side*.63,1.35,20.5),.67)
        line('pelvis/'+key+' arch',P(side*.63,1.35,20.5),P(side*2.1,-.6,20.0),.63)
    ell('pelvis/sacrum',P(0,-1.15,22.4),(1.18,1.13,2.5),'darkbone')
    for j in range(10):ell('spine/vertebra'+str(j),P(0,-1.38,24+j*1.25),(1.0,1.02,.87),'bone')
    for j in range(6):
        z=33.4-j*1.42; rad=[2.6,3.55,4,4.1,3.8,3.3][j]
        for side in (-1,1):
            pts=[P(side*rad*sin(a),-.95+2.55*(1-cos(a))/2,z-.8*sin(a)-.45*(1-cos(a))) for a in np.linspace(.08,pi-.16,8)]
            for k,(a,b) in enumerate(zip(pts[:-1],pts[1:])):line('thorax/rib%d_%d_%d'%(j,side,k),a,b,.49,.5)
    line('thorax/sternum',P(0,1.65,33.65),P(0,1.65,26.8),.64,.77)
    for side in (-1,1):
        key='L' if side<0 else 'R'
        shoulder=P(side*4.85,-.06,33.2)
        ell('thorax/'+key+' scapula',P(side*2.55,-1.94,31.8),(1.58,.65,2.3),'darkbone')
        line('thorax/'+key+' clavicle',P(side*.45,.85,34.4),shoulder,.69,.78)
        if side==-1:
            elbow=P(-6.0,-.2-attack*2.5,26.9+max(0,-attack)*2.1)
            hand=P(-6.5+max(0,attack)*3.2,2.7+attack*6.6,24.7+max(0,-attack)*5+max(0,attack)*3)
        else:
            elbow=P(6.0,-.25+guard*2,27.0+guard*.8)
            hand=P(5.8-guard*2.8,2.9+guard*2.4,25.9+guard*3)
        if clip=='Walk':
            elbow[1]-=stride*side*.4; hand[1]-=stride*side*.7
        # articulated constant-length upper arm / forearm
        delta=hand-shoulder; length=np.linalg.norm(delta); direction=delta/max(.01,length)
        if length>12.7:hand=shoulder+direction*12.7;length=12.7
        mid=shoulder+direction*((6.5**2-6.3**2+length**2)/(2*length))
        bend=elbow-mid-direction*np.dot(elbow-mid,direction);bend/=max(.01,np.linalg.norm(bend))
        elbow=mid+bend*math.sqrt(max(.05,6.5**2-np.linalg.norm(mid-shoulder)**2))
        long(key+' humerus',shoulder,elbow,.76)
        long(key+' radius',elbow,hand,.58)
        line(key+' radius/ulna',elbow+V((side*.67,0,0)),hand+V((side*.53,0,0)),.41,.4)
        ell(key+' hand/palm',hand,(.93,.84,1.27),'bone')
        if side==-1:
            v=V((-.54-.5*min(0,attack),.79+attack*.28,-.45+max(0,-attack)*1.15))
            v/=np.linalg.norm(v); base=hand-v*2.4; end=hand+v*13.4
            line('sword/grip',base,hand+v*1.75,.56,.55,'wood')
            ell('sword/pommel',base,(.9,.9,.9),'steel')
            u=np.cross(v,V((0,0,1)));u/=np.linalg.norm(u)
            cross=hand+v*1.7
            line('sword/guard',cross-u*2.0,cross+u*2.0,.38,.38,'steel')
            root=cross+v*.45; tip=end; q=np.cross(v,u); q/=np.linalg.norm(q)
            verts=np.array([root-u*.9,root+u*.9,root+q*.48,root-q*.48,tip-v*2-u*.64,tip-v*2+u*.64,tip-v*2+q*.41,tip-v*2-q*.41,tip])
            faces=[(0,2,6,4),(2,1,5,6),(1,3,7,5),(3,0,4,7),(4,6,8),(6,5,8),(5,7,8),(7,4,8)]
            add('sword/blade',(verts,faces),'steel')
        else:
            c=hand+V((1.1-guard,1.1,0)); normal=V((.61*(1-guard),1,.12));normal/=np.linalg.norm(normal)
            # Round wooden shield with iron rim and raised boss: circle lives in one plane
            line('shield/rim',c-normal*.45,c+normal*.42,5.1,5.1,'steel')
            line('shield/boards',c+normal*.43,c+normal*.62,4.68,4.68,'wood')
            for j in [-1,0,1]:
                u=np.cross(normal,V((0,0,1)));u/=np.linalg.norm(u)
                q=np.cross(normal,u)
                x=j*2.1; r=math.sqrt(4.55**2-x*x)
                line('shield/seam'+str(j),c+u*x-q*r+normal*.65,c+u*x+q*r+normal*.65,.17,.17,'darkwood')
            ell('shield/boss',c+normal*.92,(1.48,1.12,1.48),'steel')
    line('neck/cervical',P(0,-.1,34.2),P(0,.1,37.1),1.0,1.08)
    ell('skull/cranium',P(0,-.4,39.15),(2.85,2.45,2.75),'bone')
    ell('skull/maxilla',P(0,1.12,37.3),(2.00,1.72,1.44),'bone')
    ell('skull/jaw',P(0,1.05,36.03),(1.78,1.32,.68),'darkbone')
    for side in (-1,1):
        ell('skull/socket'+str(side),P(side*1.16,1.55,38.85),(.98,1.32,.82),'cavity')
        ell('skull/brow'+str(side),P(side*1.2,1.62,39.65),(1.09,.77,.45),'bone')
        ell('skull/zygoma'+str(side),P(side*1.88,1.68,37.89),(.62,.67,.67),'bone')
    ell('skull/nasal',P(0,2.48,37.98),(.53,.43,.65),'cavity')
    ell('skull/mouth',P(0,2.26,36.56),(1.3,.46,.36),'cavity')
    for x in [-1,-.5,0,.5,1]:ell('skull/tooth'+str(x),P(x,2.62,36.95),(.24,.23,.36),'bone')
    return parts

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
        pal=np.array(MATS[mat]); rgb=np.clip(np.round(pal[None,:]*shade[:,None]*.82/4)*4,9,220)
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
        spec[y0:y1,x0:x1][keep]=[72,48,29,255] if mat=='steel' else [6,90,8,255]; palette[y0:y1,x0:x1][keep]=[0,0,255,255] if mat=='steel' else ([0,255,0,255] if 'wood' in mat else [255,0,0,255])
    return out,spec,palette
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
    camera.rotation_euler=(Vector((0,0,1.0))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO'; camera.data.ortho_scale=2.8; scene.camera=camera
    bpy.ops.object.light_add(type='AREA',location=(-2,-1,3))
    light=bpy.context.object;light.data.energy=170;light.data.shape='DISK';light.data.size=2.2
    light.rotation_euler=(Vector((0,0,.5))-light.location).to_track_quat('-Z','Y').to_euler()
    scene.world.color=(.12,.12,.12)
    scene.render.resolution_x=512;scene.render.resolution_y=512;scene.render.resolution_percentage=100
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'Skeleton Warrior.blend'),compress=True)

def main():
    allposes=[(clip,i,pose(clip,i)) for clip,count in CLIPS.items() for i in range(count)]
    cols=16; total=len(allposes)*8; rows=math.ceil(total/cols)
    atlas=np.zeros((rows*S,cols*S,4),dtype=np.uint8); spec=atlas.copy(); palette=atlas.copy()
    cells=[]; anchors=[]; clipmeta=[]; offset=0; summary=[]
    for clip,count in CLIPS.items():
        clipmeta.append(f'"{clip}": Vector2i({offset}, {count})'); offset+=count
    for j,(clip,i,parts) in enumerate(allposes):
        for h in range(8):
            c,m,p=raster(parts,h)
            y,x=divmod(j*8+h,cols); y*=S;x*=S
            occupied=c[:,:,3]!=0; yy,xx=np.where(occupied)
            assert len(xx)>0 and min(xx.min(),yy.min(),S-1-xx.max(),S-1-yy.max())>=1,(clip,i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            atlas[y:y+S,x:x+S]=c;spec[y:y+S,x:x+S]=m;palette[y:y+S,x:x+S]=p
            cells.append(f'Rect2i({x}, {y}, {S}, {S})');anchors.extend([str(AX),str(AY)])
        if j%6==0:print("Baked",clip,i,flush=True)
    png(ART/'skeleton_turn.png',atlas);png(ART/'skeleton_turn_spec.png',spec);png(ART/'skeleton_turn_palette.png',palette)
    meta='[gd_resource type="Resource" format=3]\n\n[resource]\n'
    meta+='metadata/clips = {'+', '.join(clipmeta)+'}\nmetadata/cells = Array[Rect2i](['+', '.join(cells)+'])\nmetadata/anchors = PackedVector2Array('+', '.join(anchors)+')\nmetadata/directions = 8\n'
    (ART/'skeleton_turn.tres').write_text(meta)
    # Native unfiltered preview: 8 columns, select readable poses.
    picks=[0,10,20,23,30,46,50,59]
    sheet=np.zeros((len(picks)*S,8*S,4),dtype=np.uint8)
    for row,j in enumerate(picks):
        for h in range(8):
            y,x=divmod(j*8+h,cols);sheet[row*S:(row+1)*S,h*S:(h+1)*S]=atlas[y*S:(y+1)*S,x*S:(x+1)*S]
    png(SRC/'turnaround.png',np.repeat(np.repeat(sheet,2,axis=0),2,axis=1))
    (SRC/'audit.json').write_text(json.dumps({'poses':len(allposes),'directions':8,'cells':total,'padding':'at least one transparent edge pixel','material_coverage':'exact alpha match','cell':[S,S],'anchor':[AX,AY]},indent=2))
    if '--preview-only' not in sys.argv:make_blend(allposes)
main()