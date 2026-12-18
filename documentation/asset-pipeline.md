# Asset creation pipeline

## Scope and sources

This guide covers the painted `abbey4` game. Runtime uses 2D textures and metadata. Blender and Godot's 3D renderer have been used offline to prepare some assets. The older `abbey3d` project is retained as source material and a reference. Avoid changing its game implementation while working on `abbey4`.

The **3D Model Test** chat (`01a26ed8-a2a3-7610-8b4a-66538a1e9b34`) established the creature approach. A manuscript illustration supplies defining traits and a silhouette, with ambiguous anatomy reinterpreted into coherent forms. The Amphisbaena has two independent heads, two legs and folded wings. Its Blender file contains editable Idle, Walk and Bite actions. The chat's Vermis direction uses restrained olive, near-black and rust or amber accents, broad faceted shading, visible dithering, localized light and distressed surfaces. See [aesthetics](aesthetics.md) for the visual rules.

## Existing asset routes

| Asset | Source and implementation |
| --- | --- |
| Amphisbaena | `abbey3d/workshop/Amphisbaena Animated.blend` and `amphisbaena.py` export the rig and vertex colors to `abbey3d/assets/amphisbaena.glb`. The archived `workshop/bake_sprites.gd` and `poses.gd` capture the three actions in 16 directions. Runtime uses `abbey4/art/amphisbaena.png`, its `_spec.png` and `.tres` atlas metadata. |
| Penitent | `abbey3d/assets/penitent.glb` supplies the source mesh. `abbey4/tools/bake_penitent.gd` poses the named parts procedurally and captures 16 directions for Idle, Walk, Strike, Recoil and Fall into the `penitent_turn` atlas pair and metadata. The runtime basic demon uses this directional set. |
| Cantor and Regent | The older Blender workshop includes `Cantor.blend`, `Regent.blend`, `cantor.py` and `regent.py`. Abbey4 consumes the painted `cantor_turn`, `cantor` and `regent` textures and matching specular maps. Check the source and metadata for the exact asset before assuming a common rebake command. |
| Knight | `abbey4/tools/iron.gd` builds original pixel plates from palette, strokes, joint placement and directional projection. It emits `iron.png`, `iron_spec.png`, `iron_trails.png` and `iron.tres`. This is a pixel-art route, with no knight model dependency. The earlier `knight.png` is available to the fallback display. |
| Architecture | `paving.gd`, `masonry.gd` and `weathering.gd` generate the floor, walls, rocks and seeded wear at runtime. See [dungeon](dungeon.md). |

## Making a directional character

1. Record the silhouette, proportions, materials and movement reference. Keep an editable source and use the Vermis style rules for every asset. Favor readable shapes at the game's pixel scale.
2. For a model-based asset, build a low-poly mesh in Blender with clear planes and a stable origin. Keep the rig, material or vertex-color regions, and named actions editable. Export a GLB with the required animation data and vertex colors. The Amphisbaena exporter retains only its three in-place actions.
3. Use a fixed orthographic camera and rotate the asset through at least eight headings. Sixteen headings are used for the current model-based turn sheets. Keep the same ground pivot, scale, camera pitch and lighting across frames. The knight's ordinary clips use 16 headings, while its jump and airborne clips use eight.
4. Capture transparent pigment and registered surface data. The Godot bake uses separate color and surface passes, crops transparent margins and records an anchor for every cell. Apply color quantization and ordered dithering on a stable grid. Check for detached pixels, clipped limbs and flashing edges. The pixel-authored route follows the same registration requirements.
5. Pack the frames into atlases and retain the metadata. The `iron.tres` resource records `clips`, `directions`, `cells` and `anchors`. The model-based sheets record clip offsets and counts plus cell rectangles and anchors. Match all pigment, specular and trail cells exactly.
6. Bind the textures in `painting.gd`. Check frame selection against the actor's current state, facing and phase. A pose's ground anchor should stay fixed while its limbs move. Review front, back and diagonal headings in motion and against walls.

## Animation and material checks

- Characters should have readable idle, locomotion, attack, hit reaction and defeat states where appropriate. Add guard, jump and attack variants for the knight. The knight also has six slash directions, a separate Jab and airborne variants. Preserve the final attack pose and the visible trail through the configured linger and fade.
- For the basic demon, keep a four-limbed gait, a forward leap and an eased landing or shield impact. For the dragon, keep the two heads independently readable during the bite.
- Record material response alongside color. The hand-authored specular route uses red for reflection strength, green for gloss, blue for material tint and alpha for coverage. The model-based bakes can instead encode camera-space normals in red and green, with material information in blue. `abbey.gd` and `lantern.gdshader` select and decode the appropriate format. Keep the pigment and data maps registered and leave moving highlights to the lighting shader.
- Use a renderer-backed check for transparent coverage, sprite alignment, motion and lighting. Headless checks can validate metadata and state but cannot establish that the visual result is correct.

## Rebuild and verification

Run commands from the repository root with Godot 4.8 available on PATH. The bake commands overwrite generated files. Preserve the source and inspect the resulting diff before committing.

The knight's pixel plates can be rebuilt with `godot --path abbey4 --script res://tools/iron.gd`. The Penitent bake requires a working renderer and its source GLB, using `godot --path abbey4 --script res://tools/bake_penitent.gd`. The archived renderer tool can rebuild the Amphisbaena into `abbey4/art` with `godot --path abbey3d --script res://workshop/bake_sprites.gd -- amphisbaena`. This command writes the 2D output and leaves the 3D game code unchanged.

`godot --path abbey4 --headless --script res://tools/bake_specular.gd -- knight` is the older image-based specular generator. Its outputs overwrite the selected map, so check the asset's current authoring route before using it. Import new assets with `godot --path abbey4 --headless --import`, then play and inspect the relevant clips. `tools/dragon.gd`, `tools/attack_hold.gd`, `tools/lighting.gd` and `tools/zoom.gd` provide targeted regression checks.

## Registration and review

| Output | Check before accepting the bake |
| --- | --- |
| Color atlas | Transparent padding surrounds every pose. The silhouette stays clear at gameplay scale and contains no detached pixels. |
| Surface atlas | Pixel coverage and cell placement match the color atlas. The decoded normal or gloss response follows the intended material under a moving lantern. |
| Metadata | Clip offsets, frame counts, direction counts, cell rectangles and anchors match the generated sheets. Verify the wrap from the last direction to the first. |
| Trail atlas | Each trail uses the corresponding attack cell and anchor. The full-extension frame, contact samples and fade agree with the gameplay attack. |
| Source | The editable mesh, rig or pixel-generation script remains available. Record the command and source version used to rebuild the output. |

Review the front, back, left, right and diagonal poses first, then inspect every heading in motion. Compare the feet in idle, walk and attack. For the knight, check the right-hand sword and left-hand shield in the upper diagonal views, and compare the shield position on the ground and in the air. For the Penitent, inspect the four-limbed gait, forward leap and landing against the shield.

The baked Penitent uses an orthographic Godot capture with separate color and surface passes. The knight's pixel plates are authored in `iron.gd`. These routes have different inputs and rebuild commands. Keep source and generated files together when changing a pose. After an import, inspect the atlas in the running game with the lantern moving across the sprite and with CRT both on and off.
