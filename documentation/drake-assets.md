# Winged Drake art pipeline

The single-headed Drake uses the exact low-poly geometry and per-face Patina colors of `asset_sources/workshop/Drake.blend` (the original procedural generator remains `dragon.py`; the recovered static GLB and reference image remain separate in `asset_sources/recovered/`). No original source is overwritten by the recipe.

## Rebuild

From the repository root with Blender 5.3 (its bundled NumPy is sufficient):

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python asset_sources/workshop/drake_animated.py
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python asset_sources/workshop/drake_export.py
```

The first command separates the original colored geometry into 22 editable moving parts, adds a frame-keyed timeline in `Drake Animated.blend`, and bakes the sprites from the actual evaluated Blender transforms. The named timeline markers mark each clip and the strike contact. The second command produces `asset_sources/assets/drake_animated.glb` with five individually named, zero-based animation tracks. The original source vertices/material colors are retained as the Basis. Each wing has a Gathered wing shape key that sweeps its original arm and finger rods around anatomical joints to hug the flank and tail root. At full fold, the fan pleats into zero-area seams along the supporting finger rods: no red membrane surface remains visible. Idle, walk, recoil and fall keep the wings tightly gathered; the Strike wing fold transitions from fully folded at the first key through a gradual opening before contact, maintains full flare at contact, then closes before the last key. Both morph tracks are included in each named GLB animation. The full-open strikes still use the original exact wing shape and motions.

For older Blender builds that cannot read the preserved 5.2 source header, the unchanged deterministic original generator can emit a temporary equivalent source without modifying the archived file or invoking the newer glTF exporter: `blender -b --python asset_sources/workshop/dragon.py -- --blend-only /tmp/Drake-compat.blend`, followed by `blender -b --python asset_sources/workshop/drake_animated.py -- --source-blend /tmp/Drake-compat.blend`. Blender 4.3 reproduces the fully open strike texels exactly.

The atlas is `abbey4/art/drake_turn.png`, paired with `drake_turn_spec.png` and `drake_turn.tres`. Color rendering uses flat faceted planes, shadows, restrained pigments, ordered native dithering and 2x coverage sampling. The surface map is opaque only where the pigment is opaque, with view-space normal XY encoded in red/green and gloss in blue. The final pixels are native resolution (16 pixels per Blender model unit); no existing sprite is enlarged. The four-legged gait, moving tail, snapping lower jaw, wing-flare telegraph, and sideways fall are animated independently. The 45-degree orthographic projection and directions match the runtime asset convention E, SE, S, SW, W, NW, N, NE. Each cell has its own tight crop and integer anchor to the unchanged ground origin.

| Clip | Pose offset | Frame count |
| --- | ---: | ---: |
| Idle | 0 | 12 |
| Walk | 12 | 16 |
| Strike | 28 | 30 |
| Recoil | 58 | 8 |
| Fall | 66 | 12 |

Strike frame 16/29 (0.552 normalized phase) is the lunge and contact, after the wing-flaring windup. The color, normal, palette and contact masks share the same edited geometry. The actual living pose geometry can also be extracted without rerasterization: `blender -b --python asset_sources/workshop/drake_animated.py -- --shadow-only <temporary-directory>/drake.bin`. This samples the same stored pose matrices and shape-key weights into the canonical east-facing native-world triangle stream (66 live poses). Cells are indexed by `(pose_offset + pose_index) * 8 + heading`. The [native bake contact sheet](drake-native-preview.png) comprises actual cropped atlas samples at their registered pivots (Idle, Walk, windup, contact, Fall), not illustrative mockups.

Validate the actual output with the Godot editor import followed by `--headless --path abbey4 --script res://tools/drake_atlas_test.gd`.
