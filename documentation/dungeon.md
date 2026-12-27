# Dungeon

## Procedural expedition

[Playable Demo](playable-demo.md) generates nine persistent floors and loads Boss-1 as its tenth floor through the same shared scene and layout adapter. Newly visited floors use seeded irregular branching footprints; previously saved floors retain their exact prior geometry. See [dungeon progression](dungeon-progression.md#irregular-branching-generation) for the new wall, portal, and special-room rules. It shares the arena renderer, collision and actor code while supplying its own footprints, state and encounters. The sections below describe the original developer arena fixture; the campaign now derives Boss-1 from that arena's recognizable chamber and corridor geometry.

The procedural expedition projects all four sides of solid walls outward from the knight. The existing brick courses widen with height and disappear into darkness overhead. Floor entrances and exits retain their original interaction points and colliders, but now appear as ascending and descending stairways rather than repeated metal grilles. Their weathered stone archivolts and raised ascending treads occupy the same projected wall plane as the surrounding bricks, with separately registered native pigment and wall relief. The descending flight begins on the ground, its darkening tread ends joining the lightless wall aperture; actor shadows and projected foreground walls are drawn above it. The Boss-1 exit retains a visible locked iron grille until the actual boss defeat, then the static paired masonry pages refresh once to reveal the open descent. The ascending flight now has clearly differentiated foreshortened treads, lit stone nosings and darker vertical risers, receding behind the side embrasure into blackness. The three themes have distinct native contours: upper rounded dressed-stone arches, middle pointed catacomb arches and rough irregular cavern mouths; the authored Boss-1 grille retains its original upper style. On new floors a stair can attach to any cardinal long exterior wall face, with its normal translating/rotating the approach and descending ground tread correctly. The existing south crop remains authoritative there; both pigment and material on the other faces select an alpha-masked native patch by exact wall ID, inward face normal and along-wall coordinate, otherwise sampling the unchanged masonry strip. The bake is reproducible with `python asset_sources/dungeon_stairs/bake.py`. Horizontal walls south of the knight cover any portion of the knight or equipment crossing their near face. Approaching from below leaves ten extra native pixels of clearance. Side approaches and the north ends of vertical walls leave five. The top edge of a horizontal wall retains its original collision radius. The exit guide uses the same padded geometry as movement. Narrow gaps prioritize physical collision over this extra space. The buffer leaves enemy movement, shadow rays and interaction points unchanged. See [lighting](lighting.md) for projection, shadows and optional light openings.

Generated arched doorways have a rectangular opening 112 world units high (up to five per layout). Above the opening the wall continues in the same brick courses as the adjoining masonry. The lintel can hide the knight while leaving the passage open to movement, attacks and light below it. The procedural dungeon also includes 28 directionally lit physical props on the first floor and 24 on later floors, plus optional Admin spawns, with destructible loot containers and indestructible braziers. See [dungeon props](dungeon-props.md) for assets, lighting, placement and destruction.

## Boss-1 authored floor

The bespoke layout lives in [boss_one_layout.gd](../abbey4/expedition/boss_one_layout.gd). It retains the southern fighting rooms, constricted north passage, 3D-projected perimeter walls and fixed gates, camp, existing fixture identities, chest and destructibles. The old Regent placement is disabled; its art, geometry and code remain in the standalone arena and the former room footprint is navigable. The north ossuary's single authored Basilisk encounter uses its original stable ID and scaled native animation, shadow and hit masks; three pre-lit arena braziers fit the ordinary fixture budget. On first entry to the ossuary a checkpointed visual-only introduction pans and zooms, reveals the Basilisk with an authored roof shaft, plays its threatening native strike, restores the normal camera and fades in its boss bar. The north gate is locked until the Basilisk itself is dead; other actors neither unlock it nor block it after boss defeat. New deaths use one deterministic corpse reward; previously recorded rewards and claims remain unchanged. No procedural placement stream is consumed for this floor. Floor 9 leads to Boss-1 and Boss-1 leads back to Floor 9; only its unlocked terminal gate marks descent complete. Previously visited procedural floors retain their saved layouts; new or explicitly regenerated floors may use the versioned cardinal stairway placement. The internal direct arena scene is retained only for automated combat/art regression. Boss-1 uses the exact same perspective projection and material pipeline as the procedural monastery. The matched-distance material and collision regression `boss_wall_projection_test.gd` verifies opposite approaches and a Boss-1 corridor.

## Current construction (developer fixture)

The `abbey4` dungeon is a single 2D world drawn procedurally. `abbey4/abbey.gd` holds the authoritative `BOUNDS`, `WALLS`, `ROCKS`, `FIRES`, spawn waves and movement queries. Coordinates are in world units, with north toward negative Y. `north.gd` supplies the northern voids and the Regent's bone collision shapes. The layout is hand placed, while much of the surface detail is seeded.

The starting position is near (806, 328) in the central area. Side rooms and breaches are formed by rectangular wall footprints and boulders. The player can follow the central passage north into a larger chamber. The Regent is centered at (824, -1100), with room to walk around it and into open portions of the ribs. The low bones stop movement using capsules in floor coordinates. Higher parts of the silhouette can overhang the player.

The playable bounds are `Rect2(52, -1924, 1624, 2434)`. `North.VOID` excludes space on either side of the northern passage. The exact footprints in the code are the source of truth for changes.

## Drawing and materials

| File | Responsibility |
| --- | --- |
| `paving.gd` | Draws flagstones, the central runner, inlays, circular motifs and northern paving. Records the plane of each slab in a registered relief buffer and stores persistent blood marks. |
| `masonry.gd` | Draws walls and boulders into pigment and relief pages. Each piece has a crop and world bounds for sorting, visibility and light blocking. |
| `weathering.gd` | Uses a position-dependent seeded random stream for chips, cracks, grit, moss, roots, plants, vines, webs and sparse puddles. Puddles register a reflective surface in the relief data. |
| `weather.gdshader` | Builds the shared weather field for uneven surface response. The lighting pass applies it to suitable surfaces. |
| `painting.gd` | Composes the world, actors, fire, shadow disks and the Regent. It keeps foreground walls and bones in front of the knight and sorts other objects by ground position. |
| `regent_fade.gd` | Samples the Regent silhouette against the knight and smoothly adjusts the whole sprite's opacity when they overlap. |
| `lantern.gdshader` | Reads wall, rock and floor material data and evaluates light, visibility, relief and reflections. |

Pigment and relief are drawn on matching coordinates. The paving records each slab separately so its shine follows the joints. Walls carry height and blocker identity, while boulders have faceted relief. The shader uses the same footprints to test visibility. A small set of light samples produces a feathered shadow edge. The moving lantern affects both direct light and reflections.

The pause menu's Wear slider controls the density and strength of weathering. At zero, ordinary procedural dirt, plants and sparse puddles disappear. Intentional dispersed roof-fissure puddles on generated floor one and their per-patch feathered local Wear boost remain, as do the base architecture and intentional inlays. Use the same seed and world position for repeatable changes.

Wet ground reacts to actual grounded movement: water geometry and wet blood marks are indexed in world space, avoiding false splashes on dry inlays or dried stains. The knight and enemies emit short, directional ripples and a few native-pixel droplets on footsteps; water spreads faster, blood is more viscous. The lighting shader perturbs only the matching liquid material and preserves the paired material buffer; effects expire without adding persistent stains. The deterministic headless and rendered test is `res://tools/puddle_footsteps_test.gd`.

On the first three dungeon floors only, an enemy death leaves a tiny, irregular, dark ground trace. On later visits, that trace gains the same four native fly particles as Stinky. The renderer reconstructs the exact location from the existing death/loot ledgers (including no-loot deaths), seeds the fly pattern independently, and culls it using the ordinary floor visibility and depth passes. A fresh death has no flies until floor reconstruction. Collecting loot, saving, or re-entering never adds extra loot, enemies, lights, collision, or any separate saved particle record. Wilderness arenas and floors four through Boss-1 have no death trace or flies.

## Collision, visibility and navigation

- `_resolve` clamps positions to the world, pushes actors out of walls, rocks and other obstacles, and applies the Regent's low-bone capsules. `_push_box` resolves rounded corners for a circular actor.
- `_clear_path` checks the same obstacles for line of sight and swept actor clearance. `North.blocks` handles the Regent's bones.
- `_navigation_grid` builds an `AStarGrid2D` with eight-unit cells for actor radii 13 and 18. Diagonal movement cannot cut through blocked corners. `_approach` uses direct paths where clear and routes around obstacles otherwise.
- `_update_cover` blends wall and rock opacity as the player passes behind them. Walls remain opaque from the south. The render and light passes use the cover values together.
- The Regent uses low-bone capsules for collision and its full painted silhouette for draw order. Empty gaps in the sprite remain visible.

## Extending the dungeon

1. Add or adjust footprints in `abbey.gd` and check that routes, spawn locations and room exits remain passable for both actor sizes. Keep `north.gd`'s voids and bone capsules aligned with the painted scene.
2. Keep the shader arrays in `lantern.gdshader` and the blocker indices in `masonry.gd` synchronized with the footprint counts. The current shader reserves 15 wall entries, 11 rock entries and 26 cover values. Changing the counts requires reviewing index offsets and loop bounds too.
3. Generate new surface details from local seeds and preserve the common pixel grid. Give new materials matching relief and reflectance data, including recessed joints and matte wear. Do not scatter bright decorations independently of the light.
4. Check draw ordering from both sides, occlusion at corners and zoom levels, the Wear slider at zero and maximum, and routing through all passages. Render tests need a real renderer.

## Checks

From the repository root, `godot --path abbey4 --headless --fixed-fps 60 --script res://tools/passages.gd` checks passages, routes, cover fades and exploration state. `tools/lighting_render_test.gd` and `tools/zoom.gd` exercise rendered lighting and zoom behavior. Run those with a working renderer and inspect the scene visually when changing surfaces or draw order.

`tools/floor_loading_test.gd` also times cold enemy navigation setup for the small demon, bandit and drake radii and checks every prewarmed cell against the full collision solver. This keeps the current spawn-time prewarm contract visible while profiling later transition changes.

## Adding a room or obstacle

1. Sketch the intended route and the space reserved for the knight and both enemy radii. Place wall and rock footprints in world coordinates. Check neighboring passages and the northern void boundaries before changing decorative geometry.
2. Update the drawing and relief registration together. A wall's visible face can extend above its footprint. Keep its lighting blocker identity and the cover index aligned with the footprint arrays.
3. Regenerate navigation through the existing startup path. Check a small enemy and the dragon on both sides of each new corner. Test direct pursuit and the detour around the obstacle.
4. Inspect the room at the default distance and at wide zoom. Approach walls from the north and south, then walk behind the Regent's open ribs. Verify the cover fade, the silhouette and the low-bone collision independently.
5. Compare the room with Wear at zero and at its normal setting. Surface defects should repeat from their seed and follow the material. They should not become collision obstacles unless explicitly represented in the world geometry.
