"""Audit exact physical pose geometry of the snake traveling wave, wings and hood.
Run via Blender: blender -b --python audit_motion.py -- /tmp/snake-audit
"""
import sys,pathlib,math
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake
import bake_cobra

def rings(kind,clip,i):
    return bake.pose(kind,clip,i)['Serpentine hide and scutes'][0].reshape((-1,12,3))
def centers(kind,clip,i):
    return rings(kind,clip,i).mean(axis=1)
for kind in ('giant_snake','two_legged_snake','winged_snake','king_cobra'):
    paths=np.array([centers(kind,'Walk',i) for i in range(12)])
    steps=np.roll(paths,-1,axis=0)-paths
    maxstep=float(np.linalg.norm(steps,axis=2).max())
    p95=float(np.percentile(np.linalg.norm(steps,axis=2),95))
    seam=float(np.linalg.norm(steps[-1],axis=1).max())
    arc=np.linalg.norm(np.diff(paths[:,:,:2],axis=1),axis=2).sum(axis=1)
    # Phase of actual centreline yaw at each segment. Increasing phase
    # with s (tail->head) means a traveling wave is moving to the tail.
    tangent=np.diff(paths[:,:,:2],axis=1)
    yaw=np.arctan2(tangent[:,:,0],tangent[:,:,1])
    phase=np.unwrap(np.angle(np.fft.rfft(yaw,axis=0)[1]))
    slope=float(np.polyfit(np.arange(5,38),phase[5:38],1)[0])
    assert slope>0.08,(kind,slope)
    assert seam<=maxstep+.001 and maxstep<13.,(kind,maxstep,seam)
    assert float(arc.max()-arc.min())<2.,(kind,arc)
    print(f'{kind}: posterior phase slope {slope:.3f} rad/ring; max/p95 frame motion {maxstep:.2f}/{p95:.2f} native px; loop seam {seam:.2f}; arc variation {arc.max()-arc.min():.2f}')
# The plane of each full wing is mostly lateral and vertical, rather
# than extending diagonally behind the facing direction.
parts=bake.pose('winged_snake','Strike',5)
for side in (-1,1):
    v=parts[f'Flight membrane {side}'][0]
    span=float(np.ptp(v[:,0]));depth=float(np.ptp(v[:,1]))
    assert depth/span<.27,(side,span,depth)
    print(f'Wing {side}: span {span:.2f}, depth {depth:.2f}, ratio {depth/span:.3f}')
left=parts['Flight membrane -1'][0]
right=parts['Flight membrane 1'][0]
assert np.max(np.abs(left[:,1:]-right[:,1:]))<.01
# Both ventral flap hues are present on physically widened neck faces.
bake_cobra.audit_hood()
_,_,mats=bake.pose('king_cobra','Strike',5)['Serpentine hide and scutes']
assert all(x in mats for x in ('hood_red','hood_orange','hood_dark'))
print('Physical snake motion audit passed')
