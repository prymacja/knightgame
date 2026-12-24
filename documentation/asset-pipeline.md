# Asset creation pipeline

## Scope and sources

This guide covers the painted `abbey4` game. Runtime uses 2D textures and metadata. Blender and Godot's 3D renderer have been used offline to prepare some assets. Editable models are kept in `asset_sources`. The retired 3D project remains available in Git history.

The **3D Model Test** chat (`01a26ed8-a2a3-7610-8b4a-66538a1e9b34`) established the creature approach. A manuscript illustration supplies defining traits and a silhouette, with ambiguous anatomy reinterpreted into coherent forms. The Amphisbaena has two independent heads, two legs and folded wings. Its Blender file contains editable Idle, Walk and Bite actions. The chat's Vermis direction uses restrained olive, near-black and rust or amber accents, broad faceted shading, visible dithering, localized light and distressed surfaces. See [aesthetics](aesthetics.md) for the visual rules.

## Existing asset routes

| Asset | Source and implementation |
| --- | --- |
| Amphisbaena | `asset_sources/workshop/Amphisbaena Animated.blend` and `amphisbaena.py` retain the rig and vertex colors. The original sprite capture tools are in Git history. Runtime uses `abbey4/art/amphisbaena.png`, its `_spec.png` and `.tres` atlas metadata. |
| Recovered Drake | The preserved single-headed `asset_sources/recovered/dragon.glb` and `asset_sources/workshop/Drake.blend` are distinct from Amphisbaena. `drake_animated.py` builds a separately editable `Drake Animated.blend`, poses the colored original parts and bakes the eight-heading `drake_turn` pigment/material atlases and metadata. `drake_export.py` exports the corresponding animated GLB. |
| Small black demon | Reconstructed geometrically from the unchanged `asset_sources/recovered/demon_sheet.png` (48 × 48 source cells). `asset_sources/small_demon/bake.py` builds the editable `Small Demon.blend` and bakes the eight-heading `small_demon_turn` pigment/material atlases and metadata; no original sprite pixels are stretched or copied. |
| Penitent | `asset_sources/assets/penitent.glb` supplies the source mesh. `abbey4/tools/bake_penitent.gd` poses the named parts procedurally and captures 16 directions for Idle, Walk, Strike, Recoil and Fall into the `penitent_turn` atlas pair and metadata. The runtime basic demon uses this directional set. |
| Sorcerer Demon and Regent | `asset_sources/workshop` includes `Cantor.blend`, `Regent.blend`, `cantor.py` and `regent.py`. Abbey4 consumes the painted `cantor_turn`, `cantor` and `regent` textures and matching specular maps. Check the source and metadata for the exact asset before assuming a common rebake command. |
| Knight | `abbey4/tools/iron.gd` builds original pixel plates from palette, strokes, joint placement and directional projection. It emits `iron.png`, `iron_spec.png`, `iron_trails.png` and `iron.tres`. This is a pixel-art route, with no knight model dependency. The earlier `knight.png` is available to the fallback display. |
| Architecture | `paving.gd`, `masonry.gd` and `weathering.gd` generate the floor, walls, rocks and seeded wear at runtime. See [dungeon](dungeon.md). |

## Making a directional character

1. Record the silhouette, proportions, materials and movement reference. Keep an editable source and use the Vermis style rules for every asset. Favor readable shapes at the game's pixel scale.
2. For a model-based asset, build a low-poly mesh in Blender with clear planes and a stable origin. Keep the rig, material or vertex-color regions, and named actions editable. Export a GLB with the required animation data and vertex colors. The Amphisbaena exporter retains only its three in-place actions.
3. Use a fixed orthographic camera and rotate the asset through at least eight headings. Sixteen headings are used for the current model-based turn sheets. Keep the same ground pivot, scale, camera pitch and lighting across frames. Player and enemy rendering selects eight headings. Legacy 16-heading atlases retain their original stride and supply every second heading. New bakes record eight.
4. Capture transparent pigment and registered surface data. The Godot bake uses separate color and surface passes, crops transparent margins and records an anchor for every cell. Apply color quantization and ordered dithering on a stable grid. Check for detached pixels, clipped limbs and flashing edges. The pixel-authored route follows the same registration requirements.
5. Pack the frames into atlases and retain the metadata. The `iron.tres` resource records `clips`, `directions`, `cells` and `anchors`. The model-based sheets record clip offsets and counts plus cell rectangles and anchors. Match all pigment, specular and trail cells exactly.
6. Bind the textures in `painting.gd`. Check frame selection against the actor's current state, facing and phase. A pose's ground anchor should stay fixed while its limbs move. Review front, back and diagonal headings in motion and against walls.

## Animation and material checks

- Characters should have readable idle, locomotion, attack, hit reaction and defeat states where appropriate. Add guard, jump and attack variants for the knight. The knight also has six slash directions, a separate Jab and airborne variants. Preserve the final attack pose and the visible trail through the configured linger and fade.
- For the Penitent, keep a four-limbed gait, a forward leap and an eased landing or shield impact. For Amphisbaena, keep the two independent heads readable during the bite. The separate Drake has a single head, animated wings, four legs and articulate tail; its Strike clip has an identifiable windup/contact/recovery. The small black demon is a hunched, red-eyed creature with a quick reaching hand strike.
- Record material response alongside color. The hand-authored specular route uses red for reflection strength, green for gloss, blue for material tint and alpha for coverage. The model-based bakes can instead encode camera-space normals in red and green, with material information in blue. `abbey.gd` and `lantern.gdshader` select and decode the appropriate format. Keep the pigment and data maps registered and leave moving highlights to the lighting shader.
- Use a renderer-backed check for transparent coverage, sprite alignment, motion and lighting. Headless checks can validate metadata and state but cannot establish that the visual result is correct.

## Rebuild and verification

Run commands from the repository root with Godot 4.8 available on PATH. The bake commands overwrite generated files. Preserve the source and inspect the resulting diff before committing.

The knight's pixel plates can be rebuilt with `godot --path abbey4 --script res://tools/iron.gd`. The Penitent bake requires a working renderer and its source GLB, using `godot --path abbey4 --script res://tools/bake_penitent.gd`. The original Amphisbaena sprite capture tool is available in Git history.

`godot --path abbey4 --headless --script res://tools/bake_specular.gd -- knight` is the older image-based specular generator. Its outputs overwrite the selected map, so check the asset's current authoring route before using it. Import new assets with `godot --path abbey4 --headless --import`, then play and inspect the relevant clips. `tools/dragon.gd`, `tools/attack_hold.gd`, `tools/lighting_render_test.gd` and `tools/zoom.gd` provide targeted regression checks.

## Registration and review

| Output | Check before accepting the bake |
| --- | --- |
| Color atlas | Transparent padding surrounds every pose. The silhouette stays clear at gameplay scale and contains no detached pixels. |
| Surface atlas | Pixel coverage and cell placement match the color atlas. The decoded normal or gloss response follows the intended material under a moving lantern. |
| Metadata | Clip offsets, frame counts, direction counts, cell rectangles and anchors match the generated sheets. Verify the wrap from the last direction to the first. |
| Trail atlas | Each trail uses the corresponding attack cell and anchor. The full-extension frame, contact samples and fade agree with the gameplay attack. |
| Source | The editable mesh, rig or pixel-generation script remains available. Record the command and source version used to rebuild the output. |

Review the front, back, left, right and diagonal poses first, then inspect every heading in motion. Compare the feet in idle, walk and attack. For the knight, check the right-hand sword and left-hand shield in the upper diagonal views, and compare the shield position on the ground and in the air. For the Penitent, inspect the four-limbed gait, forward leap and landing against the shield.

The baked Penitent uses an orthographic Godot capture with separate color and surface passes. The knight's pixel plates are authored in `iron.gd`. These routes have different inputs and rebuild commands. Keep source and generated files together when changing a pose. After an import, inspect the atlas in the running game with the lantern moving across the sprite and with CRT both on and off. The recovered enemy graphical audit `tools/recovered_enemy_render.gd` captures actual registered material and scene-lit poses for both enemies in all eight headings via the real renderer. Optional `-- --preview` saves native gameplay crops and screenshots to a temporary directory.

Enemy lighting now also bakes the original animated model geometry into a compact native 3D occupancy atlas. See [enemy shadow geometry](../asset_sources/enemy_shadows/README.md) for reproduction and validation.

## Modular knight

Open Game Demo, start or load a run and choose Escape → Navigation → Sprite Studio. Choose a clip and heading or enable Auto turn. Drag the timeline to inspect one frame. Select None for the helmet to expose hair and beard. Choose Loincloth, no armor, no surcoat and empty hands to inspect the base. The last color button on each row opens the full picker. The editor only reads a detached snapshot of current appearance and equipment. Test opens a plain grey isolated movement area with the assembled rig; Return to Studio or Escape preserves the edited preview, and Return to game resumes the exact previously paused stage. No inventory, appearance or saved run is edited. The male rig supports live motion, attack/alternate, guard and jump; the female rig supports Idle, Walk, Pray and Sit; the elderly rig supports Idle, Walk and Sit. In civilian Sit both knees and heels are folded, the cloth settles over the thighs and the hands lie together on the lap. The elderly spine remains stooped and the walking cane is visually stowed. Both poses use the existing fixed ground pivot in every heading. Its standing/walking hips and torso are four additional native texels lower; the shortened leg volume remains under the skirt with the original ground anchor, head, sleeve size and native texel pitch. Across all eight headings the female crown sits about five texels below the unhelmeted male. The rear-diagonal bodice narrows by one native texel on the trailing back edge; straight north and front/profile plates retain their width. The selected animation, turntable angle and manual arm lifts are preview controls only.

The shared joint definitions in `iron_rig.gd` drive the legacy bake and the live renderer. `wardrobe.gd` packs independent cropped part frames and material masks into in-memory sheets on demand. A single current image pair is composed at the shared boot pivot. Changing equipment or dye never writes a combination sheet. A held torch caches six separate native flame versions per pose, using the same brighter 11×16 wall-flame atlas and independent 14 FPS clock as mounted torches. One-texel embers are separate particles, not baked into body or flame frames. `torch_flame.gd` also contains compact attack-head pixel plates and eight native motion-tail patterns. Their six tick variants composite with the held part and its reserved emissive material; the ordinary slash is hidden only for torch attacks. Actual light is centered on the knight independent of the art. The northwest heater carry places its lining and grip five native pixels screen-left in Idle/Walk/Guard; the far anatomical right elbow is tucked behind the opaque chest. The NW-specific arm and shield cache entries are isolated from reflected northeast frames. The actual animated steel/head trajectory and native cached poses supply swept contact and trails.

The Armorer sells the new equipment. The Provisioner sells the torch. The spear is now fully usable one-handed; the greatsword remains archived for future development. Weapon-specific timings, reach, damage and conductive contact come from the live native rig and the shared blade rules. The wooden shield uses its own medium native guard arc with a 65-point barrier and quicker recovery; the buckler uses the narrow arc. The lantern can be worn as an accessory with a native back-mounted iron stem with a short forward curve and suspended pierced cage. [46 native inventory art cells (including currency and archived art)](item-icons.md) use the stable 32×32 atlas, independent of in-world equipment art, with a matching [runtime 32×32 crest projection for heraldic items](heraldic-inventory.md). Cower is a preview-only pose.

The near-side primary arm is foreground in E/NE and mirrored W/NW unplated surcoat poses, including weapon and spear butt without disturbing shield-specific depth. Profile spear tilt is shallow; northward walk adds a visible one-texel head bob, and dyed tunic folds no longer contain an unduly black slab. The six [new garments and independent headwear layers](clothing.md) rasterize joint-registered body, sleeves and head covering with matching material maps; armor and separate headgear are respected.

The modular wardrobe adds eight-heading native **Pray** and **Sit** sprites and nine-frame **SitDown** / **StandUp** transitions. `iron_rig.gd` defines a separate `REST_CLIPS` registry and explicit foreshortened joints keyed to the same fixed ground pivot; `wardrobe.gd` rasterizes its existing armor, clothing, headwear, hands and knees in their camera-appropriate depth order. Lower cloth rows drape on the bent lap. No static combat atlas is regenerated or scaled. Handheld gear is visually suppressed without changing equipment; the worn accessory lantern keeps its original torso/hip attachment. In Sprite Studio select these four motions. `tools/rest_poses_test.gd` checks directional native material coverage, exact reversed transition endpoints, distinct frames, anatomically short and nearly straight seated support-arm segments with a grounded palm, loadout preservation and actual Studio captures.
### Arms

`heraldry.gd` converts transparent artwork into a distressed 33 × 41 portrait, an 18 × 26 shield face, an 18 × 14 breast motif and an 18 × 18 back motif. The field dye comes from votes near the inner rim. The front panel clears the visor and ends at the belt. Both panels follow the ribcage. Only crest pigment gets two samples per axis per art pixel. The zoom pass restores this detail after lighting and checks the visible material for occlusion. The belt, fold shadows, shield rim and material response remain separate. The skirt and vent take cues from the [Codex Manesse tournament](https://commons.wikimedia.org/wiki/File:Codex_Manesse_052r_Walther_von_Klingen_(detail_2).jpg) and [Stothard’s drawing of Aymer de Valence](https://commons.wikimedia.org/wiki/File:Portrait_of_Aymer_de_Valence,_Earl_of_Pembroke_(4672099).jpg).

Run `tools/heraldry.gd` to check creator navigation, inventory art, layering and eight headings. Run `tools/studio_bridge.gd` for a native Studio roll, save, reload, tab captures and cancel check.

To refresh the native catalog, run `node --max-old-space-size=4096 heraldry-studio/tools/game-catalog.cjs` from the repository root, then `godot --headless --path abbey4 --script res://tools/bake_arms.gd` and `godot --headless --path abbey4 --script res://tools/bake_pixel_arms.gd`. Ship the compressed source catalog and native pages under `abbey4/art/heraldry/`. Keep source credits in the original manifests. The native atlas contains 232 patterns and 263 charges (including scope-hidden historical compatibility entries).

Run `godot --path abbey4 --fixed-fps 60 --script res://tools/wardrobe.gd` to capture the editor and eight-heading samples and check pose bounds.

The nasal helm uses a tapering skull and a narrow nose bar, following [Williams and Edge](https://gladius.revistas.csic.es/index.php/gladius/article/download/39/40/40). The cower uses the cheek-level fists and tucked elbows in the [England Boxing coaching handbook](https://www.englandboxing.org/wp-content/uploads/2026/02/EB_Boxing-Coaching-Handbook-Part-1_09_02_26.pdf#page=67). The shieldless weapon pose keeps the same joints.

The wardrobe test also compares helmet pixels with the source layer, checks both shield hands facing east and west, and compares pigment and material maps under an opaque surcoat. Right-hand west carries show the shield lining unless in the actual Guard clip; the resting west shield is shifted two native pixels screen-right and partially occluded behind the torso. Southwest and blocking west keep the torso-side rim visible. The manual arm-raise equipment pose does not lift heater shields overhead. The heraldry projection regression checks that both source coordinates advance at native texel centers without detached charge rows or any subdivided world crest pixels. Run `tools/studio_save.gd` and `tools/studio_combat.gd` with the renderer to test isolated Studio/preview return and unchanged save bytes, mirrored equipment, carried light, torch attacks and admin tools.

Run `tools/northwest_shield_test.gd`, `tools/held_torch_test.gd`, and `tools/randomizer_test.gd` headlessly for the northwest anatomical cover and hand-switch cache regression, native flame frame and stable light anchor, and the admin roll/persistence checks.

[Northwest shield turn samples](northwest-shield-views.png), [six shared wall and carried flame frames with sampled embers](held-torch-frames.png), and [rolled character examples](admin-randomizer.png), and [torch attack poses](torch-attack-frames.png).

## Measured native pose and surface cache costs (Windows Godot 4.8)

The modular Wardrobe retains its bounded 384-page/32-MiB shared pigment/material part cache. Appearance and material signature snapshots are deep copies; their exact serialized bytes are recomputed only on actual gear, dye or palette changes. The pose signature field order, animation timing, native material/crest coverage and shield/weapon depth rules are unchanged. The doubled crest diagnostic image is still available for regression checks, but the now-unused diagnostic GPU texture is not created or uploaded.

All surface actors now store their native crop, not a redundant 2x nearest-neighbor copy. Both are exactly equivalent when displayed at the established integer pitch, and the world-map knight uses the native texture Wardrobe already updates. Camp/menu compositors still receive their existing doubled image interface. Outdoor rig shadow keys use lossless structural arrays referencing immutable prior pose signatures, preserving previous-pose, jump-height and solar-slot cache identity without converting hundreds of appearance/material bytes to decimal strings each draw. Atlas projection, lighting and collision are unchanged.

Run `godot --headless --path abbey4 --script res://tools/native_pose_cache_test.gd -- --profile` for full paired same-process A/B timing (routine test uses shorter loops and identical correctness checks). The representative run alternated baseline/current samples over eight varied human, canine and skeletal Wardrobes:

| CPU operation / sample size | Before median | After median |
| --- | ---: | ---: |
| 12,000 unchanged pose calls | 826.25 ms | 242.70 ms |
| 256 warm composed native poses | 590.97 ms | 542.46 ms |
| 12,000 solar shadow cache lookups | 6,472.20 ms | 41.33 ms |
| 768 surface crop and texture creations | 1,496.05 ms | 246.69 ms |

For 64 real surface actor poses, logical RGBA texture payload fell from 764,112 to 191,028 bytes (exactly 75% less); the unused crest GPU resource previously had a logical 373,248-byte payload per Wardrobe. CPU timings come from paired headless measurements on the user's Windows machine, not promises of final GPU frame rate. The new audit compares native pigment, spec/material, depth and diagnostic crest pixels across 384 mixed poses, verifies direct in-place material/appearance invalidation, previous exact-pose solar key reuse, and compares actual cached resident/follower textures and ground offsets with the old nearest-resampled output.

Remaining larger opportunity: actual 23-resident Town stress still has 22.18 ms median and 48.67 ms maximum cold knight-pose construction, with 21.61 ms Town update p95 under the concurrent test environment. Village p95 was 9.02 ms. Existing final-pose and part caches remain bounded. Full immutable composite caching or time-sliced/worker preparation could mitigate first-seen pose stalls but requires precise ownership/invalidation, contact/depth/material metadata preservation, thread-safe Image staging, and careful memory sizing; this broader restructuring is not included in the conservative optimization pass.
