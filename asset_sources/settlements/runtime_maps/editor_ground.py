"""Compile editor-only native base pigment and world-registered brush materials.

No production layout or texture is rewritten. Uses the identical Builder base
and drainage routine, leaving structural shade to the editor compositor.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image
from build import Builder, town, village, OUT, CHUNK, draw_texture_period, style
from editor_paving import _periodic_paving
from roadside_ground import arena_reference, _source_pixels, _coordinates, _byte_image, _variation, arena_noise

EDITOR=OUT/'editor_ground'
def save_exact(im,path):
    # The approved native pigment has a compact palette; use indexed PNG
    # only when round-tripping RGB exactly, otherwise preserve full RGB.
    a=np.asarray(im,dtype=np.uint32)
    rgb=a[:,:,0]*65536+a[:,:,1]*256+a[:,:,2]
    values=np.unique(rgb)
    if len(values)<=256:
        pal=Image.fromarray(np.searchsorted(values,rgb).astype(np.uint8),'P')
        colors=np.stack([values>>16,(values>>8)&255,values&255],axis=1).astype(np.uint8).ravel().tolist()
        pal.putpalette(colors+[0]*(768-len(colors)))
        assert np.array_equal(np.asarray(im),np.asarray(pal.convert('RGB')))
        im=pal
    im.save(path,optimize=True)

def compile_base(name,plan,b):
    folder=EDITOR/name;folder.mkdir(parents=True,exist_ok=True)
    origin,size,point,_,_=b.plan(plan)
    base=b.unshaded_ground(name,plan,origin,size,point)
    flows=[]
    if name=='town':
        base,patches=b.drainage_art.compose(base,plan,point)
        flows=b.drainage_art.save_flow(patches,Image.new('L',size),base,folder)
    tiles=[]
    for y in range(0,size[1],CHUNK):
        for x in range(0,size[0],CHUNK):
            w,h=min(CHUNK,size[0]-x),min(CHUNK,size[1]-y);fn=f'base_{x//CHUNK}_{y//CHUNK}.png'
            save_exact(base.crop((x,y,x+w,y+h)),folder/fn)
            tiles.append(dict(file=fn,rect=[x*2,y*2,w*2,h*2]))
    # Paint-only seamless native materials, physically periodic stone
    # centers and world-fixed phase. Original map base remains exact.
    materials={}
    for key in ('grass','dirt','cobbles','setts'):
        if name=='village' and key in ('grass','dirt'):
            # Ground brush uses original 96x96 repeat pigment and arena dirt
            # 5% darkening, as in production native roadside. Terrain
            # decoration is retained outside brush, not forcibly stamped.
            x,y=_coordinates((96,96),(0,0));pixels=_source_pixels('grass' if key=='grass' else 'dirt_path',x,y)
            if key=='dirt':pixels*=.95
            im=_byte_image(pixels)
        else:
            if key in ('cobbles','setts'):
                tile_size=(336,348) if key=='cobbles' else (408,360)
                im=_periodic_paving(key,origin,tile_size)
            else:
                tile_size=(576,288)
                im=draw_texture_period('village_grass' if key=='grass' else 'packed_earth',6.,origin,tile_size)
                # The broad source pigment fields may differ at opposite
                # edges. Gently unite that seam, retaining native grain.
                a=np.asarray(im,dtype=np.float32).copy()
                for axis in (0,1):
                    edge=np.swapaxes(a,0,axis)
                    for i in range(8):
                        blend=(1-i/8.)*.5
                        l=edge[i].copy();r=edge[-1-i].copy()
                        edge[i]=l*(1-blend)+r*blend;edge[-1-i]=r*(1-blend)+l*blend
                im=Image.fromarray(np.rint(a).astype('uint8'),'RGB')
            im=style(im,origin=(-origin[0],-origin[1]),ground=True).convert('RGB')
        filename=key+'.png';save_exact(im,folder/filename);materials[key]=filename
    (folder/'base.json').write_text(json.dumps({'schema':1,'tiles':tiles,'flows':flows,'materials':materials},indent=2)+'\n')
    print(name,len(tiles),'exact unshaded tiles',len(flows),'raw flow strips',flush=True)
if __name__=='__main__':
    b=Builder(OUT/'castle',OUT/'cloister',OUT/'drainage')
    for name,p in [('town',town()),('village',village())]:compile_base(name,p,b)
