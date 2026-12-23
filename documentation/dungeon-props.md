# Dungeon props

The Game Demo's procedural floors contain physical, destructible native-pixel props. New visits use [depth-specific environments](dungeon-progression.md): floors 1–3 use wood, storage and furniture; floors 4–6 use urns and stone coffins; floors 7–9 use sparse mineral outgrowths, silk cocoons and occasional explorer remains. Previously visited floors retain their precise legacy layout (the original first-floor showcase includes all 23 original families). **Wall-snapped solid prop placement is disabled** for now. Freestanding objects keep at least 16 world units from wall footprints; only torches remain mounted on walls. Existing cache and fixture IDs remain stable.

## Playing

- A strike intersecting a destructible prop's actual native sprite silhouette damages it. Walls and intervening physical props stop attacks. Ordinary single pieces break in one hit. Two-, three-, four-, and five-crate piles require 2, 3, 4 and 5 separate successful swings respectively; the three- and six-cask pyramids require 3 and 6. Repeated sampling of the same swing cannot spend another hit. A partial hit leaves the whole pile intact; the final hit shatters every component at once and drops component-scaled loot.
- Wood, ceramics and stone scatter chunks sampled directly from the struck sprite. Those chunks use the existing bouncing, collision-aware particle movement and settle as dry, native-pixel debris, not blood.
- Broken props shed their hitbox and lighting blocker immediately, and leave loot visible on the floor with a pulsating marker that is readable even when unlit. Approach and press **Left Ctrl** to collect all remaining stacks, or click an individual item in the exposed-marker tooltip. Partially searched drops retain the marker and exact remaining rewards across saves. Existing chests can still be opened directly with **Left Ctrl** or smashed. Intact searched chests remain physically present with an empty raised lid in the original orientation; they can be smashed afterward, but never reward loot twice. Smashed-before-search chests remain rubble. Braziers are solid, lightable and indestructible.
- Bonus rewards are seeded independently by run seed, floor and object ID, preserving the original placement and base loot. Chests add a bonus 75% of the time (68% of those rolls choose equipment); other breakables add one 14% of the time (27% equipment). Supplies include oil, potions and torches. Duplicate unique gear is converted to half-price gold instead of duplicating equipment.
- Destruction, partial hit counts and unclaimed/claimed loot survive floor travel and save/reload; prior saved opened chests remain opened.
- **Settings → Admin Commands → Spawn Destructibles** attempts an all-or-none batch of five randomly selected destructibles, placed across five randomly ordered rooms with wall, actor and existing-prop clearance and protected routes. The button is available on an active Game Demo dungeon floor, not the surface or launcher. Spawned IDs, positions, loot and durability persist. There are 48 active shadow slots; smashing props frees slots for later batches.

## Assets and material contract

- [Crate and barrel stack sheet](dungeon-props-stacks.png)
- [Furniture and spindle sheet](dungeon-props-furniture.png)
- [Closed and opened chest orientations](dungeon-props-open-chest.png)
- [Old AABB vs shape-matched shadows](dungeon-props-shadow-comparison.png)

The shadow comparison is a CPU rendering using actual native sprites and lighting approximations, not a live Godot screenshot. Earlier [lighting](dungeon-props-lighting.png) and [floor placement](dungeon-props-floor-one.png) studies document the previous 24-object pass.

Run `python asset_sources/dungeon_props/bake.py`, `python asset_sources/dungeon_props/bake_stacks.py` and `python asset_sources/dungeon_props/bake_furniture.py` from the repository root (requires NumPy and Pillow) to rebuild the paired sheets. Source models use a fixed oblique camera, rotate the geometry in eight directions, and resolve opaque surface texels directly. Horizontal cask cradles and supporting wedges take original design inspiration from [a real barrel pyramid with wood wedges](https://funkfactorybrewing.blogspot.com/2015/04/pyramid-technique-to-stacking-barrels.html) and [historical-style cask stands](https://sketchfab.com/3d-models/3d-medieval-barrels-low-poly-barrels-7d8db07c6bed4fe98b2840f0c3128a8b); no source asset is copied.

| Atlas | Rows and geometry |
|---|---|
| `props.png` + `props_material.png` | 512×512; eight 64×64 rows, ground anchor (32,48): crate, barrel, chest, broken furniture, urn, horizontal coffin, upright coffin, brazier |
| `stacks.png` + `stacks_material.png` | 768×672; seven 96×96 rows, ground anchor (48,72): two-, three-, five-crate, horizontal cask on trestles, six-cask pyramid, four-crate staggered pile and three-cask pyramid |
| `furniture.png` + `furniture_material.png` | 768×768; eight 96×96 rows, ground anchor (48,72): sideways perforated table, broken chair, fallen wardrobe, loom, broken bench, overturned stool, damaged bookstand, spinning wheel / spindle |
| `chest_open.png` + `chest_open_material.png` | 512×64; eight 64×64 open-chest facings on the original (32,48) anchor; regenerate with `bake_open_chest.py` |

All 192 original cells preserve the native pixel pitch (2 world units per texel), transparent background, matching binary pigment/material alpha and E, SE, S, SW, W, NW, N, NE columns. The three lower boxes in the four-crate pile share flush edges; the top box is offset (2,-2) and rotated 15° in local plan. Furnishings use realistic proportions; tall looms and wardrobes are larger than chairs/stools, with open frames, broken boards, physical gaps and varied silhouettes. Material RG encodes signed horizontal world normals; B encodes actual height / 128.

The paired `ink.gdshader` material pass packs the horizontal normal axes into two four-bit values in R, world-unit height into the low seven bits of G, and a one-bit owner bank into the high bit of G. B holds discrete owner tags (byte slots 20–43), for 48 live owner slots in two banks. The lantern shader decodes normal, height, owner and receiver coordinates, then applies directional incidence to the actual facets.

**The prop AABB is only a broad-phase reject and collision footprint, never the light-obscuring volume.** The shadow ray is inverse-projected into the object's rotated local coordinates. `prop_shadow_shapes.gdshaderinc` traces actual oriented cuboids, height-tapered boxes, circular frusta, chamfered coffin sections, narrow leg/beam capsules and separate component shapes. The thin legs of furniture and elevated bowls do not create a full opaque rectangle at the bottom; light passes through physically open spaces. All shapes feed the existing height-limited eight-sample area-light shadow system, including the brazier's own emitter support exception. The 27 local-space primitive lists (23 original kinds, one opened-chest shape and three deep props) are packed by `prop_shadow_data.gd` into an immutable RGBA float data texture; the shader iterates the actual primitive count rather than expanding every shape branch at every visibility call. This keeps Compatibility/OpenGL compilation tractable while preserving the original volumes.

## Placement, persistence and implementation

- `expedition/layout.gd` appends an independent deterministic placement stream after legacy generation, preserving room, rock, gate, enemy, cache and fixture records. Spawn positions are tested for projected footprint clearance, ordinary and padded player routes and reachable approaches. The rare legacy freestanding brazier with insufficient clearance is moved a minimum distance, with its stable fixture ID and matching emitter and interaction positions.
- `expedition/floor.gd` registers intact physical AABBs and shape-shadow data, resolves movement, applies one damage point per prop per swing and locally updates the affected enemy navigation cells after placement/removal. A stable live slot dictionary permits reusing released shader slots for new admin objects.
- `painting.gd` renders the actual native opaque silhouette as both pigment and material; the sweep checks that silhouette and newly swept sword, spear and mace movement; an interrupted mace recoil retires its remaining contacts before the prop pass. Fragments are cut from the same material-colored art and settle in dry persistent marks.
- `expedition/expedition.gd` stores broken and opened records separately and pays loot only once. Opened chests use the existing opened record; the raised lid and hollow shadow shape are derived at load. The existing run/save format is additive, including partial hits and admin-spawned records.

Blocker capacity: 15 walls, 11 boulders and up to 48 separate live prop owners (64–111). The three new deep prop shape rows use the same compact interpreter; the opened-chest row is unchanged. No new full rectangular shadow slab is introduced for a prop.

## Verification

- `godot --headless --path abbey4 --script res://tools/dungeon_prop_placement.gd` audits deterministic placement, wall clearance, exact original geometry, eight headings, padded player and enemy routes, loot and spread of spawned batches; optional `-- START COUNT` shards the matrix.
- `godot --headless --path abbey4 --script res://tools/dungeon_props_test.gd` exercises paired atlas cells, runtime hitboxes, seven original breakable families, indestructibility, texture debris, persistence, route updates and loot.
- `godot --headless --path abbey4 --script res://tools/dungeon_prop_expansion_test.gd` verifies actual Admin button presses, five distinct room placements, owner-bank encoding, multi-hit destruction, saved partial durability and spawned-object reload.
- `python asset_sources/dungeon_props/validate_shadow_shapes.py` optionally compiles the actual GLSL shape functions through Linux Mesa EGL/GLES and executes the ray/shape cases, verifies kind/row capacity, then cold-compiles and links the complete lighting fragment. The Linux compatibility CI job runs this check with the shader disk cache disabled and a 20-second outer budget. This is not a full Godot GPU render.

Full Godot lighting screenshots should be checked on a machine with a graphical renderer.
