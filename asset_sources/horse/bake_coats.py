"""Material-selective coat variants of the original native horse bake.
Run from the editable source checkout: blender -b --python bake_coats.py.
Registered alpha, finish responses, saddle, tack and ground pivot are never
changed; original facet lighting and small native grain are transferred
from the source color pages using their exact baked material identifiers.
"""
import pathlib, sys, struct, zlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake as B
import numpy as np

MATERIALS=('coat','flank','leg','darkleg','muzzle','mane','mane_lit','ear')
COATS={
 'light_brown':[(155,116,76),(145,107,67),(133,96,60),(97,71,47),(102,79,59),(101,79,49),(124,95,59),(112,75,53)],
 'white':[(178,174,157),(164,161,146),(152,151,140),(133,133,126),(116,108,102),(133,130,117),(155,150,132),(148,134,124)],
 'grey':[(121,126,118),(111,116,109),(98,103,99),(72,79,76),(84,91,88),(63,69,65),(75,81,75),(93,91,86)],
 'dark_grey':[(79,84,83),(70,75,74),(61,66,66),(48,52,54),(62,65,66),(39,43,43),(48,53,52),(65,63,61)],
}
PAGES=('horse_turn','horse_turn_fore','horse_grazing')

def read_native(path):
    # The original rasterizer always uses noninterlaced RGBA8 and filter 0.
    raw=path.read_bytes(); assert raw[:8]==b'\x89PNG\r\n\x1a\n'
    pos=8; chunks=[]
    while pos<len(raw):
        n=struct.unpack('>I',raw[pos:pos+4])[0]; kind=raw[pos+4:pos+8]; data=raw[pos+8:pos+8+n]; pos+=n+12
        if kind==b'IHDR':
            w,h,depth,c,comp,filt,interlace=struct.unpack('>IIBBBBB',data); assert (depth,c,comp,filt,interlace)==(8,6,0,0,0)
        elif kind==b'IDAT':chunks.append(data)
    scan=np.frombuffer(zlib.decompress(b''.join(chunks)),dtype=np.uint8).reshape(h,w*4+1)
    assert np.all(scan[:,0]==0)
    return scan[:,1:].reshape(h,w,4).copy()

def recolor(color,material,palette):
    output=color.copy(); touched=np.zeros(color.shape[:2],dtype=bool)
    for key,target in zip(MATERIALS,palette):
        base,tag=B.MATS[key]
        mask=np.all(material[:,:,:3]==tag,axis=2)&(material[:,:,3]!=0)
        assert not np.any(mask&touched); touched|=mask
        # Weighted luminance avoids overemphasizing the old red ramp;
        # native dithering and the original per-direction lighting survive.
        values=color[mask,:3].astype(float); lum=np.array([.299,.587,.114])
        shade=values@lum/(np.array(base)@lum)
        new=np.array(target)[None,:]*shade[:,None]
        output[mask,:3]=np.clip(np.round(new/2)*2,12,242).astype(np.uint8)
    assert np.array_equal(output[:,:,3],color[:,:,3]); assert np.array_equal(output[~touched],color[~touched]); return output

if __name__=='__main__':
    panes={}
    for page in PAGES:
        color=read_native(B.ART/(page+'.png')); material=read_native(B.ART/(page+'_spec.png'))
        assert np.array_equal(color[:,:,3],material[:,:,3]); panes[(page,'brown')]=color
        for name,palette in COATS.items():
            out=recolor(color,material,palette); panes[(page,name)]=out
            B.png(B.ART/(page+'_'+name+'.png'),out)
    # Every variant, eight headings, standing and grazing at the same pitch.
    contact=np.tile(np.array([77,73,53],dtype=np.uint8),(B.H*10,B.W*8,1))
    for j,key in enumerate(('brown',*COATS)):
        for r,page in enumerate(('horse_turn','horse_grazing')):
            row=contact[(j*2+r)*B.H:(j*2+r+1)*B.H]; pixels=panes[(page,key)][:B.H]; mask=pixels[:,:,3]!=0; row[mask]=pixels[:,:,:3][mask]
    B.png(B.SRC/'horse-coat-poses.png',np.repeat(np.repeat(contact,2,axis=0),2,axis=1))
    print('Four new coat palettes, three registered native pages each; unchanged alpha and every non-hair/fur pixel verified.')