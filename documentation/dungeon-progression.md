# Dungeon progression and depth art

The four-floor Game Demo now distinguishes three environments with no changes to enemy sprites, enemy placement, wall geometry, gates, camps or core combat.

| Depth | Environment | Physical breakables |
|---|---|---|
| Floors 1–2 | Upper monastery, muted olive-brown weathered slabs | Wooden storage, barrels, chests and damaged furniture. Upper floor storage remains more densely populated. |
| Floor 3 | Catacombs, ashen mauve-brown paving | Urns and upright/horizontal sarcophagi; no ordinary wooden chests. |
| Floor 4 | Deep cavern, cool slate natural scree | Sparse mineral outgrowths and silk cocoons, sometimes a long-dead explorer. No ordinary wooden chests. |

Braziers and candles remain functional lighting objects in all themes. The admin destructible spawner remains available on all floors and can add any breakable kind to a themed floor independently of its natural population. New layouts retain player and enemy navigation validation and at least 16 world units of freestanding wall clearance.

## Native assets and physical contracts

[Actual native asset contact sheet](dungeon-depth-props.png) shows all three seamless paired floor pages and all eight true facings of each deep prop. Each texel maps to exactly two world units. The atlas is a 512×192 pigment PNG with a matching material PNG; the cells remain 64×64 at (32,48) ground anchor. All new objects have opaque pixel masks and the same direction-dependent normal/height encoding as existing props, plus compact analytic shadow shapes in rows 24–26 of the original shared table. The legacy opened-chest shape remains row 23.

- **Mineral outgrowth:** dark angular matrix with unequal teal and purple crystals. Two separate hits remove the complete formation; a deterministic reward can include one amber, amethyst, ruby, emerald or diamond, coins, or nothing.
- **Spider cocoon:** pale, irregular silk wrapping a bulbous core. Breaks with one hit; occasional bandage or gold, otherwise empty.
- **Explorer remains:** rare, prone bony traveller with tattered clothes, worn gear and a pack. Approach and press F to search it once for gold and oil. A pulsating golden marker identifies unsearched remains even in darkness unless hidden by a wall. It stays visible and physically registered after search, loses its marker, and cannot be smashed. It is an environmental object, not a new enemy or a slain enemy's corpse record.

Deep reward chances are separate from the general chest bonus pool. A shattered empty cocoon or mineral node yields only textured debris. Solid props, hits, breaks and loot claims use the existing persisted floor records.

The floor textures are 128×128 native pigment and companion tilt/polish maps (depth_floor_0..2*.png) generated with periodic distances. The material page and pigment page use the same world extent, origin and two-unit texel pitch, repeated without filtering. Catacomb masonry has a subdued warmer palette, deep slate masonry has larger irregular courses and cooler hues, and upper walls retain the original monastery style.

To regenerate paired art and the new table rows from compact source meshes, run:

    python asset_sources/dungeon_props/bake_progression.py

## Compatibility and checks

Previously visited floors remain exactly on the legacy layout, including old authored chests and all saved prop/enemy/fixture IDs and positions. The first entry to an unvisited floor chooses its themed plan permanently by storing the additive floor-state field progression: true. Old saves have no field on already visited floors, so those plans remain unchanged. The asynchronous plan cache includes the per-depth selection bitmask. Direct calls to Layout.generate(seed, depth) still generate the original version-1 plans; pass a third argument true for themed plans.

    godot --headless --path abbey4 --script res://tools/dungeon_progression_test.gd
    python asset_sources/dungeon_props/validate_shadow_shapes.py

The native audit checks all 24 new prop cells and materials, distinct fixed-size floor tiles, 28 themed plans, occasional explorer placement, legacy save compatibility, runtime depth selection, all three deepest environment prop families, collision and shadow removal, one-time loot, and real floor round trips (25 runtime assertions, including the unsearched/search marker transition). The existing original showcase regressions retain their legacy fixture so all original 23 families and six stacks are still covered. The GLES audit includes six new real shape-ray cases and cold-compiles the complete lighting fragment. Full gameplay GPU visuals remain a separate check.
