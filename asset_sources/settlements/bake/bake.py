"""Orthographic native-pixel bake of the metric settlement collection libraries.

Run in Blender 4.3+: blender -b -t 2 -P asset_sources/settlements/bake/bake.py -- --kit town
Output is source art, not imported runtime art. All pixels use one 24 px/m native grid.
"""
import argparse, hashlib, json, math, re, sys, tempfile, time
from pathlib import Path
import bpy
import numpy as np
from PIL import Image
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

ROOT=Path(__file__).resolve().parents[1]
OUT=Path(__file__).resolve().parent/'sprites'
SCALE=24
ELEV=30
ANGLES=[90,45,0,-45,-90,-135,-180,-225]
HEADINGS=['E','SE','S','SW','W','NW','N','NE']
SOURCES={'town':'Town Buildings.blend','village':'Village_Architecture.blend','civic':'Civic Buildings.blend','props':'Settlement Props.blend','surfaces':'Settlement Surfaces.blend','gardens':'Gardens and Scale.blend','urban_houses':'Urban Houses.blend','stone_architecture':'Stone Architecture.blend','cathedral':'Gothic Cathedral.blend'}
SIN=math.sin(math.radians(ELEV));COS=math.cos(math.radians(ELEV))
CAM_VECTOR=Vector((0,-COS,SIN))
UP=Vector((0,SIN,COS))
RIGHT=Vector((1,0,0))
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],dtype=float)/16-.5

def model_names(path):
    with bpy.data.libraries.load(str(path), link=False, assets_only=True) as (src,dst):
        names=[n for n in src.collections if not ('swatch' in n.lower() or 'reference_' in n.lower() or 'scale_witness' in n.lower())]
    return sorted(names)

def classify(mat):
    """Generic source response RGB (strength, lobe width/gloss, warm tint).
    Keep B well below any game tag; runtime adds prop receiver tags when wired.
    The rough wood/mortar is intentionally low-reflectance; metal/water/glass separate.
    """
    s=mat.name.lower()
    if any(w in s for w in ('water','puddle','liquid')):return [36,100,2]
    if any(w in s for w in ('glass','glazing')):return [29,78,4]
    if any(w in s for w in ('iron','metal','steel','lead','bronze','copper','brass')):return [32,73,9 if any(w in s for w in ('bronze','brass','copper')) else 2]
    if any(w in s for w in ('stone','limestone','ashlar','granite','slate','brick','tile','masonry','rock','cobble','setts','mortar')):return [12,47,3]
    if any(w in s for w in ('oak','wood','timber','plank','reed','wicker','bark','shingle','board')):return [7,37,5]
    if any(w in s for w in ('grass','leaf','foliage','moss','grain','wheat','straw','thatch','plant','reed','vegetable','fruit','herb')):return [6,28,2]
    if any(w in s for w in ('lime','plaster','daub','render','whitewash','clay','earth','ground','soil','dirt','cloth','fabric')):return [5,23,3]
    return [7,36,3]

def init_scene(cfg):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene
    s.unit_settings.system='METRIC';s.unit_settings.scale_length=1
    s.render.engine='CYCLES';s.cycles.samples=cfg.samples;s.cycles.use_denoising=False
    s.cycles.use_adaptive_sampling=False;s.cycles.max_bounces=3;s.cycles.diffuse_bounces=2;s.cycles.glossy_bounces=1
    s.cycles.transmission_bounces=1;s.cycles.transparent_max_bounces=4
    s.render.threads_mode='FIXED';s.render.threads=cfg.threads
    s.render.film_transparent=True;s.render.dither_intensity=0
    s.render.resolution_percentage=100
    s.render.image_settings.file_format='PNG';s.render.image_settings.color_mode='RGBA';s.render.image_settings.color_depth='8'
    s.view_settings.view_transform='Standard';s.view_settings.look='None';s.view_settings.exposure=-.25;s.view_settings.gamma=1.
    world=bpy.data.worlds.new('Muted neutral diffuse sky');s.world=world;world.use_nodes=True
    world.node_tree.nodes['Background'].inputs[0].default_value=(.42,.43,.38,1)
    world.node_tree.nodes['Background'].inputs[1].default_value=.68
    ld=bpy.data.lights.new('Soft upper-left form light','SUN');ld.energy=1.6;ld.angle=.15
    sun=bpy.data.objects.new('Soft upper-left form light',ld);s.collection.objects.link(sun)
    # A consistent near-screen upper-left key makes geometric form readable,
    # while avoiding hard cast ground shadows in the pigment.
    direction=Vector((-.38,-.58,.72)).normalized();sun.rotation_euler=(-direction).to_track_quat('-Z','Y').to_euler()
    data=bpy.data.cameras.new('Native orthographic projection');data.type='ORTHO';data.clip_start=.1;data.clip_end=2500
    camera=bpy.data.objects.new('Native orthographic projection', data);s.collection.objects.link(camera);s.camera=camera
    camera.rotation_euler=(-CAM_VECTOR).to_track_quat('-Z','Y').to_euler()
    vl=s.view_layers[0]; aov=vl.aovs.add();aov.name='MaterialResponse';aov.type='COLOR'
    s.use_nodes=True
    nt=s.node_tree;nt.nodes.clear()
    r=nt.nodes.new('CompositorNodeRLayers')
    c=nt.nodes.new('CompositorNodeComposite');nt.links.new(r.outputs['Image'],c.inputs['Image'])
    file_node=nt.nodes.new('CompositorNodeOutputFile')
    file_node.format.file_format='PNG';file_node.format.color_mode='RGB';file_node.format.color_depth='8';file_node.file_slots[0].path='response_'
    file_node.format.color_management='OVERRIDE';file_node.format.view_settings.view_transform='Raw';file_node.format.view_settings.exposure=0.;file_node.format.view_settings.gamma=1.;file_node.file_slots[0].save_as_render=True
    nt.links.new(r.outputs['MaterialResponse'],file_node.inputs[0])
    return s,camera,file_node,direction

def add_material_aov(collection):
    materials={m for o in collection.all_objects if o.type in ('MESH','CURVE') for m in o.data.materials if m}
    for mat in sorted(materials,key=lambda m:m.name):
        if not mat.use_nodes:mat.use_nodes=True
        nt=mat.node_tree
        n=nt.nodes.new('ShaderNodeOutputAOV');n.name='MaterialResponse source response';n.aov_name='MaterialResponse'
        # Raw output transform stores linear channel encodings.
        n.inputs['Color'].default_value=tuple(x/255 for x in classify(mat))+(1.,)
    return sorted({tuple(classify(mat)) for mat in materials})

def bounds_of(s,coll):
    s.collection.children.link(coll);bpy.context.view_layer.update()
    points=[]
    for o in coll.all_objects:
        if o.type not in ('MESH','CURVE','SURFACE','FONT'):continue
        points.extend(o.matrix_world@Vector(v) for v in o.bound_box)
    s.collection.children.unlink(coll);bpy.context.view_layer.update()
    if not points:raise RuntimeError('No geometry: '+coll.name)
    lo=[min(p[i] for p in points) for i in range(3)];hi=[max(p[i] for p in points) for i in range(3)]
    if coll.instance_offset.length>1e-5:raise RuntimeError('Unexpected non-zero asset offset: '+coll.name)
    return points,lo,hi

def projections(points):
    bounds=[]
    for angle in ANGLES:
        m=Matrix.Rotation(math.radians(angle),3,'Z')
        qp=[m@p for p in points]
        x=[v.x*SCALE for v in qp];y=[-v.dot(UP)*SCALE for v in qp]
        bounds.append((math.floor(min(x))-3,math.floor(min(y))-3,math.ceil(max(x))+3,math.ceil(max(y))+3))
    return bounds

def render_pack(s,camera,file_node,direction,coll,points,indices,cfg,tmp):
    all_b=projections(points)
    minx=min(all_b[i][0] for i in indices);miny=min(all_b[i][1] for i in indices)
    maxx=max(all_b[i][2] for i in indices);maxy=max(all_b[i][3] for i in indices)
    w=maxx-minx;h=maxy-miny
    # Space cells apart in the camera plane so neighboring instances never
    # cast a shadow on each other. The gap derives from model depth and
    # the light ray's projection; crop it away afterwards.
    lo=Vector([min(v[i] for v in points) for i in range(3)])
    hi=Vector([max(v[i] for v in points) for i in range(3)])
    depth_span=(hi-lo).length
    ray_forward=max(.35,direction.dot(CAM_VECTOR))
    ratio=max(abs(direction.dot(RIGHT)),abs(direction.dot(UP)))/ray_forward
    gap=max(4,math.ceil(depth_span*SCALE*ratio)+4)
    # The origin can be a little off the true bounds centre (shop awnings,
    # wells, fence corners). Bound the actual depth across distinct rotations
    # too. Six extra pixels from per-cell trim padding are guaranteed.
    depths=[(Matrix.Rotation(math.radians(ANGLES[i]),3,'Z')@q).dot(CAM_VECTOR) for i in indices for q in points]
    gap=max(gap,math.ceil((max(depths)-min(depths))*SCALE*ratio)-5)
    # Pack into a landscape sheet, no artificial cropping into fixed icon cells.
    nx=min(4,len(indices));ny=math.ceil(len(indices)/nx)
    # The conservative isolated gap is not part of any sprite.
    W=nx*w+(nx-1)*gap;H=ny*h+(ny-1)*gap
    if W*H>cfg.max_pixels and len(indices)>1:
        mid=len(indices)//2
        return render_pack(s,camera,file_node,direction,coll,points,indices[:mid],cfg,tmp)+render_pack(s,camera,file_node,direction,coll,points,indices[mid:],cfg,tmp)
    s.render.resolution_x=W;s.render.resolution_y=H;s.render.pixel_aspect_x=1;s.render.pixel_aspect_y=1
    camera.data.ortho_scale=max(W,H)/SCALE;camera.location=CAM_VECTOR*(max(80,depth_span*4+10))
    bpy.context.view_layer.update()
    # Blender orthographic viewport honors the larger image dimension. Assert
    # exact native pitch rather than trusting an image aspect assumption.
    a=world_to_camera_view(s,camera,Vector((0,0,0)));b=world_to_camera_view(s,camera,RIGHT)
    if abs((b.x-a.x)*W-SCALE)>1e-3:raise RuntimeError('Incorrect camera horizontal scale')
    b=world_to_camera_view(s,camera,UP)
    if abs((b.y-a.y)*H-SCALE)>1e-3:raise RuntimeError('Incorrect camera vertical scale')
    instances=[];origins=[]
    for j,index in enumerate(indices):
        x=j%nx*(w+gap);y=j//nx*(h+gap)
        ax=x-minx;ay=y-miny
        offset=RIGHT*((ax-W/2)/SCALE)+UP*((H/2-ay)/SCALE)
        i=bpy.data.objects.new('Bake '+HEADINGS[index],None);i.instance_type='COLLECTION';i.instance_collection=coll
        i.rotation_euler.z=math.radians(ANGLES[index]);i.location=offset;s.collection.objects.link(i);instances.append(i)
        origins.append((index,x,y,ax,ay))
    bpy.context.view_layer.update()
    for i,(_,_,_,ax,ay) in zip(instances,origins):
        uv=world_to_camera_view(s,camera,i.location)
        if abs(uv.x*W-ax)>1e-3 or abs((1-uv.y)*H-ay)>1e-3:raise RuntimeError('Subpixel anchor')
    name=str(indices[0])
    s.render.filepath=str(tmp/f'color_{name}.png');file_node.base_path=str(tmp)
    file_node.file_slots[0].path=f'response_{name}_'
    bpy.ops.render.render(write_still=True)
    raw=np.array(Image.open(s.render.filepath).convert('RGBA'))
    response=np.array(Image.open(str(tmp/f'response_{name}_{s.frame_current:04d}.png')).convert('RGB'))
    result=[]
    for idx,x,y,ax,ay in origins:
        img=raw[y:y+h,x:x+w].copy();spec=response[y:y+h,x:x+w].copy()
        result.append((idx,img,spec,(ax-x,ay-y)))
    for i in instances:bpy.data.objects.remove(i,do_unlink=True)
    return result

def reduce_pixels(raw,response,anchor,palette,thin=False):
    """Threshold coverage into intentional hard native pixels. Keep muted hue
    relationships, coarse value steps and minor four-pixel ordered dither.
    No sharpening/edge outline, no CRT, no interpolation or resize.
    """
    alpha=raw[:,:,3].astype(float)/255.
    opaque=alpha>=.50
    if thin:
        # A near-one-pixel rope or thin rod straddling a texel boundary may
        # never reach half coverage in either adjacent sample. Preserve its
        # 1px ridge only when there is measured native coverage and a
        # continuation along the line. Never draw pixels beyond geometry.
        a=np.pad(alpha,1)
        left,right,up,down=a[1:-1,:-2],a[1:-1,2:],a[:-2,1:-1],a[2:,1:-1]
        support=(a[:-2,:-2]>=.24)|(a[:-2,1:-1]>=.24)|(a[:-2,2:]>=.24)
        support&=(a[2:,:-2]>=.24)|(a[2:,1:-1]>=.24)|(a[2:,2:]>=.24)
        ridge=(alpha>=.24)&(alpha>=left)&(alpha>right)&(left<.5)&(right<.5)&support
        support=(a[:-2,:-2]>=.24)|(a[1:-1,:-2]>=.24)|(a[2:,:-2]>=.24)
        support&=(a[:-2,2:]>=.24)|(a[1:-1,2:]>=.24)|(a[2:,2:]>=.24)
        ridge|=(alpha>=.24)&(alpha>=up)&(alpha>down)&(up<.5)&(down<.5)&support
        opaque|=ridge
    # Blender straight-alpha PNG; AOV RGB may be alpha-weighted at coverage edges.
    col=raw[:,:,:3].astype(float)
    luma=col@np.array([.2126,.7152,.0722])
    col=luma[:,:,None]*.10+col*.90
    # Lower bright plaster slightly and retain dirty recesses rather than crushing.
    col=col*.91+np.array([1.5,1.3,0.0])
    yy,xx=np.indices(alpha.shape); d=BAYER[(yy-anchor[1])%4,(xx-anchor[0])%4]
    # Preserve material hues by dithering luminance, with an eight-byte
    # stepped color ramp. Dither is subtle beside actual modeled texture.
    step=8.
    col=np.floor(col/step+.5+d[:,:,None]*.63)*step
    out=np.zeros(raw.shape,np.uint8);out[:,:,:3]=np.clip(col,0,240).astype(np.uint8);out[:,:,3]=opaque*255;out[~opaque]=0
    # AOV is composited over black at partially covered edges. Normalize
    # coverage before projecting to the finite source-material palette;
    # interior samples preserve their exact intended response. This also
    # eliminates meaningless single-byte channel noise from raster mixing.
    pal=np.array(palette,dtype=float)
    values=response[opaque].astype(float)/np.maximum(alpha[opaque,None],.5)
    delta=(values[:,None,:]-pal[None,:,:])*np.array([1.,.55,3.])[None,None,:]
    nearest=pal[np.argmin(np.sum(delta*delta,axis=2),axis=1)].astype(np.uint8)
    mat=np.zeros_like(out);mat[opaque,:3]=nearest;mat[:,:,3]=out[:,:,3];mat[~opaque]=0
    # Trim to content but keep one transparent gutter on all sides; anchors
    # are relative to the trimmed frame, possibly outside transparent space.
    ys,xs=np.where(opaque)
    if not len(xs):raise RuntimeError('Empty native sprite')
    x0=max(0,int(xs.min())-1);x1=min(raw.shape[1],int(xs.max())+2)
    y0=max(0,int(ys.min())-1);y1=min(raw.shape[0],int(ys.max())+2)
    return out[y0:y1,x0:x1],mat[y0:y1,x0:x1],(anchor[0]-x0,anchor[1]-y0)

def pack(arrs):
    # Independent trimmed rects with 1px gutters, rows of four.
    row_heights=[max(arrs[i][1].shape[0] for i in range(j,min(j+4,len(arrs)))) for j in range(0,len(arrs),4)]
    row_w=[sum(arrs[i][1].shape[1] for i in range(j,min(j+4,len(arrs)))) for j in range(0,len(arrs),4)]
    W=max(row_w);H=sum(row_heights)
    color=np.zeros((H,W,4),np.uint8);spec=np.zeros_like(color);frames=[]
    y=0
    for j in range(0,len(arrs),4):
        x=0
        for i,col,mat,anchor in arrs[j:j+4]:
            h,w=col.shape[:2];color[y:y+h,x:x+w]=col;spec[y:y+h,x:x+w]=mat
            frames.append({'heading':HEADINGS[i],'rotation_deg':ANGLES[i],'rect':[x,y,w,h],'anchor':list(anchor),'opaque_pixels':int(np.count_nonzero(col[:,:,3]))})
            x+=w
        y+=row_heights[j//4]
    assert np.array_equal(color[:,:,3],spec[:,:,3])
    return color,spec,frames

def list_libraries(root):
    paths={}
    for folder in sorted(p for p in root.iterdir() if p.is_dir() and p.name!='bake'):
        files=sorted(folder.glob('*.blend'))
        if not files or not (folder/'manifest.json').is_file():continue
        favorite=folder/SOURCES.get(folder.name,'')
        path=favorite if favorite.is_file() else files[0]
        paths[folder.name]=path
    return paths

def bake_library(path,cfg):
    names=model_names(path)
    if cfg.asset:names=[n for n in names if any(re.search(p,n,re.I) for p in cfg.asset)]
    if not names:return 0
    s,camera,aov,direction=init_scene(cfg)
    print('Library',path,'assets',names,flush=True)
    count=0
    digest=hashlib.sha256(path.read_bytes()).hexdigest()
    for name in names:
        if cfg.skip_existing and (cfg.out/(name+'.json')).exists():continue
        st=time.monotonic()
        with bpy.data.libraries.load(str(path),link=False,assets_only=True) as (src,dst):dst.collections=[name]
        coll=dst.collections[0]
        points,lo,hi=bounds_of(s,coll);palette=add_material_aov(coll)
        thin=name.startswith(('Prop_02_','Prop_03_','Prop_05_','Prop_11_','Prop_12_'))
        s.cycles.samples=max(cfg.samples,64) if thin else cfg.samples
        with tempfile.TemporaryDirectory(prefix='settlement-bake-') as tmp:
            raw=render_pack(s,camera,aov,direction,coll,points,list(range(8)),cfg,Path(tmp))
            arrs=[(i,*reduce_pixels(c,m,anchor,palette,thin)) for i,c,m,anchor in raw]
        color,spec,frames=pack(arrs)
        cfg.out.mkdir(parents=True,exist_ok=True)
        Image.fromarray(color).save(cfg.out/(name+'.png'),compress_level=8)
        Image.fromarray(spec).save(cfg.out/(name+'_spec.png'),compress_level=8)
        data={'schema':1,'collection':name,'source':path.relative_to(cfg.root).as_posix(),'source_sha256':digest,'px_per_m':SCALE,'elevation_deg':ELEV,
              'heading_order':HEADINGS,'angles_deg':ANGLES,'frames':frames,'metric_bounds':[[round(v,5) for v in lo],[round(v,5) for v in hi]],'atlas_size_px':[color.shape[1],color.shape[0]],
              'pigment':name+'.png','material':name+'_spec.png','material_channels':['response_strength','gloss','warm_metal_tint','coverage'],
              'anchor_convention':'relative to trimmed rect, top-left corner, integer pixel boundary at projected local ground origin',
              'projection':'x=24*world_x, y=-12*world_y-24*cos(30deg)*world_z; world y points north; no independent scaling',
              'render_samples':s.cycles.samples,'source_responses':palette,'coverage_rule':'half coverage plus supported thin ridges' if thin else 'half coverage'}
        (cfg.out/(name+'.json')).write_text(json.dumps(data,indent=2)+'\n')
        print('BAKED',name,'atlas',data['atlas_size_px'],'material_unique',np.unique(spec[spec[:,:,3]!=0,:3],axis=0).shape[0],f'{time.monotonic()-st:.1f}s',flush=True)
        # Clear asset content to cap Blender memory; source library stays unchanged.
        bpy.data.collections.remove(coll)
        bpy.data.orphans_purge(do_local_ids=True,do_linked_ids=True,do_recursive=True)
        count+=1
    return count

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--out',type=Path,default=OUT)
    p.add_argument('--kit',action='append');p.add_argument('--asset',action='append',help='regex, can repeat')
    p.add_argument('--samples',type=int,default=16);p.add_argument('--threads',type=int,default=2)
    p.add_argument('--max-pixels',type=int,default=3500000)
    p.add_argument('--skip-existing',action='store_true')
    cfg=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    cfg.root=cfg.root.resolve();cfg.out=cfg.out.resolve()
    libraries=list_libraries(cfg.root)
    kits=cfg.kit or list(libraries)
    count=sum(bake_library(libraries[k],cfg) for k in kits)
    print('Completed',count,'asset turnarounds',flush=True)
if __name__=='__main__':main()
