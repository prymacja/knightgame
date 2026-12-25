"""Prove native ground sampling is stable across crop/strip boundaries."""
from paving import paving
import numpy as np

def audit(name):
    whole=np.asarray(paving(name,(107,83),(421,251),37))
    single=np.asarray(paving(name,(107,83),(421,251),251))
    crop=np.asarray(paving(name,(107-53,83-29),(271,173),17))
    assert np.array_equal(whole,single),f"{name}: strip-dependent pixels"
    assert np.array_equal(whole[29:202,53:324],crop),f"{name}: camera-dependent pixels"
    assert np.unique(whole.reshape(-1,3),axis=0).shape[0]>=24,f"{name}: over-flat palette"
    # Former source maps repeated every few metres. Exact horizontal/vertical
    # copies at those practical period offsets must no longer occur.
    for step in (24,48,72,96):
        assert np.mean(np.all(whole[:,step:]==whole[:,:-step],axis=2))<.4
        assert np.mean(np.all(whole[step:]==whole[:-step],axis=2))<.4
    print(name,"native sampling crop/strip and anti-repeat checks passed")

if __name__=="__main__":
    for kind in ("cobbles","setts"):
        audit(kind)
