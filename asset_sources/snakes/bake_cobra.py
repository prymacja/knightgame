"""King cobra: articulated hood morph on the shared, lengthened snake mesh.

From checkout root, Blender -b --python asset_sources/snakes/bake_cobra.py
 -- <temporary shadow directory>. Uses the same two-world-unit texel pitch,
 voxel bake, animation timeline, and lossless packed cell reconstruction.
"""
import sys, pathlib, numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake

KIND='king_cobra'
bake.KINDS=(KIND,)
bake.PAL[KIND]={'hide':(93,92,55),'side':(119,103,63),'saddle':(49,50,33),
    'ridge':(132,115,73),'belly':(187,157,101),'belly_dark':(125,96,60),'cheek':(92,75,47)}
# Warm pigment belongs to the forward/ventral hood surface, not a
# post-process color overlay. Keep it palette-editable as underside.
bake.PAL[KIND].update({'hood_red':(200,62,38),'hood_orange':(228,135,63),'hood_dark':(158,45,31)})
for material in ('hood_red','hood_orange','hood_dark'):
    bake.CATEGORY[material]=3
    bake.GLOSS[material]=.10
base_pose=bake.pose

def pose(kind,clip,i):
    parts=base_pose(kind,clip,i)
    if kind!=KIND:return parts
    _,rise,snap,gape,flare,fall,_=bake.states(clip,i)
    verts,faces,colors=parts['Serpentine hide and scutes']
    # The first mesh is a 12-sided tube running from tail to skull. The
    # ribcage widens sideways behind the skull; its centreline, head and
    # ground anchor stay exactly where the shared snake animation put them.
    # A king cobra's seven-to-ten lengthened cervical ribs spread beneath
    # its skin: no disconnected panels, pasted pixels or extra head lobes.
    rings=verts.reshape((-1,12,3)).copy()
    count=len(rings)
    old_samples=np.linspace(0,1,38)
    samples=np.concatenate((np.linspace(0,old_samples[18],37),old_samples[19:]))
    assert count==len(samples),'Shared lengthened snake ring topology changed'
    # Wide high hood beneath narrow crown, feather back into the neck.
    profile=np.interp(samples,[0,.63,.70,.76,.83,.89,.94,.98,1.], [0,0,.04,.48,.87,1.,.96,.50,0.])
    extent=bake.DEATH_HOOD[i] if clip=='Fall' else flare*(1-fall)
    if clip in ('Idle','Walk'):extent=0.
    center=rings.mean(axis=1)
    for j in range(count):
        if profile[j]<=0:continue
        ring=rings[j]-center[j]
        lat=bake.unit(ring[0]-ring[6])
        up=bake.unit(ring[3]-ring[9])
        old_width=float(np.linalg.norm(ring[0]-ring[6])*.5)
        widen=1.+extent*profile[j]*(12.0/max(old_width,.01)-1.)
        # The thin cross-section follows the cervical lateral ribs; retain
        # some roundness and flesh at the central ridge, rather than a plate.
        deepen=1.-.39*extent*profile[j]
        rings[j]+=np.outer(ring@lat,lat)*(widen-1.)+np.outer(ring@up,up)*(deepen-1.)
    # A dark olive king cobra with pale cervical cross-bars, even in the
    # closed pose; pigment is assigned to physical scales, not screen UVs.
    cs=list(colors)
    for j in range(count-1):
        s=(samples[j]+samples[j+1])*.5
        for k in range(12):
            v=1+j*12+k
            dorsal=np.sin(2*np.pi*(k+.5)/12)
            if s>.72 and s<.98 and dorsal<0. and abs(np.cos(2*np.pi*(k+.5)/12))>.28:
                # The hood flaps are marked on the ventral face of the
                # same physical ribs in both closed and flared shapes.
                cs[v]='hood_orange' if dorsal>-.38 else 'hood_dark' if j%7==3 else 'hood_red'
            elif dorsal<-.28:
                # Pale throat and segmented scutes; an amber border glints
                # softly on the upper edge when the hood flares.
                cs[v]= 'belly_dark' if j%4==0 else 'belly'
            elif (j%7==1) and s<.97:
                cs[v]='ridge' if dorsal>.1 else 'side'
            elif dorsal>.35:
                cs[v]='saddle' if j%7 in (3,4,5) else 'hide'
            elif dorsal>-.28:
                cs[v]='side' if j%7 in (0,1) else 'hide'
    parts['Serpentine hide and scutes']=bake.part(rings.reshape((-1,3)),faces,cs)
    return parts

def audit_hood():
    """Audit the actual cervical geometry, not the sprite outline or a guess."""
    old_samples=np.linspace(0,1,38)
    samples=np.concatenate((np.linspace(0,old_samples[18],37),old_samples[19:]))
    neck=np.flatnonzero((samples>.70)&(samples<.98))
    def width(clip,i):
        r=pose(KIND,clip,i)['Serpentine hide and scutes'][0].reshape((-1,12,3))
        return float(np.linalg.norm(r[neck,0]-r[neck,6],axis=1).max())
    folded=max(width(c,i) for c in ('Idle','Walk') for i in range(bake.CLIPS[c]))
    flared=width('Strike',5)
    recovered=width('Strike',15)
    assert folded<7.3 and flared>23. and recovered<7.3,(folded,flared,recovered)
    print(f'King cobra cervical width: folded {folded:.2f}, flared {flared:.2f}, recovered {recovered:.2f} native texels',flush=True)

bake.pose=pose
if __name__=='__main__':
    if '--species' not in sys.argv:sys.argv.extend(['--species',KIND])
    audit_hood()
    if '--audit-only' not in sys.argv:
        bake.previews() if '--preview-only' in sys.argv else bake.main()
