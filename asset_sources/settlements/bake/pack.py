"""Lossless indexed PNG optimization, atlas QA, and deterministic archive tooling.

Requires Python 3 + Pillow + numpy. Run `python pack.py pack` after baking,
`python pack.py extract --out /your/staging/art` to restore individual PNG/JSON
files from the committed packs. A source artist can also open a ZIP directly.
"""
import argparse, hashlib, io, itertools, json, math, zipfile
from pathlib import Path
import numpy as np
from PIL import Image

BASE=Path(__file__).resolve().parent
HEADINGS=['E','SE','S','SW','W','NW','N','NE']
ANGLES=[90,45,0,-45,-90,-135,-180,-225]

def optimized_png(path):
    # The bake stores true hard-edge transparent pigment/material RGBA. Most
    # reduced images fit the 255 visible colors (+ transparent index 0). Do
    # not re-quantize if any image would lose a color: keep original RGBA.
    im=Image.open(path)
    if im.mode=='P':return
    a=np.asarray(im.convert('RGBA'))
    visible=a[:,:,3]==255
    assert np.all((a[:,:,3]==255)|(a[:,:,3]==0)),path
    u=a[visible,:3].astype(np.uint32)
    key=(u[:,0]<<16)|(u[:,1]<<8)|u[:,2]
    pal,inv=np.unique(key,return_inverse=True)
    if len(pal)>255:return
    q=np.zeros(a.shape[:2],dtype=np.uint8);q[visible]=inv.astype(np.uint8)+1
    colors=np.stack((pal>>16,(pal>>8)&255,pal&255),axis=1).astype(np.uint8)
    palette=[0,0,0]+colors.ravel().tolist()
    packed=Image.fromarray(q,'P');packed.putpalette(palette+[0]*(768-len(palette)))
    packed.info['transparency']=0
    assert np.array_equal(np.asarray(packed.convert('RGBA')),a),path
    tmp=path.with_name(path.name+'.tmp.png');packed.save(tmp,optimize=True,transparency=0);tmp.replace(path)

def verify(meta,read):
    n=meta['collection']; frames=meta['frames']
    p=np.asarray(Image.open(io.BytesIO(read(meta['pigment']))).convert('RGBA'))
    m=np.asarray(Image.open(io.BytesIO(read(meta['material']))).convert('RGBA'))
    assert p.shape==m.shape and p.ndim==3 and p.shape[2]==4,n
    assert meta['atlas_size_px']==[p.shape[1],p.shape[0]],n
    assert meta['px_per_m']==24 and meta['elevation_deg']==30,n
    assert meta['heading_order']==HEADINGS and meta['angles_deg']==ANGLES,n
    assert [f['heading'] for f in frames]==HEADINGS and [f['rotation_deg'] for f in frames]==ANGLES,n
    assert len(frames)==8,n
    assert np.array_equal(p[:,:,3],m[:,:,3]),n
    assert np.all((p[:,:,3]==255)|(p[:,:,3]==0)),n
    assert np.all(p[p[:,:,3]==0]==0) and np.all(m[m[:,:,3]==0]==0),n
    # Exact untagged material classes, not color-managed or baked highlight.
    c=m[m[:,:,3]>0,:3].astype(np.uint32)
    codes=np.unique(c[:,0]*65536+c[:,1]*256+c[:,2])
    responses={((int(v)>>16)&255,(int(v)>>8)&255,int(v)&255) for v in codes}
    assert responses <= {tuple(v) for v in meta['source_responses']},(n,responses)
    assert all(v[2]<16 for v in responses),n
    union=np.zeros(p.shape[:2],dtype=np.uint8)
    lo,hi=np.asarray(meta['metric_bounds'])
    assert np.all(hi>lo) and np.isfinite(lo).all() and np.isfinite(hi).all(),n
    points=list(itertools.product(*zip(lo,hi)))
    tiny_components=0
    for f in frames:
        x,y,w,h=f['rect'];ax,ay=f['anchor']
        assert all(isinstance(v,int) for v in (x,y,w,h,ax,ay)),n
        assert x>=0 and y>=0 and w>=3 and h>=3 and x+w<=p.shape[1] and y+h<=p.shape[0],n
        assert not union[y:y+h,x:x+w].any(),n
        union[y:y+h,x:x+w]=1
        alpha=p[y:y+h,x:x+w,3]
        assert int(np.count_nonzero(alpha))==f['opaque_pixels']>0,n
        # Audit disconnected one- and two-texel islands without a SciPy
        # dependency; some foliage has intentional separate seed heads.
        mask=alpha!=0; pad=np.pad(mask,1);degree=np.zeros(mask.shape,dtype=np.uint8)
        for dy,dx in itertools.product(range(3),repeat=2):
            if (dy,dx)!=(1,1):degree+=pad[dy:dy+h,dx:dx+w]
        single=np.count_nonzero(mask&(degree==0))
        pairmask=mask&(degree==1);pp=np.pad(pairmask,1);neighbor=np.zeros(mask.shape,dtype=np.uint8)
        for dy,dx in itertools.product(range(3),repeat=2):
            if (dy,dx)!=(1,1):neighbor+=pp[dy:dy+h,dx:dx+w]
        pair=np.count_nonzero(pairmask&(neighbor==1))//2
        tiny_components+=int(single+pair)
        # The independent transparent pixel gutters make imported filtering
        # safe and also prove the projected native asset never hit its crop.
        assert not (alpha[0].any() or alpha[-1].any() or alpha[:,0].any() or alpha[:,-1].any()),(n,f['heading'],'silhouette touches rect border')
        theta=math.radians(f['rotation_deg']);co,si=math.cos(theta),math.sin(theta)
        a=[24*(v[0]*co-v[1]*si) for v in points];b=[-12*(v[0]*si+v[1]*co)-24*math.cos(math.radians(30))*v[2] for v in points]
        ys,xs=np.where(alpha>0)
        # Native geometry with a subpixel sample tolerance; anchors can sit
        # outside a trimmed piece (e.g. isolated overhanging canopy).
        assert xs.min()-ax>=math.floor(min(a))-1 and xs.max()-ax<=math.ceil(max(a))+1,(n,f['heading'],'horizontal origin scale')
        assert ys.min()-ay>=math.floor(min(b))-1 and ys.max()-ay<=math.ceil(max(b))+1,(n,f['heading'],'vertical origin scale')
    assert np.all(p[union==0]==0),n
    return {'collection':n,'source':meta['source'],'source_sha256':meta['source_sha256'],'atlas_size_px':meta['atlas_size_px'],'frames':len(frames),'opaque_pixels':sum(f['opaque_pixels'] for f in frames),'material_classes':len(responses),'isolated_1_2px_components':tiny_components}

def verify_folder(src, optimize=False, kits=None):
    results=[]
    for f in sorted(src.glob('*.json')):
        m=json.loads(f.read_text())
        if kits and m['source'].split('/')[0] not in kits:continue
        if optimize:
            optimized_png(src/m['pigment']);optimized_png(src/m['material'])
        results.append(verify(m,lambda n:(src/n).read_bytes()))
    if not results:raise RuntimeError('No directional art in '+str(src))
    return results

def write_zip(path,src,assets):
    # No host timestamps or absolute paths. PNGs already compressed; JSON
    # deflates well. ZIP contents are individual, ready-to-import files.
    with zipfile.ZipFile(path,'w') as z:
        for a in assets:
            for file in sorted([a+'.json',a+'.png',a+'_spec.png']):
                i=zipfile.ZipInfo(file,(2000,1,1,0,0,0));i.external_attr=0o644<<16
                z.writestr(i,(src/file).read_bytes(),compress_type=zipfile.ZIP_DEFLATED if file.endswith('.json') else zipfile.ZIP_STORED)

def pack(src,archives,cap,kits=None):
    rows=verify_folder(src,optimize=True,kits=kits)
    archives.mkdir(parents=True,exist_ok=True)
    groups={}
    for row in rows:
        kit=row['source'].split('/')[0]
        groups.setdefault(kit,[]).append(row['collection'])
    index={'schema':1,'px_per_m':24,'elevation_deg':30,'heading_order':HEADINGS,'packs':[],'assets':rows}
    for kit,names in sorted(groups.items()):
        subgroup=[];size=0;number=1
        def flush():
            nonlocal size,subgroup,number
            if not subgroup:return
            f=archives/f'{kit}_{number:02d}.zip'
            write_zip(f,src,subgroup)
            index['packs'].append({'file':f.name,'kit':kit,'collections':subgroup[:],'bytes':f.stat().st_size,'sha256':hashlib.sha256(f.read_bytes()).hexdigest()})
            number+=1;size=0;subgroup=[]
        for n in names:
            s=sum((src/f).stat().st_size for f in [n+'.json',n+'.png',n+'_spec.png'])
            if size+s>cap and subgroup:flush()
            subgroup.append(n);size+=s
        flush()
    expected={p['file'] for p in index['packs']}
    for f in archives.glob('*.zip'):
        if f.name not in expected:f.unlink()
    index['counts']={'collections':len(rows),'frames':sum(x['frames'] for x in rows),'opaque_pixels':sum(x['opaque_pixels'] for x in rows)}
    (archives/'index.json').write_text(json.dumps(index,indent=2)+'\n')
    print('Packed',index['counts'], 'into',len(index['packs']),'archives',sum(p['bytes'] for p in index['packs']),'bytes')
    verify_archives(archives,None)

def verify_archives(archives,out,source_root=None):
    index=json.loads((archives/'index.json').read_text())
    rows=[];names=set()
    if out:out.mkdir(parents=True,exist_ok=True)
    for p in index['packs']:
        path=archives/p['file']
        assert hashlib.sha256(path.read_bytes()).hexdigest()==p['sha256'],path
        with zipfile.ZipFile(path) as z:
            assert z.testzip() is None,path
            expected={f for n in p['collections'] for f in [n+'.json',n+'.png',n+'_spec.png']}
            assert expected==set(z.namelist()),path
            for n in p['collections']:
                assert n not in names,n;names.add(n)
                m=json.loads(z.read(n+'.json'))
                rows.append(verify(m,z.read))
            if out:
                for file in z.namelist():
                    assert Path(file).name==file
                    (out/file).write_bytes(z.read(file))
    assert sorted(rows,key=lambda a:a['collection'])==sorted(index['assets'],key=lambda a:a['collection'])
    if source_root:
        expected={}
        for row in rows:
            key=row['source']; value=row['source_sha256']
            if key in expected:assert expected[key]==value,key
            expected[key]=value
        for key,digest in expected.items():
            src=source_root/key
            assert src.is_file() and hashlib.sha256(src.read_bytes()).hexdigest()==digest,('source hash mismatch',key)
            mf=json.loads((src.parent/'manifest.json').read_text())
            rec=mf.get('models',mf.get('assets',[]))
            if isinstance(rec,dict):rec=list(rec.values())
            collections=set()
            for item in rec:
                name=item.get('collection',item.get('asset_collection',item.get('collection_name')))
                if not name or 'swatch' in name.lower() or 'reference_' in name.lower() or item.get('scale_reference_only'):continue
                collections.add(name)
            actual={row['collection'] for row in rows if row['source']==key}
            assert collections==actual,(key,'source inventory mismatch',sorted(collections-actual),sorted(actual-collections))
        print('Exact Blender source SHA-256 and manifest inventory verified for',len(expected),'libraries.')
    print('Verified',len(rows),'collections /',len(rows)*8,'native frames, registered pigment+material alpha, bounds and anchors.')

def main():
    p=argparse.ArgumentParser()
    p.add_argument('action',choices=['pack','extract','verify','verify-folder'])
    p.add_argument('--kit',action='append',help='optional selected libraries for incremental pack/verify-folder');p.add_argument('--sprites',type=Path,default=BASE/'sprites');p.add_argument('--archives',type=Path,default=BASE/'packs')
    p.add_argument('--out',type=Path);p.add_argument('--source-root',type=Path,help='optional integrated settlements source folder to verify exact Blender hashes');p.add_argument('--max-pack-mb',type=float,default=2.4)
    cfg=p.parse_args()
    if cfg.action=='pack':pack(cfg.sprites,cfg.archives,int(cfg.max_pack_mb*1_000_000),cfg.kit)
    elif cfg.action=='extract':verify_archives(cfg.archives,cfg.out or cfg.sprites,cfg.source_root)
    elif cfg.action=='verify-folder':
        rows=verify_folder(cfg.sprites,kits=cfg.kit);print('Validated',len(rows),'loose collections')
    else:verify_archives(cfg.archives,None,cfg.source_root)

if __name__=='__main__':main()
