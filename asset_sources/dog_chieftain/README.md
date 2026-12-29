# Dog-Headed Chieftain native moving art

An original articulated giant cynocephalus, modeled in the same fixed native coordinate system as the other enemies. `bake.py` is the authoritative editable rig: individually posed shoulders, neck, hound skull/jaw, elbows, fixed boot joints, several deep wool skirt pleats, hood pouch, independently deformed cloak panels, wooden heater shield with dull rim and boss, and the long convex voulge/bardiche blade. Material and body-only contact shapes arise from the same z-buffered geometry, not separate cartoon outlines. His green wool has dull olive folds, a stitched old repair, ragged hems and controlled native stipple. Tiny subdued red eyes remain visible from front/side and disappear from direct rear. The silhouette is approximately twice the actual ordinary Cynocephali height, measured from the height of the body/shield only (not the raised weapon).

| Clip | Canonical start | Native poses | Intent |
|---|---:|---:|---|
| Idle | 0 | 6 | Planted breathing / ready weapon |
| Walk | 6 | 8 | Lower shield, heavy walking gait |
| Stalk | 14 | 8 | Guarded, deliberate crouched gait |
| Smash | 22 | 10 | Raised overhead anticipation and downwards lunge at frame 6 |
| Stab | 32 | 10 | Coil, horizontal full extension at frame 6, pull back |
| Dash | 42 | 8 | Distinct shield-up backwards recoil, low coasting step |
| Recoil | 50 | 6 | Weight thrown back and recovery |
| Fall | 56 | 10 | Knees collapse, torso rolls forward and settles into a grounded corpse |

`Strike` and `Guard` are exact metadata aliases for `Smash` and `Stalk`. Each canonical pose has eight headings and independently rasterized integer pixels on a losslessly packed atlas. All registered cells carry a fixed model-origin pivot. The compact enemy preview is generated from the same actual Idle cells without resizing. R in the receiver-height atlas represents physical vertical world units (alpha is exact pigment coverage), derived from each winning triangle's z coordinate. The full hit mask registers the entire pigment. The body-only mask excludes weapon-only poles/blades; where body lies behind the weapon the actual body still counts. Shield, clothing and armor remain in the physical contact mask. `weapon_tips` and `grips` record native screen coordinates relative to the pose's pivot in the same order as `cells`. At contact frame 6 the tip's local `(lateral,forward,height)` native coordinates are (15.378, 52.112, 7.064) for Smash, and (8, 63.624, 31.955) for Stab. Multiply by 2 for world units.

The 66 physical shadow tiles contain the same actual model geometry at half scale so the tall actor fits the established 48×48×32 occupancy format. Runtime must cast this distinct actor at 2× native voxel scale; do not set the Basilisk's 3× receiver flag. The pigment itself is genuinely rasterized at native pitch (2 world units per texel) and must not be scaled by the caster setting.

Rebuild from the repository root:

```sh
blender -b --python asset_sources/dog_chieftain/bake.py
# Add -- --blend to produce a separate editable model/shape-key animation.
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/bake_dog_chieftain_resources.gd -- ../asset_sources/dog_chieftain/body_hit_mask.png
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/dog_chieftain/shadow-manifest.json
godot --headless --path abbey4 --fixed-fps 60 --script res://tools/dog_chieftain_art_test.gd
```

Native asset verification: 528 individually rasterized directional cells; exact registered color/material/palette/height alpha and both physical masks; body-only native heights `[85, 85, 80, 85, 84, 78, 76, 79]` versus ordinary Cynocephalus `[41, 40, 41, 42, 41, 41, 42, 43]`; maximum receiver height 192 world units; visible red eyes from front and profiles, zero in north. The voxel append retains all 1,482 previously registered tiles byte-for-byte, and adds 66. Native preview cells are byte-identical to source. Actual game runtime/lighting/AI registration is independently audited by the integration implementation.
