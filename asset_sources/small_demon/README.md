# Small demon reconstruction

Source reference: `asset_sources/recovered/demon_sheet.png` (recovered unmodified from `knight/art/characters/demon_sheet.png`, Git `bbd66fc`). The legacy game used a 384 x 384 sheet of 48 x 48 atlas regions: 8 idle, 8 walk, 6 attack, 3 hit and 8 death frames, each 10 fps; the original left-facing shape was flipped to face right. The original black silhouette had a bulbous, hunched back, rounded head with red eyes, narrow extended hands and short legs. This is a new geometrical reconstruction, not old art transformed into a texture. No source pixels were copied.

## Rebuild

From the repository root with Blender 5.3 installed:

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' -b --python asset_sources/small_demon/bake.py
```

`Small Demon.blend` contains editable low-poly named mesh parts and an animated timeline of shape-key poses at 10 fps, grouped by clip markers. `bake.py` builds the exact vertex poses and rasterizes them using an orthographic z-buffer, preserving a hard native texel grid, directional occlusion and flat shaded facets. The camera looks down 30 degrees from the horizon. One model unit is one native texel; the editable model is scaled to .05 Blender units per texel. Art is deliberately close to black with bruised charcoal shading and blood-red eyes. The hero-only emissive tags are not used; the material map has low specular response. The runtime tags this creature separately and preserves only the matching authored red eye texels as faint self-luminous pigment, without illuminating its body or casting light. The fallen pose uses a single rigid whole-body rotation and settles its lowest vertex to the ground plane.

The runtime pigment and material textures (`abbey4/art/small_demon_turn.png` and `small_demon_turn_spec.png`) and `.tres` metadata are written by the baker. Cells are 48 x 48 with fixed ground pivot (24,35); heading order E, SE, S, SW, W, NW, N, NE within each frame. Clip metadata offsets are cumulative frame counts (not atlas cells): Idle 0/8, Walk 8/8, Strike 16/10, Recoil 26/4, Fall 30/8. The full, reaching hand swipe reaches contact at normalized phase .5 (frame 5) and recovers thereafter. `small-demon-all-poses.png` shows every actual native frame, enlarged 2x nearest neighbor; `small-demon-animation-preview.png` shows three headings for each clip. `audit.json` records actual pixel bounds and visible red eye texel count by clip, frame and heading. During baking the two alpha silhouettes are checked, border clipping is rejected, and disconnected fragments from sub-texel tips removed.
