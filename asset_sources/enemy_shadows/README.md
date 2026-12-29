# Geometry-driven enemy shadows

The 2D game uses original animated 3D meshes, not a circular shadow proxy. The bake packs 338 living poses from the Penitent, Cantor, Amphisbaena and Drake into one linear RGBA8 occupancy atlas; the small black demon intentionally uses a cylinder. Each texel represents a 4×4 world-unit floor column with 32 vertical bits (4 world units per bit, from −16 to 112). Thin two-sided surface geometry, wings, horns, tail, limbs and gaps are retained. The pixel pitch remains two world units per drawn sprite texel.

Original sources:
- Penitent: `asset_sources/assets/penitent.glb`, the exact current procedural `bake_penitent.gd` pose function.
- Cantor, Amphisbaena: the original GLBs and procedural pose program from commit `4e08491`, under `abbey3d/assets/` and `abbey3d/workshop/poses.gd`. Skinning is evaluated directly from original per-vertex bone indices, weights, bind poses and animated skeleton transforms, even in a headless run.
- Drake: `asset_sources/workshop/Drake Animated.blend` and its reproducible `drake_animated.py` geometry, including the tightly tucked Gathered wing shape keys; the membranes become zero-area seams at rest. The GLB is exported with those tracks; for shadow extraction use the direct native triangle stream so all shape-key morphs match the sprite rasterizer exactly.

Rebuild (PowerShell from repo root; use actual installed Godot and Blender Python paths):
```powershell
$work = Join-Path $env:TEMP 'knightgame-shadow-source'
New-Item -ItemType Directory -Force $work | Out-Null
git archive --format=zip -o (Join-Path $work 'models.zip') 4e08491 abbey3d/assets/cantor.glb abbey3d/assets/amphisbaena.glb
Expand-Archive (Join-Path $work 'models.zip') $work -Force
godot --headless --path abbey4 --script res://tools/extract_enemy_shadow_geometry.gd -- "$work/abbey3d/assets" $work --skip-drake
blender -b --python asset_sources/workshop/drake_animated.py -- --shadow-only "$work/drake.bin"
python asset_sources/enemy_shadows/bake_voxels.py -- $work
godot --headless --path abbey4 --script res://tools/pack_enemy_shadow_voxels.gd -- $work
```

NumPy is required (Blender's bundled Python works). The intermediate triangle streams and byte atlas stay in the temporary directory; the single `abbey4/art/enemy_shadow_voxels.res` is a lossless compressed native resource, with the per-frame transformed bounds and texture bytes. No texture importer can alter alpha or convert stored mask bytes. The bake checks all eight headings against registered sprite frame bounds (2,704 projections), with subpixel median error for each species. No model or sprite atlas is overwritten. For a scoped dragon update, extract the archive rig with `--dragon-only`, extract the Drake with the Blender command above, and run `bake_voxels.py -- $work --dragon-tiles` to emit separate `dragon_voxels.bin`, `drake_voxels.bin` and JSON metadata. Each tile is 48x48 RGBA8 row-major, 9216 bytes, in original pose order; the JSON `first` is subset-relative, so use the existing global atlas offsets during merging. The two-headed morph and its pelvis-attached pose are shared between `tools/bake_amphisbaena.gd` and `tools/extract_enemy_shadow_geometry.gd`; the shadow extractor skips the now-degenerate membrane triangles at full fold. When crossing graphics drivers, preserve the approved non-wing pixels via `asset_sources/workshop/preserve_amphisbaena_pixels.py APPROVED_STEM BASELINE_STEM REVISED_STEM` after rendering the archived pre-refinement pose/bake scripts (commit `3cb91d3`) and the revised bake on the same renderer. Each stem is a copy of the aligned `.tres`, `.png` and `_spec.png` atlases, independent of atlas packing. The comparison preserves approved pixels where the baseline and revised geometry agree and all approved fully-flared cells; it does not change the new geometry coverage.

Runtime: `painting.enemy_shadow_pose` selects the exact existing sprite frame and discrete heading. `abbey.gd` binds it to the same material receiver slot with the snapped ground anchor. The shader traces the finite source-to-receiver ray through transformed 3D columns, using a conservative triangle-sampled surface voxel approximation at two native texels. Each column covers the entire traversed height interval; legs and wings therefore do not become an artificial solid hull. No new 3D viewport or light is created. The existing physical light sources and wall/prop occlusion remain in charge.

The production geometry never uses the old rounded analytic proxy. Zero-index legacy synthetic rays remain solely for compatibility proof fixtures; native mesh models bind positive voxel IDs; the small demon and legacy fixed skeleton use cylinder IDs, and modular humans/skeletons retain articulated shadow shapes. Dead slots are inactive. Actual GPU validation: `tools/enemy_shadow_voxel_test.gd` compares 54 rendered 32×32 model-shadow projections with independent dense CPU ray sampling and exact occupied-voxel-box checks for grazing disagreements. `tools/enemy_shadow_gameplay.gd -- --preview` captures the actual game framebuffer with and without enemy shadows. The headless `tools/enemy_shadow_binding_test.gd` verifies pose/heading binding and slot lifecycle.

## Extended native bestiary

`bestiary_manifest.json` lists the exact canonical 48×48 RGBA8 pose streams: row-major grids, one 32-bit little-endian vertical occupancy mask per horizontal 4-world-unit cell, x/y in -96..96 and z in -16..112. The original, unchanged Penitent/Cantor blocks remain at frames 0..179; the edited Amphisbaena and Drake retain their original frame ranges 180..271 and 272..337. The appended ten initial families use frames 338..807; King Cobra is appended at 808..857, the bee swarm at 858..917, and the two 56-frame canine motion extensions at 918..973 and 974..1029, giving 1,030 canonical tiles overall. The latter are separate shadow model keys, so the existing 44-frame wolf and dog entries and all their old indices remain unchanged. The longer snakes, upward-tusk boar, rearing bear and tighter folded dragons replace existing frames at their original indices. Fur-color variants share the base canine geometry and native pose indices.

After authoring/rebaking the source model tile streams, run from the project checkout with the same Godot version used for the other bake tools:

```powershell
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- "C:/path/to/knightgame/asset_sources/enemy_shadows/bestiary_manifest.json"
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/bake_enemy_masks.gd -- --bestiary-only
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd
```

The append operation rejects incompatible replacement counts and verifies the unrelated original tile bytes before saving the native resource. The preview bake uses only the actual Idle atlas crops, never scales them, and preserves each ground pivot; identical bat-cloud direction rectangles are stored only once.

## Ambient idle extensions

Pack the prey and predator action manifests in the following order after the corresponding native pigment, material and hit-mask assets have been baked:

```bash
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- "$PWD/asset_sources/passive_wildlife/shadow-manifest.json"
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- "$PWD/asset_sources/animal_idles/shadow_manifest.json"
```

The revised hare replaces its 18 canonical tiles in place; the existing doe and stag frames are unchanged. The separate `*_idle` model banks add 132 frames at the tail of the shared atlas, yielding 1,234 canonical tiles with all earlier model IDs retained. `AmbientIdle.SHADOW_START` maps each native clip's atlas offset to its new local voxel bank, prior to the original wolf/dog extension mapping. The real runtime test `ambient_idle_test.gd` verifies every supported coat's actual rendered clip, eight headings and exact caster ID.

## Basilisk

The approved source supplies 50 canonical tiles in `asset_sources/basilisk/basilisk_tiles.bin`, with matching physical bounds. Pack using `godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- "$PWD/asset_sources/basilisk/shadow-manifest.json"`. This appends 50 tiles at 1,234–1,283 and preserves all 1,234 earlier canonical tiles byte-for-byte. The existing eight-heading rendering binds the exact native pose.

### Supplementary corporeal Fall casters

The original Amphisbaena retains its 92 live-pose slots and exact 1,472 directional live cells. Its original archived rig can be recovered with `git show 4e08491:abbey3d/assets/amphisbaena.glb > /tmp/amphisbaena.glb`. The Godot Compatibility bake `godot --path abbey4 --script res://tools/bake_amphisbaena.gd -- /tmp/amphisbaena.glb --fall-only` appends 12 articulated poses (sixteen headings), necks bending independently, legs folding, physical side roll and exact grounded final placement. Run it against the original pre-Fall atlas pages; the live cell placements and source pixels remain unchanged. The bake emits `amphisbaena-fall.bin` into the OS temporary directory, which `python asset_sources/enemy_shadows/pack_dragon_fall.py /tmp/amphisbaena-fall.bin` voxelizes. The combined death manifest appends each new caster ID without changing prior model IDs, and replaces only the eight revised Basilisk Fall slots (its earlier 42 poses remain exact).

Drake's supplemental Fall bank uses the recovered original procedural geometry with a divided neck, relaxed jaw, inward-folding then extended feet, uncurled tail and a complete gravity-settled side roll. Its 12 caster poses are independently appended as `drake_fall`; no original 66 live caster slots move. Rebuild on Blender 4.x by generating a compatible source with `blender -b --python asset_sources/workshop/dragon.py -- --blend-only /tmp/drake-native-source.blend` and then use `blender -b --python asset_sources/workshop/drake_animated.py -- --source-blend /tmp/drake-native-source.blend --fall-only /tmp/drake-fall.bin`. Voxelize using `python asset_sources/enemy_shadows/pack_dragon_fall.py /tmp/drake-fall.bin drake` and pack the combined death manifest. The Fall-only raster replaces the original 96 Fall cells, leaving the accepted 528 live rectangles and all pigment/material/palette bytes exact.

Death choreography revision: the combined `death_manifest.json` replaces the registered native Fall model ranges for the quadrupeds, snakes, passive wildlife, dragons, Basilisk and bat swarm. Counts, model IDs and live frame indices remain fixed; the canonical source streams preserve all live-pose geometry. The Amphisbaena Fall-only baker now accepts an atlas already containing Fall, retains precisely the 92 live pose rectangles, and overwrites just the death bank. In Drake's death, planted independent paw paths, neck flop, tail follow-through and reflexive wing flare precede the final folded grounded hold; the ordinary live wing fold/attack behavior is unchanged.

### Dog-Headed Chieftain

The editable procedural mesh bake in `asset_sources/dog_chieftain/bake.py` supplies 66 canonical half-scale voxel poses at slots 1482–1547. The actual renderer expands their physical ray space twofold for this actor only, preserving all 1,482 previously registered tiles. Native pigment, material, palette, height receiver and distinct body-contact mask align at the standard two-world-unit pitch. See the [Chieftain source guide](../dog_chieftain/README.md) for reproduction.
