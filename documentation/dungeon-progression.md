# Dungeon progression and depth art

New Game Demo expeditions now span nine floors, arranged in three visual tiers. The same native environment art, gates, camps and core combat are reused; a separate population stream increases enemy numbers and health on every new floor.

| Depth | Environment | Physical breakables |
|---|---|---|
| Floors 1–3 | Upper monastery, muted olive-brown weathered slabs | Wooden storage, barrels, chests and damaged furniture. Upper floor storage remains more densely populated. Three, four and five enemies respectively. |
| Floors 4–6 | Catacombs, ashen mauve-brown paving | Urns and horizontal sarcophagi; no ordinary wooden chests. Upright sarcophagi are no longer in new placement or random admin pools, but existing placements and assets remain intact. Six, seven and eight enemies respectively. |
| Floors 7–9 | Deep cavern, cool slate natural scree | Sparse mineral outgrowths and silk cocoons, sometimes a long-dead explorer. No ordinary wooden chests. Nine, ten and eleven enemies respectively. |

Braziers and candles remain functional lighting objects in all themes. The admin destructible spawner remains available on all floors and can add any breakable kind to a themed floor independently of its natural population. New layouts retain player and enemy navigation validation and at least 16 world units of freestanding wall clearance.

## Encounter progression

The new plan stream has a fixed target of three enemies on Floor 1, adding exactly one per floor, to eleven on Floor 9 (one live slot remains for the existing 12-actor admin/lighting limit). Each creature’s original maximum health is multiplied by `1 + 0.09 × (floor_number - 1)`. Existing monastery pools gradually introduce possessed/cantors; the middle catacombs add reanimated, possessed and dragons; the deepest cavern favors demons and dragons using the existing art. Floor 9 always has at least one dragon. The algorithm places actors after props and gates, distributes room groups, avoids the entrance/camp/stairs/doorways, and verifies that the exit and camp remain reachable even with initial bodies occupying the map. No enemies are required to die to descend; clearing a floor still unlocks its Calm anchor. Navigation groups all nine buttons into upper, middle and deep rows, with scrolling on constrained layouts.

## Native assets and physical contracts

[Actual native asset contact sheet](dungeon-depth-props.png) shows all three seamless paired floor pages and all eight true facings of each deep prop. Each texel maps to exactly two world units. The atlas is a 512×192 pigment PNG with a matching material PNG; the cells remain 64×64 at (32,48) ground anchor. All new objects have opaque pixel masks and the same direction-dependent normal/height encoding as existing props, plus compact analytic shadow shapes in rows 24–26 of the original shared table. The legacy opened-chest shape remains row 23.

- **Mineral outgrowth:** dark angular matrix with unequal teal and purple crystals. Two separate hits remove the complete formation; a deterministic reward can include one amber, amethyst, ruby, emerald or diamond, coins, or nothing.
- **Spider cocoon:** pale, irregular silk wrapping a bulbous core. Breaks with one hit; occasional bandage or gold, otherwise empty.
- **Explorer remains:** rare, prone bony traveller with tattered clothes, worn gear and a pack. Approach and press Left Ctrl to search it once for gold and oil. A pulsating golden marker identifies unsearched remains even in darkness and behind a wall (the knight silhouette still occludes the cue). It stays visible and physically registered after search, loses its marker, and cannot be smashed. It is an environmental object, not a new enemy or a slain enemy's corpse record.

Deep reward chances are separate from the general chest bonus pool. A shattered empty cocoon or mineral node yields only textured debris. Solid props, hits, breaks and loot claims use the existing persisted floor records.

The floor textures are 128×128 native pigment and companion tilt/polish maps (depth_floor_0..2*.png) generated with periodic distances. The material page and pigment page use the same world extent, origin and two-unit texel pitch, repeated without filtering. The three themed floor textures are also applied verbatim to corresponding wall surfaces, with paired registered material sampling and full 256-world-unit vertical repeated strips. No default wall foliage is placed; dirt remains. [Native wall/floor sample comparison](depth-wall-preview.png).

To regenerate paired art and the new table rows from compact source meshes, run:

    python asset_sources/dungeon_props/bake_progression.py

## Compatibility and checks

Previously visited floors remain exactly on the legacy layout, including old authored chests and all saved prop/enemy/fixture IDs and positions. The first entry to an unvisited floor chooses its themed plan permanently by storing the additive floor-state fields `progression: true` and `coffin_pool_v2: true`. Previously visited themed plans retain their original upright-coffin placement IDs. Old saves have no field on already visited floors, so those plans remain unchanged. The additional `nine_floor_v1: true` field permanently selects the expanded layout/population on first visit. Existing visited floors 1–4 retain their precise original versions (including previous environment splits and enemy health), and old completed runs retain completion. Floors previously unvisited, including all new depths, receive the nine-floor plan. The asynchronous plan cache includes every per-depth selection bitmask, including irregular topology; it prefetches adjacent floors and eventually all nine. Direct calls to Layout.generate(seed, depth) preserve original version-1 plans for depths 0–3; pass a third argument true for earlier themed plans, and the fifth argument true for the nine-floor layout. Depths 4–8 necessarily use the nine-floor generator.

    godot --headless --path abbey4 --script res://tools/dungeon_progression_test.gd
    godot --headless --path abbey4 --script res://tools/nine_floor_test.gd
    python asset_sources/dungeon_props/validate_shadow_shapes.py

The native audit checks all 24 new prop cells and materials, distinct fixed-size floor tiles, 28 themed plans, occasional explorer placement, legacy save compatibility, runtime depth selection, all three deepest environment prop families, collision and shadow removal, one-time loot, and real floor round trips (33 runtime assertions, including the unsearched/search marker transition). The existing original showcase regressions retain their legacy fixture so all original 23 families and six stacks are still covered. The GLES audit includes six new real shape-ray cases and cold-compiles the complete lighting fragment. Full gameplay GPU visuals remain a separate check.

The nine-floor audit covers 90 plans (10 seeds × 9 depths), deterministic layout and escalating population, both ordinary and player-buffered routes, the native shader capacities, every visible Navigation button, exact persisted corpse/chest state, an old completed four-floor save, and plan cache immutability. An independent SHA-256 comparison of 120 serialized original plans (10 seeds × 4 original floors × 3 progression/coffin flag combinations) matched the previous committed generator byte-for-byte.

## Irregular branching generation

On first entry to a previously unvisited floor, `irregular_v1: true` selects a new independent geometry stream. Visited floors with no flag regenerate exactly their historical geometry and object IDs. The seventh argument to `Layout.generate(seed, depth, progression, legacy_coffins, nine_floor, recovered_enemies, irregular)` selects irregular plans; older direct calls remain unchanged. The cache includes the flag in its per-floor keys and returns private duplicates.

Each generated plan has an explicit orthogonal union of actual room and corridor floor rectangles, with varying widths, offsets, north/south orientations, and side arms. Perimeter segments are merged from exposed edges of that union; physical wall segments are the same ones rendered and used for collision, visibility, and shadowing. Middle and deep floors optionally narrow branch mouths with arched masonry. This keeps at most 15 wall/5 arch/11 rock/48 prop/12 actor slots, leaves unused wall IDs as off-map sentinels, and does not change lighting shader indices. Black exterior areas are omitted from native pigment and paired floor material, rejected by both navigation grids and the actual actor resolver, excluded from surveying, prop/enemy/fixture placement and roof aperture/puddle placement. Doors between floors use only sufficiently long real external wall south faces: samples across the door width and 26–300 world units north of its sill must all face the void; approaches must be interior, reachable, and the two stair sites at least 310 world units apart.

New Upper monastery floors contain a chapel branch with two banks of three pews facing its altar (central aisle and arch access) and a cell block with three individual masonry-partitioned cells off a corridor. Each cell has a distinct 90-unit horizontal rusted gate touching both flanking walls. Gates require three ordinary hits, break independently and leave no loot; the altar is indestructible and pews breakable. Special room geometry and prop IDs persist by regenerating the exact seeded plan; the existing hit/break ledger restores opened cells. Cells are intentionally optional and unreachable while closed, never on a progression path. Other rooms and all live enemies and ordinary props are reachable without opening them. Random generic props, enemies and fixtures avoid the special room footprints.

Run `godot --headless --path abbey4 --script res://tools/irregular_layout_test.gd` for the 90-plan matrix over all nine floors, exact deterministic regeneration, gate topology, footprint/nav checks, cell approach and destruction, save/resume and old version compatibility. Run without `--headless` and with `-- --runtime-only` for actual room renders and floor-material exterior sampling. The existing `floor_loading_test.gd` audits cold async entry, cached transitions and every collision-grid cell against its full resolver oracle.
