# Dungeon props

The Game Demo's procedural floors now include physical, destructible native-pixel props. Floor one deliberately displays all eight families: wooden crates, barrels, ironbound chests, broken furniture, ceramic urns, horizontal stone sarcophagi, upright sarcophagi, and braziers. Subsequent upper floors use the wooden repertoire; deeper floors favor urns and stone coffins. Existing chests and braziers keep their deterministic legacy IDs, positions, loot or lit state.

- **[Floor 1 placement preview (seed 42)](dungeon-props-floor-one.png)**
- **[Close native-scale preview](dungeon-props-close.png)**
- **[Opposing lamp directions and scale reference](dungeon-props-lighting.png)**

These are CPU previews of the actual atlas, seeded positions and physical material data. They are not real-time GPU captures.

## Playing

- A strike that intersects a destructible prop's actual native sprite silhouette smashes it. Walls and intervening physical props stop the attack from reaching through them.
- Wood, ceramics and stone scatter chunks sampled directly from the struck sprite. Those chunks use the existing bouncing, collision-aware particle movement but settle as dry, native-pixel debris, not blood.
- Broken props shed their hitbox and lighting blocker immediately, and leave loot visible on the floor. Approach and press **F** to collect the loot once. Existing chests can still be opened directly with **F** or smashed with a strike. Braziers are solid, lightable and indestructible.
- Destruction and unclaimed/claimed loot survive floor travel and save/reload; prior saved opened chests remain opened. Old layout seeds preserve their original architecture, actors, cache records and fixture IDs.

## Assets and material contract

Run `python asset_sources/dungeon_props/bake.py` from the repository root (requires NumPy and Pillow) to rebuild the paired sheets. The source models use a fixed oblique camera, rotate the geometry in eight directions, and resolve opaque surface texels directly, not by resampling an already painted sprite.

| Asset | Path |
|---|---|
| Pigment / albedo | `abbey4/art/dungeon_props/props.png` |
| Physical material | `abbey4/art/dungeon_props/props_material.png` |
| Bake source | `asset_sources/dungeon_props/bake.py` |
| Native atlas adapter | `abbey4/dungeon_prop_art.gd` |

Both sheets are 512×512 RGBA. Each 64×64 cell uses the same native pixel pitch (2 world units per texel), transparent background, and ground-center anchor (32,48). Columns are E, SE, S, SW, W, NW, N, NE. Rows are crate, barrel, chest, furniture, urn, sarcophagus, upright sarcophagus, brazier. Material RG encodes signed horizontal world normals; B encodes actual height / 128; alpha matches pigment exactly. This permits the faces to respond to light independently of the muted engraved surface colors. The waist-high models occupy roughly 30–38 world units of vertical height, and the upright coffin reaches 70.

The paired `ink.gdshader` material pass packs the horizontal normal axes into two four-bit values in R, per-pixel height into G, and a discrete registered owner index into B (byte slots 20–43). The lantern shader decodes those into a normal and world-space receiver, applies directional incidence, and uses the physical object's footprint and height to test shadows from the existing eight synchronized player-light samples and lit fixtures. Unlike a full-height wall, a short prop cannot block a ray that passes above it. Brazier emission carries the source support ID so its own physical bowl does not extinguish its light.

## Placement, collision and persistence

- `expedition/layout.gd` appends an independent deterministic placement stream after legacy generation. It outputs no more than 24 props per floor, including the original chests and brazier. It preserves room, rock, gate, enemy, cache and fixture generation. Clusters and flush cardinal wall-aligned arrangements have room for the original masonry clearance. Upright sarcophagi are wall-backed.
- Each prop record has a stable ID, kind, eight-way heading, ground center, projected AABB half-size, loot and breakable flag, with optional links to old cache or fixture IDs. A wall-snap record also carries the wall index and normal.
- `expedition/floor.gd` registers exactly the intact footprint AABBs with collision, obstruction rays and shadow uniforms, and resolves players/enemies outside them. The placement grid validates ordinary, enemy-occupied and actual asymmetric padded player routes, plus reachable approaches to every prop. When an object is removed, only the affected enemy navigation cells are updated and the player exit route refreshes.
- `painting.gd` samples the same native opaque silhouette as the displayed sprite, with the current sword/mace transient motion included. Debris textures are cut from the same art, bounce via existing particle physics and settle in persistent dry marks.
- `expedition/expedition.gd` stores broken and opened records separately and pays loot only once. The existing run/save format is additive.

Blocker capacity is deliberately fixed: 15 walls, 11 boulders and up to 24 separate solid props. The prop owner indices are 64–87, separate from walls, rocks and doorway lintels. When extending the system, preserve these assignments or update the material and visibility shaders together.

## Verification

`godot --headless --path abbey4 --script res://tools/dungeon_prop_placement.gd` checks 100 seeds × 4 floors; its optional `-- START COUNT` arguments divide the matrix. `godot --headless --path abbey4 --script res://tools/dungeon_props_test.gd` checks all native cells, registration, actual hitboxes, reachable approaches, real sword strikes on all seven breakable families, indestructibility, texture fragments, loot pickup, local navigation updates, and persistence.

Full GPU lighting screenshots should be checked on a machine with a graphical Godot renderer.
