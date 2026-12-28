# Native serpent family

Three separately editable animated models, built from original procedural swept meshes (not resized existing dragons or flat sprite rotations):

* **Giant Snake**: long sinuous tapered body, dark olive dorsal pattern, ochre belly scutes, wedge skull, amber eyes and articulated lower jaw. Low slither, then cobra-like raised neck and forward bite. The tail stays planted while the front body arches.
* **Two-Legged Snake**: the same body scale with a wider shoulder/trunk, compact horned dragon-like head and two jointed clawed forelimbs. Forepaws plant and alternate while slithering, brace or lift under the raised neck; there are no hind legs.
* **Winged Snake**: slender serpent with two folded rust-brown, jointed bat-like membranes and actual spars. Wings flare and broaden during the bite preparation, then fold back during recovery without changing attachment or topology. The closed wings follow the curved upper flank as a nearly flush finger bundle; the web is geometrically tucked below it rather than visibly spread. No membrane texels remain visible in any Idle or Walk pose or at either endpoint of the strike.

The ground projection is the game-aligned orthographic east convention (x, y-z). World units are twice the authored native sprite texel scale. The mid-body planar anchor remains stable. Fixed arc-length tangent integration drives slithering and the pitch curve raises the front neck without stretching. The posterior now has 18 additional rings and a smooth 95% arc-step extension tapered out before the pivot, for a 40% total body-length increase (roughly 54→75 native texels). The original forward body, head, legs, raised neck and fully spread wing coordinates remain unchanged. The tail has its own longer slither wave and remains grounded; no global sprite resizing is used. The skull and jaw dimensions remain constant, with real articulation. All three are chest-height at full raise: original raised-neck/head height preserved. The bite contact is phase .5 (Strike frame 8); maximum jaw gape frame 7, raised anticipation frames 3-6, recoil/recovery 9-15; wing flares 2-8 then folds.

### Slither and wing refinement

Real lateral undulation uses a continuous bending wave that travels from the leading head toward the tail, with each following segment approximately retracing its path; see Fu et al., *Journal of Experimental Biology* 222 (2019), [doi:10.1242/jeb.185991](https://doi.org/10.1242/jeb.185991), especially the measured lateral velocity/yaw kymographs and supplemental movement video. We reversed the previous tail-to-head traveling phase, approximate physical arc-length phase through the lengthened posterior, and damped the tangent amplitude toward the leading crown. The four species use the same approximately 1.58-second cycle in game and Studio instead of the previous 0.84–0.87 seconds, without reducing chase velocity, damage or bite timing. The offline geometric audit verifies head-to-tail phase slope (+0.212 vs former −0.225 radians/ring), max/p95 frame displacement 4.87/4.27 native texels vs 5.87/5.26, and only 0.24-texel variation in projected centerline arc length. The 12-frame pose count stays compatible with existing shadow slots.

The deployed wing fan is centered on the upright/lateral plane perpendicular to the actual heading, not the current flexed trunk tangent. Each paired membrane spans 20.43 native texels laterally and only 5.30 in longitudinal depth (slight physical cupping); both have identical forward and vertical coordinates at full flare. This produces bilateral horizontal wings facing south and anatomically foreshortened profile views. The original flank-following tucked geometry and exact zero-visible-membrane rule remain for locomotion. Run `blender -b --python asset_sources/snakes/audit_motion.py -- /tmp/serpent-motion-audit` for direct geometry assertions; the actual production art audit separately checks visible membrane category, native coverage, masks and front/back vs profile area.

Each creature uses eight directions E, SE, S, SW, W, NW, N, NE, with 50 animation poses and 400 directional frames:

| Clip | Poses |
|---|---:|
| Idle | 8 |
| Walk | 12 |
| Strike | 16 |
| Recoil | 6 |
| Fall | 8 |

## Build

Run from the root with Blender 5.3 or 4.3.2 (adjust installed path; use its NumPy):

```powershell
$shadow = Join-Path $env:TEMP 'knightgame-serpent-shadows'
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python-exit-code 1 --python asset_sources/snakes/bake.py -- $shadow
godot --headless --editor --path abbey4 --import
godot --headless --path abbey4 --script res://tools/bake_snake_masks.gd
godot --headless --path abbey4 --script res://tools/snake_art_test.gd
```

Optional `--species giant_snake` (or either other ID) rebuilds one species, including separate audit. `--preview-only` produces internal turnaround QA sheets in the provided output directory, not production sprites. Each .blend retains actual fixed-topology editable shape keys, physical materials and timeline markers. Each .tres contains clip spans, per-pose trimmed rectangles, and registered ground anchors. The code rasterizes at native pitch with 2x coverage sampling, stepped form lighting, muted colors and stable ordered dithering, **without black outlines**. Lossless packing trims only transparent space, with two native texels of clear padding around every box. The three RGBA planes have identical alpha; raw categorical material page R contains indices 1 scales, 2 eye/socket, 3 underside/mouth, 4 teeth/claws/horn, 5 wing membrane. The matching material page encodes projected normals and gloss. The baked alpha hit masks are exact imported texture alpha and avoid runtime setup stalls.

The offline raw shadows use the same actual posed triangles as the sprite, rotated canonical east. Per species the requested output directory contains `{id}_tiles.bin` (50 sequential 48x48 RGBA byte tiles, 460,800 bytes) and `{id}_bounds.json` (50 bounds in x/y/z, cell=4, zmin=-16). Each texel stores 32 vertical-occupancy bits, little-endian RGBA; xy spans -96..96 and z -16..112. These are inputs to the shared runtime enemy-shadow resource; never import the raw bytes as normal color PNG. They can be regenerated independently from the editable source.

## Audit

Exact baked contact-sheet evidence: the `*_turnaround.png` files show Idle, Walk, raised anticipation, bite, recovery and settled Fall in all eight headings; `*_motion.png` files retain every frame in the east/SE/S headings at native scale. They are drawn from the actual atlas cells, not artist mockups. Reviewed entire motion paths, the body/ground/arm/membrane continuity and all eight directional silhouettes; independent critic passed; one internal iteration refined small head/foreclaw proportions and broadened the edge-on wing flare. For the longer posterior, the conservative raster safety cell is now 112x112, anchor 56,63, with no native scale change. Trimmed cells still register to the identical physical body pivot.

- Final revised native raster: 400 frames per species; actual vertex-to-sprite bounds max/median native errors 2.043/.667, 2.043/.662 and 2.043/.672. No clipping or remaining disconnected raster components; each species removes at most one isolated subpixel fleck per frame.
- Packed atlas sizes 768x1129, 768x1200 and 768x1190, eliminating 82.72%, 81.63% and 81.79% of the larger padded safety atlas texels. All 400 frames in all three planes per creature were reconstructed byte-for-byte against the original native safety cell.
- Actual headless Game Flow / Dungeon arena painting resource loader and imported native asset/mask audit: 115 checks, zero failures, including axial tail extent behind the unchanged body pivot and exact wing membrane visibility throughout locomotion. Existing enemy profiles, game attack reach and movement behavior remain unchanged. Native contact sheets are separate from actual in-game screenshots.

## Physical outdoor solar stamp data

Rebuild the four species' signed native 3D surface point bank from the same
canonical Blender mesh poses and packing order as the existing color atlases:

```sh
blender -b --python asset_sources/snakes/bake_solar_points.py -- /tmp/serpent-solar
godot --headless --path abbey4 --script res://tools/pack_snake_solar_points.gd -- /tmp/serpent-solar
```

The generated compressed `abbey4/art/snake_solar_points.res` stores 50 frames
per species, in canonical east-facing native coordinates; runtime rotates and
projects geometric height into the common sun-shadow mask. Existing color
atlases and dungeon lamp-shadow voxels are not overwritten.

### Articulated terminal poses (2026-12-28)

The serpents' Fall actions are individually staged. The giant snake snaps its
neck back, sends a fading lateral contraction through the tail, and relaxes
into a loose curl; the two-legged variant loses one forelimb before the other,
drags both paws, then lowers its muzzle. The winged variant makes one
asymmetric frantic wingbeat before both spars droop onto the floor, still
partially spread. The king cobra first spreads its hood in a last high arch,
then folds the cervical ribs as the head and tail settle separately. Eyes
narrow and jaws relax late. These are separate jointed curves, not transformed
living images. The final two frames are held on the same native pivot.

The motion uses the measured cervical-to-posterior deformation wave in
[Fu et al. (2019), *Journal of Experimental Biology*](https://doi.org/10.1242/jeb.185991)
and the staged mass/appendage follow-through principle described in the
[Game Animator's guide to overlapping action](https://www.gameanim.com/2019/05/15/the-12-principles-of-animation-in-video-games/).

Rebuild only Fall without touching the 336 approved living cells per species:

    blender -b --python asset_sources/snakes/rebake_falls.py -- /tmp/serpent-fall
    blender -b --python asset_sources/snakes/bake_solar_points.py -- /tmp/serpent-solar
    godot --headless --path abbey4 --script res://tools/pack_snake_solar_points.gd -- /tmp/serpent-solar --fall-only
    godot --headless --editor --path abbey4 --import
    godot --headless --path abbey4 --script res://tools/bake_snake_masks.gd
    godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- asset_sources/enemy_shadows/reptile_fall_manifest.json
    godot --headless --path abbey4 --script res://tools/reptile_fall_test.gd

The manifest also includes the Basilisk's matching eight replacement caster
frames. Its model-specific Fall rebake is asset_sources/basilisk/rebake_fall.py;
follow it with receiver_depth.py and the mask baker's --basilisk-only
option. The Basilisk reacts with a wing flare, buckles one leg, drops its
chest, and then drapes the neck, bill, tongue and wings near the floor. All
native pigment/material/alpha, registered geometry, source timeline and
actual Studio views describe the same poses. The original 168 living solar
surface-point frames and all 210 living lamp caster tiles across the five
families are unchanged.
