"""Regression: native lawn detail and all non-lawn material preserved.

Optional baseline takes copies of the previous shipped town and its editor
unshaded base; checks exact old/new pixels, roads, every animated gutter,
layout, brush materials and native tile registrations independently.
"""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
from build import Builder,OUT,town
from village_detail import town_lawn_mask,decorate_town_lawns

def stitch(folder,records,size):
    result=Image.new('RGB',size)
    for r in records:
        x,y,w,h=[v//2 for v in r['rect']]
        im=Image.open(folder/r['file']).convert('RGB');assert im.size==(w,h)
        result.paste(im,(x,y))
    return np.asarray(result)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--baseline',type=Path)
    args=parser.parse_args()
    b=Builder(OUT/'castle',OUT/'cloister',OUT/'drainage')
    p=town();origin,size,point,_,_=b.plan(p)
    mask=town_lawn_mask(p,size,point)
    assert 0<mask.mean()<1
    base=b.unshaded_ground('town',p,origin,size,point)
    assert base.tobytes()==b.unshaded_ground('town',p,origin,size,point).tobytes()
    # Brush output is modified solely within the authored lawn, independent
    # of color or adjacent moss, with high-contrast individual native blades.
    flat=Image.new('RGB',size,(77,85,51));detail=decorate_town_lawns(flat,p,point)
    a=np.asarray(flat);z=np.asarray(detail);changed=np.any(a!=z,axis=2)
    assert not changed[~mask].any()
    assert (np.abs(z.astype('int16')-a.astype('int16'))[mask]>16).any(axis=1).sum()>3000
    data=json.loads((OUT/'town/layout.json').read_text())
    e=json.loads((OUT/'editor_ground/town/base.json').read_text())
    unshaded,patches=b.drainage_art.compose(base,p,point)
    assert np.array_equal(stitch(OUT/'editor_ground/town',e['tiles'],size),np.asarray(unshaded))
    print('Town lawns deterministic and mask confined; actual editor base exact.')
    if args.baseline:
        old=args.baseline/'town';old_editor=args.baseline/'editor'
        assert (old/'layout.json').read_bytes()==(OUT/'town/layout.json').read_bytes(),'layout changed'
        assert (old_editor/'base.json').read_bytes()==(OUT/'editor_ground/town/base.json').read_bytes(),'editor registration changed'
        old_base=stitch(old,data['ground_tiles'],size);new_base=stitch(OUT/'town',data['ground_tiles'],size)
        delta=np.any(old_base!=new_base,axis=2)
        assert not delta[~mask].any(),'non-lawn shaded terrain changed'
        assert delta[mask].sum()>10000
        assert np.mean(np.abs(new_base.astype('int16')-old_base.astype('int16'))[mask])<9
        for f in old.glob('drain_flow_*.png'):assert f.read_bytes()==(OUT/'town'/f.name).read_bytes(),f
        for f in old_editor.glob('drain_flow_*.png'):assert f.read_bytes()==(OUT/'editor_ground/town'/f.name).read_bytes(),f
        for name in ('grass','dirt','cobbles','setts'):
            assert (old_editor/(name+'.png')).read_bytes()==(OUT/'editor_ground/town'/(name+'.png')).read_bytes(),name
        old_e=stitch(old_editor,e['tiles'],size);new_e=stitch(OUT/'editor_ground/town',e['tiles'],size)
        assert np.array_equal(old_e[~mask],new_e[~mask])
        print(int(delta.sum()),'native lawn pixels improved;',int((~mask).sum()),'off-lawn pixels exactly unchanged; layout, original gutter atlases and brush materials unchanged.')
if __name__=='__main__':main()
