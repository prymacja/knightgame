# Dungeon progression and depth art

Play expeditions span nine procedural floors arranged in three visual tiers, followed by the hand-authored Boss-1 (tenth floor) and the Boss-2 (eleventh floor). The same native environment art, gates, camps and core combat are reused; a separate population stream increases enemy numbers and health on every new floor.

| Depth | Environment | Physical breakables |
|---|---|---|
| Floors 1–3 | Upper monastery, muted olive-brown weathered slabs | Wooden storage, barrels, chests and damaged furniture. Upper floor storage remains more densely populated. Three, four and five bandits respectively; rare dog-headed cynocephali, plus occasional separately saved rats or wolves. |
| Floors 4–6 | Catacombs, ashen mauve-brown paving | Urns and horizontal sarcophagi; no ordinary wooden chests. Upright sarcophagi are no longer in new placement or random admin pools, but existing placements and assets remain intact. Six, seven and eight enemies respectively: black demons are the majority, skeleton warriors the stronger common alternative, and an occasional double-headed dragon. |
| Floors 7–9 | Deep cavern, cool slate natural scree | Sparse mineral outgrowths and silk cocoons, sometimes a long-dead explorer. No ordinary wooden chests. Nine, ten and eleven enemies respectively: black demons, Leaping Demons, Sorcerer Demons and double-headed dragons; rarely a Drake. |
| Boss-1 (10) | Authored monastery arena and Basilisk ossuary, native masonry | Fixed crates, barrels, chest, urn, sarcophagus, mineral and cocoon with ordinary seeded loot; three Leaping Demons, one Small Demon, one Sorcerer Demon, the Amphisbaena and the single authored Basilisk boss. |
| Boss-2 (11) | Boss-1 architecture duplicated with independent IDs | Dog-Headed Chieftain alone in the northern ossuary, three southern sentries, three pre-lit triple-output braziers. Existing visited slots retain the original Idol chamber. |

Both floor travel sites now use native weathered stairway assets rather than identical barred gates. Ascending stairs are visible as narrowing stone steps through the projected wall arch; descending stairs recede across the near ground into a black doorway. Already visited floors retain their deterministic gate locations, safe interaction positions, and movement routes. New and explicitly regenerated procedural floors use the cardinal placement version described below. Floor-state persistence is preserved. Both authored boss floors retain an iron grille until their own respective boss is defeated.

Braziers and candles remain functional lighting objects in all themes. The admin destructible spawner remains available on all floors and can add any breakable kind to a themed floor independently of its natural population. New layouts retain player and enemy navigation validation and at least 16 world units of freestanding wall clearance.

## Encounter progression

The current plan stream has a fixed target of three enemies on Floor 1, adding exactly one per floor, to eleven on Floor 9 (one live slot remains for the existing 12-actor admin/lighting limit). Bandits use ordinary 35 HP with their equipment chance increasing across floors 1-3; other creatures' current species maximum health is multiplied by `1 + 0.09 × (floor_number - 1)`. The current `enemy_tiers_v2` roster is deterministic and independent of the placement-retry stream. The base tier roster for Floors 1-3 contains only bandits, with an independent 6% chance of a cynocephalus for each bandit. Newly visited floors with the additive `dungeon_fauna_v1` flag may also receive one rare wolf or one to two giant rats after geometric and reachability validation; actual safe sources are saved in `dungeon_fauna` without replacing any bandit or modifying older visited floors. Legacy rebalanced enemy health preserves the recorded wound proportion against the new cap. Floors 4-6 always contain a strict majority of black demons (4/6, 4/7 and 5/8 respectively), skeleton warriors in the remaining slots, and a 12/16/20% chance per floor of one double-headed dragon replacing a skeleton. The medium skeleton has a 3.25 base HP (4.1275, 4.42, 4.7125 after the three depth multipliers), compared with a 2.5-base black demon and 7-base double-headed dragon; randomized armor and shields retain their distinct protection and condition. Previously saved live skeletons preserve wound proportion against the new cap. Floors 7-9 always include black demons, Leaping Demons, Sorcerer Demons and double-headed dragons; an occasional single Drake (12/15/18% chance per floor) replaces one common slot without excluding the double-headed dragon. The tenth floor's authored roster retains its stable actor IDs; the Basilisk alone receives the Boss-1 profile. Earlier visited floor versions retain their exact prior seeded placements, species, IDs, kills and loot; unvisited floors use the new pool. The asynchronous cache includes the additional version bit. The algorithm places actors after props and gates, distributes room groups, avoids the entrance/camp/stairs/doorways, and verifies that the exit and camp remain reachable even with initial bodies occupying the map. No enemies are required to die to descend; clearing a floor still unlocks its Calm anchor. Navigation groups the nine procedural buttons into upper, middle and deep rows, followed by Boss-1 and Boss-2, with scrolling on constrained layouts. The two authored boss layouts and placements are independent of run seed. Basilisk defeat opens access to Boss-2. The Dog-Headed Chieftain gates the final descent in newly visited Boss-2; historical visited Idol floors retain their target, geometry and completion.

## Native assets and physical contracts

[Actual native asset contact sheet](dungeon-depth-props.png) shows all three seamless paired floor pages and all eight true facings of each deep prop. Each texel maps to exactly two world units. The atlas is a 512×192 pigment PNG with a matching material PNG; the cells remain 64×64 at (32,48) ground anchor. All new objects have opaque pixel masks and the same direction-dependent normal/height encoding as existing props, plus compact analytic shadow shapes in rows 24–26 of the original shared table. The legacy opened-chest shape remains row 23.

- **Mineral outgrowth:** dark angular matrix with unequal teal and purple crystals. Two separate hits remove the complete formation; a deterministic reward can include one amber, amethyst, ruby, emerald or diamond, coins, or nothing.
- **Spider cocoon:** pale, irregular silk wrapping a bulbous core. Breaks with one hit; occasional bandage or gold, otherwise empty.
- **Explorer remains:** rare, prone bony traveller with tattered clothes, worn gear and a pack. Approach and press Left Ctrl to search it once for gold and oil. A pulsating golden marker identifies unsearched remains even in darkness and behind a wall (the knight silhouette still occludes the cue). It stays visible and physically registered after search, loses its marker, and cannot be smashed. It is an environmental object, not a new enemy or a slain enemy's corpse record.

Deep reward chances are separate from the general chest bonus pool. A shattered empty cocoon or mineral node yields only textured debris. Solid props, hits, breaks and loot claims use the existing persisted floor records.

Upper and middle floor pigment and companion tilt/polish maps (depth_floor_0..1*.png) are 512×512 native texels, sixteen times the previous sample area. Deep scree retains the exact original 128×128 pages. The deterministic toroidal nearest-site generator uses irregular staggered oblong masonry or smaller catacomb paving, the existing palette and directional bevel/material tags, and mild ordered native grain. Both maps use the same winner, gap and wrap phase; the ordinary wrap crossing is selected jointly for pigment and material so a dark mortar course cannot become an artificial horizontal seam. The former 128px lattice correlation drops from 1.0 to 0.04–0.084 for pigment and 0.12–0.235 for relief; all new seam/interior mean adjacent-texel ratios are 0.975–1.107 (old upper horizontal seam 5.98 pigment / 5.86 relief). No per-frame randomization, mirroring, scaling, or normal orientation changes occur.

The native art repeats at two world units per texel with nearest filtering; pigment/material share exact origin, UV and clipped floor region. The walls sample the exact bottom 128 native rows of the matching wide field (512×128, or 128×128 for deep), preserving the physical 256-world-unit vertical projection period and registered elevation/owner/mortar namespace. No default wall foliage is placed; dirt remains. The [older native wall/floor sample comparison](depth-wall-preview.png) and original [depth-prop contact sheet](dungeon-depth-props.png) document the historical 128px paving, not the current enlarged upper/middle fields.

To regenerate paired art and the new table rows from compact source meshes, run:

    python asset_sources/dungeon_props/bake_progression.py

## Compatibility and checks

Previously visited floors remain exactly on the legacy layout, including old authored chests and all saved prop/enemy/fixture IDs and positions. The first entry to an unvisited floor chooses its themed plan permanently by storing the additive floor-state fields `progression: true` and `coffin_pool_v2: true`. Previously visited themed plans retain their original upright-coffin placement IDs. Old saves have no field on already visited floors, so those plans remain unchanged. The additional `nine_floor_v1: true` field permanently selects the expanded layout/population on first visit. Existing visited floors 1–4 retain their precise original versions (including previous environment splits and enemy health), and old completed runs retain completion. Floors previously unvisited, including all new depths, receive the nine-floor plan. The asynchronous plan cache includes every per-depth selection bitmask, including irregular topology; it prefetches adjacent floors and eventually all nine. Direct calls to Layout.generate(seed, depth) preserve original version-1 plans for depths 0–3; pass a third argument true for earlier themed plans, and the fifth argument true for the nine-floor layout. Depths 4–8 necessarily use the nine-floor generator.

    godot --headless --path abbey4 --script res://tools/dungeon_progression_test.gd
    godot --headless --path abbey4 --script res://tools/nine_floor_test.gd
    python asset_sources/dungeon_props/validate_shadow_shapes.py
    python asset_sources/dungeon_props/validate_floor_tiles.py
    godot --headless --path abbey4 --script res://tools/themed_paving_test.gd
    godot --path abbey4 --resolution 1600x900 --script res://tools/themed_paving_test.gd

The native audit checks all 24 new prop cells and materials, distinct native floor page dimensions and paired wall UVs, 28 themed plans, occasional explorer placement, legacy save compatibility, runtime depth selection, all three deepest environment prop families, collision and shadow removal, one-time loot, and real floor round trips (33 runtime assertions, including the unsearched/search marker transition). The existing original showcase regressions retain their legacy fixture so all original 23 families and six stacks are still covered. The GLES audit includes six new real shape-ray cases and cold-compiles the complete lighting fragment. The new themed paving audit checks actual upper/middle Game Demo floor loads, texture sizes, paired wall ownership/elevation and native clipping (12 headless / 16 graphical checks); the GPU directly compared 4,141 upper and 3,713 middle floor pigment/material texel pairs with the authored images, all exact. The existing projected-wall tag GPU check also passed all six checks in dark and bright ambient.

The nine-floor audit covers 90 plans (10 seeds × 9 depths), deterministic layout and escalating population, both ordinary and player-buffered routes, the native shader capacities, every visible Navigation button, exact persisted corpse/chest state, an old completed four-floor save, and plan cache immutability. An independent SHA-256 comparison of 120 serialized original plans (10 seeds × 4 original floors × 3 progression/coffin flag combinations) matched the previous committed generator byte-for-byte.

## Irregular branching generation

On first entry to a previously unvisited floor, `irregular_v1: true` selects a new independent geometry stream. Visited floors with no flag regenerate exactly their historical geometry and object IDs. The seventh argument to `Layout.generate(seed, depth, progression, legacy_coffins, nine_floor, recovered_enemies, irregular)` selects irregular plans; older direct calls remain unchanged. The cache includes the flag in its per-floor keys and returns private duplicates.

Each generated plan has an explicit orthogonal union of actual room and corridor floor rectangles, with varying widths, offsets, north/south orientations, and side arms. Perimeter segments are merged from exposed edges of that union; physical wall segments are the same ones rendered and used for collision, visibility, and shadowing. Middle and deep floors optionally narrow branch mouths with arched masonry. This keeps at most 15 wall/5 arch/11 rock/48 prop/12 actor slots, leaves unused wall IDs as off-map sentinels, and does not change lighting shader indices. Black exterior areas are omitted from native pigment and paired floor material, rejected by both navigation grids and the actual actor resolver, excluded from surveying, prop/enemy/fixture placement and roof aperture/puddle placement. Doors between floors use only sufficiently long real external wall south faces: samples across the door width and 26–300 world units north of its sill must all face the void; approaches must be interior, reachable, and the two stair sites at least 310 world units apart.

For newly visited procedural floors, the additive saved `exit_room_v1` bit selects a reserved gate/bonfire layout before spawning loot, rocks or enemies. The entrance and descent must occupy two distinct actual chamber rectangles, not merely distant points on one corridor. Both are supported by real exterior masonry and reachable interior approaches; the bonfire and its usable player approach stay entirely within the descent chamber, 110–250 world units from the descent point. The entrance may occupy a clear chapel wall when needed on the upper floors, but neither gate uses the individual cells, and the descent/bonfire never occupy the chapel or cell block. Original visited geometry, IDs, props, fires and saved positions regenerate without this newer flag; the hand-authored Boss-1 gate remains at its original exterior wall. The asynchronous plan cache includes the bit.

Fresh procedural floors additionally store `cardinal_gates_v1`. Its independent directional preferences allow both entry and descent on the north-, south-, east- or west-facing sides of substantial exterior masonry. The registered sill stays in the real face plane; the interaction point is 29 units along its inward normal. Each 72-unit door is at least 32 units from the ends of its host wall, rejects perpendicular junctions, retains 20-unit masonry thickness, verifies the void beyond the entire span, and reserves a padded unobstructed approach. The normal also selects the rotated descent tread and interior wall texture without duplicating any portal on the opposite face or in repeated side strips. The bonfire still remains in the distinct descent chamber. New-floor generation, admin regeneration and the asynchronous worker cache include this geometry bit. Previously visited floors lacking it produce the exact earlier layout and saved object IDs; the authored Boss-1 geometry and gate lock are unaffected. The stone stairway test exercises both roles on all cardinal faces and themes and `-- --stress --matrix-only` audits the larger matrix.


New Upper monastery floors contain a chapel branch with two banks of three pews facing its altar (central aisle and arch access) and a cell block with three individual masonry-partitioned cells off a corridor. Each cell has a distinct 90-unit horizontal rusted gate touching both flanking walls. Gates require three ordinary hits, break independently and leave no loot; the altar is indestructible and pews breakable. Special room geometry and prop IDs persist by regenerating the exact seeded plan; the existing hit/break ledger restores opened cells. Cells are intentionally optional and unreachable while closed, never on a progression path. Other rooms and all live enemies and ordinary props are reachable without opening them. Random generic props, enemies and fixtures avoid the special room footprints.

Run `godot --headless --path abbey4 --script res://tools/exit_room_test.gd` for distinct room, real door wall, safe exit-room bonfire footprint, reachability, actual descent/ascent, checkpoint/resume and old save compatibility; append `-- --stress --matrix-only` for the large seed matrix. Run `godot --headless --path abbey4 --script res://tools/irregular_layout_test.gd` for the 90-plan matrix over all nine floors, exact deterministic regeneration, gate topology, footprint/nav checks, cell approach and destruction, save/resume and old version compatibility. Run without `--headless` and with `-- --runtime-only` for actual room renders and floor-material exterior sampling. The existing `floor_loading_test.gd` audits cold async entry, cached transitions and every collision-grid cell against its full resolver oracle.


## Human brigand layer

The new upper dungeon pool contains three, four and five actual [human bandits](bandits.md) on newly visited floors 1, 2 and 3. Each spawned actor receives an independent, reproducible outfit/weapon/condition seed. The explicit andit_pool_v1 floor-state flag and ninth Layout.generate parameter preserve already-visited legacy upper-floor enemies and stable IDs. The asynchronous plan cache includes the version bit; old saved deaths and loot are never rerolled. Middle/deep pools and their recovered monsters remain unchanged.


## Boss-1 encounter

The stable `foe_boss1_basilisk` starts at (470,-1560). Its visual exception is threefold; its original sheets, material, native pivot and pose masks are unchanged. Only that actor has radius 58, 83 world-unit/s base movement, a .67s windup, .61s recovery and 1.15s cooldown. The ordinary Basilisk profile remains 23 / 55 / .84 / .84 / 1.70. Attack reach and authored bill interception use the larger boss presentation, with the original shield and damage rules. The lower Regent collision and shadow hooks are inactive on this floor only.

Three special pre-lit 440-unit boss room braziers with the original visual art and triple emitted power sit around the Basilisk and the existing south and north fixtures retain their IDs. Seven fixture records plus the one campfire never exceed eight shader slots. The authored roof aperture ramps from dark to a steady white shaft during the first room entry. The 5.15s fixed simulation reveal temporarily controls camera and native pose without altering actual enemy attack mode or health. `boss_intro_seen` is checkpointed at the start; an interrupted save resumes ordinary combat, and previously fighting or slain legacy actors do not receive a retroactive intro. The bottom boss bar reads real HP, is titled “The Vile Snake-Cock”, and only appears in the ossuary after introduction. The local high key light and physical receiver map leave the standard Basilisk art and ordinary dungeon lighting untouched.

A death in the new encounter checkpoints the normal corpse record: 80 gold, two diamonds, two rubies, one emerald, three raw meat and one 72%-condition fine helmet. This replaces the ordinary roll rather than awarding an additional item set. The normal loot claims and physical inventory transaction are authoritative. Old corpse records and already-opened claims remain untouched. Only the boss's persisted HP at or below zero unlocks the existing north gate; all other enemies may remain alive. The same normal death/revive and save/re-entry paths remain available.


## Boss-2 Chieftain and historical Idol stage

The new versioned Boss-2 copies the original Boss-1 architecture, props, lamps, stairs and camp under separate stable IDs. Its isolated north duel uses the Chieftain actor and shared boss bar; death alone opens the terminal gate, with one deterministic corpse reward. The three southern sentries remain. Only first entry commits the `boss2_chieftain_v1` flag; the asynchronous layout cache predicts the same choice and discards stale work without changing any other floor. Historically visited Boss-2 folders continue using [the original layout](../abbey4/expedition/boss_two_layout.gd), which deliberately stages a static stone Idol surrounded by eight unarmed white habit/cowl worshippers. Their shared human rig holds the fully bowed native frame of Prostration (8) facing the Idol; they retain authored position and can be damaged using the usual actor system. Six pre-lit braziers (four using existing triple-output boss light) illuminate the scene and leave clear approaches to both stairs. The temporary, reproducible native stone image and paired material are generated by `asset_sources/idol/bake_developer_idol.py`. The real stationary Idol actor has a stable ID, standard contact and boss-bar health, no flesh effects, no AI attacks, and no drafted reward. Stage 11 uses the ordinary save ledger, so damage/death, gate state and the prostrate roster persist. Boss-1 and all procedural plans retain their original identities and generation. The historical placeholder remains available to those saves.


## Admin floor regeneration

The Admin Commands button **Regenerate level** replaces only the current procedural floor with an independent random layout seed. Its additive layout_seed belongs to that floor's record, and drives the private plan cache, environment, properties, enemies and loot on every revisit. Candidate generation is validated before replacement. The original run seed, inventory, health, stamina, calendar, other floor records and authored Boss-1 are preserved. The replacement ledger and safe new entry coordinate are saved atomically before switching scenes; failure leaves the existing floor installed.


## Diagonal masonry partitions

New procedural floors also select an additive diagonal_masonry_v1 flag. The independent seed stream may fill one existing unused wall registry slot with a 45-degree freestanding stone partition in spacious chambers after the ordinary layout is accepted. A candidate is rejected near walls, gates, camps, actors, special rooms, loot or props, and unless both ordinary and padded routes still work. Old visited floors, the authored Boss-1 and other floor seeds are unchanged. The oriented prism shares the same world-registered stone relief, native pixel pitch, occlusion and shader owner slot as cardinal masonry. The enclosing AABB is only broad-phase; physical collision, enemy routing, throwables and smoke use its exact local rectangle.

## Upper-floor hearths and lighting furniture

A new procedural floor stores `dungeon_lights_camps_v1` on first entry. The existing generated topology and actor IDs are kept; a deterministic private-plan decorator replaces the original fixture placements only on that version. Previously visited floors and the authored Boss-1 are unchanged. Upper floors 1–3 receive two pre-lit bandit hearths (one cooking-pot fire), a basket of burning coals, standing candle furniture and a fallen chandelier, with up to seven fixtures in total plus the existing exit-room camp. Middle floors use at most four, deep floors two, and roof fissures taper 3/2/1/0. Occupied and player-clearance routes must remain valid for every new solid object or relocated brigand. The fixture ledger saves ordinary ignitions and prop destruction, so pre-lit camps never relight on a resumed floor.

Bandits gather near their own fires, face the hearth, sit, play the lute or stand sentry. Their carried lights are stowed and most weapons out of sight until a lit player enters direct sensing range or a camp member is attacked. The group alarms together and equips its own physical, finite-fuel lights and rolled weapons; equipment, actor health/identity, corpse loot and the alarm survive save/re-entry.

Run `godot --headless --path abbey4 --script res://tools/dungeon_light_furniture_test.gd` for deterministic geometry, art and real runtime/persistence; append `-- --stress --matrix-only` for a larger seed matrix. Run graphical Compatibility with `-- --runtime-only` to capture new furnitures and camp alarm.

## Safe entrance and prioritized room preparation (December 27)

New procedural floors and explicit admin regeneration store `safe_entry_v1`.
The actual chamber rectangle containing the ascending stairs is reserved,
including the clearance of enemy bodies just outside its boundary. The
ordinary seeded roster still contains the intended 3–11 enemies, but
placement, bandit hearth relocation and additive wildlife cannot populate
that chamber. The new version is independent in the asynchronous cache;
pre-existing saved floors, their kills/loot/positions and the authored
Boss-1 are not rewritten. Enemies can still pursue or flee through the
entrance later in play; this is a spawn rule, not an artificial safe zone.

The full topology, physical props, light sources, actors, actor shadow
indices and save ledger are authoritative immediately on entry. Only the
expensive, non-authoritative resource preparation is streamed, prioritizing
the actual chamber graph from the knight outwards. A reached/visible actor
always uses its exact normal sprite and collision path even if its optional
preparation has not completed; no rooms become temporarily traversable,
empty, invulnerable, or unlit. Nearby demand changes priority as the player
moves. This separation is important: holding back projected walls or
remote caster identities would change lighting, reflected geometry, AI and
saves. The small immutable topology is prepared on the existing worker;
remote atlas imports advance one at a time, and exact navigation grids and
actual native modular bandit/skeleton visible poses are prepared in
separate per-actor steps after the initial frame. Quiet stationary
travel/entry also prepares the adjacent floor's pure geometry without
committing a visit.

Run `tools/room_streaming_test.gd` for the seeded placement matrix, real
interactive entrance, actual movement, immediate full checkpoint, save/resume,
deeper-room ordering, and exact render parity; use `-- --stress --matrix-only`
for an expanded placement matrix and `-- --runtime-only --preview` for the
actual Compatibility captures.
