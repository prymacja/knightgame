"""Update only the 8 existing Fall poses; retain all live and appended cells."""
import sys,json
from pathlib import Path
import numpy as np
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import bake as B

def read(path):
    img=B.bpy.data.images.load(str(path),check_existing=False)
    w,h=img.size
    raw=np.empty(w*h*4,np.float32);img.pixels.foreach_get(raw)
    out=np.rint(raw.reshape(h,w,4)[::-1]*255).astype(np.uint8)
    B.bpy.data.images.remove(img)
    return out

def main():
    for fam in ('wolf','dog'):
        variants=[name for name in B.COLORS if name.startswith(fam)]
        atlases={n:read(B.ART/(n+'_turn.png')) for n in variants}
        spec=read(B.ART/(fam+'_turn_spec.png'));tags=read(B.ART/(fam+'_turn_palette.png'))
        cols=spec.shape[1]//B.S
        tilefile=HERE/(fam+'-shadow.bin'); data=bytearray(tilefile.read_bytes())
        jsonfile=HERE/(fam+'-shadow.json'); box=json.loads(jsonfile.read_text())
        for i in range(8):
            if i==0:continue # approved initial grounded key and caster
            parts=B.pose('Fall',i,fam=='dog')
            tile,bb=B.voxel(parts);j=36+i
            n=tile.nbytes;data[j*n:(j+1)*n]=tile.tobytes();box['bounds'][j]=bb
            for h in range(8):
                y,x=divmod(j*8+h,cols);y*=B.S;x*=B.S
                rect=np.s_[y:y+B.S,x:x+B.S]
                mask,shade=B.raster(parts,h,0.); yy,xx=np.where(mask>=0)
                assert len(xx)>20 and min(xx.min(),yy.min(),63-xx.max(),63-yy.max())>=1,(fam,i,h)
                spec[rect]=B.material(mask)
                block=np.zeros_like(spec[rect]);block[mask>=0,0]=1;block[mask==5,0]=2;block[mask==6,0]=3;block[mask>=0,3]=255
                tags[rect]=block
                for name in variants:atlases[name][rect]=B.color(mask,shade,B.COLORS[name])
        for name in variants:
            assert np.array_equal(atlases[name][:,:,3],spec[:,:,3])
            B.png(B.ART/(name+'_turn.png'),atlases[name]);B.png(B.ART/(name+'_turn_spec.png'),spec);B.png(B.ART/(name+'_turn_palette.png'),tags)
        tilefile.write_bytes(data);jsonfile.write_text(json.dumps(box,separators=(',',':'))+'\n')
        # The original editable source did not contain the later additive
        # yawn bank. Keep the 100 base poses/keys exactly ordered.
        if '--no-blend' not in sys.argv:
            B.make_blend([(clip,i,B.pose(clip,i,fam=='dog')) for clip,count in B.CLIPS.items() for i in range(count)],fam)
        print(fam,'updated eight Fall poses and matching shadow tiles',flush=True)

if __name__=='__main__':main()
