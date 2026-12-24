#!/usr/bin/env python3
"""Check reproducible native paving, wrap transitions and former lattice lag."""
import numpy as np
from PIL import Image
from bake_progression import ROOT, _wide_floor

def measure(a, axis):
    interior=np.abs(np.diff(a,axis=axis)).mean()
    wrap=np.abs(np.take(a,0,axis=axis)-np.take(a,-1,axis=axis)).mean()
    centered=a-a.mean(axis=(0,1))
    lag=np.corrcoef(centered.ravel(),np.roll(centered,128,axis=axis).ravel())[0,1]
    exact=np.mean(np.all(a==np.roll(a,128,axis=axis),axis=2))
    return wrap/interior,lag,exact

def main():
    out=ROOT/"abbey4/art/dungeon_props"
    count=0
    for theme in (0,1):
        baked=_wide_floor(theme)
        for k,suffix in enumerate(("","_material")):
            name=f"depth_floor_{theme}{suffix}.png"
            image=Image.open(out/name)
            assert image.size==(512,512) and image.mode=="RGB"
            assert image.tobytes()==baked[k].tobytes(),f"{name} source mismatch"
            a=np.array(image,dtype=float)
            for axis in (0,1):
                ratio,lag,exact=measure(a,axis)
                print(f"{name} axis={axis}: wrap/interior={ratio:.3f}, old 128px lag corr={lag:.3f}, exact={exact:.3f}")
                assert .75<ratio<1.25, f"{name}: seam atypical of native adjacent pixels"
                assert abs(lag)<.32 and exact<.55, f"{name}: former 128px lattice still present"
                count+=1
        material=np.array(baked[1])
        assert set(np.unique(material[:,:,2]))=={42,123,205}, "Existing three material depth bands retained"
        count+=1
    print(f"Native paving validation: {count} metric checks passed")

if __name__=="__main__":
    main()
