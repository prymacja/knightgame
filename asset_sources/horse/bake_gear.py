"""Native equine caparison and articulated barding, modular depth-baked maps.
Reference: Met, The Armored Horse in Europe 1480–1620 and Royal Armouries,
The Hundred Years' War. Uses original horse body/rig without altering it.
Run: blender -b --python asset_sources/horse/bake_gear.py
"""
import pathlib,sys,math,json
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake as B
import bake_grazing as G
import bake_idle_actions as I
import bake_coats as C
import numpy as np
from math import sin,cos,pi
V=B.V
B.MATS.update({'barding':((119,118,104),(65,180,25)), 'barding_edge':((83,83,74),(54,157,22)), 'cloth_panel':((122,102,77),(4,53,8)), 'cloth_hem':((93,78,59),(4,53,8)), 'cloth_hood':((122,102,77),(5,53,8)), 'cloth_hood_edge':((93,78,59),(5,53,8))})

def add(parts,key,verts,faces,mat,front=False,uv=None):
    parts[key]=(np.asarray(verts),faces,mat,front,uv)

def tube(parts,key,a,b,r1,r2,mat='barding_edge',front=False):
    v,f=B.tube(a,b,r1,r2,7);add(parts,key,v,f,mat,front)

def ell(parts,key,c,s,mat='barding',front=False):
    v,f=B.ellipsoid(c,s,6,10);add(parts,key,v,f,mat,front)

def cloth(base,rider,clip,frame):
    out={}; bob=rider[2]-28.7; pitch=.08*sin(frame/12*2*pi+1.) if clip=='Run' else 0.
    pace=sin(frame/12*2*pi) if clip=='Run' else sin(frame/8*2*pi) if clip=='Walk' else 0.
    wind=1.5 if clip=='Run' else .2 if clip=='Walk' else 0.
    # Two draped panels along the barrel wrapping over croup, with the
    # saddle seat, stirrups and lower legs uncovered. Front/rear panels
    # taper naturally with the anatomical chest/hip silhouette.
    yr=[-16.,-13.,-9.,-5.,0.,5.,9.,12.,14.]
    for side in [-1,1]:
        rows=[]
        for k,y in enumerate(yr):
            end=abs(y)>11.; top=25.8-.9*max(0.,abs(y)-9.)/5.
            width=[2.6,4.6,5.6,5.7,5.85,5.65,5.15,3.8,2.4][k]
            # Neck and rump remain separate from the tack; panel hems
            # lift a little at front/back, and are softly scalloped.
            hem=7.6+2.8*(abs(y)/16.)**2+.42*sin(k*2.35)+wind*.8
            if k in [0,len(yr)-1]:hem+=2.2
            drape=[]
            for i,t in enumerate([0.,.24,.50,.77,1.]):
                x=width+(1.15+(.44*sin(k*2.2)))*sin(t*pi*.73)
                if k in [0,len(yr)-1]:x=width+.65*t
                py=y-wind*t*t*(.65+.25*cos(k*1.1))+pace*sin(k*1.8)*t*.4
                z=top+(hem-top)*t+bob+pitch*y*(1-t)*.65
                drape.append([side*x,py,z])
            rows.append(drape)
        vertices=np.array(rows).reshape(-1,3)
        faces=[]
        for k in range(len(yr)-1):
            for i in range(4):
                a=k*5+i; faces.append((a,a+5,a+6,a+1))
        add(out,'Cloth '+str(side),vertices,faces,'cloth_panel')
        for k in range(len(yr)-1):tube(out,'Hem '+str(side)+' '+str(k),rows[k][-1],rows[k+1][-1],.22,.22,'cloth_hem')
    # Curved tail opening and breast joining sweep; no unsupported blanket
    # edge floating in the center of the cloth.
    for k in [0,len(yr)-1]:
        y=yr[k];w=2.6 if k==0 else 2.4;top=25.8-.9*max(0.,abs(y)-9.)/5.;hem=12.4 if k==0 else 12.0
        verts=[]
        for x in [-w,-w*.5,0.,w*.5,w]:
            for t in [0.,.35,.7,1.]:
                # Rear split leaves dock/tail free; front joins under neck.
                py=y+(-.8 if k==0 else .7)*sin(pi*t)*(.7+.3*(1-abs(x)/w))
                z=top+(hem-top)*t+bob+pitch*y*.4
                verts.append((x,py,z))
        fs=[]
        for a in range(4):
            for b in range(3):
                i=a*4+b;fs.append((i,i+4,i+5,i+1))
        add(out,'Cloth end '+str(k),verts,fs,'cloth_panel')
    # Close the cloth seam over both shoulders, where the shaped
    # shoulder muscle otherwise protrudes through the front drape.
    # The upper textile follows the shoulder, above the mobile elbow;
    # steel peytrals remain outside this soft shell when equipped.
    for side in (-1,1):
        vv,faces,_=base['Shoulder'+str(side)];center=vv.mean(axis=0)
        fitted=center+(vv-center)*V((1.10,1.08,1.08))
        fs=[]
        for face in faces:
            middle=fitted[list(face)].mean(axis=0)
            if middle[2]>15.5+bob and middle[1]>5.4 and middle[0]*side>.7:fs.append(face)
        add(out,'Cloth shoulder '+str(side),fitted,fs,'cloth_panel')
    # Fitted medieval trapper hood: a continuous curved covering
    # over the withers, neck and skull, with a genuine open cheek/eye
    # aperture at the poll. Ears, nostrils, bit and soft muzzle remain
    # uncovered. Both lofts follow the actual animated horse geometry,
    # including grazing, the head shake and the raised pawing poll.
    for key,count,u0,u1,scale in [('Neck',4,.54,.79,1.10),('Head',5,.79,1.0,1.105)]:
        base_rings=np.asarray(base[key][0]).reshape(count,12,3); centers=base_rings.mean(axis=1)
        vertices=[];uv=[];fs=[]
        for r in range(count):
            for i in range(13):
                j=i%12;rel=base_rings[r,j]-centers[r]
                # A soft close-fitting fabric shell, not a helmet.
                p=centers[r]+rel*scale
                vertices.append(p)
                uv.append([u0+(u1-u0)*r/(count-1),.5+.5*sin(j*2*pi/12)])
        for r in range(count-1):
            for j in range(12):
                # Open eye and cheek windows on both sides. The front
                # nose ring stays behind the protruding soft muzzle.
                if key=='Head' and r in [0,1] and j in [0,11,5,6]:continue
                a=r*13+j;fs.append((a,a+1,a+14,a+13))
        add(out,'Hood '+key,vertices,fs,'cloth_hood',True,np.asarray(uv))
    return out

def shell_sections(out,name,verts,rings,n,indices,scale=1.07,front=False,seam=True):
    v=np.asarray(verts).reshape(-1,n,3); centers=v.mean(axis=1)
    for j in rings:
        knots=[]
        # Overlapping plate lames; exact model-local head and neck motion.
        for r in [j,j+1]:
            for i in indices:
                p=centers[r]+(v[r,i]-centers[r])*scale
                knots.append(p)
        fs=[];count=len(indices)
        for i in range(count-1):fs.append((i,i+1,i+count+1,i+count))
        add(out,name+str(j),knots,fs,'barding',front)
        if seam:
            for i in range(count-1):tube(out,name+' seam '+str(j)+' '+str(i),knots[i],knots[i+1],.14,.14,'barding_edge',front)

def armor(base,rider,clip,frame):
    out={}; bob=rider[2]-28.7;pitch=.08*sin(frame/12*2*pi+1.) if clip=='Run' else 0.
    # Long tapering open shaffron, leaves muzzle, ears and both eyes free.
    shell_sections(out,'Shaffron',base['Head'][0],[0,1,2,3],12,[7,8,9,10,11],1.16,True,False)
    # Crest of neck uses overlapping transverse plates; follow complete
    # neck pose (even lowered grazing and head shake), not the sprite box.
    shell_sections(out,'Crinet',base['Neck'][0],[0,1,2],12,[6,7,8,9,10,11,0],1.17,True,True)
    # Horse's two shoulders: broad front-facing steel shells clipped to
    # the upper chest; supple leg joints and reins remain mechanically free.
    for s in [-1,1]:
        name='Shoulder'+str(s); verts,faces,_=base[name]; c=verts.mean(axis=0)
        vv=c+(verts-c)*1.12
        fs=[f for f in faces if np.mean(vv[list(f)],axis=0)[2]>17.+bob and np.mean(vv[list(f)],axis=0)[1]>8.+pitch*2 and np.mean(vv[list(f)],axis=0)[0]*s>1.0]
        add(out,'Peytral'+str(s),vv,fs,'barding')
        # Central front breast joined across the chest beneath the neck.
        a=(s*4.6,12.6,24.0+bob); b=(s*3.3,14.4,20.0+bob);c2=(0,15.2,19.1+bob);d=(0,14.3,26.0+bob)
        add(out,'Breast plate'+str(s),[a,b,c2,d],[(0,1,2,3)],'barding')
        tube(out,'Peytral edge'+str(s),b,c2,.20,.20)
        # Two short articulated flank plates below the saddle edge.
        for j,y in enumerate([-5.,.3]):
            x=s*6.35; top=23.8+bob+pitch*y; low=18.4+bob+pitch*y
            vs=[(x*.94,y-2.6,top),(x*.95,y+2.5,top),(x*1.04,y+2.7,low+.6),(x*1.07,y-.1,low),(x*1.04,y-2.6,low+.6)]
            add(out,'Flanchard'+str(s)+str(j),vs,[(0,1,2,3,4)],'barding')
            tube(out,'Flanchard edge'+str(s)+str(j),vs[4],vs[3],.20,.20)
            tube(out,'Flanchard edge b'+str(s)+str(j),vs[3],vs[2],.20,.20)
    # Layered crupper hugging the actual croup rings, open around tail.
    shell_sections(out,'Crupper',base['Barrel'][0],[0,1],14,[0,1,2,3,4,5,6,7],1.14,False,True)
    return out

# Same projection and coverage as the accepted horse rasterizer.  For
# overlay pixels barycentrically sample original model coordinates, not
# screen coordinates; a heraldic panel thus turns with the body.
def raster(parts,h,zbuf=None,mode=None,foreground_headings=(1,2,3)):
    theta=h*pi/4-pi/2; ct,st=cos(theta),sin(theta); rot=np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
    if zbuf is None:zbuf=np.full((B.H,B.W),-1e9)
    art=np.zeros((B.H,B.W,4),dtype=np.uint8);spec=art.copy();front=np.zeros((B.H,B.W),dtype=np.uint8)
    light=V((-.53,-.25,.81)); light/=np.linalg.norm(light)
    for name,p in parts.items():
        verts,faces,mat=p[:3];is_fore=p[3] if len(p)>3 else False;piece_uv=p[4] if len(p)>4 else None
        if not faces:continue
        v=verts@rot.T; xy=np.stack((B.AX+v[:,0],B.AY+.5*v[:,1]-.8660254*v[:,2]),axis=1);depth=.8660254*v[:,1]+.5*v[:,2]
        ids=np.asarray([(f[0],f[j],f[j+1]) for f in faces for j in range(1,len(f)-1)])
        p=xy[ids];d=depth[ids]
        x0=max(0,int(np.floor(p[:,:,0].min())));x1=min(B.W,int(np.ceil(p[:,:,0].max()))+1);y0=max(0,int(np.floor(p[:,:,1].min())));y1=min(B.H,int(np.ceil(p[:,:,1].max()))+1)
        if x0>=x1 or y0>=y1:continue
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5);X=X[None,:,:];Y=Y[None,:,:]
        px=p[:,:,0][:,:,None,None];py=p[:,:,1][:,:,None,None]
        den=(py[:,1]-py[:,2])*(px[:,0]-px[:,2])+(px[:,2]-px[:,1])*(py[:,0]-py[:,2]);valid=np.abs(den)>1e-8;den=np.where(valid,den,1.)
        a=((py[:,1]-py[:,2])*(X-px[:,2])+(px[:,2]-px[:,1])*(Y-py[:,2]))/den
        b=((py[:,2]-py[:,0])*(X-px[:,2])+(px[:,0]-px[:,2])*(Y-py[:,2]))/den
        c=1-a-b;zz=a*d[:,0,None,None]+b*d[:,1,None,None]+c*d[:,2,None,None];zz=np.where(valid&(a>=-1e-5)&(b>=-1e-5)&(c>=-1e-5),zz,-1e9)
        winners=np.argmax(zz,axis=0);best=np.max(zz,axis=0);z=zbuf[y0:y1,x0:x1];keep=best>z;z[keep]=best[keep]
        if mode is None or not np.any(keep):continue
        n=np.cross(v[ids[:,1]]-v[ids[:,0]],v[ids[:,2]]-v[ids[:,0]]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8);view=V((0,.8660254,.5));n[n@view<0]*=-1
        shade=.58+np.maximum(0,n@light)*.83
        yi,xi=np.where(keep);w=winners[keep];grain=((xi+x0)*7+(yi+y0)*13+((xi+x0)*(yi+y0))%5)%19
        delta=np.where(grain==0,-.07,np.where(grain<3,.04,0.))
        slab=art[y0:y1,x0:x1]
        if mode=='cloth':
            uv=piece_uv
            if uv is not None:
                sample=uv[ids[w,0]]*a[w,yi,xi,None]+uv[ids[w,1]]*b[w,yi,xi,None]+uv[ids[w,2]]*c[w,yi,xi,None]
                u=np.clip(sample[:,0],0,1);vv=np.clip(sample[:,1],0,1)
            else:
                coords=verts[ids[w,0]]*a[w,yi,xi,None]+verts[ids[w,1]]*b[w,yi,xi,None]+verts[ids[w,2]]*c[w,yi,xi,None]
                u=np.clip((coords[:,1]+17.)/32.,0,1);vv=np.clip((29.-coords[:,2])/22.,0,1)
            # field and native print coords; grain and folds register to
            # real lit triangles. R encodes 0–1.6 original dye exposure.
            exposure=np.clip(shade[w]+delta-(.24 if mat=='cloth_hem' else 0.),0,1.6)
            rgb=np.stack((np.round(exposure/1.6*255),np.round(u*255),np.round(vv*255)),axis=1)
        else:
            rgb=np.clip(np.round(np.array(B.MATS[mat][0])[None,:]*(shade[w,None]+delta[:,None])/5)*5,12,190)
        slab[keep,:3]=rgb.astype(np.uint8);slab[keep,3]=255
        spec[y0:y1,x0:x1][keep]=list(B.MATS[mat][1])+[255]
        front[y0:y1,x0:x1][keep]=255 if h in foreground_headings and is_fore else 0
    return zbuf,art,spec,front

def base_poses():
    for clip,count in B.CLIPS.items():
        for f in range(count):yield clip,f,*B.pose(clip,f)
    for clip,count in G.CLIPS.items():
        for f in range(count):yield clip,f,*(G.grazing(f) if clip=='Graze' else G.walking(f))
    for clip,count in I.CLIPS.items():
        for f in range(count):yield clip,f,*I.pose(clip,f)

# Crop each map at the same fixed native rectangle (never rescale), and
# pack material + foreground ownership into the non-rendered alpha code.
# Runtime retains only one cloth map and the needed steel map, not
# several full RGBA atlases. Coverage pages are independent of dyes.
CLOTH_CROP=(12,8,64,56)
ARMOR_CROP=(12,8,64,56)
def pack(sheets,rows):
    def crop(im,bounds):
        x,y,w,h=bounds;out=np.zeros((rows*h,8*w,4),dtype=np.uint8)
        for r in range(rows):
            for d in range(8):
                full=im[r*B.H:(r+1)*B.H,d*B.W:(d+1)*B.W];small=full[y:y+h,x:x+w]
                assert np.count_nonzero(full[:,:,3])==np.count_nonzero(small[:,:,3]);out[r*h:(r+1)*h,d*w:(d+1)*w]=small
        return out
    cl=sheets['cloth'].copy(); mask=cl[:,:,3]>0
    u=cl[:,:,1]/255.;v=cl[:,:,2]/255.
    # Broad woven folds, not random pixel noise. Follow physical panel UV.
    folds=(.07*np.sin(u*6*pi+v*.85)+.03*np.sin(u*12*pi-v*1.1))*np.clip(v*1.4,0,1)
    cl[:,:,0][mask]=np.clip(cl[:,:,0][mask].astype(float)+folds[mask]*255,1,255).astype(np.uint8)
    hood=sheets['cloth_spec'][:,:,0]==5
    front=sheets['cloth_fore'][:,:,3]>0
    cl[:,:,3][mask]=128+hood[mask].astype(np.uint8)+2*front[mask].astype(np.uint8)
    B.png(B.ART/'horse_gear_cloth.png',crop(cl,CLOTH_CROP))
    for key in ['armor','armor_over_cloth']:
        a=sheets[key].copy(); m=sheets[key+'_spec'];f=sheets[key+'_fore'];mask=a[:,:,3]>0
        edge=m[:,:,0]==B.MATS['barding_edge'][1][0]
        a[:,:,3][mask]=np.where(edge[mask],129,128)+np.where(f[:,:,3][mask]>0,2,0)
        B.png(B.ART/f'horse_gear_{key}.png',crop(a,ARMOR_CROP))
    for key in ['shadow_cloth','shadow_armor','shadow_both']:B.png(B.ART/f'horse_gear_{key}.png',sheets[key])

def main():
    poses=list(base_poses());W,H=B.W,B.H; rows=len(poses)
    names=['cloth','cloth_spec','cloth_fore','armor','armor_spec','armor_fore','armor_over_cloth','armor_over_cloth_spec','armor_over_cloth_fore','shadow_cloth','shadow_armor','shadow_both']
    sheets={n:np.zeros((rows*H,8*W,4),dtype=np.uint8) for n in names}
    naked=np.concatenate([C.read_native(B.ART/f'{p}.png') for p in ['horse_turn','horse_grazing','horse_idle_actions']],axis=0)
    audit=[]; model=[]
    for row,(clip,f,base,foreground,rider) in enumerate(poses):
        cloth_parts=cloth(base,rider,clip,f);armor_parts=armor(base,rider,clip,f)
        if row in [0,4,16,20,28,44,56,66,72]:
            merged=base.copy();merged.update({k:v[:3] for k,v in cloth_parts.items()});merged.update({k:v[:3] for k,v in armor_parts.items()});model.append((clip,f,merged,foreground,rider))
        for h in range(8):
            z,_,_,_=raster(base,h)
            zc,cl,cls,clf=raster(cloth_parts,h,z.copy(),'cloth')
            _,ar,ars,arf=raster(armor_parts,h,z.copy(),'armor')
            _,bo,bos,bof=raster(armor_parts,h,zc.copy(),'armor')
            def mask_page(mask):
                img=np.zeros_like(cl);img[mask>0]=255;return img
            bare=naked[row*H:(row+1)*H,h*W:(h+1)*W,3]
            # Preserve every existing horse pixel in the merged coverage;
            # verify no floating gear fragments occur in the union.
            imgs=[cl,cls,mask_page(clf),ar,ars,mask_page(arf),bo,bos,mask_page(bof),mask_page(np.maximum(bare,cl[:,:,3])),mask_page(np.maximum(bare,ar[:,:,3])),mask_page(np.maximum(np.maximum(bare,cl[:,:,3]),bo[:,:,3]))]
            for image in imgs[-3:]:
                yy,xx=np.where(image[:,:,3]>0);left=set(zip(yy.tolist(),xx.tolist())); todo=[left.pop()]
                while todo:
                    y,x=todo.pop()
                    for dy in (-1,0,1):
                        for dx in (-1,0,1):
                            q=(y+dy,x+dx)
                            if q in left:left.remove(q);todo.append(q)
                assert not left,(row,h,'detached coverage')
            for name,img in zip(names,imgs):
                sheets[name][row*H:(row+1)*H,h*W:(h+1)*W]=img
            for image in (cl,ar,bo):
                yy,xx=np.where(image[:,:,3]>0);assert len(xx)>35 and xx.min()>0 and yy.min()>0 and xx.max()<W-1 and yy.max()<H-1,(row,h,len(xx))
            audit.append([clip,f,h,int(np.count_nonzero(cl[:,:,3])),int(np.count_nonzero(ar[:,:,3])),int(np.count_nonzero(bo[:,:,3]))])
        if row%8==0:print('gear row',row,clip,f,flush=True)
    pack(sheets,rows)
    # Editable rig sample includes both coverings in the original geometry.
    B.make_blend(model,'Horse-gear.blend',{'Gear poses':len(model)})
    (B.SRC/'gear-audit.json').write_text(json.dumps({'cells':len(audit),'rows':rows,'anchor':[B.AX,B.AY],'counts':audit},indent=2))
    print('Horse gear',len(audit),'native modular cells')
if __name__=='__main__':main()
