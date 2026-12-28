# Update log

Record each change here before committing and pushing. Use an ISO 8601 timestamp with its time zone. List affected paths and summarize the change. Add newest entries first.

## 2026-12-28T23:50:26+01:00 — Freeze the independent calendar in exact World zoom frame comparisons

- `abbey4/tools/world_v4.gd`: the actual fixed-60-FPS manual Compatibility audit exposed 133 one-channel ±1-LSB differences between otherwise uniform corresponding world texels; World and Flow were paused while Expedition's day/night clock continued. Freeze and restore that clock only over the two captured frames. The original exact comparisons and complete image sampling remain unchanged; no production renderer, shader or gameplay change.

## 2026-12-28T23:49:19+01:00 — Keep the ruined approach free of incidental town speech

- `abbey4/travel_view.gd`, `tools/monastery_approach_test.gd`, `documentation/world-map.md`: retain wandering lepers and physical contact, but do not transplant the existing Town/Village ambient chatter into the abandoned monastery.

## 2026-12-28T23:48:48+01:00 — Outdoor monastery approach (placeholder Floor 0)

- `abbey4/expedition/expedition.gd`, `travel_view.gd`, `settlement_layout.gd`, `settlement_population.gd`: ordinary World monastery entry opens a local native map with twelve independently randomized wandering Stinky lepers; actual nearby sanctuary interaction descends, ascent returns to the doorway and the path restores exact World coordinates. Retained normal floor seeds/indices, predictive preparation, legacy direct-floor routes, mounts, followers, equipment, local calendar and save/resume.
- `abbey4/art/settlements/monastery/`, `asset_sources/settlements/runtime_maps/monastery.py`: new data-only local manifest and six native tiles, collapsed versions of existing stone facade/curtain sprites, graveyard, ruined cloister, well, foliage and combat scenery. Static footprint-aligned ground art preserves the two-world-unit pitch.
- `abbey4/tools/monastery_approach_test.gd`, `world_v4.gd`, `expedition.gd`, `floor_prefetch_test.gd`, `overnight_integration_test.gd`, `test_inventory.json`: real World, local doorway and return controls, twelve residents, physical movement, exact save/reload and failed-save gate, legacy floor return, unchanged prefetch and progression. Focused Godot 4.8 headless 19/19 and actual fixed-60-FPS software Compatibility 22/22; three normal runtime screenshots inspected. Adjacent World, expedition, floor prefetch (27/27), overnight integration (30/30), settlement quick exit (19/19) passed headlessly. Windows hardware and full CI not measured by this local pass.
- `documentation/world-map.md`, `documentation/dungeon.md`: document the ordinary approach, return, controls, rebuild and save compatibility.

## 2026-12-28T23:46:50+01:00 — Eliminate repeated checkpoint work and retired packed floor arrays

- `abbey4/expedition/{expedition,floor,run_store}.gd`, `abbey4/throwables.gd`: actual Ctrl exit preserves the departure write and commits the restored World once (retry on failure only); lit vessel-triggered ignition commits with the completed strike rather than prematurely; historical marks reuse their packing in all surface/encounter modes, and slot picker, new run or floor removal release old cache references. Native save format and render path unchanged.
- `abbey4/tools/checkpoint_work_test.gd`, `tools/test_inventory.json`: actual heavy-run baseline reproduced four failures, corrected focused 26/26 headless and 27/27 Compatibility; real World packing 1→0, encounter writes 3→2, adversarial vessel write count 2→1, precise failure and reload state; full native pigment/material/lit bytes identical across redundant checkpoint. Related store 24, exit 35, fixture ignition 17 and light furniture runtime 27 headless checks passed. Documented timings and rejected settlement LRU candidate; no physical GPU or full CI result claimed.

## 2026-12-28T23:45:41+01:00 — New expedition mock mission prologue

- `abbey4/expedition/{expedition,intro_cutscene}.gd`: accepted fresh Character Creator now opens a three-page provisional mission dialogue over the existing native castle gate, with a brief settling shot and standard Continue/Depart, Skip or Escape. Freeze game time, HUD and gameplay input. Both paths spawn in the safe northern castle forecourt; initial save already carries that intended world coordinate and layout version, so interruption and existing slot resume are safe. Ordinary travel and direct developer bootstraps do not change.
- `abbey4/tools/intro_cutscene_test.gd`, `test_inventory.json`, existing Creator-confirmation integrations and transition profiler: live Play/Creator, normal and skipped dialogue, closed gate clearance, starter kit, persistence and interruption checks; 28/28 headless and actual Compatibility. Existing startup and starter/health recovery tests pass. Actual mission and arrival captures reviewed. Updated game flow/playable and verification guides.

## 2026-12-28T15:01:55+01:00 — Freeze independent reticle clock in full-buffer parity fixtures

- `abbey4/tools/{corpse_art_cache_test,solar_cache_lifetime_test,retired_actor_art_test}.gd`: reproduced prior Compatibility CI failure using exact fixed-60-FPS flags. Raw pigment/material unchanged; the lit buffer differed only in 36 aim reticle pixels (7×7 box) because HUD fade ran on its own process clock. Freeze the visible marker at fixed alpha; no masked pixels or relaxed assertions. Two exact CI-flag iterations pass corpse 12/12, solar 10/10, retired art 15/15 and combat lifetime 23/23. No game code or rendering change.

## 2026-12-28T14:54:50+01:00 — Retire unused enemy and follower art without losing corpse poses

- `abbey4/{abbey,painting}.gd`, `expedition/{floor,follower_party}.gd`: release unused contact rigs immediately and terminal offscreen appearance/Idol intermediate frames, escaped actor rigs, skip dead roster builds until actually reactivated. Current paired draw commands pin actor and horse textures until replaced. `tools/retired_actor_art_test.gd`: 12/12 headless and 15/15 real Compatibility (eight reproduced baseline failures), exact native final pixels and submitted-buffer lifetime. Actual corpse, gore, crowded corpse, follower, dungeon flight, Aetherial and horse equipment regressions pass. Docs and inventory updated.

## 2026-12-28T14:47:59+01:00 — Protect active solar mask draw references

- `abbey4/painting.gd`, `expedition/{wilderness_art,wilderness_props}.gd`: exact actor/tree/scenery cache hits become recent and native solar draw commands keep their textures alive until replacement. Fixed reproduced old-cache eviction visual artifact and unnecessary repeat bakes; existing budgets and actual shadow shapes unchanged. `tools/solar_cache_lifetime_test.gd` 2/2 headless, 10/10 Compatibility, warning-free pressure/eviction and exact native full pigment/material/lit buffers; wilderness 116/116 and snake solar 21/21 actual GL. Updated documentation and strict inventory.

## 2026-12-28T14:45:00+01:00 — Release reciprocal combat actors on stage teardown

- `abbey4/abbey.gd`, `expedition/follower_party.gd`: break strong companion target/hit links only after actual stage snapshot and before replacing a party. Reproduced 20 retained actors/rigs after five floor transitions; now 0/20, with exact saved/restored ally commitments. `tools/combat_lifetime_test.gd` 23/23 headless and Compatibility including slot-resume teardown, existing actual follower 52/52 and corpse 63/63. Updated verification inventory and guides.

## 2026-12-28T14:30:11+01:00 — Terminal corpse texture lifetime and cache

- `abbey4/{abbey,painting}.gd`: atlas-backed corpse crops are shared descriptors, not generated-cache entries. Only non-submitted custom enemy/companion textures may be evicted; 66 visible unique textures are retained, then return to the normal 64 bound. Fixes reproduced white rectangles from expired draw textures and repeated outfit recomposition after 64 mixed bodies. `tools/corpse_art_cache_test.gd` 8/8 headless, 12/12 Compatibility; exact prior/native art digest across 74 body poses, warm/cold pigment/material/lit equal, median 74-body art lookup 2.719→.024ms headless and 5.361→.102ms Compatibility. Actual corpse persistence 63/63. No gameplay, shader, loot or save changes; updated docs/manifest.

## 2026-12-28T14:22:27+01:00 — Exact wall ray CPU work reduction

- `abbey4/abbey.gd`: avoid concatenating walls and voids and duplicate zero-radius slabs; preserve identical diagonal, margin, corner and epsilon arithmetic. `tools/navigation_path_audit_test.gd` 63/63 with exact previous production and independent geometry oracle over eight live stages, paired point-ray median 13–27% faster (not whole-frame FPS). Real Compatibility pairs all 12 native wall-mount images byte-identical (13/13 each), projected occlusion 9/9, persistent bodies 63/63. No shader edits or gameplay/save changes. Updated guides.

## 2026-12-28T14:18:25+01:00 — Female Studio Idle verification

- `abbey4/tools/female_apron_idle_test.gd`: include the intentional articulated Fall motion in the exact Female Studio menu contract. The original four-frame Idle, scrub, clothing and apron assertions remain unchanged. Actual launcher-equivalent headless 10/10 and Compatibility 12/12; Female Studio, neckline, clothing, hair, pose and human Fall regressions pass. Windows full Verify must rerun. No production changes.

## 2026-12-27T22:17:30+01:00 — Medieval bestiary Tranes enemy

- `asset_sources/passive_wildlife/bake_tranes.py`, `Tranes.blend`, native audit and shadow stream: distinct red-furred helmeted hare-like beast derived from articulated model geometry, enlarged 1.58× length/height and 1.88× width while keeping one native texel = two world units. Gauntlet revision widened the body and made the steel bucket crown taller and its visor/rim legible at actual game scale. 368 native cells, four exactly registered pigment/material/palette/hit-mask planes, 48 exact cropped spawner poses, 46 physical voxel frames; all 1,364 unrelated caster frames byte-identical. Independent editable helmet/fur palette. Existing Hare and Killer White Hare assets unchanged.
- `abbey4/{enemy_kind,enemy_studio_rig,painting,abbey,sprite_test_area,soundscape}.gd`, `expedition/{wildlife_pool,wilderness_layout,expedition}.gd`: separate hostile pouncing species, native Run/Strike/Recoil/Fall, normal timed guard/armor/damage/loot, no ordinary passive/flee/one-hit animal behavior. Versioned new forest-only 4% random draw or explicit V Tranes group (two or three), historical encounter seeds/identities unchanged. Registered native spawner and Studio/Test. `tools/tranes_test.gd` passed 462/462 headless, 468/468 Compatibility; real forest and dungeon screenshots and all headings inspected. General bestiary 459/459 headless, 493/493 graphical; regional 55/55 in both modes; guard 41/45 with 12 actual Tranes visual interception witnesses and zero bypasses, actual full GPU voxel audit 165/165 (all four Tranes ray witnesses exact CPU/GPU). Original Killer Hare 453/453, spawner 109/109, turning 99/99, shadow binding 33/33, passive wildlife 75/75 and full Studio registration 206/206 (20,160 poses). Updated expected graphical manifests and relevant guides.

## 2026-12-27T22:06:00+01:00 — Audit mounted residents using their actual physical footprint

- `abbey4/tools/settlement_population_test.gd`, `Play.ps1`, `tools/test_inventory.json`: previous build reached 194/195 Compatibility suites; Windows launch passed but the same settlement wandering assertion stopped full verification. The old audit used the pedestrian-grown box for every rider, even though mounted actors use a projected longitudinal horse capsule. The actual Town edge at (3244,1268) is rejected by the pedestrian margin while the actual horizontal capsule is clear; an interior building point is rejected by the new audit. Audit each mounted actor's real scenery, parked-player mount and ambient clearance while retaining pedestrian, cache and per-frame budget checks. No production collision, art, gameplay or saves changed. Twelve explicit seeded Town runs (4,320 movement ticks) passed real mounted clearance and bounded walking; 89/89 headless, 90/90 actual Compatibility and 17/17 settlement animals passed; updated exact suite evidence.

## 2026-12-27T21:58:50+01:00 — Single-use fantasy Rocket weapon

- `abbey4/{rocket,rocket_art,abbey,painting,equipment_data,item_icons,wardrobe}.gd`, `expedition/floor.gd`: native physical item, either-hand equipment, normal Weaponsmith/Spawner, one Attack press releases one straight game sprite and spends only the active copy. First existing physical collision or actor hit ends flight; standard defense/HP/death hooks, no melee path or repeated consumption. Persist active shot with spent equipment, rollback failed release checkpoint, immediately checkpoint ended contact effects. Native icon, held pigment/material and depth-sorted flight. `tools/rocket_test.gd`: both hands, eight headings and Idle/Walk, actual pointer attack, first enemy/obstruction and actual disk save/re-entry. Headless 60/60 including finished-projectile save and competing throwable input; actual Compatibility 63/63, three in-game captures reviewed; loadout 159/159. Windows hardware unverified.

## 2026-12-27T21:55:45+01:00 — Oscillating throwable aim, Bomb and Holy Hand Grenade

- `abbey4/{throwables,throwable_art,abbey,overlay,input_bindings,wardrobe,equipment_data,item_icons,censer_swing}.gd`, `expedition/{floor,wilderness_floor,town_shop_catalog}.gd`: held/remappable throw gesture previews item-specific dotted ground radius and sweeps smoothly between minimum and maximum, reversing indefinitely; release commits aim, existing native arm release consumes once. Preview and actual impact clip against physical walls. New stacked Gunpowder material, Bomb (one-shot small high-damage transient game effect) and larger reflective Holy Hand Grenade pool, native separate inventory/held/flight art, ordinary shop and spawner; old water/fire/poison art, masks and saved defaults preserved. Separate damage and visual lifetimes, wall-clipped blast texels cached once; saved impact does not duplicate.
- `tools/throwable_aim_test.gd`: 32/32 headless and 42/42 real Compatibility checks, inspected actual dungeon dotted rings and both effects; old throwable 44/44 headless, poison, fire ignition, Censer bees, inventory right-click, merchant and organ HUD passed. Registered graphical suite; documentation updated.

## 2026-12-27T21:25:20+01:00 — Exact live interaction and plan recipe bookkeeping

- `abbey4/expedition/expedition.gd`: cull far chest, dropped loot and fixture candidates before row/physical lookup; same 62-unit strict boundary, gate precedence, original tie order, loot-only handling and reachability. Preserve exact stamina and discovered/anchor/survey state; skip geometric proof only when corresponding saved boolean is already true. Actual four dungeon themes/Boss and wilderness compare the entire original selection arrays, with changed loot ledger and equal-distance rows; 10/10 headless checks. Paired repeated lookup batches 15–37% faster, settled status ticks approximately 3× faster, modest absolute savings; real full loot, camp and encounter regressions passed.
- `floor_plan_cache.gd`: one exact pass derives all historical/current masks and independent overrides, replacing per-frame repeated scans. 600 mixed recipes and actual historical vs current cache identity 3/3; interleaved 2000-call medians no visited 15.841→1.234ms, five visited 26.820→9.540ms, ten visited 40.673→20.327ms. No gameplay, visuals, saves or flag semantics altered. Tests, UIDs, performance and verification guides included.

## 2026-12-27T21:24:00+01:00 — Reuse exact dungeon survey proofs

- `abbey4/expedition/{floor,expedition}.gd`: retain per-floor geometry-only survey centre clearances and exact per-player-position visibility results, both cleared on all obstacle registrations. Original 150ms survey cadence, radius, map ordering, physical solver/rays and save schema remain intact. `tools/survey_ground_cache_test.gd`: 27/27 checks, exact full mapped state and insertion order at every tick, actual prop/rubble destruction, checkpoint/resume; irregular 693/693, persistent floor 52/52. Paired 60-tick moving trace medians Floor 1 66.624→10.007ms / Floor 5 24.958→6.288ms, stationary 120-tick Floor 5 120.907→3.729ms (about 0.98ms per 150ms tick). Final rerun confirmed gains and exact order. Updated testing/performance guides and imported audit script UIDs.

## 2026-12-27T21:22:18+01:00 — Exact wall-mounted fixture enumeration

- `abbey4/expedition/floor.gd`, `painting.gd`: group eligible torches once per draw rather than scanning every fixture per wall. Preserve physical host ordering and exact original mount, flame and spark submissions; no cache invalidation or visual/lighting changes. `tools/wall_mount_batch_test.gd`: 4/4 headless across seeded floors and reordered/duplicate fixtures; paired 90-position scan medians 1,378→112 μs (Floor 1), 885→76 μs (Floor 5), 1,423→201 μs (Boss floor); small fraction of a millisecond per frame. Actual Compatibility old/new 13/13 capture checks each, all 12 full native images exactly equal. Performance/testing guides updated. Windows GPU timing unavailable.

## 2026-12-27T21:20:51+01:00 — Select the actual player hearth in the cauldron audit

- `abbey4/tools/camp_cauldron_test.gd` corrects the sole prior Compatibility and Windows verification failure: the safe-entrance layout can expose independent bandit hearth rows inside the broad player camp cull region. Match the exact player hearth world anchor for its camp and all three projected rods. Retain the original assertion semantics and explicitly check neighboring bandit records independently remain visible and unaffected by player ignition/cook qualification. Production renderer, geometry and saves unchanged.
- Actual headless 35/35, Compatibility 44/44, full-party native overlap zero; material apex 1.0 and each ground foot .0078 with matching fixture owner. Real field and dungeon captures reviewed. Manifest count updated and new full CI requested.

## 2026-12-27T19:39:59+01:00 — Prepare actual modular poses in the room queue and integrated evidence

- `expedition/floor.gd`: split optional radius grid preparation and the actual modular bandit/skeleton visible native pose into separate per-frame steps. Exact existing render rig, clock and state retained; no new final-pose cache. Cold entrance modular pose maximum 11.384ms headless / 16.505ms actual Compatibility, middle-floor skeleton 6.159ms. Actual complete 20/20 room checks, 15/15 focused headless runtime checks and unchanged 99-floor matrix. All six full native before/after buffers exact; real remote actor is visible before optional prep is complete. Strict graphical expected count updated.
- Integrated complete actual cold pointer route 11.760→9.454s; reused-cache 6.488→4.249s, largest first-entry frame 8.670→7.160s cold / 2.579→1.973s warm on software renderer. Synthetic immediate ascent slower on the new first-room placement before modular preparation. A final warm route allowing each room queue to complete returned in .255s; first floor 3.383s, descent .393s, resume .476s, maximum modular pose warm 13.753ms. No universal speedup claimed. Actual dark probe 36/36 with 25 exact previous-shader comparisons; indoor specialization 32/32; projected actor occlusion 9/9. Physical Windows GPU offline. Updated performance/dungeon guides.

## 2026-12-27T19:34:14+01:00 — Safe dungeon entrance and outward room resource stream

- `expedition/layout.gd`, `floor_plan_cache.gd`, `dungeon_light_furniture.gd`, `dungeon_flight.gd`: new versioned procedural entrance chamber excludes enemy body footprints, bandit gatherings and additive fauna while retaining the complete intended roster; historical committed recipes and Boss-1 unchanged. 99 new floors (11 seeds × nine depths), 6 rare wildlife, 60 fires, no entry-room contacts; cache version isolation and real checkpoint/resume verified.
- `expedition/expedition.gd`, `floor.gd`, `floor_room_assets.gd`, `abbey.gd`, `painting.gd`, `wilderness_preparation.gd`: real full topology and actor ledger installed immediately; exact remote visual and navigation resource preparation only after actual first-frame fence, one resource request / actor step at a time, room-graph priority follows player, authoritative demand fallback. Idle safe-floor/Travel predicts adjacent immutable geometry; skipped wilderness-only script roots stay stage-bounded on actual outdoor selection. No placeholder polygons, missing actors, altered shadow registry or save gaps. Exact local collision contact stamping retained full solver at ambiguous cells. Sample headless bandit setup 72.78→20.24ms and small demon 93.89→27.85ms; actual cold first-floor pointer route 11.760→11.149s before independent probe optimization (software renderer, not Windows GPU), next-floor 486.8→321.5ms, one immediate ascent sample slower/noisy. Full-screen variant with exact images but slower actual combat rendering rejected.
- `tools/room_streaming_test.gd` 27 headless/19 actual GL checks, including real movement, complete remote checkpoint, same IDs on resume, rapid demand in a remote chamber, visible real actor before its optional preparation, 42,354 exact live grid cells, six full native before/after buffers at illuminated entrance and remote actor. Existing floor loading, floor prefetch27, persistence52, enemy tiers131, irregular693, furniture432, flight27, exit-room651, regeneration13, World prep7, dark navigation14, bandit102 and ambient idle13 headless all pass. Documentation and strict manifest updated; 326 tests, 194 graphical. Real physical GPU timing remains unavailable.

## 2026-12-27T19:33:20+01:00 — Reduce independent one-cell Touch Sense shader compile cost

- `abbey4/touch_sense_probe.gdshader`: one ordered source traversal shares the direct and eight-ray area emitter visibility and actor occlusion call sites, preserving exact source order, energy, 52 contacts, .005 threshold, wall/actor/prop/fixture/roof geometry, flame mean, warning and global bypass. Full-resolution lantern shader untouched.
- Isolated actual cold GL draw pairs 998/874→442/497ms; reversed actual pointer route pairs first floor 11.390→11.282s, 11.490→10.813s (mean 11.440→11.047s; peak mean 8.783→8.293s); warm within noise. Actual mixed/cross-wall probe timings unchanged within modest readback/frame variance; forced low-energy stress repeated without material regression. All descent/ascent/resume/return routes complete.
- `tools/darkness_navigation_test.gd` preserves prior gameplay and frame checks and compares all real native probe results against frozen `tools/touch_probe_reference.gdshader`; mixed source and actual 52-contact witnesses. 36/36 graphical checks twice, 25/25 exact prior matches, and 14/14 headless. Manual diagnostics `tools/lighting_compile_probe.gd -- --touch`, dark navigation `-- --profile`; lighting/performance guides updated. Physical Windows GPU not measured.

## 2026-12-27T19:09:00+01:00 — Approved projected dungeon shader compilation variant

- Derive a cached indoor-only shader using proven perspective/local wall cover true and outdoor false/daylight zero, preserving all dynamic physical roof, walls, oriented masonry, actor, prop, wet, fixture and fading paths at 1280×720. The dark-touch diagnostic remains live and normally enabled. Original lantern source/flat arena and existing outdoor variant remain independent.
- Actual isolated cold GL first draw 8.516→4.824s (43.4%); actual pointer first dungeon 13.707→11.365s cold and 5.340→4.286s reused cache; no live-map shader compile transferred. Paired runtime roof/fade stable and deeper/Boss faster, no graphics quality reduction. Actual exact old-old-new-new-old 108 full buffer comparisons, 32/32 including visible near/far diagonal; graphical dark-touch 33/33, roof/fissure710/710, diagonal25/25 and outdoor40/40, headless startup21, floor persistence52, roof694, darkness14, Boss79, projected actor occlusion5 and outdoor identity7 all pass. Physical Windows GPU unverified.
- Affected `abbey4/expedition/{floor,dungeon_light_shader}.gd`, `tools/{dungeon_light_specialization_test,outdoor_light_specialization_test,lighting_compile_probe}.gd`, test inventory and lighting, game-flow, performance guides.

## 2026-12-27T19:07:19+01:00 — Cold Windows import bootstrap and exact Mesa proof adapter

- `abbey4/Play.ps1` retains the direct ordinary launch when real UID/class caches and all declared imported products exist. Only tiny import declarations and file metadata are inspected, not source/product hashes or a second Godot verifier process. Clean/incomplete caches invoke the real import, with isolated temporary editor APPDATA/LOCALAPPDATA restored before gameplay/saves; a failed warm initialization may repair once, never relaunch after a menu-ready trace. Explicit `-Verify` keeps full import/test discovery. Windows CI now requires actual generated products and menu-ready on cold, no editor invocation or changed product timestamp on warm, and recovery after deliberate removal of a native menu product. No optimistic stamp assertion.
- `asset_sources/dungeon_props/validate_hero_lighting.py` supplies the exact current GLSL shade signature: center tag and real four ordered neighboring native samples for stone, zeros elsewhere as in production. No shader/lighting approximation. Standalone Mesa under the actual 35-second cutoff: 42/42 shadow-shape, 14/14 marker cases, complete cold GLSL link 0.93s under 8s budget, all directional hero and dynamic enemy probes passed.
- Actual clean Linux native import created all 841 declared products (1,682 nonempty imported files); equivalent metadata readiness scan 38ms, followed by two real main-menu traces (engine 1.622/1.227s). Removing the actual menu gauntlet texture was detected, editor repaired it, and real menu returned (1.146s engine). Local sandbox editor emitted non-resource ObjectDB snapshot-directory/Icon diagnostics despite successful product import; PowerShell and Windows profile execution were unavailable. Windows CI tests the real wrapper rather than treating this native data-path test as a Windows pass. Updated game flow, demo and verification guides.

## 2026-12-27T19:03:02+01:00 — Lightweight first-visible Play slots

- `abbey4/game_flow.gd`, `expedition/{play_slots,slot_panel,expedition}.gd`: the actual Play button immediately opens the existing native read-only slot menu without constructing an Expedition or loading the heavy actor/gameplay graph. Share exact panel/rows with in-run Save & quit. After the first visible frame and 0.20 s without activity, prepare existing script roots in soft-16ms main-thread groups; atomic compilation may exceed the budget, so no threaded GDScript or hidden shader render. A single chosen slot waits for those resources, transfers that RunStore into the one real Expedition and invokes its existing Creator/resume; stale displayed/queued identities are rechecked, focus loss/Escape cancel, Main Menu releases the shell, no change to storage/format/slots/commit semantics. Title-only audio remains until selection. Direct internal developer expedition entry is retained.
- Final headless interleaved cold Play 1585/1375 ms → 17/17 ms; immediately chosen Creator 287/288 ms → 1990/2187 ms. Warm Play 5.4/6.0→4.7/3.5 ms, Creator 158/116→108/103 ms. Actual Compatibility paired Play 1385→90 ms and immediate Creator 521→2969 ms; 325 ms maximum atomic prep group and 409 ms largest selection frame gap. Independent idle prep 1.89 s headless (373/374 ms maximum group/gap) or 4.62 s on concurrent software Compatibility (294/375 ms); after the graph is ready, Creator 361 ms headless or 605 ms Compatibility. The actual first-visible click improves substantially, but atomic hitches above 100 ms remain and total immediate Creator can be slower; physical Windows timing is not claimed. Full timing probe `tools/play_slot_profile.gd`, docs `game-flow.md`.
- Actual mixed slot shell and ordinary slot view compare all 921,600 pixels exactly with dynamic CRT jitter disabled and pointer/focus aligned. `play_slot_shell_test.gd` 37/37 headless and 38/38 Compatibility verifies supported binary, incompatible legacy, empty/Codex interrupted deletion, no mutation before confirmation, actual pointer and keyboard focus, configured native controller acceptance (no new default binding), focus/duplicate/stale selection/Back, real Creator and resume/Save & quit. Expanded startup route 23/23 both. Existing actual game-flow 32 assertions, UI polish 18/18 headless, slot labels 7/7, Revive deletion 25/25, pointer 89/89, mouse gain 26/26, flight 27/27 headless +29/29 Compatibility, Boss-1 79/79 headless +80/80 Compatibility, Basilisk 49/49 headless +53/53 Compatibility passed. Updated the actual old launcher-click witnesses to select a real shell row before their ordinary game assertions, and registered the new audit. Local X11 and editor emitted known sandbox-only shader cache/ObjectDB snapshot-directory notices; actual framebuffer draws and all script parse/runtime checks recorded above passed. Remote Windows/Compatibility CI is separate.

## 2026-12-27T19:03:00+01:00 — Prepared entrance diagnostic

- `tools/world_preparation_profile.gd`: optional `--prepared` waits for the real stationary immutable CPU geometry after the ordinary movement trace, reports readiness and whether real floor entry consumed it. No shader warmup or artificial frame-rate threshold. Dungeon guide updated.

## 2026-12-27T18:59:20+01:00 — Predicted immutable floor geometry and exact preparation CPU optimization

- `abbey4/expedition/{floor_plan_cache,expedition,floor}.gd` retain untouched raw layouts across per-floor recipe/seed changes and predict only entrance/last or adjacent actionable floors. After raw readiness on a stationary peaceful surface, one pure CPU worker prepares the actual diagonal masonry and deterministic fixture/camp/bandit layout in a private copy. No scene/GPU/save record is created. Real entry takes the exact matching geometry without waiting, otherwise uses its original authoritative path; cached revisits still bind current loot, corpse and fixture state and initialize prelit lamps only on first actual entry.
- `layout.gd` uses an exact unique-nearest-cell shortcut, early nonimproving camp rank rejection and reversible enemy-body circle stamping. `dungeon_light_furniture.gd` reuses exact deterministic site scores and three base route grids for candidate lamps; same RNG/IDs/geometry and ledger. Alternating-order 72 baseline/candidate generated plans and 72 paired furniture applications showed zero differences; isolated CPU medians 86.9 → 78.1 and 30.5 → 25.6 ms respectively. The more complex connectivity component experiment showed no consistent total benefit and was discarded.
- `tools/floor_prefetch_test.gd`: 27 checks including native-grid and half-cell ties, real keyboard World travel/entrance, exact prepared plan consumption without early saves, flag/seed cache isolation, stale jobs, next floor and saved extinguished camp. Updated dungeon guide and strict test inventory. Full-resolution shader compilation remains separately measured.

## 2026-12-27T18:55:00+01:00 — Safe live-map background preparation and shader isolation

- Keep asynchronous prepared floor plans, imported textures and exact idle arena ground on the World Map. Stop hidden main-thread GDScript compile stages during ordinary world movement/idle and unrelated menus; compile only after actual V selection or explicit Preparing floor panel. Paired real 15s moving-map warm frame p50 30.66→27.98ms, p95 60.02→46.31, p99 165.48→80.17, max 376.42→189.80; same travel distance, more moving frames. First warm floor transition 1.667→2.788s, explicitly reported responsiveness tradeoff.
- Isolated actual 8×8 shader first draw 7.310s cold versus .214s same disk cache; source load 3.8ms. Official Godot 4.8 Compatibility/2D cannot precompile pipelines asynchronously. Rejected individually threaded script stages (39 RefCounted engine leaks) and separate below-normal-priority renderer/cache experiment (slower map, 10.03→9.68s actual initial floor, no robust gain); no hidden shader draw or resolution change.
- Actual World preparation audit 7/7 both headless and Compatibility; existing arena expansion 27/27, startup 21/21, encounter flow 22/22 and regional encounters 49/49. Affected `abbey4/expedition/expedition.gd`, `tools/{world_preparation_test,world_preparation_profile,lighting_compile_probe,encounter_entry_profile}.gd`, test inventory, game-flow/wilderness guides.

## 2026-12-27T18:39:10+01:00 — Exact surface-entry caches and regression registration repair

- `abbey4/world_region.gd` retains only immutable authored data and shader input texture references, copies private image handles and prop/bridge dictionaries, and rereads user extras on each entry. Actual native fields/prop/bridge pigment, independent material uniforms and edits, and pre-CRT World A/B/A are byte-identical. Paired actual Compatibility authored setup median 25.03 → 4.30 ms, not total screen entry time.
- `abbey4/settlement_population.gd` caches exact fixed clearance and incremental nearest-actor gaps during seeded initial position selection only, bounded by the authored spawn count. Compatibility placement-only medians Town 27.30 → 15.58 and Village 23.12 → 6.05 ms; full raster roster time varies, so the original initial pose order is unchanged. `tools/settlement_entry_test.gd`, `tools/world_entry_cache_test.gd`, and opt-in `tools/surface_transition_profile.gd` cover exact native evidence, actual view, editor isolation, and repeated entry timings.
- Renamed registered `encounter_terrain_profile.gd` and UID to `encounter_terrain_test.gd` (manual encounter entry profile stays manual). All three strict graphical list partitions enumerate successfully. Updated the seasonal actual mounted-settlement release regression to require normal time throughout a bounded physical coast, not immediate stopping, retaining foot/World, dungeon and wilderness checks. Seasonal 54/56 headless/Compatibility, terrain 16/16 both. No production clock or momentum change.
- Updated `documentation/{world-map,testing,wilderness-encounters}.md`. Physical Windows renderer benchmarking remains separate.

## 2026-12-27T18:37:00+01:00 — Full-resolution transition responsiveness

- Approved one-or-two layer physical light sampling through one `shade` call site (unchanged 1280×720 native buffers, materials, ray/lighting math and full-resolution rendering). Actual cold GL first dungeon 26.632→15.601s in one route, 17.177→14.696s in another; same-process warm render medians no regression. 120 nontrivial exact full-frame comparisons across 10 actual scenes, true fading passage/tree witnesses, Boss1, flat arena, reconstructed historical shader source exactly matched. Actual paired profile and `transition_shade_test.gd`.
- Play defers unused Camp and HirePreview script graphs to first actual use and retains them; actual three-pair headless pointer median 1517→1134ms, with unchanged audio preparation. First dungeon uses the existing bounded texture/script prep over visible preparation frames: CPU peak 1696–1767→302–393ms, total 1.85–1.87→2.00–2.29s. No title precompile transfer, state/seed/loot/save/visual change. Actual startup 21/21 graphical and headless; outdoor specialization 40/40 graphical with exact buffers; floor loading, floor persistence 52, camp 36, hire dog 199, follower roster 287 headless.
- Affected `abbey4/{lantern.gdshader,expedition/{expedition,wilderness_preparation}.gd}`, focused shade/startup tests, manual actual route profiler and graphics test inventory, game-flow/lighting/performance guides. Physical Windows GPU and Play.cmd execution unavailable.

## 2026-12-27T18:22:08+01:00 — Revert Intel UHD visual downgrade

- Restored `abbey4/abbey.gd`, `abbey4/lantern.gdshader`, and the lighting audit tool to the full-resolution implementation from the parent commit. The 640×360 lighting fallback and its source-pixel override are removed.
- Relaunched the original game path through `abbey4/Play.cmd`. The user requested this rollback after reviewing the lighting quality; performance notes now mark the temporary measurements as reverted.

## 2026-12-27T18:09:27+01:00 — Intel UHD lighting pass performance fallback

- `abbey4/abbey.gd` and `abbey4/lantern.gdshader`: regular launches on Intel UHD render only the expensive world-light shader at 640×360, then nearest-upscale into the unchanged 1280×720 compositor. World/material buffers, actors, incense, HUD and final frame stay native size. The source-pixel uniform preserves world-coordinate mapping. Script-driven graphical tests stay full resolution unless explicitly forced.
- On the local Intel UHD OpenGL Compatibility renderer, fenced dungeon-night median/p95 went 53.106/76.783 → 39.508/40.558 ms; eight close fire zones went 86.902/119.220 → 65.940/76.371 ms. Shared-load runs varied; these are not game-wide FPS promises. Final-scale captures were reviewed and the lighting audit passed with zero failures for day/night, distant/near fire, repeated night and blood reflection.
- `abbey4/tools/lighting_optimization_audit.gd` can optionally capture final frames. Updated `documentation/performance-gauntlet.md` with measurements, hardware scope and visual tradeoff.

## 2026-12-27T17:41:49+01:00 — AtEase runtime fixture follows genuine resident mount state

- `abbey4/tools/at_ease_runtime_test.gd`: Windows CI selected the first three of five Town knights, although three or four now ride. Independent baseline reproduced six failed assertions: two mounted witnesses used real native saddle key z=3, one on-foot witness passed; the old test forcibly called the pedestrian-only `_stop` on riders, which live mounting dispatch never does. Run the existing duration, motion, exact cached native planted pose and exit checks for every real on-foot knight across actual initial entry and two deterministic population variants (at least three independent witnesses), and independently test that actual mounted knights pause and resume with native saddle keys and never plant a weapon. No production behavior or layout changes.
- Two independent headless runs passed 104/104, actual Compatibility 115/115; existing settlement animal/mounted regression 17/17 headless and 21/21 actual. Original dungeon/Town rendered captures reviewed; genuine mounted equipment and hover masks retained. The first isolated Linux graphical launch reported its shader cache directory was not yet created; actual rendering and regression completed. Windows CI remains separate. Updated `documentation/combat.md`.

## 2026-12-27T17:41:00+01:00 — Measured wilderness entry latency, exact terrain and outdoor shader

- The actual V-picker baseline isolated the first cold Software Compatibility shader render (22.922s of 25.332s); CPU navigation was only 3–10ms. Approved outdoor-only compilation now removes impossible roof/dungeon branches and zero-area wall sentinel visibility rays, using the original lantern source and cached derived Shader; original dungeon/flat source and resource unchanged, fallback with real roof/wall geometry. Cold click→first render 12.820s (49.4% faster), warm disk cache 4.220s vs 4.458s; no title/travel shader freeze transfer.
- Exact native terrain blit/sparse edits and cached grass blend; stationary world ground prep after 250ms without consuming serial, movement, seed, clock, save or loot; stale jobs cancel and reap. 16 exact reference/cancellation checks, real picker idle/Back/moved-seed and save/resume. Eight actual rendered fixtures old-old-new-new-old 96 full image comparisons exactly equal including visible actors, props, puddles, dynamic lights, fog, tree underpass, day/night/dusk; Compatibility 40/40 and headless 7/7. No physical Windows GPU timing. Existing encounter flow 22/22, regional 49/49, wilderness 100/100, outdoor night 8/8; actual arena expansion 27/27 headless and Compatibility.
- Affected `abbey4/{abbey.gd,lantern_visibility.gdshaderinc}`, `expedition/{expedition,wilderness_art,wilderness_preparation,wilderness_floor,wilderness_light_shader}.gd`, tooling/manifest and wilderness/performance guides.

## 2026-12-27T17:34:42+01:00 — Settlement shop labels require visible building art

- `abbey4/travel_view.gd`: named services on authored Town/Village maps are now labelled only when the camera intersects actual nontransparent native pixels of their building. A visible interaction-marker rectangle or empty corner of the building texture no longer produces a floating offscreen label. Partially visible art is still labelled, with the original fixed text pitch, safe-area placement, label hit range and exit-gate/path behavior. Cropped native service images are cached lazily and decisions reused for an unchanged camera; the editor's live layout reload invalidates both caches.
- `abbey4/tools/settlement_scroll_test.gd`: independent per-native-texel visibility oracle at 1,524 sampled camera positions across four zoom levels in both maps, plus exact marker-only, transparent-corner, partial-art and offscreen edge witnesses. Actual headless 140/140 and Compatibility with review captures 161/161. `abbey4/tools/settlement_editor_model_test.gd`: moved the real shop four units into an exact cropped camera boundary, verified the label appears on live reload, then disappears on Reset+Save; 73/73 headless. World-map guide updated.

## 2026-12-27T17:33:08+01:00 — Full-crown long male hair

- `abbey4/{studio_hair_beard_art,wardrobe}.gd`: replace the former crown with a perforated center and short stepped nape by five continuous, textured native directional hair plates, reflecting for all eight headings. Hair reaches 3–4 native texels farther down, with distinct face-framing locks and a tapered rear drape. An exact native under-raster of the three upper face scanlines seals fractional Guard scalp edges. The existing Angel uses this same hairstyle; short hair, tonsure, raised cowl, closed helmet, coif and other body types retain their previous rules. No character-creator additions or saved appearance migration.
- `tools/studio_hair_beard_test.gd`: verify 272 actual scalp, tip and face witnesses through Idle/Walk/Guard/Across; matched pigment/material alpha and exact closed-headwear concealment in all headings and three motions; intentional tonsure exact across eight headings. Actual Studio and detached Test captured and visually reviewed all eight headings. Native Angel audit 1,939/1,939 (five-pixel stature and feather artwork retained), actual Angel Studio 72/72. Focused 44/44 headless and 69/69 Compatibility. Physical Windows renderer not independently executed.

## 2026-12-27T17:29:32+01:00 — Heraldry Studio gallery frame clipping

- `abbey4/heraldry_studio.gd`: Godot's ItemList clips to its outer control rectangle, so the ornamental panel style did not prevent scrolling icons, captions and selected tiles from painting over its gilded rim. Render the original frame as a separate enclosing PanelContainer with a 14-logical-pixel protected inset; retain the native tile art, four/five gallery columns, existing external geometry and selection behavior. Composition and saved arms unchanged.
- `abbey4/tools/heraldry_outfit_preview_test.gd` now drives genuine wheel scrolling and tile selection, comparing rendered frame pixels before/after scrolling in both galleries at 1280×720, 1024×576 and 800×450. Actual previous frame comparisons showed up to 5,901 altered rim pixels; all six fixed comparisons have zero. Headless 39/39; X11/Mesa Compatibility 62/62 including the native outfit and apply/cancel assertions. Character-creation guide updated.

## 2026-12-27T17:23:57+01:00 — Actual rebuilt Tavern recruitment click regression

- `abbey4/tools/follower_roster_test.gd`: the preceding woman's successful hire recreates the Tavern's VBox. The old test clicked its new Bard row before a layout pass; a real headless diagnostic measured the immediate rect at (0,0) 338×38 and the genuine laid-out rect at (169,431) 486×38. Wait three actual frames, check every real row's nonoverlapping onscreen bounds (including the separate Dog row and Back), and verify the actual Bard hover before clicking its center with the same mouse input. Also check every row at the smaller graphical window size. No production menu or hire behavior changed.
- Three independent integrated headless runs passed 287/287; actual X11/Mesa Compatibility passed 288/288, including the complete exact hire/payment/appearance transaction, both field and dungeon Bard lute animations, and small-window recruitment layout.

## 2026-12-27T17:23:46+01:00 — Make fresh Godot launches direct

- Normal `Play.cmd` launches now let Godot start the project and handle its first asset import, instead of requiring a separate headless editor import and cache probe that can fail in restricted Windows profiles. Explicit `-Verify` keeps its import and verification flow.
- Updated the playable-demo quickstart with the Windows launcher, Godot 4.8+ discovery, `GODOT_BIN` fallback and editor import path. A real `Play.cmd` launch reached `game_menu_ready` on Godot 4.8; no test suite was run.
- Affected: `abbey4/Play.ps1`, `documentation/playable-demo.md`, `documentation/update-log.md`.

## 2026-12-27T17:23:39+01:00 — Companion canine landing follow-through

- `expedition/follower_party.gd` now carries a bounded portion of a companion dog's measured leap speed into the native planted phase, using the existing GroundDust cap/deceleration and checked dog-body microsteps that stop at masonry, player, mounted horse or other living actors. The authored landing continues on the committed heading even when its original victim dies; no second bite or duplicate touchdown dust. Dry-ground dust comes from the same existing emitter, excluding liquid/blood. Impulse is transient and clears on interruption, recovery or stage transfer; human follower logic and shader are unchanged.
- `tools/hire_dog_test.gd` passed 199/199 headless and 200/200 actual Compatibility, including native leap bite, authentic target death and retained forward landing, ground-slide cap/end, dry touchdown and no second dust, and real solid-wall interruption. Companion guide updated.

## 2026-12-27T17:17:10+01:00 — Tavern dog companion

- Town and ordinary Village Taverns now offer a single visit-bound Dog for 6 gold alongside existing human offers. Name confirmation (1–24 characters) is an atomic checkpoint purchase; cancel, invalid name, party capacity and failed save do not charge or remove stock. Five native coats share the exact production dog art; named records have only Combat and no human clothing, gear or roles. In settlements, World Map and camp the companion uses the persistent party, with native eight-direction movement and idle art. Dungeon/wilderness autonomous Strike and Leap follow the actual canine attack profiles and collision-safe ground trajectory, one contact per attack through ordinary foe damage/guard/loot, independent enemy targeting and HP, and no fabricated sword or weapon trails.
- Changes: `expedition/{expedition,follower_roster,follower_party,dog_follower_rig}.gd`, `surface_party.gd`, `abbey.gd`, `painting.gd`, `lantern.gdshader`. The unique follower material ID preserves native canine RG normals and coverage with a dedicated blue tag carrier; physical humanoid material path unchanged. With the independently animated HUD aim marker frozen, the original and updated shader produced byte-identical actual human-only dungeon and outdoor pigment, material and lit buffers (921,600 pixels each, six comparisons; A/B/A restoration also exact). Compatibility dog receiver confirmed real native tag coverage.
- `tools/hire_dog_test.gd` passed 190/190 headless and 191/191 actual Compatibility, including 160 exact native pose/coat material pairs, real Tavern UI naming, save failure rollback, cap, ordinary Village, bite/leap/injury and camp/save. Existing follower-roster (287), follower-party (50) and UI shop/hire gauntlet (18) passed headless. Added launcher/graphical registration and updated follower/testing guide. Physical Windows CI execution remains separate.

## 2026-12-27T17:14:03+01:00 — Raven bill curves downward

- Following the profile review, revised the two-jaw model to bow the distal upper ridge and shared mandible seam downward, retaining the already approved black pigment, independent wedge tail, width/length, body and flight poses. All 12 side idle profiles now descend 2–3 native pixels from the substantial proximal ridge to a connected tip at row 33 instead of the previous horizontal row 31; all 24 diagonal idle profiles preserve the physical curve under perspective foreshortening. The head stops just above the ground-contact plane during Peck rather than forcing the curved bill through the floor. Rebuilt all 272 paired directional poses, 34 physical caster and solar frames in place, exact hit masks and preview bank. All 1,330 unrelated caster frames byte-identical; stable ID, body scale and gameplay unchanged. Affected `asset_sources/passive_wildlife/bake_crow.py`, `Crow.blend`, paired crow assets, shared caster archive, enemy/source guides and `crow_test.gd`.
- Reviewed magnified six-direction profile comparison and actual gameplay day/night/lantern. 31/31 headless, 51/51 actual Compatibility. Exact same 102 actor pigment, material and coordinates across the lighting states; 2,620 same-coordinate unchanged native ground texels dim from .475 daylight to .147 moon. Deep near-black pigment remains visibly darker than ground and preserves spectral moon wash/warm lantern gain; the moon ink is deliberately added after reduction and may slightly lift very black pixels, so the oracle no longer assumes every black texel monotonically brightens in sunlight. No lighting shader/runtime change. Physical Windows renderer not separately verified.

## 2026-12-27T17:13:44+01:00 — Strengthen settlement contact and native rider verification

- `settlement_contact_test.gd`: an actual on-foot resident is chosen for pedestrian shove checks. Keep the prior push distances, walking pose, exact separation, no inventory mutation and retreat requirements; active mounted residents and dogs remain present. Check mounted actors' actual longitudinal capsules rather than their conservative broadphase radii, and avoid unrelated animal/horse bodies along the foot-test lane. Two new isolated checks prove that a mounted resident physically stops contact without being pushed and remains escapable.
- `settlement_animals_test.gd`: exact combined native alpha mask audit now includes every opaque horse AND rider source texel across all 16 directions/standing/walking poses, requiring independently visible rider cells. Removed arbitrary minimum crop dimensions that depend on the randomly offered knight's genuine wardrobe and heading. No production movement, art, or collision changes.
- Three independent integrated headless runs passed both settlement suites (34 contact and 17 animal checks each), preserving all earlier geometry checks and actual save/identity paths.

## 2026-12-27T17:12:00+01:00 — Mounted hoof dust silhouette refinement

- Separate fuller rounded, dither-edged 17×13 native hoof billows from the deliberately small 11×7 enemy scuffs. Warm layered earth pigment and lateral diffusion remain anchored at the rear hoof contact; hard pixel alpha avoids double-darkening. Preserve cadence, particle cap, all physics, lighting and collision checks. Side-on open real arena witness and organic coverage/decay audit. 39/39 headless and 41/41 actual Compatibility; open outdoor side-on and native 2× town/village captures inspected, dust-off render still exact.

## 2026-12-27T17:06:01+01:00 — Settlement dogs, grazing horses and mounted residents

- `settlement_animals.gd`, `settlement_population.gd`, `settlement_mounted_art.gd`, `travel_view.gd`: four Town and three ordinary Village dogs, plus four Village pasture horses with quiet graze/walk/gesture poses. Three to four existing knights, up to two eligible male burghers and rarely a common man ride in Town. Original 35/20 human counts, clergy/women restrictions, Tavern identity and Village D leper test remain intact. Independently seeded animal/horse choices, physical capsules, low-speed dog yielding, current editor obstacle recovery, original native coats and exact mounted saddle/stirrup/forehead depth and shield/polearm overlay. Mounted hover uses the combined native silhouette; ordinary dogs/horses never receive human names or alter saved ownership.
- `settlement_animals_test.gd`, `tools/test_inventory.json`, `documentation/world-map.md`: actual Game Demo town/village audit 17/17 headless and 21/21 graphical, sixteen native horse/rider mask poses checked, actual mounted knight, Town dog, grazing horse and Village dog captures reviewed. Headless existing settlement population 88/88, contact 32/32, horse 38/38, editor navigation 29/29, chatter 28/28, nameplates 22/22, scroll 138/138, sampled segment audit 22/22; Compatibility names 26/26 and chatter 30/30. Physical Windows/remote CI unverified.

## 2026-12-27T17:05:00+01:00 — Ground momentum and native dust

- Preserve the established wilderness horse coast, adding hoof scuffs on real fast braking; extend short, collision-aware release momentum to settlement riding. Carry measured landing momentum into a capped, swept planted slide for the Leaping Demon and canine leaps, without increasing the attack window. Ground knockback kicks up restrained dust only on resolved motion. Shared transient native dust uses hard-alpha pigment/material, depth and dry-ground checks; no added lights, RNG contamination or persistent particles. Preserve optional physical landing state across saves.
- Verified 38/38 headless and 40/40 actual Compatibility checks, including visible paired particle buffers and pixel-identical no-dust pigment/material/lighting. Existing canid, leaper, horse, mounted charge, mounted obstacles and settlement horse suites passed (323 checks). Native touchdown, shield bash and wilderness/Town/Village braking captures reviewed.
- Affected: `abbey4/{ground_dust,horse_drive,abbey,painting,canid_tactics,travel_view}.gd`, `expedition/{floor,wilderness_floor}.gd`, new registered ground momentum audit, horse/combat/enemy guides.

## 2026-12-27T17:01:49+01:00 — Exact projected-corner brazier and flame regression

- Reproduced the sole failed remote Compatibility fixture at `377cdac`: its camera stood inside the authored arch and the later lintel projection had already concealed the brazier's unequivocal wall-face pixels even with depth disabled. Of 99 before/after owner pixels, all 73 cap pixels were in the intended jamb reveal and 26 physically clear. The paired native material images were identical, so this witness could not test partial solid-face clipping.
- `abbey4/tools/projected_actor_occlusion_test.gd` now selects a real reachable corner outside ambiguous arch cutaways, independently intersects physical cardinal/oriented wall prisms (not diagonal broad-phase AABBs) and keeps cap/tangent geometry out of unconditional face claims. The actual lit brazier is legally placed with its associated fixture, then projected native owner cells are checked individually, including the high owner-bank bit, positive clear/hidden samples, restoration to masonry and flame, zero introduced tags and zero unrelated pigment/material changes. No production code, light, shadow or art changed; `documentation/testing.md` records the strengthened oracle.
- Actual seed-42 Game Demo headless 5/5, Compatibility 9/9 twice. Final witness: 104 wall-face occluded owner cells restored exactly, 51 clear cells kept, 23 light-flame cells restored; zero classification misses, introduced owners, unrelated material or pigment-only differences. Original Leaping Demon witness still clips exactly 310/659 cells, and both pre/post native material PNGs match the original audit byte-for-byte. Inspected actual equipped-lantern and global-debug fixture screen captures before/after. Physical Windows GPU not separately verified.

## 2026-12-27T17:00:52+01:00 — Black Raven with a longer pointed bill

- Studied the [Cornell Lab Raven photographs](https://www.allaboutbirds.org/guide/Common_Raven/id), [USFWS side-profile](https://www.fws.gov/media/common-raven-sidejpg) and [RSPB identification references](https://www.rspb.org.uk/birds-and-wildlife/raven). Revised the existing articulated bird with two closed substantial black mandibles joined at a long pointed tip, a few throat hackles and a graduated wedge tail, no copied photo pixels and no body/wing enlargement. Its six side-profile Idle frames now end at 37/18 with one pointed tip texel instead of the earlier short 35/20; Peck contact uses row 39 just above the native anchor. Reworked the black ramps to mean raw luma 21.55/255 from 36.93, retaining at least 12 distinct near-black colors per frame.
- Rebuilt all 272 paired directional native poses, exact hit masks and preview bank, 34 physical voxel poses and 34 true mesh solar sample sets in the existing crow slots. All 1,330 unrelated caster frames byte-identical; stable ID, ground anchor, flight/idle/peck timing, world scale and save/encounter logic unchanged. Affected `asset_sources/passive_wildlife/crow-*`, `Crow.blend`, `bake_crow.py`, `abbey4/art/crow_*`, shared `enemy_shadow_voxels.res`, enemy guide and `crow_test.gd`.
- Reviewed the complete eight-heading native before/after, actual Studio and movement, plus actual day/moon/lantern play. Crow/Raven 29/29 headless and 48/48 actual Compatibility, including connected silhouettes, exact new bill registration, all 103 actor pigment texels unchanged across frozen lighting conditions, visible native tone counts 13/6/60. Other headless checks: ambient idle 13, Entity Studio 216, Enemy Spawner 107, passive wildlife 75 and actor shadow binding 33, all passing. Physical Windows renderer not separately verified.

## 2026-12-27T17:00:22+01:00 — Portable regression screenshot destinations

- Windows CI passed all 2,211 Censer assertions on 377cdac but rejected its Linux-only literal screenshot path. Use Godot's platform-native temporary directory for every hardcoded test PNG destination, including Censer, Halo, hire preview and Horse Equipment. Assert successful artifact export instead of silently ignoring it. No game runtime, assets, shaders, or acceptance checks changed. Actual Linux headless Censer 2,212/2,212 and Halo 1,986/1,986; actual Compatibility Censer 2,214/2,214, Halo 1,987/1,987, hire 19/19 and horse equipment with explicit preview 46/46. Verified written PNG files. Physical Windows CI pending.

Affected: `abbey4/tools/{censer_swing_test,halo_walk_test,ui_shop_hire_gauntlet_test,horse_equipment_test}.gd`, `documentation/update-log.md`.

## 2026-12-27T16:30:16+01:00 — Versioned upper-tier roof fissure regression

- The Windows explicit launcher tail contained a stale first-floor-only live witness. Retain the original unversioned seeded checks; validate the real versioned floor 1/2/3/4 aperture counts of 3/2/1/0, exact packed geometry/slants and wet pool registries, zero unused slots, noon and midnight behavior, exact reopened floor-two state, and an unversioned legacy floor-three restore with no ceiling source. No runtime lighting, layout, save or native assets changed.
- `abbey4/tools/roof_fissures_test.gd` and `documentation/lighting.md`: corrected audit passes 694/694 headless and 710/710 actual Compatibility, including real noon/night pool luma of 0.510/0.000 on floor two and 0.399/0.000 on floor three. All 70 explicit launcher calls after weapon expansion passed on the independent Linux a685b7d checkout after correcting this witness, preserving exact arguments, success evidence, error scanning and corpse-resume ordering. Physical Windows follow-up remains separate.

## 2026-12-27T16:30:08+01:00 — Discovered headless audit and oriented geometry witnesses

- Ran all 41 tracked tests not explicitly called by `Play.ps1` or registered in its graphical manifest with the launcher-equivalent fixed 60 FPS headless entry points and isolated save/cache paths. 38 passed as-is. Corrected stale navigation and randomizer assertions, then both tests passed (55 navigation checks, all 35,066 paired route rays across five rounds, and all 64 deterministic randomizer rolls plus actual admin save/reload/arena cases). The separate Boss-1 grid prewarm discrepancy is handled by the dedicated collision fix.
- `tools/navigation_path_audit_test.gd` retains all prior cardinal ray oracles and adds independent world polygon/edge clearance comparisons and explicit actual diagonal face, end, AABB-only corner and rounded edge witnesses. `tools/randomizer_test.gd` checks the intentionally nonrandomized optional cape/cloak against exact defaults, with every randomized field still required to use the exact finite palette. No gameplay or art changed in either witness. Updated the discovered count to 313 (306 headless-capable / seven graphical-only) in the testing guide.
- Remaining unmodified headless suites include 8,810 attack-depth poses, 6,492 shield/head and 2,304 mace-ribbon poses, 249,480 tattering samples and 3,456 tattering pose variants, 2,688 sword sweeps with 1,275,348 contact and 24,192 actual steel pixels, 364 follower-contact checks, 513 player trace checks, 111,525 exact boss capsule comparisons, 651 exit-room checks, 131 enemy tier checks, 464 heraldic field pairs and all 263 preserved source charge plates, 495 composed reference designs, 27 launcher-cache attestation checks and all other assigned suites, each zero failures. Physical Windows execution remains CI's separate responsibility.

## 2026-12-27T16:29:00+01:00 — Prewarm true Boss-1 navigation clearance

- Prewarm the actual stable Boss-1 Basilisk radius 58 at species configuration rather than building orphan radius 23 and allocating radius 58 during the first obstructed approach. Ordinary/debug Basilisk retains radius 23. The newly verified large-radius grid exposed a genuine authored-perimeter collision defect: a nearer outward crate face could return an impossible unchanged coordinate at the wall. Enforce the existing custom-floor physical inset for resolved candidates and prove out-of-inset grid nodes blocked directly; no procedural geometry/lighting changes. Keep the exact full-solver grid oracle and independently audit west-wall cells and their true wall/rock/prop clearance. Floor performance 52/52, Boss-1 79/79, ordinary Basilisk 49/49, floor loading and stone stairs 824/824 headless. Affected: `abbey4/abbey.gd`, `expedition/floor.gd`, `tools/{floor_persistence_performance,boss_one}_test.gd`, floor performance guide. Actual Boss-1 Compatibility 80/80.

## 2026-12-27T16:28:54+01:00 — Combined stair and regression verification

- Integrated all art, gate, combat and AI changes and reran exact native and live tests without failures: stairs 824 headless and 122 Compatibility, nine-floor 4,402, regeneration 13, progression 33, both floor loading modes, prop-loot, light furniture 432, overnight 30, Boss-1 78, diagonal walls 25, flight 29, turning 99, wolf pack 28, arena lighting 16. The formerly unrun graphical tail now has verified results including starter recovery, enemy spawner 107, Raven 46, dungeon camp 61 (the two resource-killed processes were rerun successfully in isolation). All nine previously reported suites plus historical Wardrobe passed the combined graphical audit. Actual opposite-face door projection remained byte-identical in the independent 59-check audit; every checked doorway used the registered face. Physical Windows launch probe passed, full Windows verification awaits the newest audited commit.
- Clarified in `documentation/dungeon.md` and `dungeon-progression.md` that previously visited procedural floors are preserved, whereas new and explicitly regenerated floors opt in to cardinal gates.

## 2026-12-27T16:22:30+01:00 — Lodged halberd thrust regression witness

- Correct obsolete halberd alternate-thrust multi-target oracle after the intended lodged-stab change. Both hands now prove nearest-target contact against reversed actor ordering, one wear tick, original delayed shove, constant extended pose with no trail, closed contact throughout withdrawal; a real two-enemy atlas witness repeats the case. Primary halberd slash and both axe attacks still require exact multi-target damage. No runtime or weapon art changes. Headless weapon expansion 2,193/2,193, actual Compatibility 2,199/2,199 (held-thrust screenshot inspected); Studio 33, follower native contact 480, pole weapon 4,852, combat refinements 127 and continuous aim 12,936 focused headless checks also passed. Affected: `abbey4/tools/weapon_expansion_test.gd`, combat guide.

## 2026-12-27T16:14:09+01:00 — Register the complete dungeon camp audit

- Corrected the stale graphical success string for `abbey4/tools/dungeon_camp_test.gd`; actual Compatibility completed all 61 checks without failures, including the three organ-HUD assertions that increased the earlier 58-check inventory. This only changes exact runner evidence, not the test or runtime.

## 2026-12-27T16:13:00+01:00 — Ascending stone flights and cardinal exterior gates

- Redesigned the ascending passage as a receding flight with separate horizontal treads, lit nosings and shaded risers, with distinct round upper-monastery, pointed catacomb and irregular cavern contours. Studied surviving medieval stone stair photography from Dover/Conisborough and English Heritage Warkworth Castle, retaining 36×56 native cells and matched relief. Boss-1 locked grille remains the upper original.
- Fresh procedural floors carry `cardinal_gates_v1`: both entry and descent choose seeded long exterior faces in all four cardinal directions, reserve 32 units beyond the door's half-width at wall ends, reject crossing jambs/corners and thin/short masonry, and validate both player and ordinary routes. The two rooms stay distinct and the bonfire remains in the exit room. The worker cache keys the new bit and regenerates old saved plans exactly (90 previous-generator comparisons).
- The non-south faces project a tightly registered alpha-masked native patch from the same paired masonry atlas by real wall owner, face normal and along-wall position. Transparent texels fall back to the original side strip, and the ground descent rotates towards the actual clear interior. South-face and authored Boss-1 projection use the original path. No new collision holes or wall shadow slots.
- Tests: 540 floor stress plans / 4,346 checks, 90-plan latest cache matrix / 748 checks, 90 legacy plans exactly equal, 92 headless rendered-entry checks, 122 actual Compatibility checks with paired native patch and all real gate-face black aperture witnesses, including Boss-1 unlock. Updated the older expedition flow witness to isolate its synthetic wall and require persisted Basilisk defeat for final completion. Floor loading, irregular layout runtime (15), exit-room runtime (12), regeneration (13), enemy tiers (40), flight (27) and dungeon light furniture (27) passed. Actual 1280×720 centered/lateral captures reviewed; no physical Windows session.
- Affected: `abbey4/expedition/{expedition,floor,floor_plan_cache,layout}.gd`, `abbey4/{masonry,ink.gdshader,lantern.gdshader,wall_projection.gdshaderinc}`, `abbey4/art/dungeon_props/stone_stairways*.png`, `asset_sources/dungeon_stairs/bake.py`, stairs and affected cache/expedition tools/manifest, dungeon and verification guides.

## 2026-12-27T16:08:52+01:00 — Shared enemy facing in camp and flight

- Correct shared enemy facing on calm hearth early returns: simulate the ordinary turn clock from the physical fire bearing and use that registered heading in the seated/standing pose. Older camper saves initialize lazily again; stunned escape ticks also advance the same clock, and already-kneeling mercy actors obey the ordinary rate cap after their immediate initial kneeling turn. No changes to camp alarm, flight pathing, attack commitment or equipment. Extended `enemy_turning_test.gd` covers real camp and ordinary dormant save/re-entry, stunned flight, mercy and directional boundaries: 97/97 headless, 99/99 actual Compatibility, real camp and committed attack captures inspected. Adjacent dungeon furniture 432/432 both, flight 27/27 headless and 29/29 Compatibility, bandit 102/102 headless. Affected: `abbey4/{enemy_facing,bandit_enemy}.gd`, `expedition/floor.gd`, `tools/enemy_turning_test.gd`, enemies guide.

## 2026-12-27T16:08:16+01:00 — Dungeon wolf discovery and pack coordination

- `abbey4/wolf_pack.gd`, `abbey4/expedition/floor.gd`: an undiscovered dungeon wolf cannot reserve a pack lead/ring slot or transmit a stale alert. Individually illuminated wolves can still share a finite actual visible packmate deadline. No change to ordinary standalone and outdoor wolf coordination, dog independence, light thresholds, retreat, contact or art.
- `abbey4/tools/wolf_pack_test.gd`, graphical manifest: replace the old distant-unlit expectation with actual carried torch discovery, undetected dark escape, subsequent real discovery of the second wolf, exact group formation, exclusion of a neutral unlit member, finite alert sharing, stale deadline rejection, and expiry. Never access a missing alert key on a failure.
- Godot 4.8 headless: wolf pack 27/27, canid leap 87/87, animal tactics 111/111, dungeon flight 27/27. Actual X11 Mesa Compatibility: wolf pack 28/28 and dungeon flight 29/29. Physical Windows/remote CI unverified.

## 2026-12-27T16:04:15+01:00 — Black Raven plumage and visible rename

- Repainted the source bird's ten material ramps toward near-black, subtly cooled feather surfaces with restrained lighter coverts. Rebaked all 272 native poses and direct-cropped Enemy Spawner preview; Studio and spawner now say Raven but keep the original crow ID and existing saves. All 31,560 opaque native texels retain exactly their prior alpha; mean pigment luma 66.56→36.93 (0–255). The full matched relief, material IDs, collision/hit mask, voxel data, solar samples and per-frame anchors were byte-identical; no species behavior, scale, placement or timing changed. Affected `asset_sources/passive_wildlife/{Crow.blend,bake_crow.py,crow-all-poses.png,README.md}`, `abbey4/art/crow_turn{.png,_preview.res}`, `enemy_kind.gd`, `enemy_studio_rig.gd` and enemy guide.
- Expanded `crow_test.gd` to validate all 272 black palette ramps, actual Studio and spawner labels, and exactly 98 registered actor pigment texels under the same frozen noon, moonlight and actual lantern-lit gameplay pose. Native luma 0.131; lit means 0.151/0.090/0.131 with 25/12/77 visible tones. Reviewed all headings and real daytime/nighttime captures. Raven 27/27 headless, 46/46 actual Compatibility. Related headless enemy spawner 107/107, ambient idle 13/13, entity Studio 216/216 and passive wildlife 75/75. No physical Windows test.

## 2026-12-27T16:02:52+01:00 — Plate-style bascinet metal finishes and merchant coverage

- Both Bascinet and Plumed Bascinet now accept the exact polished/ordinary/dark/blackened steel swatches from the existing plate palette. Native metal and ferrule pigmentation varies while silhouette, relief, heraldic feather, armor mechanics and item IDs stay unchanged. Legacy appearances inherit the existing steel color until a physical choice is made. Item Spawner and EQ offer the four finishes (right-click and Shift+right-click respectively); both remain available at the Armorer; Studio Head and detached Test carry independent finishes including Elder. Physical items preserve dye through copies, presets, save and ground transfers. Affected `abbey4/bascinet_art.gd`, `item_dyes.gd`, `item_icons.gd`, `equipment_data.gd`, `equipment.gd`, `wardrobe.gd`, `elder_headwear_art.gd`, `sprite_studio.gd` and `studio_layer_dropdown.gd`.
- Fixed the incomplete merchant regression oracle: stackable dungeon-earned keys intentionally never appear for sale. Every other tradeable ID still appears in exactly one merchant; live Armorer purchases now exercise both helmet IDs. Updated `expedition/town_shop_catalog.gd`, `tools/town_shop_catalog_test.gd` and registered test evidence counts.
- Focused Bascinet audit passed 494/494 headless and 504/504 actual Compatibility, including 64 native eight-direction metal variants, unchanged plume/material, actual item grants and EQ checkpoint, Studio/Test and four dungeon captures. Inspected full native turnaround and actual screenshots. Town stock 89/89, spawner dye 152/152, decorative hats 376/376, fine armor 21/21, cloak inventory 31/31, Equipment right-click 138/138 actual Compatibility. No physical Windows renderer access.

## 2026-12-27T16:02:09+01:00 — Preserve reviewed wardrobe witnesses and complete graphical CI

- Replayed the complete frozen A/B native comparison in the exact pre-rim commit `e473ae9` and approved rim commit `3143750` (which includes `9b349b6`). All 288 original/reviewed-south buffer digests matched before the two shield edits. Their only Wardrobe source changes are closed shield-rim erosion and removal of exterior bevels; 1,403 pigment and 1,393 relief texels changed across 96 poses, with zero crest-detail changes. Current unmodified code exactly matches all 288 approved post-rim hashes. Preserved both original fixture files; new provenance-checked supplementary hashes bind every changed pose to both its original approved digest and exact historical rim commit. Headless 547/547, actual Compatibility 572/572; no production art changes.
- The previous graphical job timed out after 155 of 181 suites. The complete unchanged inventory now runs in three independent CI shards, non-fail-fast, with disjoint explicit partitions of 61/60/60 suites, isolated runner data and unique diagnostics. Single-process mode remains available for local verification; tested full coverage and non-overlap with list-only mode.

Affected: `abbey4/tools/{wardrobe_review_test.gd,wardrobe_approved_rim.json,run_graphical_tests.py}`, `.github/workflows/dungeon-shader-check.yml`, `documentation/{testing,update-log}.md`.

## 2026-12-27T16:01:53+01:00 — Isolate animated HUD from exact arena light comparisons

- Reproduced the reported `lighting_render_test.gd` failure on actual Compatibility: off-screen count 3 differed by 158 reference-frame pixels in a 20×19 region tracking the independently animated lung medallion. The lit scene was unchanged. Freeze the HUD process for the frozen-light trial but keep its full composition visible. No runtime, art, shader, or shadow logic was edited.
- Strengthened the 16 existing arena assertions: exact full unresized frame plus the native lit, pigment and material buffers for 1, 3 and 8 off-screen sources, and the same exact restoration after a real in-range source. The positive control brightened 16,176 visible reference-frame pixels, darkened none and preserved native pigment/material. Compatibility audit 16/16 passed. Three separate actual frozen day/night dungeon and flat arena scenarios returned all 45 native capture buffers byte-identical across old-old-new-new-old shader permutations; the early unmodified arena capture pairs (raw, CRT, material) are also exact. Darkness navigation headless 14/14 passed. Physical Windows GPU not exercised. Updated `abbey4/tools/lighting_render_test.gd` and `documentation/testing.md`.

## 2026-12-27T16:01:00+01:00 — Combat CI regression fixes

- Correct the real diagonal-wall no-contact roundtrip drift that invalidated exact debris clearance; preserve world coordinates unless local collision moves them. Restore original rank/tie/point head benchmark while independently checking new 2–3 native-cell extension (1,608 exact + 172 new contacts; 8,192 exact debris results). God mode uses actual flight/landing before the ordinary damage check, and mounted charge uses the full widened corridor envelope for its initial non-contact witness. Headless checks: God mode 32/32, mounted charge 56/56, multi-hit 566/566, combat refinement 127/127, diagonal wall 187/187, stamina 365/365, enemy guard 40/40 and latency 40/40. Actual Compatibility checks: 32 God mode, 56 mounted charge, 546 multi-hit, 133 combat refinement and 188 diagonal wall, all passed; mounted attack and diagonal masonry captures inspected. Affected: `abbey4/abbey.gd`, `abbey4/tools/{god_mode,mounted_charge,multihit_performance}_test.gd`, combat and performance guides.

## 2026-12-27T16:00:42+01:00 — Reconcile wilderness and overnight roster verification

- `abbey4/tools/wildlife_pool_test.gd`: reproduced the old brigands/dogs failure caused by the intentional reduction of ordinary bandit HP from 100 to 35. Keep every seed-local encounter factor (.55–.70 for weak bandits) and grade-zero equipment rule; now assert exact applied HP for each real actor, verify stable actor IDs, and freeze before a physics tick on entry/reload.
- `abbey4/tools/overnight_integration_test.gd`, `documentation/dungeon-progression.md`: retain the exact three guaranteed bandits plus the independently persisted upper-floor fauna records (at most two, only wolves/giant rats), rather than expecting all enemies to be human. Check the real saved actor IDs/species/health and the same burning bandit and both rosters after a checkpoint/reload. Production gameplay, old layout compatibility, all encounter data and the existing graphical assertion counts are unchanged.
- Local Godot 4.8 headless: wildlife 39/39, overnight 30/30, dungeon flight 27/27, enemy tiers 131/131, regional encounter 49/49, bandit enemy 102/102, ambient wildlife 36/36. Actual X11 Mesa Compatibility: wildlife 44/44 and overnight 34/34 including nine real scene captures; inspected brigand/dog encounter and dungeon hearth. Full remote CI and physical Windows remain unverified.

## 2026-12-27T15:59:21+01:00 — Crow idle and detached-flight CI corrections

- `abbey4/tools/ambient_idle_test.gd` and `entity_studio_test.gd`: reproduced all four assertions against the real production paths. The old generic oracle assumed the bird's action had the mammalian 7–19 second scheduler and an appended caster page, and that passive movement always stopped immediately. Retain all other species' original contracts; verify the bird's 2–6 second Peck wait and 1.15s duration, exact slot/orientation of all 96 native Peck poses against its existing full 34-pose caster, takeoff translation, all four landing frames despite held attack/guard, and a planted non-attacking endpoint. No production behavior or artwork changed. Headless 13/13 and 216/216; actual Compatibility 13/13 and 226/226. Updated `documentation/testing.md`.

## 2026-12-27T11:27:55+01:00 — Integrated dungeon expansion verification

- Merged all new features into the same actual game: the per-floor regeneration seed also drives guaranteed keys, wildlife, fixtures, camps, corpses, weather and loot. New layout variants stay additive and the Boss-1 authored floor remains unchanged. Fixed a surface-camp seed lookup to retain the run seed outside a dungeon; the staged combined test caught it.
- Rebased the floor-loading and historical-tier/coffin regression oracles on the explicit new private-plan transformations, without changing their raw worker-cache or saved-legacy invariants. Restored test isolation for a wounded canine bandit by checking proportional health and freezing before a real torch tick.
- Combined Compatibility: HUD 55, regeneration 13, diagonal wall 25, Key/prop loot 41, Crow 37, Bascinet 248, combat refinements 133, dungeon flight 29, light furniture 27, stone stairs 35, Boss-1 78 checks with zero failures. Combined headless: all focused features passed, including 4,402 nine-floor, 131 enemy tier, 33 dungeon progression, 126 camp, 58 dungeon camp, 18 mounted contact, 40 enemy guard and 33 enemy shadow binding checks, and 639 distinct-exit matrix checks.
- Two actual frozen ordinary dungeon day/night cases with standard fixtures, carried torch, Basilisk/Drake, projected masonry and wet surfaces returned byte-identical native pigment, material and lit buffers in all old-old-new-new-old shader permutations.

## 2026-12-27T11:20:00+01:00 — Projected native stone stairways

- Replaced identical progression grilles with separately authored ascending/descending 36×56 native stone arch cells and matched height/receiver relief, using upper monastery, catacomb and cavern pigments. Near descending treads sit on the ground, darken directly into the black passage, and paint beneath projected masonry and actor shadows. Boss-1 retains its separate barred descent until persisted Basilisk defeat; the original paired masonry pages refresh once when the gate unlocks. No interaction points, routes, floor state, original terrain art, fixtures, light/shadow shader, or geometry changed. Affected `abbey4/expedition/floor.gd`, `abbey4/painting.gd`, `abbey4/art/dungeon_props/{stone_stairways,descending_stair_treads}*.png`, `asset_sources/dungeon_stairs/`, and dungeon guides.
- Native/actual Game Demo audit passed 35/35 headless and 35/35 Compatibility (center, left, and right at each stair across all three themes and Boss-1, plus live gate unlock; reviewed torch-lit actual captures). Actual Boss-1 encounter 78/78 and projected-wall audit 26/26 Compatibility passed. Before/after raw paired masonry pages at seed 42 on Floors 1, 4, 7 and Boss-1 retained identical dimensions and gate regions; all 8,450,560 native texels outside the gate footprints remained byte-identical. Includes repeatable page comparator and registered graphical test. Physical Windows GPU not separately verified.

## 2026-12-27T11:19:57+01:00 — Native diagonal masonry partitions

- layout.gd / diagonal_masonry.gd and floor/Abbey collision: versioned independent 45-degree partitions fill a free indexed wall slot only in navigable open regions. The true rotated box (not its AABB) drives physics, enemy navigation, projectile and puddle clipping, incense walkability and floor re-entry.
- Oriented wall projection/shading shares the same native themed masonry texture strip, relief, material IDs, occlusion and finite physical rays; ordinary branch is preserved. Extended smoke feathering and darkness probe. Seeded matrix 187/187 across 108 plans (69 real partitions); real Compatibility 25/25, including 44 exact projected face receiver samples and actual views from both sides. Regenerate-floor regression remained 13/13.

## 2026-12-27T11:17:41+01:00 — Forgiving weapon contact, held thrust, jump protection and wounds

- `abbey4/abbey.gd`, `painting.gd`, `censer_swing.gd`, `expedition/wilderness_floor.gd`, `expedition/wilderness_hives.gd`, `sprite_test_area.gd`: exact contact prioritized, bounded two-native-cell extension (three for spear alternate); ordinary player thrusts lodge on first damaging target, .24 s hold then withdraw with original impulse, no stab trail for player/follower/bandit/Studio, ballistic jump direct-hit immunity. Mounted charge and guard paths retained.
- `enemy_kind.gd`, `expedition/floor.gd`, `ink.gdshader`: ordinary life balance, one-hit rats/hares, helpless one-hit merciful state, legacy HP proportion migration, stable native clustered blood pigment and removal of nonboss HP bars. Boss bar and physical material unchanged.
- `tools/combat_refinements_test.gd` and inventory registration: live Game Flow 127/127 headless and 133/133 actual Compatibility; exact grip/margin, successful lodged contact, physical jump shield/damage, life migration, stable progressively wounded native pigment and exact material. Legacy exact-contact oracles explicitly opt out of added tolerance; bandit roster and old spear contact expectations updated.

## 2026-12-27T11:16:47+01:00 — Passive Crow and native eight-direction flight

- Original articulated mesh bake under `asset_sources/passive_wildlife`: 272 native Idle/Peck/Fly cells, exact pigment/material/palette/hit masks, 34 physical caster poses, 34 native solar surfaces and original editable Crow.blend. Existing 1,330 caster frames retained byte-for-byte. Runtime crow uses shared takeoff/flap/landing phases, optional ground peck interrupted by approach, passive navigation around colliders, Studio/Test and spawner; a crow never blocks wilderness completion. Existing hostile and terrain selection remains exact; new independently flagged encounters can substitute an occasional incidental crow without overwriting rare killer hares or older saves.
- `tools/crow_test.gd`: 23/23 headless, 37/37 real Compatibility including all eight directions, 375 paired encounter plans, actual procedural/calm/peck/flight/landing gameplay, persisted airborne phase and actual physical sun shadow. Native contact sheets and in-game captures inspected. Updated bestiary and source rebuild instructions.

## 2026-12-27T11:15:00+01:00 — Universal keys for iron-braced dungeon chests

- Added diagonal native 32px ornate brass Key inventory art (`asset_sources/item_icons/bake_key.py` reproduces it); Keys stack as ordinary materials and preserve the original icon atlas. `expedition/chest_keys.gd` deterministically assigns sufficient keys to a reachable breakable storage prop, with a reachable ordinary chest fallback and separate persisted recovery marker for exhausted legacy floors.
- The existing Ctrl interaction consumes one Key and atomically checkpoints the universal unlock and inventory; on save failure both roll back. The open lid and matching physical shadow reveal original chest rewards through the ordinary loot marker, without forced collection or repeated key consumption. No existing loot RNG or opened/claimed ledgers changed.
- Expanded `prop_loot_balance_test.gd`: real Compatibility 41/41, including deterministic route-safe holder, actual destruction and pickup, live Equipment icon/stack, no-key hint, remote/failed unlock rejection, save/resume, original rewards, and late legacy migration. Updated dungeon props guide.

## 2026-12-27T11:14:45+01:00 — Admin procedural floor regeneration

- expedition/expedition.gd, floor_plan_cache.gd, floor.gd and tuning.gd: regenerate the current procedural floor using a fresh persisted per-floor seed, with a fully reset encounter/prop/loot ledger and safe entry point. The cache isolates seed overrides and drops only changed cached floors when other settings are equal. The run-wide seed, other floors, inventory, health, stamina and authored Boss-1 remain intact.
- Actual Admin command, on-disk checkpoint, different generated geometry/population, repeat regeneration, other-floor round trip and Boss-1 guard passed 13/13 headless and actual Compatibility. Classified the new regenerate_floor_test.gd in the test inventory.

## 2026-12-27T11:14:00+01:00 — Beaked and plumed bascinets

- Added independently painted native beaked visor helmets to `bascinet_art.gd` with matched material relief and 32px item icons. Registered both ordinary armor items in `equipment_data.gd`, `item_icons.gd`, `wardrobe.gd`, `cloak_art.gd`, `elder_headwear_art.gd`, `elderly_studio_rig.gd`, `devotional_pose.gd`, `sprite_studio.gd`, `bandit_enemy.gd`, and `poison_status.gd`. Plumed version follows the primary crest field tincture defined in `heraldry.gd`; no random wardrobe or loot changes.
- New focused `tools/bascinet_test.gd` passed 248/248 actual Compatibility checks with native turnaround, live Equipment, Studio, detached Test and four dungeon views inspected. Existing headless decorative hat (376), item icons (1792), equipment layers (392), cloak inventory (31), cloak art (438), Elder headwear (886), Studio hair and beard (24), fine armor (21), and surcoat styles (51) audits passed. CI inventory updated, and equipment/testing guides document the items. Physical Windows GPU not separately tested.

## 2026-12-27T11:12:14+01:00 — Resize live crest and organ HUD

- `abbey4/hud_art.gd` increases the fixed crest display from 64 to 76 logical pixels, the nearest even dimension to +20%, while retaining the original 128-pixel Creator source. `organ_hud.gd` uses compact 32-native-texel/64-logical-pixel rings and 24-native-texel organ poses, aligned beneath the crest center with the same two-pixel pitch. All reticles are narrower than the crest; native depletion, heartbeat, hover and name/color behavior remain intact.
- Updated combat guide and real HUD tests. Headless HUD 46/46, actual Compatibility HUD 55/55 and dungeon camp 61/61, including all 303 depletion states, long identity, alternate styles, compact camp row, loot/throwables and common resolutions. Reviewed the actual CRT-composited gameplay capture.

## 2026-12-27T10:47:04+01:00 — Boss-1 lighting and title correction

- abbey4/abbey.gd, lantern.gdshader, and art/basilisk_boss_receiver.png register the large actor's original pose normals and reconstructed physical XY/Z receivers for all 400 directional cells. The reproducible asset_sources/basilisk/receiver_depth.py projects the existing shadow voxel surfaces into the original alpha exactly: 486,521 opaque texels, zero missing rays; no enemy source art or ordinary profile changes. High neutral roof lighting follows the shaft axis above the comb, reducing the unnatural washed-out overlay without flattening the original feathers.
- Three boss-room-only 440-unit braziers share the standard asset/collider and emit threefold nominal light, with standard brazier color. Their actual shader and darkness probe use the identical slot mask; camp and ordinary lights remain unchanged. The boss bar is now “The Vile Snake-Cock”.
- Boss-1 77/77 headless, 78/78 actual Compatibility checks, including original mask coverage, receiver binding, normal sheet and fixture mask at all eight slots. Inspected real reveal, idle, flare, bite, fall and open-gate shots. Two frozen ordinary-dungeon day/night cases with normal Basilisk, carried/fixture lamps, projected masonry and wet surfaces returned exact native pigment/material/lit buffers across all old-old-new-new-old shader permutations.

## 2026-12-27T10:46:10+01:00 — Restore the upper-left organ HUD and original right-side clock

- Restored the original fixed (12,12) native 64px crest anchor, full identity directly to its right, and the original dungeon/wilderness date, floor and globe offsets. Three unchanged 80px organ medallions stack beneath the crest's left edge, clear of the CRT margin; long names wrap without shifting them. Condition icons, hover labels and debug readouts no longer obstruct the stack. Alternate style borders paint behind organ pigments. Bottom-left throwables and centered loot keep their existing coordinates and logic.
- Dungeon camp alone uses a compact horizontal row above the existing left follower sidebar, which remains below the medallions and above occupied throwable slots; leaving restores the exact vertical combat stack. No changes to physiology, heartbeat, save schema, input or lighting.
- Final HUD 46/46 headless and 55/55 actual Compatibility; real dungeon camp 58/58 headless and 61/61 Compatibility, incl. live follower sidebar and returning to combat. Calendar 48/48 headless and 50/50 Compatibility; status 26/26 headless and 29/29 Compatibility; encounter camp 36/36 and heartbeat 6/6 headless. Reviewed actual native/CRT captures, long identities, common window sizes, alternate style frames and simultaneous flasks/loot. Affected: `abbey4/{organ_hud,overlay,styles/hud,surface_camp,expedition/expedition}.gd`, `tools/{hud_vitals,dungeon_camp,seasonal_calendar}_test.gd`, combat, game-flow, camping and testing guides.

## 2026-12-27T01:20:18+01:00 — Shared organ HUD and heartbeat

- Replaced visible combat HP/stamina bars with a right-corner crest/name and three equally sized 40-native-cell Blood, Spirits and Reason rings. Native 32px hand-painted anatomical organ cells and fixed-grid contraction/pump frames are baked by `asset_sources/organ_hud/bake.py`. Health and stamina continue to read the real combat stats; additive clamped sanity/sinfulness run stubs default to 1/0 with no gameplay effects. Brain desaturates; heart darkens in red only. Retained all legacy bar code/art and style functions, disabled their old vital draws, preserved style grading and frames. Live non-input-consuming labels, status icons, adjacent calendar, bottom-left three throwable slots, bottom-centre click/sweep loot with 12-column wrapping and non-overlapping hints. Settings Admin Commands has four temporary preview sliders, with no stat/save mutation.
- `organ_vitals_clock.gd` owns the single .92–.46s pulse cadence shared with the existing imported two-impulse pulse voices. No old low-health timer or new sound; one reserved existing pool voice, exact pitch, quiet at full health and faster at low health. Actual TCP PulseAudio null sink master capture decoded 20,480 frames with impulse groups at 10ms-bin indices [1,24] and no duplicate cue; all 8 checks passed. Physical speaker perception/latency was not measured.
- `hud_vitals_test.gd` passed 44/44 headless and 52/52 Compatibility, including 303 depletion states, full/partial/near-zero/zero real framebuffer, inherited crest pixels, actual mouse hover, long-name and window stretch at 960×540 / 1280×800 / 1280×720, debug sliders, save stub checkpoint and combined displayed flasks/loot. Reviewed actual screenshots. Legacy native bars still independently pass. Actual corpse preview, selective click (44), loot sweep/drop (48), darkness (33), status display (29), seasonal calendar (49), outdoor camp (36) and pause/exit (35) graphical checks passed, alongside corresponding headless runs. Real heartbeat dispatch Dummy passed 6/6. Updated guides and test inventory. Normal combat, saves, loot ledger and fixture paths untouched.

- Integrated the two features together: Boss-1 72/72 headless and 73/73 Compatibility, including shared heartbeat freeze and boss bar lifting above centered multirow loot without changing the loot coordinates; organ HUD 44/44 headless and 52/52 Compatibility; heartbeat 6/6 in both. The ordinary-floor shader witness (seed 42, normal Basilisk pose 1259, lit fixtures and held torch) compared the exact native pigment, material and lit buffers with the prior shader and found every byte identical. No additional lighting changes.

## 2026-12-27T01:16:38+01:00 — Boss-1 Basilisk encounter

- Reused the stable authored `foe_boss1_basilisk` with local 3× visual scale, real atlas-anchor/contact transforms, scaled finite voxel shadow ray and native wall clipping. The Boss-only larger radius and faster cadence are isolated from the species/Studio profile. Disabled Regent placement without removing original art, data or standalone collision.
- Three pre-lit ossuary braziers and one authored volumetric roof shaft; all seven fixtures plus the camp remain within capacity. The 5.15-second introduction commits a persistent seen bit before safe visual-only pan, strike and camera restoration. The separate CRT-composited bottom bar reads only boss health, and the terminal gate depends only on the persisted boss defeat. One deterministic high-value corpse reward uses the original claims system.
- Prior identical implementation passed 57/57 headless and 58/58 actual Compatibility Boss-1 checks, including player death/Revive, interrupted cinematic resume, legacy floor round trips, ordinary Basilisk isolation and one-time rewards. Basilisk 49 headless/53 graphical; Boss projected masonry 26 graphical; nine-floor 4,399; progression 33. The cloud executor unexpectedly reset; exact tested source and audit scripts were reconstructed before publishing, with tests repeated when resources allow.

## 2026-12-27T01:08:05+01:00 — Final Rations apple leaf

- `asset_sources/item_icons/bake.py` adds a small attached faded sage-green leaf beside the sharp brown apple stalk, retaining the existing apple, fish and thin-biscuit geometry. Rebuilt Rations cell and its manifest/contact preview only; 67 unrelated atlas cells remain byte-exact. Native audit 1,784/1,784 and actual Equipment, spawner and Provisioner 8/8 in both headless and Compatibility. Reviewed live inventory and transparent native sprite.

## 2026-12-27T00:49:54+01:00 — Refine Rations apple and biscuits

- In `asset_sources/item_icons/bake.py`, painted three independently angled thin hardtack planes with one-texel sidewalls, perforated top and distinct rims. Redesigned the red apple as a rounded, shaded fruit with paired shoulders and exposed diagonal woody stalk. Dried fish geometry and count margin retained. Rebuilt only the changed Rations cell/manifest entry and updated its documentation contact cell. All 67 unrelated atlas cells and records remain byte-identical.
- Native audit 1,783/1,783 headless and Compatibility; live Equipment, Item Spawner and saved Provisioner transaction audit 8/8 in both render modes. Inspected exact native and live inventory captures, including the unobstructed white quantity. No gameplay or pricing changes.

## 2026-12-27T00:47:13+01:00 — Refine Aetherial Dark translucency

- `abbey4/aetherial_art.gd` now retains the original Dark interior pigment at 40% opacity and black inner contour at 35% opacity, with no opaque pixels. Light remains unchanged. `painting.gd` preserves underlying material and physical wall occlusion for both translucent states; no normal actor or lighting shader changes.
- Updated the entity guides and focused tests. Actual Studio/Test passed 33/33 headless and 39/39 Compatibility, including all 848 authored Demon frames and 40 modular Angel samples. Dungeon renderer passed 12/12 Compatibility, with 443 visible and 483 masonry-hidden pigment pixels per state, exact backing material and byte-identical normal pigment, material and lit restoration. Reviewed live Studio, Test movement/strike and dungeon images.

## 2026-12-26T17:22:05+01:00 — Simplify Sprite Studio section titles

- Removed Roman numeral prefixes from Figure, Motion, Palette, Clothing, Clothing and armor, and Hands in `abbey4/sprite_studio.gd`, retaining their original font, color, hierarchy and all nonnumbered dividers. `abbey4/tools/studio_setup_test.gd` checks the real headings in six representative entity views; 21/21 headless and 23/23 Compatibility. The final Aetherial Studio preview also passed its 38 Compatibility checks and was visually reviewed.

## 2026-12-26T17:21:30+01:00 — Ambient settlement speech

- Added 50 short medieval ambient lines in `abbey4/settlement_chatter.gd`; an independent RNG shuffles them without replacement, chooses only visible residents, avoids immediate speaker repetition, and spaces single active 4.5-second lines with quiet intervals. The native screen-space lettering floats 28 pixels upward and fades out, follows the displayed actor and camera zoom, respects opaque scenery and service labels, and is hidden/frozen under menus. No changes to resident RNG, identity, movement, hiring, saved state or World Map.
- `abbey4/travel_view.gd`, `tools/settlement_chatter_test.gd`, graphical test inventory and world-map guide updated. Tests: 28/28 headless and 30/30 actual Compatibility; reviewed the actual Town/Village screenshots, 26/26 resident nameplates and 138/138 settlement scrolling checks.

## 2026-12-26T17:21:15+01:00 — Leaping Demon detached Aetherial Dark

- In `abbey4/sprite_studio.gd` and `enemy_studio_rig.gd`, the Leaping Demon alone gains a Normal / Aetherial (Dark) selector. The shared spectral transform applies the native opaque black inner contour and 10% interior after optional palette edits. Test inherits the detached selection, which persists through entity switches and same-session Studio reopening. Normal and all other enemy previews retain the direct atlas path; no campaign actors spawn in Dark.
- Expanded `abbey4/tools/aetherial_state_test.gd` and its inventory description: 32/32 headless and 38/38 Compatibility including all 848 authored directional frames, original pigment and relief bytes, native pitch, texture reuse, palette restoration, actual Test movement/strike and independent reopen. Updated `documentation/enemies.md`.

## 2026-12-26T15:52:49+01:00 — Refine Aetherial Light translucency

- In `abbey4/aetherial_art.gd`, Light now retains original pigment at uniform 40% opacity, including native silhouette pixels, with no solid white contour. The Dark state retains its prior black rim and 10% interior. `painting.gd` only enables the unlit contour lighting branch for Dark; Light retains the backing material, normal entities and physical depth. No changes to Protect or default Angel illumination.
- The focused Studio/Test audit passed 11/11 headless and 15/15 real Compatibility, including all 40 assembled poses and combined Protect. Actual dungeon renderer passed all 12 checks, 443 visible and 483 wall-hidden Light pigment texels, exact backing material, unchanged Dark contour and restored normal pigment/material/light. Updated entity and Studio guides.

## 2026-12-26T15:38:00+01:00 — Angel Protect pose

- Added held Protect action and forward-wrapped native shell geometry, with shoulder-connected wings, separate almost-touching tips, feathered silhouette and per-texel depth composition in `abbey4/{angel_art,wardrobe,sprite_test_area}.gd`. Existing spread, folded and flapping art unchanged. The actual Studio and detached Test expose the pose; normal movement/combat cancels the hold. No gameplay protection or save changes.
- Audited plain and armored Angel composites across eight headings, matching material/alpha, actual foreground and background gear occlusion, native bounds, cache limits, byte-exact return to Idle and detached UI/action behavior. `abbey4/tools/angel_protect_test.gd`: 64/64 headless and actual Compatibility. Existing native art 1,939/1,939, Studio/Test Compatibility 72/72, equipment occlusion 226/226, halo layering 113/113, light headless 12/12 passed. Inspected native turnaround and captured actual Studio/Test renders. Updated test manifest, Studio test description and `documentation/equipment.md`.

## 2026-12-26T15:36:00+01:00 — Aetherial visual states

- Added optional enemy spectral rendering and detached Angel Studio/Test state. Light uses exact white native silhouette, Dark exact black; interior pigment is 10% opaque, original footprint and physical contact geometry retained.
- Normal remains the default. Only Angel Studio exposes Light; Dark is available in the shared renderer for future enemy use.
- Focused native/Studio/Test audit 9/9 headless and 12/12 Compatibility; live dungeon renderer 2/2 headless and 12/12 Compatibility. Tested both exact ungraded outline colors, 123 visible/100 masonry-clipped contour pixels per polarity, unchanged attack geometry, and restoration of byte-identical normal pigment, material and lit buffers. Modular bandit polarity and restoration also passed. Reviewed actual Angel Studio and Test and both dungeon captures.
- Integrated the two features and extended the native comparison to five motions / 40 assembled poses, including Protect. Actual Aetherial Studio/Test selection and held Protect texture pass 15/15 Compatibility; independent dungeon contour audit 12/12 and Protect 64/64 also pass.

## 2026-12-26T15:13:00+01:00 — Live heraldry equipment showcase

- `abbey4/heraldry_studio.gd`: replaced the generic knight strip with native Wardrobe cape (rear), detailed surcoat (front), and full-face physical shield (side) specimens, plus a side-on horse in the actual field-only heraldic caparison below. One shared two-logical-pixel texture, original pose pixels, no duplicate explanation, and lazily loaded horse equipment. Pattern, pigment palette, charge and mirrors refresh through the ordinary deferred draft pipeline without altering saved arms until confirmation.
- `abbey4/tools/heraldry_outfit_preview_test.gd`, `test_inventory.json`, and `documentation/character-creation.md`: exact native production-art comparisons, charge-free horse, real creator/gallery/picker/flip callbacks, unchanged original and Cancel/Apply, unclipped preview/confirmation at 1280×720 and 1024×576. All 31 headless and 32 actual Compatibility checks passed; native and reduced screenshots reviewed. Existing palette alignment 8, menu-resize headless 13, startup loading 20, projection 80 assembled poses and outline 464 pattern pairs/263 charge plates passed.

## 2026-12-26T15:13:00+01:00 — Knightly title and actual directional Creator likeness

- `abbey4/character_creator.gd`: replaced the generic menu heading with the live gold **Sir [name] the [cognomen]** title; actual inputs, lookup, profile and seed remain unchanged. Redistributed patronage, appearance, dice and crest controls within the two framed columns, keeping the save/return actions. Below the face is a native strip of north, south and north-east plain-tunic poses from the real modular Wardrobe, sharing gameplay appearance mapping at two-logical-pixel pitch. Render only after a changed selection, coalescing UI events and keeping the rig detached from the player inventory.
- Added `tools/creator_live_preview_test.gd` and registered both renderer and launcher checks; adjusted the existing `tools/game_flow.gd` expectation to the display-only Sir prefix. Actual fresh expedition audit passed 13 headless / 17 Compatibility checks (including byte-exact gameplay sprite crops, live skin/hair/beard changes and 1024×576 window); existing UI polish 14, bowl-hair 8, hairstyle, patronage and startup 20 headless checks also passed. Reviewed native and small-window screenshots.

## 2026-12-26T15:10:25+01:00 — Travel Rations inventory icon

- Repainted only the native `food` / Rations 32×32 cell: three stacked pinholed ochre hardtack cakes, an olive-tan dried fish with an attached forked tail and dark eye, and a rust-red apple. Authored stepped facets, connected hard alpha and clear lower-right quantity margin; all 67 other atlas cells and their manifest records remain byte-identical. `asset_sources/item_icons/bake.py`, `abbey4/art/item_icons/items.png`, `manifest.json`, and the focused documentation contact cell.
- Strengthened native item-art checks and registered `tools/ration_icon_test.gd` to verify actual Equipment and Item Spawner textures, saved grant, unchanged text-only Provisioner price, paid purchase and actual shop Equipment quantity/return. Native art audit 1,783/1,783 headless and 1,784/1,784 Compatibility; real live audit 8/8 headless and Compatibility. Reviewed actual CRT and native EQ previews, including final revision to prevent digit overlap. No gameplay, price, save or other item art changes.

## 2026-12-26T15:09:00+01:00 — Cap fresh wilderness serpent groups

- `abbey4/expedition/wildlife_pool.gd`, `expedition/wilderness_layout.gd`, `expedition/expedition.gd`: new random and V-picker encounters persist `serpent_groups_v9`. Pure snake encounters retain their first two or three members (all four serpent variants share the same count limit); rare forest Amphisbaena and Drake families independently roll an equal chance to be solo or accompanied by exactly two snakes with the existing snake HP scale. Original regional probabilities, other groups, and dungeon/boss encounters are unchanged. Saved fights without v9 reproduce their prior full, including four-snake, rosters and exact kill/loot state.
- `abbey4/tools/regional_encounter_test.gd`, `tools/test_inventory.json`, `documentation/enemies.md`, `documentation/wilderness-encounters.md`: audited 112,000 paired modern/historical family rosters (13,032 former four-snake groups capped), 120,000 regional weights, 384 deterministic new arena plans with spacing/approach clearance, real V-button and Random entry, mixed/solo dragons, and legacy save re-entry. Final local actual 49/49 headless and 49/49 Compatibility regional checks, 39/39 adjacent legacy wildlife pool checks. Reviewed centered actual encounter captures. No engine errors in final render run.

## 2026-12-26T15:07:00+01:00 — Original serpent hiss bank

- Replaced `abbey4/audio/hiss0.wav`, `hiss1.wav`, and `hiss2.wav` with three short original, dry, broadband turbulent-air hisses, different exhalation tails and no pitched snarls; reproducible generator `asset_sources/snakes/bake_hisses.py`. Existing cue loudness, proximity, timing, obscuration, variation, wing layer and all non-serpent calls are preserved; adjusted serpent-specific pitch to maintain sibilance on lower variants and death. `abbey4/soundscape.gd`, `documentation/game-flow.md`.
- Three 48 kHz mono takes passed measured peak/RMS, broadband, and edge-continuity checks. New `abbey4/tools/snake_hiss_test.gd` passed 28/28 headless-Dummy and 30/30 genuine PulseAudio null-sink checks (actual decoded master-bus playback). Registered in the full test inventory; no physical listening device available.

## 2026-12-26T14:57:00+01:00 — Enemy direction boundary stability

- Added `abbey4/enemy_facing.gd` and per-actor native heading/cooldown in `abbey.gd` plus `expedition/floor.gd`: five-degree hysteresis across each ordinary 45-degree sector boundary, a minimum 0.20 seconds between ordinary changes, including sensing-limited floor actors and all directional species. The ordinary heading is preserved through checkpoint/re-entry; old records without either field initialize lazily. Physical movement, swept body collision, combat target selection and attack/guard rays do not wait for the presentation timer.
- `painting.gd`, `bandit_enemy.gd` and `skeleton_enemy.gd` share this native presentation in the ordinary directional draw, material, shadow and contact mask paths; immediate committed attack/guard bearings, recovery, authored idle one-shots and locked caster target remain intact. Fixed-view swarms, player controls and Sprite Studio remain unaffected. Registered `tools/enemy_turning_test.gd` in the graphical and auto-discovered verification inventory, and documented the new behavior in `documentation/enemies.md`.
- Actual 86/86 headless and 88/88 Compatibility turning checks passed (all 32 directional enemy IDs, 120 repeated boundary ticks per actor, all eight sector seams, 30/60/120 Hz rate tests, real wall corner detour, unlocked committed strike, caster, generated floor persistence/legacy save). In-game captures reviewed. Adjacent headless checks passed: enemy guard 40, ambient idle 13, canid leap 87, leaper 56, enemy recoil 4, wolf pack 22, snake gait 12; actual Compatibility enemy guard 44/44 also passed.

## 2026-12-26T14:55:00+01:00 — Dungeon calendar HUD

- The active expedition now draws the existing two-line date and 12-hour clock in the upper-right dungeon corner without the day/night globe, with the current floor name directly below. The default and alternate combat HUDs retain vitals, status icons and debug labels without duplicating or colliding with the floor/date; outdoor layout and actual calendar speed remain unchanged. `abbey4/expedition/expedition.gd`, `overlay.gd`, `styles/hud.gd`, `surface_camp.gd` and the game-flow/world-map guides.
- Dungeon camp shows only its established centered calendar when the menu finishes the zoom and the floor indicator stays separate; Leave and Sleep immediately restore the ordinary corner date, including the saved wake hour. Tested: seasonal calendar 47 headless and 49 graphical checks (real midnight, Boss-1, save/reload, smaller viewport, alternate HUDs and unchanged outdoor chronology); dungeon camp 55 headless and 58 graphical, encounter camp 36 graphical, world day/night 26 graphical and exact HUD vitals 23 graphical, all zero failures. Reviewed live torchlit dungeon, alternate styles and seated/returned camp captures.

## 2026-12-26T14:54:00+01:00 — Exclusive decorative golden crown

- Added `golden_crown` to the canonical Head item, Tailor, Item Spawner and Sprite Studio catalogue; a fixed-gold, non-protective piece, not part of generated NPC outfits. The dedicated eight-direction native coronet, reflective gold material and separate 32px item illustration reside in `abbey4/decorative_hat_art.gd` at the established pixel pitch.
- The crown excludes every other Head layer including the folded cowl, the raised cloak hood, female/Elder veil or other crown; a lowered cloak remains compatible. Actual equipment moves, quick loadouts, malformed save recovery, both conflict orders, fixed dye controls and visual head-anchor behavior preserve all displaced physical items. Human, bandit, skeleton, angel, female and Elder Studio/Test support verified, canine exclusions unchanged.
- Updated `equipment_data.gd`, `wardrobe.gd`, `female_studio_rig.gd`, `elder_headwear_art.gd`, `sprite_studio.gd`, `studio_layer_dropdown.gd` and decorative hat audits/manifest. Native art audit 2,646 checks; actual catalogue, equipment and Studio 372 headless and Compatibility checks; existing equipment layers 392 and Town shop catalogue 85 checks, all passing. Reviewed all eight native directions and live Equipment and Studio frames.

## 2026-12-26T14:53:00+01:00 — Remove generic Potion from new dungeon loot

- `abbey4/expedition/layout.gd`, `expedition/floor.gd`, and `expedition/expedition.gd`: current chest, urn, locked chest and fallback bonus rolls substitute the former generic Potion slot with a ration at the exact same quantity and RNG consumption. All ten floor variants and admin-spawned dungeon objects use the rule. Exposed, partially claimed and serialized old rewards remain exact; acquired or player-dropped stacks, Apothecary/Spawner stock, throwable flasks, and outdoor loot remain unchanged. No geometry, inventory, rarity or visual changes.
- `abbey4/tools/prop_loot_balance_test.gd`, `round_wooden_shield_test.gd`, `documentation/dungeon-props.md`: verified 52,000 paired prop RNG states (865 former potion rolls), 4,000 historical/current fallback rolls (156 substitutions), 30 actual seeded procedural/Boss-1 plans and corpse rewards, legacy exposed urn and fresh chest reload, saved admin loot, live loot and lock behavior. Headless prop audit 23/23, real Compatibility 24/24 (render inspected), chest regression, selective loot 44, physical loot 17, and legacy shield pool 7,263 checks passed with zero failures.

## 2026-12-26T14:35:00+01:00 — Scattered cathedral memorials and low wicker fence

- Expanded the actual cathedral green close from 23 to 50 graves (22 western, 28 eastern). Five distinct weathered forms occupy irregular clustered positions instead of near-single rows; exact footprint checks leave wall breaks and all surrounding structures and paving free. Existing landmarks, walkable service routes, resident spawn cells, drainage and default Village unchanged; only four Town ground shadow chunks altered.
- Added `asset_sources/settlements/rural_furnishings/` with original editable Blender low woven hazel panel (nominal 2 m span, 0.83 m tall) and two compact weathered stone marker collections, 24 actual directional native pigment/material/shadow poses, matched binary alpha and connected silhouettes. Editor catalogue now exposes **Low wicker fence** under **Fences and walls**, with real collision, thin diagonal slices, rotate/place/undo, physical shadow and persistent saved edits. Direct source regions retain the original editor atlas pages; no default Village placement imposed.
- Validation: 362 new source/geometry checks, 9,016 map checks, 20,046 catalogue checks, 55 byte-exact full ground/water recomposition checks, 624 headless and 662 actual Compatibility settlement preview checks, 65 headless and 67 Compatibility editor model checks, 55 Compatibility editor GUI checks, all passing. Reviewed native gameplay captures of each cemetery and the placed fence. No personal save changes.
- CI maintenance: `abbey4/tools/test_inventory.json` now expects all 17 passing fire-flask fixture checks in the current generated seed-42 layout (previous CI failed a stale 16-check evidence string); no test assertion or gameplay behavior changed.

## 2026-12-26T14:35:00+01:00 — Native settlement zoom and always-visible service titles

- The wheel and remappable zoom bindings now step Town and Village through ½×, 1×, 2× and 3×, preserving native pixel pitch, camera limits, collision, clock, and all actor/ground culling. Service titles are fixed-size dark-backed screen text; visible doors or buildings retain their full labels even near viewport edges, with adjacent titles separated. Clicking a title uses its genuine interaction radius; shop/pause views do not zoom the underlying map. NPC pointer/nameplate conversion uses the same inverse camera transform; no change to the World Map or editor controls.
- Affected: `abbey4/travel_view.gd`, `tools/settlement_scroll_test.gd`, `documentation/world-map.md`. Extended actual settlement scrolling suite passed 138 headless checks and 155 graphical checks with 17 captures reviewed; 1,524 camera-position layouts across both maps and all zooms retained exact visible titles without clipping or overlap. Graphical nameplates 26, town/village date-night 26, quick exit 19 all passed.

## 2026-12-26T14:31:00+01:00 — Dungeon camp destination labels

- Removed the redundant Anchor wording from the live dungeon camp and legacy camp destination buttons; Town/Floor N selectors retain their existing unlocked-destination gating, travel callbacks, and layout. The live dungeon-camp regression now checks the actual visible labels and excludes locked floors without adding a menu action or changing save data. All 55 headless and 58 Compatibility dungeon camp checks passed; the actual seated menu was captured and checked at 1280x720.

## 2026-12-26T04:07:00+01:00 — Full-run feedback: snake solar shadows and true masonry obscuration

- Added `expedition/snake_solar_shadow.gd` with lazy compact source-model surface points for all four snake species, baked from the actual original three-dimensional animated geometry. Their ground footprint and dynamically projected time-of-day shadows remain connected during slithering, rising and wing movement. Existing solar union, actor/material scale, daylight, soft edges and non-serpent projections retained.
- In `painting.gd`, `ink.gdshader` and `burn_visuals.gd`, marked normal indoor enemy and brazier native draws now resolve the actual projected wall depth per occupied texel in both pigment and material. Real native transformed positions, door jamb caps and camera translation are respected; clipped texels restore the actual masonry rather than showing enemy outlines through walls. Brazier visible fragments survive corner movement instead of all-or-nothing foot-point culling. Marker-free/transparent pixels skip the extra rays, indices bounded by actor/prop capacities; outdoor/standalone and intentional debug highlights retain original paths.
- Actual Compatibility: serpent shadow 21, corner obscuration 9, Boss-1 projected wall 26, with 310 occluded actor texels restored byte-exact and 349 visible retained; matched unrelated pigment/material had zero residuals. Lit brazier remained partially visible at the independently proven corner. Headless serpent 17 and snake motion 12 checks passed. Added registered regression suites and updated lighting/source-model guides. The integrated new floor layout exposed two legitimately foreground altar texels in the older supposedly unobstructed wall fixture; both old and new shaders produced the exact same two samples. The test now independently checks registered prop alpha before selecting a wall witness, not after reading GPU tags. Both original and corrected shader routes pass all 26 wall assertions at the clean witness.

## 2026-12-26T04:05:00+01:00 — Full-run feedback: civic lawn and churchyard props

- Modeled empty timber gallows, wooden stocks and three weathered grave styles in original editable Blender source `asset_sources/settlements/churchyard/`. Baked 40 real directional native pigment/material and physical shadows, including a readable subtle hemp loop. The town civic lawn southwest of the castle gate receives gallows/stocks; cathedral-side lawns receive 11 western and 12 eastern graves without obstructing protected approaches. Only the six affected town shadow ground chunks changed; original pigment, gutters, road routes and village unchanged.
- Integrated complete level-editor catalogue entries, collision and anchor metadata. Source composition reviewed at native pitch; 8,800 map checks, 19,529 editor catalogue checks, 591 actual Godot settlement entry checks, and 32 exact editor-ground checks passed. Added actual native gameplay captures of civic lawn and both churchyards.

## 2026-12-26T04:04:00+01:00 — Full-run feedback: courage, bandit defense and damage flashes

- In `bandit_enemy.gd`, `enemy_tactics.gd`, `abbey.gd`, `expedition/floor.gd` and `painting.gd`, bandits have a stable 80% brave classification derived independently of gear generation. Brave bandits no longer enter wounded panic; a smaller cowardly group still can. Shield carriers now use actual proactive and reactive visible guard with a deliberate counterattack window, normal frontal interception, wear and rear vulnerability. Reptiles and amphibians no longer flee/enrage because of ordinary injury; their actual species tactics remain. Existing saved incompatible flee/rage states normalize on restore.
- Removed transient red hurt pigment modulation for all native enemy atlas branches, preserving contact/recoil, blood, poison, fire and death effects. Godot headless animal tactics 111, full bandit 102, front/rear contacts 40, toad 38, burn/tactics 305 passed; actual Compatibility bandits 73 and burn/tactics 322 passed, including eight byte-exact hurt/non-hurt pigment/material comparisons covering 5,375 opaque ownership pixels. No transient red substitute.

## 2026-12-26T04:03:00+01:00 — Full-run feedback: missing loot and enemy equipment condition

- Fixed actual reward paths in `expedition/expedition.gd`, `expedition/corpse_loot.gd`, `bandit_enemy.gd` and `overlay.gd`: generated duplicate equipment now enters backpack as physical independently worn copies rather than secretly converting to resale gold. Capacity and failed checkpoints leave the unclaimed amount on its original marker; partial fuel units remain exact. The HUD reflows partially claimed live cells even when a merged stack has the same displayed remaining count. Enemy equipment snapshots have at least 5% durability or sharpness, while real torch/lantern fuel and player-dropped condition are exact. Bandit food/Oil provisions are no longer omitted.
- New real-game physical loot audit passed 17/17 headless and Compatibility, including 4,096-copy cap, mouse sweep, actual EQ, same-count stale cells, rollback, bandit/skeleton snapshots and partial torch re-looting. Existing chest/corpse, skeleton 70, selective 44 and drag/drop 45 regressions pass.

## 2026-12-26T04:02:00+01:00 — Full-run feedback: encounter exit confirmation, pause ambience and foot speed

- In `expedition/expedition.gd`, `game_flow.gd`, `soundscape.gd`, `travel_view.gd` and `world_view.gd`, a standalone interaction (Ctrl by default) opens the explicit Exit to Map / Return panel in an encounter; actual reachable loot retains Loot All priority. Alert cannot exit, Calm can confirm from anywhere, Return/Escape restores the same encounter, and failed saves roll back. Ambient beds and ongoing ambient point sounds stream-pause through actual pause/focus/modal state; UI cues and active services/camp preserve expected ambience. Only overland foot pace is 15% faster; mounted, town and village values unchanged.
- Actual headless and Compatibility encounter exit/ambient controls tests both 35/35; existing encounter flow 22, seasonal calendar 41, wilderness encounter 100, encounter camp 36 and settlement quick exit 19 all passed. Inspected both real Alert and Calm modal frames; no unrelated UI change.

## 2026-12-26T04:01:00+01:00 — Full-run feedback: dungeon gate and camp locations

- New procedural floors use explicit `exit_room_v1` generation recorded per floor, including async plan-cache identity. Entrance and exit are placed on separate accessible room regions at genuine outer wall faces; the bonfire is safely approachable in the exit's room. Props, opponents and decorative fixture placement respect the reserved spaces. Previously visited floors and authored Boss-1 remain exactly on their earlier layout.
- `tools/exit_room_test.gd` exercised 990 actual layouts across 110 seeds/all nine procedural depths (6,939 validation checks), actual Game Demo descent/ascent/checkpoint/resume and cache path 12/12, 31 original-plan comparisons exact, irregular topology 15, special rooms 99, enemy tiers 40, bandit 68 and recovered enemy 372 with no failures.

## 2026-12-26T04:00:00+01:00 — Full-run feedback: shield durability, jump and spear

- In `abbey4/abbey.gd`, `blade.gd`, `equipment_data.gd`, `bandit_enemy.gd`, `skeleton_enemy.gd`, `overlay.gd` and `painting.gd`, full-size wooden/metal shields now expend one fifth of their former permanent block condition; broken equipment uses ordinary shieldless aiming and movement without granting a block. Temporary barrier, buckler wear, shield geometry and repair policies remain distinct. The on-foot spear's knockback is near zero; mounted charge and halberd thrust preserve force. Increase only the alternate spear's head contact by one cardinal native cell with existing rank and wall clearance. Foot jumps travel 25% farther and run at 1.10× speed, preserving fixed fatigue-invariant flight and mounted motion.
- Updated actual guard, durability, mounted contact, stamina and spear/mace regressions; the independent head-rank oracle accounts only for the intentional special-sweep margin. Real focused tests: stamina 365, wooden guard 40, round shield 7,263, spear/mace 190, mounted contact 18, native head/particle audit 309; all passed. Existing enemy guard contact 40 and Basilisk 48 also passed. No sprite, shader or save-format change.

## 2026-12-26T03:34:30+01:00 — Reduce title startup and diagnose the actual Windows launcher

- Kept the real title lightweight by constructing the Equipment panel and native Wardrobe/attack geometry only on first access, deferring spawner art, sourcing the floor-count/save metadata from `expedition/layout_rules.gd`, and preparing the original gameplay audio at the Play/demo transition rather than behind the title. Menu visuals/cues, frame order, pointer, equipment identity, combat audio, save and generation behavior are retained.
- Parallelized exact bounded launcher SHA-256 reads and per-declaration provenance validation while retaining v2 fingerprint order, same-byte MD5/SHA validation, race guards and full editor import on a miss. Cached automatic engine path with revalidation, lengthened only the cache probe timeout, and added a local phase trace to `Play.ps1` and the real game's first rendered menu.
- Expanded `tools/startup_loading_test.gd` and `tools/launcher_import_cache_test.gd` (20/20 and 27/27 headless). Windows CI now explicitly exercises clean ordinary launch and the successive warm cache hit before full verification, rather than only testing the forced import path. Cloud first title median 989→569 ms; exact warm probe 983→796 ms; post-import attestation 1,351→983 ms. No claim is made for the disconnected Windows hardware. See `documentation/game-flow.md` and `testing.md`.

## 2026-12-26T02:57:00+01:00 — Extend the native grass overgrowth to town lawns

- Shared the village's actual native grass-blade cluster generator in `asset_sources/settlements/runtime_maps/village_detail.py` and applied it in the urban base compiler on true grass areas only, with slightly brighter native olive blade faces to read through the town's darker mottled grass texture. Weathered stone verges, roads, protected doorways, all animated gutters, source geometry and Village pixels remain untouched. Rebuilt town and editor base tiles with the original independently verified physical maximum-union shadows; exact comparison found 1,717,294 improved lawn texels and 2,849,546 unchanged off-lawn texels.
- Restored the existing mounted-formation regression's live test witness to the actual authored reachable street coordinates. Its old fixed search was entirely outside the rebuilt town's walking bounds; the replacement requires a legal full mounted footprint, a real dismount landing and a clear eight-follower line. No horse behavior, collision geometry or formation assertions were changed.

## 2026-12-26T02:10:00+01:00 — Native town and village level editor

- Added `abbey4/settlement_editor.gd`, `settlement_editor_model.gd`, and `settlement_editor_ground.gd` with direct alpha-aware object picking/dragging, genuine authored orientations, categorized searchable native preview palette, duplicate/Delete, snap/footprints, camera pan/zoom, widths and continuous terrain paint/erase, per-gesture undo/redo, and explicit save/reset/discard. The editor is loaded on demand from two new Navigation destinations; the existing World Map editor remains separate.
- Editor source catalogue compiler packs missing actual architecture directions and physical native shadow masks; 112 asset types, 714 native poses, including authentic remaining church/Cloister views; facade-only and single-view foliage remain fixed. No enlarged/rotated flat sprites. Preserve existing source terrain and rebuild only dirty native areas using maximum-union static shade; grass, dirt, cobbles, setts paint and original flowing gutters retain registered materials.
- The model publishes user-local atomic map editions separate from saved expeditions. Protected service IDs remain, approaches follow moved/rotated structures, safe entry/physical recovery and connected resident/Village D routes are validated. Return refreshes the paused actual Town/Village in place, preserving party, hire identities and mounted/parked horse ownership. Default map remains unchanged, and Reset+Save restores it exactly.
- Added real editor ground, model, UI and Navigation regression suites to the classified Compatibility inventory and actual renderer screenshot capture. Native alpha, anchor and projected shadow checks cover all catalogue poses; game tests exercise placement/rotation/paint/history, live reload, save and reset, original routes and ordinary gameplay. Research: Tiled object selection and keyboard shortcuts, Unity tile-palette brush preview and paint/erase workflow.

## 2026-12-26T02:01:00+01:00 — Enrich the rural village's working yards, church and wet terrain

- Raised the editable fieldstone church tower from 7.17m to 10.12m and rebaked pigment/material/physical shadow at native pitch without changing the horizontal footprint or entrance. Fifteen of eighteen standing trees now use the established oak variants. Expanded the cargo groups, including crate stacks and grain sacks, and placed four stone horse/livestock troughs without obstructing service approaches or Village D's open market.
- In `asset_sources/settlements/runtime_maps`, composed deterministic broken/curved paired cart ruts, muddy shallow irregular puddles with broken cool glints, hoof/clod scuffs, textured grass tuft clusters and weathered dirt verges, and six editable geometrical native foliage varieties. 93 low nonblocking clumps at roots and building margins receive grounded single-union static solar shadows. Studied reconstruction photographs at [Cosmeston Medieval Village](https://www.valeofglamorgan.gov.uk/en/enjoying/Coast-and-Countryside/cosmeston-lakes-country-park/cosmeston-medieval-village/History-and-Reconstruction.aspx) and [West Stow](https://www.weststow.org/anglo-saxon-village/); no external image pixels were copied.
- Rebuilt only village ground and scenery assets; Town and combat source pixels remain unchanged. Added registration/accessibility/cargo/foliage/terrain and native gameplay verification, retaining the exact service IDs and 20-member Village D approach test. Native terrain/shadow composition compared at normal scale.

## 2026-12-26T01:32:00+01:00 — Rebuild rural settlement from actual roadside combat terrain

- Replaced the formal rural strip/croft layout with nineteen varied buildings around a loose earthen market (four stalls, one well), softer branching footpaths and a small native stone parish church with editable Blender source. Removed miniature gardens and ornamental orchard trees. Kept the same map extent, services, open Village D test area and navigation.
- Reused exact production combat terrain, trees, wagons and cargo sprites in `asset_sources/settlements/runtime_maps/{roadside_ground,combat_scenery,village_plan,town_scenery}.py`. Retained native scale/anchors, original shadow projections and physical collisions; exact rectangle union reduces redundant collision strips. Town keeps its geometry, destinations, wells and gutters but has a few scattered carts/cargo and true combat tree art.
- Validated actual Godot terrain reference pixels, 43 native scenery types/211 poses, church geometry and registration, all rural frontages, native shade, and actual settlement runtime entry/navigation. Kept Village D's open pursuit region within the market's unobstructed middle; its test now counts movement during the preview interval as well as the subsequent stress loop, while checking collision and speed throughout. All five seeded 20-member crowds converge. New town/village object and ground data is in `abbey4/art/settlements/`.

## 2026-12-26T01:27:35+01:00 — Match impact sounds to weapons, shield materials and breakage

abbey4/audio, abbey4/soundscape.gd, abbey4/abbey.gd abbey4/bandit_enemy.gd abbey4/censer_swing.gd abbey4/expedition/floor.gd abbey4/expedition/wilderness_floor.gd and documentation/game-flow.md. Sharp and blunt strikes, steel and wood blocks, prop hits, shattered glass and splintering timber have 17 new takes. Enemy shields select the material before wear. Censer and mounted contacts also trigger their physical impact. Checked both player shield types, follower sword and mace hits and a shattering flask in an arena master capture.

## 2026-12-26T01:24:08+01:00 — Sync weapon swings and boot and hoof sounds to movement

abbey4/audio, abbey4/soundscape.gd, abbey4/abbey.gd abbey4/bandit_enemy.gd abbey4/expedition/follower_party.gd and documentation/game-flow.md. Added six sword swings, three heavy swings and distinct stone, grass and hoof recordings. Each sound cycles through all takes before reshuffling. Step timing follows animated stride and requires actual movement. World paving and bridges use hard footfalls. Bandits and followers trigger their attacks at active frames. Checked seven sword releases, a mace and walking on the arena audio bus.

## 2026-12-26T01:13:00+01:00 — Blend town drains into the paving and animate murky runoff

- Refine native coping and water pigment in `asset_sources/settlements/runtime_maps/drainage.py`, use varied coverage in the linked Town plan and rebuild the five affected ground chunks. Five selective runs and fourteen crossings replace eight runs and twenty-two crossings; West Gate has two drains, South High Street and Copper Lane have one, castle avenue has none. Five compact pre-shaded eight-frame ripple strips draw under actors and bridges in `abbey4/travel_view.gd`; no new lights, blockers or startup loads.
- Update source and runtime plan audits and the native game preview test. Preserve all buildings, services, shadows and unaffected map pixels.

## 2026-12-26T01:12:12+01:00 — Position creature calls in stereo and add dungeon acoustics

abbey4/audio, abbey4/soundscape.gd, abbey4/abbey.gd and documentation/game-flow.md. Creature calls pan according to their position at emission. Obstructed calls lose 11 dB using the stage clearance query. In-world sounds share one room effect that fades outdoors. UI and ambience remain dry. Captured left, right and blocked calls through Godot in the arena and checked audio bus teardown.

## 2026-12-26T01:10:19+01:00 — Give specialist merchants and character creation distinct sounds

abbey4/audio, abbey4/soundscape.gd, abbey4/expedition/expedition.gd abbey4/character_creator.gd abbey4/heraldry_studio.gd and documentation/game-flow.md. Shop activity follows the active trade and pauses behind settings and equipment. A purchase of at least ten gold produces a heavier coin sound. Uncorking a potion and signing a character or crest also have distinct cues. Checked all nine merchant types on an isolated Godot campaign and listened to the master capture.

## 2026-12-26T00:34:41+01:00 — Follow world terrain and settlement interiors in the ambient mix

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/abbey.gd abbey4/expedition/floor.gd abbey4/throwables.gd and documentation/game-flow.md. The world layer reads forest weights and nearby water from the map fields. Open ground, woodland, tavern and chapel have separate ambience. Verified the tavern, cathedral, town, village, world and dungeon targets on a temporary campaign. Numbered mono WAVs under abbey4/audio use the cue name plus one digit. The optional slash, heavy, cut, blunt, wood, steel, glass, splinter, stone, grass and hoof slots are wired but have no recordings. Missing slots stay silent.

## 2026-12-26T00:32:38+01:00 — Censer smoke absorbs light

- Reworked `abbey4/incense_overlay.gdshader` and `abbey4/censer_smoke.gd` with drifting folds, a broken native-pixel perimeter and thinner rising threads. Preserved field diffusion, fuel, navigation, persistence and wall projection.
- Updated `documentation/lighting.md` and `abbey4/tools/incense_runtime_test.gd` to check absorption, unchanged black pixels and no channel brightening. Local graphical runs passed 32 runtime, 32 wall/pause and 1,401 censer/bee checks.

## 2026-12-26T00:29:44+01:00 — Synchronize exertion, illness and equipment sounds with player and party actions

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/abbey.gd abbey4/expedition/follower_party.gd abbey4/expedition/wilderness_floor.gd abbey4/throwables.gd and documentation/game-flow.md. Weapon release varies breath and garment sounds, with a deeper set for heavy weapons. Jump, guard, parry, throw, bash, mounted charge, bandits, followers and disease have cues. Travel advances fabric and saddle sounds by resolved distance. Verified three sword releases followed by mace, spear and torch through the arena combat code. Physical weapon, breakage and footfall recordings remain pending.

## 2026-12-26T00:26:40+01:00 — Complete wildlife voices and add mount cues

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/expedition/expedition.gd abbey4/expedition/wilderness_floor.gd abbey4/travel_view.gd and documentation/game-flow.md. Boars, hares, toads, swarming bees, the basilisk and horses use individual field recordings. The basilisk layers a lowered hawk cry with wings. Checked day and night mix targets through town, world, village and dungeon entry on an isolated run.

## 2026-12-26T00:24:00+01:00 — Layer irregular cave and woodland details, magic and player condition cues

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/abbey.gd abbey4/censer_swing.gd abbey4/throwables.gd abbey4/expedition/floor.gd and documentation/game-flow.md. Random intervals separate soft drips, rustles and birds from rare cavern groans. Censers, flask contents, fixtures, sorcery, loadouts, arena rounds, low health, exhaustion and status onsets have dedicated cues. Captured overlapping creature and status sounds on the arena master bus.

## 2026-12-26T00:21:53+01:00 — Score menu controls, equipment, camp, trade and expedition interactions

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/equipment.gd abbey4/expedition/expedition.gd and documentation/game-flow.md. Buttons and dice, opening and dragging equipment, trade, recruitment, loot, stairs, map, death, sleep and camp actions use small foley cues. Inventory uses a buckle and paper rustle. The launcher, expedition selector and arena inventory ran in Godot.

## 2026-12-26T00:19:12+01:00 — Give bestiary encounters proximity and varied creature calls

Abbey4 audio, soundscape.gd, game_flow.gd abbey4/abbey.gd abbey4/soundscape.gd.uid and documentation/game-flow.md. A pool of 16 voices plays dry mono calls, wing beats and bone rattles. Nearby attacks, occasional movement and deaths select by enemy family. Each cue avoids immediate repeats and has its own cooldown. Verified through the arena spawner and captured audio.

## 2026-12-26T00:15:36+01:00 — Blend original woodland, settlement, fire and vault ambience

Abbey4 audio, soundscape.gd, game_flow.gd  and documentation/game-flow.md. Game Flow owns the audio players. The campaign solar clock blends birds and nocturnal wind. Market voices follow daylight, campfires respond to proximity, and underground rooms blend drips with a low water wash. The launcher and arena transition was captured through the Godot master bus.

## 2026-12-25T22:09:44+01:00 — Editable medieval civic-building Blender source kit

Six original human-scale parish church, guild/market hall, gatehouse, wayside chapel, smithy and infirmary building collections with weathered procedural materials, separate orthographic QA fixtures, exact dimension manifest and historical design sources. Geometry/pivot/material/open-passage checks pass; no game integration or sprite bake.

Affected: asset_sources/settlements/civic/ (Blender source, generator, validator, manifest and README), documentation/update-log.md.

## 2026-12-25T21:10:30+01:00 — Integrated evening performance Gauntlet verification

Recorded the combined exact-output benchmarks, focused headless and Compatibility regressions, rejected tattering and persistence candidates, and larger proposals awaiting approval. The integrated shader and incense oracle reruns pass after controlling the independently animated HUD aim marker; no masked/cropped scene comparison and no additional production changes.

Affected: documentation/{performance-gauntlet,update-log}.md.

## 2026-12-25T21:09:56+01:00 — Isolate animated aim cues in frozen scene audits

Fixed the actual graphics verification fixtures: the stage was frozen but its HUD independently faded a 36-native-pixel aim ring composited after lighting. New-vs-new comparison reproduced the exact discrepancy with unchanged pigment/material and every subsequent old/new frame matching. Freeze and hide only the non-scene reticle/marker/loot cue layers before capturing both branches; compare every full scene pixel without masks or tolerances. Retain all permutations and require exact old-old and new-new controls in both tests. No production code, light, smoke or HUD behavior changes.

Affected: abbey4/tools/{lighting_zero_lobes_audit,incense_clip_performance_test}.gd, documentation/{performance-gauntlet,update-log}.md.

## 2026-12-25T21:05:00+01:00 — Skip mathematically zero-energy specular lobes

Avoid `shine()` normalization, Fresnel and exponential calculations only when the exact respective beam/flame/fixture/extra source weight is zero. Keep all nonzero equations and compositing unchanged. Six-scenario fresh-process and seven-scenario old/new/new/old actual comparisons match 39/39 complete native 1280×720 RGBA lit/pigment/material images, 35,942,400 pixels, zero channel differences. Complex roof and outdoor night medians 84.39→62.73 and 64.76→52.17 ms; some simpler cases are effectively unchanged, with alternating tail measurements reported in the performance guide. Actual manual audit 7/7, frozen 18/18, roof headless 675/675 and shadow binding 33/33. No light-caster list specialization, art or shader architecture change.

Affected: abbey4/lantern.gdshader, abbey4/tools/lighting_zero_lobes_audit.gd and UID, documentation/{lighting,performance-gauntlet,update-log}.md.

## 2026-12-25T21:04:00+01:00 — Reuse identical local world-map masonry rotations

Identical authored texture-and-angle rotations within a single overview construction now reuse immutable native texture objects (41 rotations reduced to 15 unique source-angle pairs); no cross-run mutable cache or editor state retention. Independent uncached reconstruction compares all prop pixels, origins, depth and dimensions; the complete original/new map, navigation, solid and bridge footprint SHA-256 digests are byte-for-byte identical. The paired median CPU for the 41 authored rotations was 1.700→0.653 ms; the small time win also removes 26 redundant texture allocations/readbacks per construction. All 296 exact checks, world day/night 20/20 and surface travel pass. No lighting or art modifications.

Affected: abbey4/world_region.gd, abbey4/tools/world_rotation_cache_test.gd and UID, documentation/{testing,update-log}.md.

## 2026-12-25T21:03:00+01:00 — Audit and close related shield contact bypasses

Reproduced toad and bandit off-axis visible guard hits, Drake lateral extended-jaw hits and a bear second-paw strike that could reach the player's health after a visual shield interception. Forward native shield witnesses now reach the existing guard resolver: actual weapon/tongue pixel witnesses are carried into damage, while the Drake jaw and queued opposite paw use the bounded authored mesh sweep. No change to unguarded damage, other enemy timing, sprites, terrain, status or light. Ordinary frontal/rear checks and separate swarm/contact/poison rules retain their prior outcomes.

Verification: exact prior-main audit 39 checks/8 failures; revised 40/40 headless. Across 389 tracked native/legacy lateral attack fixtures, actual moving contact witness regressions remain guarded; remaining rear directions are not granted immunity. Existing Basilisk 48, bestiary 441, wooden shield 40, bandit runtime 67, toad 38 (solo rerun), bear 57, canid 87, leaper 56, wildlife 75, serpent poison 28, bat 317, bee 354, dragon wings 249 headless; zero failures. Final real Compatibility 44/44, with separate replay captures after the deterministic witness matrix; reviewed all four actual impact scenes.

Affected: abbey4/{abbey,painting,bandit_enemy,toad_tongue,basilisk_guard}.gd, abbey4/tools/{enemy_guard_contact_test,enemy_guard_geometry_fixtures}.gd, abbey4/tools/test_inventory.json, asset_sources/guard_contact_points.py, documentation/{combat,enemies,update-log}.md.

## 2026-12-25T21:02:50+01:00 — Reduce repeated work in exact navigation rays

Hoist the invariant segment bounds and rounded wall-cross pads out of each wall/prop loop, and reject rocks only when their conservatively expanded segment bounds cannot contain the center. The precise closest-point, slab/corner, floor-region and collision decisions are unchanged. Tested the original copied predicate directly against actual standalone arena, four campaign floors including Boss-1, and all three wilderness terrains over 34,898 rays (including axis-aligned and exact rock tangent cases), with five paired full-vector runs and every exact wall/sight result. All 48 regression checks pass. Median paired CPU milliseconds per batch: arena 12.675→8.234; F1 12.202→9.115; F5 12.480→9.112; F9 11.057→8.207; Boss-1 18.529→14.187; road 21.054→11.730; plains 14.523→10.249; forest 26.106→16.081. This is diagnostic CPU work, not an FPS guarantee. Existing darkness navigation 14/14, floor performance 49/49, canid leap 87/87, mounted obstacle/charge 16/16 pass. No shader, asset or visual rules changed.

Affected: abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/tools/navigation_path_audit_test.gd and UID, documentation/{testing,update-log}.md.

## 2026-12-25T21:02:30+01:00 — Cull unrelated buildings from long settlement approach segments

For long segments fully inside the settlement bounds and without a parked horse, the original sampled collision query now checks only scenery footprints intersecting its conservative bounding rectangle. The exact sample positions and occupied-footprint membership are unchanged, and near-boundary/horse/short paths keep the original monotonic escape checks. In actual Town and Village geometry, paired full vectors over 18,224 segments including exact bounds/building edges and parked-horse scenarios all match across five repetitions (22/22). Median CPU for Town ordinary 4,716 rays 61.55→18.19 ms, Village ordinary 4,396 rays 47.24→13.47 ms; parked cases unchanged in code, timings variable. Settlement contact 32/32, Village D leper approach 19/19, settlement horse 38/38; no visual changes or path replan cadence changes.

Affected: abbey4/settlement_population.gd, abbey4/tools/settlement_segment_audit_test.gd and UID, documentation/{testing,update-log}.md.

## 2026-12-25T21:02:00+01:00 — Exact native incense clip proof

Use actual stage/region containment and nonintersection with walls/voids to prove fully open smoke tiles once, bypassing 144 native-centre probes only when all are known walkable. Ambiguous tiles still use the original exact clipping oracle, preserving thin walls, mesh, persistence and visual output. Four loaded-stage old/new cold mesh medians 28.904→3.777, 27.039→5.352, 30.032→4.593 and 14.639→2.583 ms; all 14,274 tile results exact, mesh/persistence identical, all 12 actual lit/pigment/material buffers byte identical. New regression 8/8 headless, 12/12 graphics; existing incense field 19/19, runtime 24/24 and wall/pause 15/15 headless. No shader, lighting or smoke appearance changes.

Affected: abbey4/{abbey,incense_field,incense_runtime}.gd, abbey4/expedition/floor.gd, abbey4/tools/incense_clip_performance_test.gd and UID, abbey4/tools/test_inventory.json, documentation/{lighting,performance-gauntlet,update-log}.md.

## 2026-12-25T20:55:00+01:00 — Skip provably redundant Regent collision sweeps

The unchanged three-pass capsule resolver now stops after a complete pass leaves the position exactly unchanged. All unresolved overlaps retain the previous pass limit. This removes redundant static boss collision work in route-grid initialization and actor movement without changing the route, occupancy, geometry, lighting, or persistent state. Copied-original oracle 111,525 exact Vector2 comparisons, zero differences. Dense solver median 131.5 → 71.2 ms; live instrumented Boss-1 warm entry median 485.5 → 264.5 ms (shared CPU, earlier unchanged median 407.4 ms). Existing actual floor-persistence audit 49/49. The current cached eight-floor full checkpoint remains fast (1.56 ms warm); no serialization restructuring.

Affected: abbey4/north.gd, abbey4/tools/north_collision_performance_test.gd and UID, documentation/{floor-performance,testing,update-log}.md.

## 2026-12-25T20:48:56+01:00 — Defer canid leap corridor probes until an attack is permitted

The full-body landing-corridor check now runs only after warning/pack intent has released the actor to attack, not each tick during an unused stalking slot. Native travel, attacks, contact/landing, guard and persistence are unchanged. Independent code review passed; original actual Compatibility audit 91/91 including four live flight/block screenshots, deferred-probe headless canid 87/87, pack 22/22 (identical attack starts), animal tactics 105/105. Independent test encounters clear stale injury/impact overlays before subsequent graphical captures.

Affected: abbey4/abbey.gd, abbey4/tools/canid_leap_test.gd, documentation/update-log.md.

## 2026-12-25T20:46:49+01:00 — Genuine dog and wolf leaping approaches

All nine canine variants now use their pre-existing native Leap animation and matching shape caster for a real attacking approach (wolf trigger 98, dog 76 world units), with planted crouch, frame-4 takeoff, frame-7 single bite and frame-9 landing. Eased fixed-heading travel uses strict body-radius swept wall/prop/actor clearance, target edge, and bounded 92/68-unit travel. Both rearm on leaving close-bite distance; rapid grounded follow-ups and leaderless pack scheduling remain intact. Guard and bash interrupts preserve descent and ordinary damage/knockback, and saved recovery remains once-only. Focused actual arena/expedition regression 87/87; existing animal tactics 105/105, wolf pack 22/22, shadow binding 33/33. Measured wind travel at near-limit approach: wolf 59.62 and dog 44.06 units. No art rebake or unrelated species changes.

Affected: abbey4/{abbey,canid_tactics,enemy_kind,painting,wolf_pack}.gd, abbey4/tools/canid_leap_test.gd and UID, documentation/{enemies,update-log}.md.

## 2026-12-25T20:43:20+01:00 — Basilisk physical early guard interception

The full native bite telegraph could visually pass through a raised buckler while the final actor-centre ray was evaluated only after the pointer followed the descending bill past the knight. Check the original authored eight-heading bill trajectory during its committed extension against exact native shield pixel runs, only forward of the active shield, aligned, within existing reach and unobstructed. Shared guard resolution now records a single real block/recoil, existing barrier/condition cost and sparks at the contact point. Rear, depleted, broken, weak guard, damage and unrelated enemies retain their established behavior; no art or lighting changes.

Verification: actual Boss-1 seed42 production physical RMB and cursor tracking reproduced four before-fix failures (lateral headings, both arms, eight assertions). Revised focused headless 48/48, including full 24 stable front windups, no repeat impact, rear/depleted/broken rejection, timed parry and partition. Existing bestiary integration 441/441, wooden guard 40/40. Actual Compatibility 52/52, including the reviewed early-impact capture.

Affected: abbey4/{abbey,basilisk_guard}.gd, abbey4/tools/basilisk_test.gd, documentation/{combat,enemies,update-log}.md.

## 2026-12-25T20:43:00+01:00 — More decisive Leaping Demon attack and shadow escape

Increased the leaper’s clean attack trigger from 116 to 148 world units and flight travel by 35%, retaining its original 0.30-second pose, arm contact, shield response and recovery. Light avoidance now moves toward real reachable shelter at 96 rather than 62 units/sec. Open-room candidates no longer encourage endless retreat for tiny light-falloff improvements, and no viable refuge means approaching normally until a clean leap becomes available. The permanent angry transition remains, including full-radius clearance for each attack. No light/shader or asset changes. Actual headless/Compatibility regression: 56/56 (eight headings, three attack speeds, shield and body, refuge and open room, real generated dungeon). Existing burn/tactics 305/305; original leap 36 cases and 19 landing sequences pass. The retired, unregistered `stun.gd` test has the exact same 13 failures on the unchanged base and revised code.

Affected: abbey4/{abbey,enemy_tactics}.gd, abbey4/tools/leaper_balance_test.gd and UID, abbey4/tools/test_inventory.json, documentation/{enemies,combustion-and-tactics,update-log}.md.

## 2026-12-25T20:42:00+01:00 — Temporary player Revive

Game Over retains the same frozen stage and offers Revive alongside Return to Expeditions. A pending zero-HP checkpoint is accepted only with its explicit marker and a floor/encounter location; reopening a pending slot reopens Game Over. Revive durably restores full health and stamina, with minimal fatigue adjustment when needed, clears acute burning and poison, and retires stale action input without changing the position, mount, inventory, wear, loot, enemies, fixtures or clock. Only the original exit commits the permanent Codex outcome. Interrupted save/deletion remains retryable and cannot duplicate the outcome. The temporary option is gated by a single constant.

Verification: 25/25 focused headless, run-store 24/24, snake poison 28/28, burn tactics 305/305, starter recovery passed. Actual Compatibility Game Over and resumed dungeon/wilderness screenshots inspected.

Affected: abbey4/expedition/{expedition,floor,run_store}.gd, abbey4/tools/{expedition,revive_player_test}.gd and new test UID, abbey4/tools/test_inventory.json, documentation/{playable-demo,game-flow,testing,update-log}.md.

## 2026-12-25T20:24:00+01:00 — Native dropdown scrollbar outside the plain close glyph

The scrolling Sprite Studio entity selector and all shared native OptionButtons now show their genuine scrollbar on the right of the unboxed 50%-opacity X, both inside the gilded rim. The outer scrollbar shares the built-in ScrollContainer Range while the original internal bar becomes noninteractive and visually transparent, preserving actual native wheel/track/drag and row selection behavior without reparenting engine-owned controls. The right gutter grows only when scrolling is present; short menus keep their existing compact geometry and no extra top block. Real long entity popup and scrolled captures inspected. Focused test exercises actual track click, native wheel, visible thumb drag, independent X closure without changing selected index, standard popup reopening API and compact short popup. The old full-height embedded popup already failed an immediate synthetic root-click reopen because it covers its own trigger; the regression uses the ordinary popup API for reopening before actual wheel and drag input, rather than silently treating that pre-existing synthetic behavior as a new failure.

Affected: abbey4/menu_theme.gd, abbey4/tools/dropdown_scroll_test.gd and UID/test_inventory.json, documentation/{game-flow,testing,update-log}.md.

## 2026-12-25T20:22:00+01:00 — Feather and project dungeon incense above the wall footprint

The lingering cloud still obeys its exact physical wall-blocked concentration, but its visible volume now shares the actual projected dungeon camera eye, with a shallow 34-world-unit airborne slab and real material-height occlusion. Low wall courses can receive a faint visible foreground veil, higher masonry remains untouched, and the final 10–16 world units before physical boundaries feather rather than cut off sharply. A nearby boundary list is rebuilt only on field revisions. Outdoor smoke, animated swirl, persistence, AI costs, lighting and pigment are unchanged. Actual four-direction regression: 15/15 headless, 32/32 Compatibility, projected-edge luma jumps 0–0.0135 (sum of three normalized channels), zero new pixels in black or high masonry, and exact pigment/material/empty frames.

Affected: abbey4/{incense_overlay.gdshader,incense_runtime.gd}, abbey4/tools/incense_wall_pause_test.gd and UID, abbey4/tools/test_inventory.json, documentation/{lighting,update-log}.md.

## 2026-12-25T20:20:00+01:00 — One standard Escape and focus-loss pause

Centralized active-GameFlow application focus-loss handling through the same authoritative expedition Paused panel used by Escape, including town, World Map and dungeon. The retired standalone arena still owns its own ordinary pause when launched without GameFlow; attached floors no longer independently open the arena tuning overlay. Focus changes leave existing menus, creator, camp, loading and outcome states intact; focus regain never resumes a paused run. Tested actual Escape buttons and full-tree focus notification against exact menu controls, font and bounds, same stage, repeated focus and existing merchant/Equipment/Navigation; real X11 desktop focus transfer also opened the same in-town panel. Captured and inspected the paired actual dungeon and town screens.

Affected: abbey4/{game_flow,abbey}.gd, abbey4/expedition/expedition.gd, abbey4/tools/pause_focus_test.gd and UID/test_inventory.json, documentation/{game-flow,testing,update-log}.md.

## 2026-12-25T20:19:30+01:00 — Contextual held censer repeats

Holding the existing contextual attack input (primary with shield/empty hand, secondary beside an actual weapon) now repeats a censer swing after full recovery. Each cycle reacquires aim, spends 8 stamina, resets its one-contact ledger, and emits one spatial release only at the existing lit active frame. Unlit/empty swings remain physical but emit no smoke. Releasing the last physical binding stops future cycles without cancelling the active one. Pause/focus/mouse leave, death, stow and contextual equipment changes safely retire the held latch; neither a save nor resume reconstructs held input. The detached Test mirrors repeat timing. Fatigue, other-hand attack/guard, ordinary contact, smoke geometry and effects remain unchanged.

Verification: standalone 22/22 headless actual gameplay checks, three independent primary hits and exactly three queued physical smoke births, secondary release during windup, remapped alternate coalescing, focus/pause/stow/context reset, slow exhausted repetition, detached Test and live input save/reload. Existing censer swing 2,211/2,211, ambient wildlife 36/36. Final Compatibility 23/23, including an actual in-game held swing capture, visually reviewed.

Affected: abbey4/{abbey,censer_swing,sprite_test_area}.gd, abbey4/tools/censer_repeat_test.gd, abbey4/{Play.ps1,tools/test_inventory.json}, documentation/{combat,equipment,update-log}.md.

## 2026-12-25T20:19:00+01:00 — Simplified run choices and Navigation locations

Removed visible slot-number prefixes from empty, saved and incompatible expedition choices without changing slot order, saved identity, seed or callbacks. Navigation retains Character Creator, World Map, Town, Village D, Map editor and all dungeon floors/boss; individual specialist shops, Provisioner, Tavern, Cathedral and Hospital are entered at their ordinary settlement markers rather than through visible teleport buttons. Internal destination routing remains valid for existing saves and administration. Actual entry regression verifies all three empty labels, second-slot creation and resume and the complete visible Navigation location partition (7/7 checks).

Affected: abbey4/expedition/expedition.gd, abbey4/tuning.gd, abbey4/tools/slot_navigation_labels_test.gd and UID/test_inventory.json, documentation/{game-flow,testing,update-log}.md.

## 2026-12-25T20:19:00+01:00 — Restore pause-menu clicks during censer swings

A committed censer swing previously consumed mouse attack/guard presses even while the game was paused, keeping the frozen swing active indefinitely and preventing pause-menu clicks. Suppress gameplay inputs only while unpaused; preserve the committed pose and recovery through menus. The actual input regression starts a mouse swing and disperses smoke, pauses with Escape and clicks Settings, Navigation and Continue. The original condition reproduced four failed checks, while the corrected path passes 10/10 headless and actual Compatibility clicks. No smoke, combat timing or GUI layout changes.

Affected: abbey4/abbey.gd, abbey4/tools/incense_pause_click_test.gd, abbey4/tools/test_inventory.json, documentation/{game-flow,update-log}.md.

## 2026-12-25T20:19:00+01:00 — One-hit ordinary hare hunting

An actual unblocked weapon strike now kills only the ordinary passive hare, including weak worn steel, torch and the physical censer (both hands), through the existing damage/death path. Native hit masks, armor/guard, condition wear, raw meat ledger, non-damaging bashes, status and ram behavior, and the 9.5-HP Killer White Hare are unchanged. Shared ordinary follower strike damage also follows the rule for an eligible manual-spawn hare; incidental wildlife remain excluded from automatic follower targeting.

Verification: 33/33 actual headless native weapon/loot tests including all six weapons, both hands and primary/alternate modes at low condition (24 full-health targets), both censer hands, natural hare loot/save/reload, and rare killer surviving real contact. Existing ambient wildlife and censer strike suites pass. Actual graphical 34/34 including naturally generated hare loot.

Affected: abbey4/{enemy_kind,abbey,censer_swing}.gd, abbey4/tools/hare_one_hit_test.gd, abbey4/{Play.ps1,tools/test_inventory.json}, documentation/{enemies,update-log}.md.

## 2026-12-25T20:18:28+01:00 — Accessory-free Sprite Studio and Test

Seed the isolated Studio only from body and hand gear, never from accessory slots. Clear gem/cross-pendant projection and mounted lamp at detached look, renderer and legacy snapshot boundaries; the independently copied Test rig never inherits them. Remove the mounted-lamp restriction on handheld lights in Studio, retaining the actual held lamp’s own switch if already equipped. The cassock’s intrinsic cross and all ordinary clothing/armor/hand art remain unchanged. Live gear, jewelry, mounted light, fuel, save bytes and return path are untouched.

Focused actual Studio/Test isolation 22/22 headless, 26/26 Compatibility including visible Studio, Test, carried lantern and cassock. Exact pigment/material matching across all eight Idle/Walk/AtEase directions with independently authored accessory-free outfit, preserved original live accessory pixels and save bytes, and old snapshot sanitization. Adjacent regressions passed Studio save 29/29, Studio setup 20/20, Cowl/lantern directional depth 5,217/5,217 headless and 13/13 actual rendered cowl/lantern views, jewelry 1,832/1,832 and gem pendant 2,843/2,843 headless.

Affected: abbey4/{studio_appearance,sprite_studio,sprite_test_area,tuning}.gd, abbey4/tools/{studio_accessories_test,cowl_lantern_depth_test}.gd, abbey4/tools/test_inventory.json, documentation/{game-flow,clothing,update-log}.md.

## 2026-12-25T20:02:04+01:00 — Named settlement residents, actual hire candidates and gold shop text

All local inhabitants now have historically sourced given names from the exact recruitment pool and role labels, sharing one naming helper. Independent resident-name RNG preserves existing appearance and travel random streams. Every Town/Village offer claims its matching existing actor slot (including the woman's appropriate peasant/burgher wardrobe group); body, appearance, crest, name and cognomen match the menu. Successful recruitment removes the corresponding actual NPC, while failed saves leave them in place. Village D remains twenty named nonhireable lepers. Hover resolves the currently displayed opaque native texels through a compact cached BitMap and the virtual pointer's scrolled coordinates; the small charcoal nameplate under the feet hides on cursor departure/menus. All nine merchants and the village/legacy Provisioner/Armorer counter use the shared antique gold text tint; stock and prices are unchanged.

Verification: 22/22 headless, 26/26 Compatibility actual nameplate tests; verified Town/Village candidate bijection, historical identities, viewport positions and transparent pixels, menu suppression, successful recruitment and all merchant balance tints. Existing follower roster 287/287, settlement population 88/88, settlement scroll 21/21, shop catalogue 85/85 headless. Actual noon Town/Village nameplates and shop balance visually reviewed.

Affected: abbey4/{settlement_names,settlement_population,travel_view}.gd, abbey4/expedition/{follower_roster,expedition}.gd, abbey4/tools/settlement_names_test.gd and test inventory/UIDs, documentation/{world-map,testing,update-log}.md.

## 2026-12-25T19:49:34+01:00 — Specialist town merchants and institution stubs

Registered nine exclusive town trade categories (Armorer, Weaponsmith, Tailor, Saddler, Jeweler, Apothecary, Chandler, Provisioner, General Goods). Every current registered equipment item, provision and material is assigned exactly once, including all jewelry and loose stones, herbs, flasks, clergy items and horse equipment; gold, locked/retired and state aliases remain excluded. Existing item/provision prices, dye ownership, condition and inventory semantics are unchanged. Formerly unpriced stackable materials receive authored utility/rarity prices. Village Provisioner retains the old journey essentials, and Tavern keeps its existing behavior. Town Cathedral and Hospital are Back-only stubs. All services use the actual town-map approach markers, and all merchants preserve stock rows, scroll, same-stage Back and Equipment access, with shared transaction/save rollback for gear, repairs and capped stacks. Admin Navigation routes to the current authored approach, and old standalone Armorer saves normalize to the existing modal.

Verified combined with the companion larger-town layout: 85/85 headless and actual Compatibility shop checks, all nine actual immediate marker entries/price-button purchases and saved state, complete unique item partition, owned gear refusal, retained mace repair, stack cap rejection, failed Potion checkpoint rollback, Equipment-return refresh, actual long jewelry scroll, both harmless institutional stubs, direct distant Navigation and old-save migration. Existing surface entry/navigation 22/22 and horse equipment 42/42 headless; updated its actual horse stock route to Saddler. Reviewed real rendered merchant and stub screenshots, including long jewelry labels.

Affected: abbey4/expedition/{town_shop_catalog,expedition}.gd and new catalogue UID, abbey4/{equipment_data,tuning}.gd, abbey4/tools/{town_shop_catalog_test,horse_equipment_test}.gd and new test UID/test_inventory.json, documentation/{equipment,game-flow,testing,update-log}.md.

## 2026-12-25T19:49:00+01:00 — Expanded, native scrollable settlement layouts

Unified Town/Village simple timber-house rendering and dirt lanes; both maps span 2560×1440 at unchanged native texel pitch, camera follows and clamps on both axes, saved local positions initialize the camera immediately. Original service positions/indices, world exits, map grade and fixed HUD remain; nine new Town marker IDs with open approaches, including simple civic buildings. Buildings block the player’s swept path and constrain residents/followers; legacy overlaps can escape. Exactly 35 Town and 20 Village inhabitants still populate, Village D remains its original approach fixture. No change to world map camera/zoom or underlying region.

Verification: new actual-entry scrolling, two-axis walking, physical houses, service clicks, far resume and exact Village world return checks; headless 21/21, final GL 26/26, legacy Navigation 22/22, contact 32/32, horse 38/38, surface party 25/25, world day/night 20/20 headless and 26/26 graphical, Village D 19/19, settlement population 88/88. Final GL captures include native labels, camera-fixed HUD, connected roads, no scrolling-label overlap with fixed HUD, and unchanged day/night grade.

Affected: abbey4/{travel_view,village_view,settlement_population}.gd, abbey4/tools/{settlement_scroll_test.gd,test_inventory.json}, documentation/world-map.md.

## 2026-12-25T19:42:03+01:00 — Mounted charge physical contact and reticles

Expanded the held polearm forward corridor from 48–108/6 radius to 36–114/14 radius plus target radius, with bounded two-unit interpolation tolerance. Previous-to-current real heading/aim and travel are swept within the authorized forward aim cone; each hit uses an unobstructed sampled origin through ordinary damage and guard routing, fixing valid earlier contacts rejected by the final center ray. Only fully held/post-windup travel can hit; independent targets retain one contact until leaving the widened corridor. Successful charge hits impart 40% more default impulse, including visibly pushing committed targets while preserving their attack clocks. A dedicated temporary swept-body collision path preserves scenery clearance and saved impulse state. Standard on-foot strikes, ordinary mounted taps, armor, condition wear, native pigment/material and shadow rendering are unchanged. The round weapon aim marker disappears immediately during the charge and returns after release. Calm metal shield displays retain the actual full profile even when the equipped shield is broken (zero fill, still no physical guard); both hands and both metal aliases. No new UI.

Verification: 18/18 focused headless, including 32 native heading/hand edge hits missed by the old narrow capsule, negative rear/side/rock cases, intermediate aim hit, true earlier ray, committed push and safe obstacle stop, zero tuning and twelve nonlethal shove stress (CPU p95 0.550 ms, peak 0.610 ms), Calm metal shape and charge marker. Final Compatibility 22/22, including clean ordinary/charge and full/depleted metal-reticle captures. Existing mounted charge 55/55, forest obstacle/perf 16/16, wooden guard 40/40. Three controlled baseline/revised 12-rat runs killed all twelve; per-contact-batch CPU p95 old 1.04–1.51 ms, revised 1.47–2.87 ms (wider batches group more hits, not a graphics frame-rate claim).

Affected: abbey4/{abbey,overlay}.gd, abbey4/expedition/{floor,wilderness_floor}.gd, abbey4/tools/mounted_contact_test.gd, abbey4/{Play.ps1,tools/test_inventory.json}, documentation/{horse,combat,update-log}.md.

## 2026-12-25T19:41:04+01:00 — Fire Flash fixture ignition and contact-footprint nightvision exit

Fire Flash now permanently lights actual unlit candle clusters (including supported rock candles), wall-mounted torches, braziers and the dungeon campfire when their physical supports intersect the real wall-clipped fire mask. It batches fixture updates and checkpoints the spent flight/ground patch/fixture state after removing the airborne projectile; no torch is needed for the alternative flask campfire ignition. Water/poison and masonry-separated supports do not ignite. Restored older live patches get one contact check. Ordinary fixture art, light radii, occlusion and other gameplay remain unchanged.

The nightvision probe checks the actual projected contact ellipse at center, 16 perimeter and eight interior native positions at ground/torso height, excluding samples beyond solid walls; first perceptible physical overlap returns entirely to the existing normal visual style, even before light reaches the knight. Nominal wick output avoids mode oscillation from ordinary flame flicker. The probe stays one GPU cell with early exit and no readback; native anchor sample sets are cached. Measured 441 distinct-anchor rebuilds median 0.065 ms / p95 0.077 ms on the generated floor.

Verification: fixture ignition 16/16 both headless and Compatibility; actual R throw, all real fixture support types/campfire, cross-wall rejection, temporary expiry, immediate saved spent flask without duplicated flight, and re-entry. Expanded darkness 14/14 headless and 33/33 Compatibility including actual edge-only overlap while original two foot/torso samples remained dark, exact normal visible frame and warning removal, stable flicker phases, wall-occluded light, carried light and styles. Existing throwable 44/44 headless, 66/66 Compatibility including exact late-fade and reflected water material. Actual displayed screenshots inspected. Both frozen lighting audit executions passed; all 18 before/after pigment/material/lit RGBA buffers were byte-identical across day, night, nearby/distant fire, repeat and blood reflection once random starting tunic/surcoat dyes were frozen explicitly in that test fixture. No normal scene lighting shader altered.

Affected: abbey4/{throwables,touch_sense}.gd, abbey4/touch_sense_probe.gdshader, abbey4/expedition/floor.gd, abbey4/tools/{flask_fixture_ignition_test,darkness_navigation_test,lighting_optimization_audit}.gd and new test UID/test_inventory.json, documentation/{combat,lighting,testing,update-log}.md.

## 2026-12-25T19:38:00+01:00 — Stronger, swirling incense cloud presentation

The existing spatial incense mist now displays brighter translucent neutral-white billows and moving, curled native-pixel wisps, with medium-density opacity lifted for an individual swing and a .56 display cap for accumulated fog. Animation is world-anchored and advances with live unpaused smoke; no concentration, source timing, diffusion, persistence, route cost or wall-clip changes, and no mesh rebuild for visual time alone. On an identical frozen actual dungeon field, total RGB lift was 1.986× the prior shader; advancing only the visual clock by 1.35 seconds changed 18,291 native lit pixels and zero absolute-black pixels. Original pigment/material buffers and empty/cleared lit frames remained byte-identical. Actual single-swing, accumulated-cloud, alternate swirl phase and default censer-only lighting captures reviewed. Runtime 24/24 headless and 32/32 Compatibility, field 19/19 headless. Warm old/new complete-frame software timings fluctuated under concurrent graphics tests; alternating pairs showed both positive and negative differences, so no hardware FPS claim. No new CPU texture generation or per-frame mesh work.

Affected: abbey4/{incense_overlay.gdshader,incense_runtime.gd}, abbey4/tools/incense_runtime_test.gd, documentation/{lighting,update-log}.md.

## 2026-12-25T19:35:00+01:00 — Blackened plate Barding inventory illustration

Replaced only the native 32x32 Barding icon with darker forged iron: stepped shaffron and crinet, recessed eye, staggered neck lames, curved overlapping crupper/flank plates, open saddle notch, pitting and selective subdued upper-left highlights. Eight muted pigments, 420 opaque texels in one four-connected silhouette, 2/3 native pixel margins, no accidental isolated components; mean perceptual channel luminance 77.2/255. No atlas, other inventory item, equipment rule, or mounted world art modified. Real graphical Equipment and Item Spawner both match the authored native 32px image byte-for-byte, with nearest filtering; both final viewport captures visually reviewed. Horse Equipment 42/42 headless and 44/44 actual Compatibility.

Affected: `abbey4/horse_gear_art.gd`, `abbey4/tools/horse_equipment_test.gd`, `documentation/horse.md`.

## 2026-12-25T19:32:33+01:00 — Weathered, fractured bone pile

Repainted the 36×26 rare hare bone pile from scratch in response to owner visual feedback. Replaced intact icon-like skeleton parts and uniform ivory with discolored, overlapping splinters, incomplete bent ribs, partially buried cranium and cheek fragments, dark crevices, uneven gaps and restrained chipped highlights. Average opaque native pigment luminance dropped from 148.8 to 111.0 on the 0–255 scale; only 5 of 345 opaque texels exceed 160 compared with 213 of 363 previously. Exact native pitch, blood-pool geometry, ground-mark flow, gameplay, seed streams and all surrounding art remain unchanged. Actual seed 1042 noon and dawn inspected. All 36 headless and 38 rendered ambient wildlife checks passed, including hue restraint, exact pigment/alpha, blood contact and full save/resume.

Affected: abbey4/art/dungeon_props/bone_pile.png, abbey4/tools/ambient_wildlife_test.gd, asset_sources/bone_pile/{bake.py,README.md}, documentation/{enemies,wilderness-encounters,update-log}.md.

## 2026-12-25T19:21:30+01:00 — Isolated startup import verifier and reusable first import

Ordinary Play.cmd launches now run resource verification in a tiny temporary Godot project rather than loading the game's pointer/HUD autoload graph. On an empty cache that graph raised missing-import parse errors and prevented the old launcher from preserving an otherwise usable source snapshot. The isolated verifier reuses the already computed source snapshot from a failed cache check and retains the exact v2 logical hash record format, full source/product/engine validation and pre-/post-import race guard. The first successful unchanged clean import can now immediately establish a reusable stamp; errors still fall back to the full editor import, as does every -Verify run. Cloud native timings: warm hit median 1.273 → 0.898 s, miss plus snapshot 2.164 → 0.892 s; clean snapshot 0.434 s; first actual clean import and attestation established an immediate 0.990 s hit. Verified the same marker from both native project-relative and isolated absolute probes, including paths with spaces. Real source changes during import refused attestation. Focused cache fixture 20/20; complete actual rendered startup routes 12/12 cold and warm (game first menu 2.325/1.534 s). Windows PowerShell execution and hardware/antivirus timing remain unavailable; no game renderer, save or resource content changed.

Affected: abbey4/Play.ps1, abbey4/tools/{launcher_import_attestation,launcher_import_cache,launcher_import_cache_test}.gd, documentation/{game-flow,update-log}.md.

## 2026-12-25T19:18:50+01:00 — Dedicated rare hare bone pile and irregular blood

Replaced the coarse scattered marks with an original 36×26 native static pigment asset, with three recognizable skulls, two curved ribcages, an exposed pelvis, broken long bones and joints using the skeleton warrior bone ramp. The asset is lazily converted to exact dry ground spans with the existing paired material response. Three larger asymmetrical blood pools cover 121, 128 and 126 native cells before bone overlap, with varied dark interiors and existing wet contact. The site stays beside the hare inside the obstacle-free middle; no extra enemy, loot, collision, mutable marks, lighting changes or spawn rolls. Actual natural forest seed 1042 inspected at dawn and noon. The ambient wildlife audit passes 36 headless and 38 Compatibility checks, including visible pigment and alpha registration, three distinct broad footprints, 120,000 spawn frequency samples, 240 old/new plan comparisons and active/dead checkpoint persistence.

Affected: abbey4/expedition/wildlife_pool.gd, abbey4/art/dungeon_props/bone_pile.png (+ import), asset_sources/bone_pile, abbey4/tools/ambient_wildlife_test.gd, abbey4/Play.ps1, abbey4/tools/test_inventory.json, documentation/asset-pipeline.md, enemies.md, wilderness-encounters.md and update-log.md.

## 2026-12-25T19:11:00+01:00 — Integrated wildlife and rare hare verification

The wildlife gameplay and native art are now integrated. Existing actor picker IDs keep their prior relative order, with the rare hare registered beside the ordinary hare in Studio and appended to the spawn roster. Actual Compatibility captures of natural forest seed 68 (hare/stag), seed 24 (doe), and seed 1042 (red-eyed Killer White Hare by the bone/blood site) were visually reviewed at noon. Exact legacy encounter plan retained its original hostile and props; the before/after material buffer was byte-identical and all terrain/lighting texels outside the player were identical. The only 111 lit texel differences were within the randomized starter tunic (red versus blue), corresponding to 109 pigment changes, not a lighting change. All 1,284 old physical shadow tiles remain exact.

Integrated headless: ambient wildlife 34, killer art 453, bestiary integration 441, native enemy Studio registration 194 across 19,520 poses, passive wildlife 75, regional encounter 25, wilderness encounter 100, wildlife pool 39, overnight 30, encounter flow 22, encounter camp 36, arena expansion 23, regional props 24, follower roster 287, censer swing 173 and incense runtime 23; zero failures. Focused actual Compatibility wildlife 36 and hare art 457, zero failures. The tests include real native sword hunting/loot, the aggressive bite and evasive sidestep, actual save/resume and old version preservation.

Affected: abbey4/{enemy_kind,enemy_studio_rig}.gd, documentation/update-log.md (integrated verification of the following two feature entries).

## 2026-12-25T19:08:00+01:00 — Incidental outdoor wildlife and Killer White Hare

New v8 wilderness encounters occasionally contain huntable hare, doe or stag independent of the unchanged hostile roster. Passive incidental animals do not block Calm, camp or retreat, and knight followers leave them alone. A close unwounded incidental stag prefers escape; injured/cornered stags can still use their native defensive charge. Only a normal selected hare with a valid spawn position makes a separate exact 1/100 killer substitution draw. The rare aggressive Killer White Hare is a strong hostile with committed directional bite, actual native hop locomotion, and an adjacent permanent coarse bone pile and three wet native ground blood pools. Its presence counts toward the original 12-actor cap, including hive reservations, and toward Alert. Ordinary wildlife remains huntable for standard raw-meat corpse loot, with exact kill/save/resume persistence. Older encounter versions, debug spawns, existing hostility tiers, and regular scenery RNG are preserved. Permanent paired Paving stains stay separate from the dynamic saved marks budget and are deterministically restored without duplication.

Verification: 34/34 focused headless with actual stage spawn/Calm/camp/exit, three passive species, follower discrimination, full-health native blade contact and loot, killer lunge/dodge, and active/cleared save restoration. 120,000 independent region samples and 240 paired v7/v8 layouts confirmed optional frequency and conditional rare draw, exact ordinary hostile positions/props, and 12-actor limit. Existing wildlife pool 39/39, regional 25/25, encounter camp 36/36 and wilderness 100/100 headless. Actual Compatibility run passed 36/36, including live wildlife and rare-site rendering.

Affected: abbey4/{abbey,enemy_kind,paving}.gd, abbey4/expedition/{expedition,floor,follower_party,wilderness_floor,wilderness_layout,wildlife_pool}.gd, abbey4/tools/{ambient_wildlife_test,wildlife_pool_test,regional_encounter_test,wilderness_encounter_test,overnight_integration_test}.gd, abbey4/{Play.ps1,tools/test_inventory.json}, documentation/{enemies,wilderness-encounters,update-log}.md.

## 2026-12-25T19:07:53+01:00 — Native Killer White Hare art

Authored a separate pale ivory hare with red eyes using the established brown-hare model geometry and native 56×56 cells. Independent articulated pounce compresses its haunch, extends forepaws and trailing hindleg, visibly opens the hinged lower jaw and displays its small incisors; contact frame 6/12. Idle, Run, Strike, Recoil and Fall comprise 368 registered native pigment/material/palette/mask cells and 46 exact physical caster poses. Preserve the brown hare's original native rest bounds and all 1,284 prior caster tiles. Wire only this hostile moving state to Run in Painting and the actual detached Sprite Studio/Test runtime, preserving existing other actors.

Verification with companion gameplay profile temporarily present: native and actual Studio/Test/arena 453/453 headless, 457/457 Compatibility including four captured actual views. The focused audit checks every cell, native crop and physical contact pose; front/rear/quarter red-eye occlusion, planted rest size, exact begin/end bite pose and mouth opening at contact verified.

Affected: asset_sources/passive_wildlife/{bake_killer_hare.py,Killer_Hare.blend,killer_hare-*,README.md}, abbey4/art/{killer_hare_turn*,enemy_shadow_voxels.res}, abbey4/{enemy_studio_rig,painting,sprite_test_area}.gd, abbey4/tools/{bake_bestiary_previews,bake_enemy_masks,bestiary_integration_test,killer_hare_art_test}.gd, abbey4/tools/test_inventory.json, documentation/{enemies,update-log}.md.

## 2026-12-25T19:03:00+01:00 — Persistent fuel-aware incense clouds and physical censer swing

The held thurible can now be swung with the primary attack alongside a shield/no weapon, or the secondary binding alongside an ordinary weapon. Ten authored native frames in both hands and eight directions, one small physical damage/knockback contact per enemy, eight stamina with fatigue-controlled windup/recovery, and one world-ground deposit at active frame five if the same physical vessel remains equipped, fuelled and lit. Ordinary sword/guard, fuel duration, existing passive wisps and candle-grade lamp behavior remain separate. The Studio and detached Test support the appropriate handed animation.

Added a sparse 24-world-unit fuel-specific concentration field with fixed 0.25s diffusion, exact wall/native clipping, 42s/1.65s indoor/outdoor half-lives, 34% capped neutral opacity before native modulation, and bounded cache/entries. Passive held sources emit .096 mass per two seconds; swings deposit six mass. Fifteen sweeps fog 100% of a 144-unit room at ≥.10 nominal opacity versus 15.1% of a 432-unit hall. Outdoor mass drops >92% in eight seconds. Concentrations are queryable by ingredient and optional weighted paths reuse the existing grid then restore its weights; no new animal/demon repulsion is assigned yet. Stage-local snapshots age on absence/sleep and no empty payload is stored. The post-light/pre-zoom mist overlay is hidden when empty, preserves absolute darkness and does not alter the light, material, shadow or hit buffers.

Integrated actual runtime 23/23 headless, 27/27 Compatibility; field 19/19, 20/20; censer swing 173/173, 175/175; existing censer light 23/23, 26/26. Real generated-room screenshot comparison changed 21,555 lit texels, zero darker or originally black, and native pigment/material buffers as well as the cleared lit image were byte-identical. Real wilderness decay, re-entry and optional routing verified. Actual EQ resin icon remains independently published.

Affected: abbey4/{incense_field,incense_runtime,incense_overlay,censer_swing,censer_swing_art,abbey,painting,wardrobe,clerical_hand_art,sprite_studio,sprite_test_area}, abbey4/expedition/floor.gd, abbey4/tools/{incense_field_test.gd,incense_runtime_test.gd,censer_swing_test.gd,test_inventory.json}, documentation/{lighting,combat,equipment,update-log}.md.

## 2026-12-25T18:55:39+01:00 — Raw resin Incense inventory illustration

Replaced the old brass dish/sticks icon with an original 32×32 native-pixel heap of raw resin granules: irregular amber, ochre, mustard and reddish-brown faces, warmed outline and internal contacts, upper-left lighting, three gloss pinpricks, small seeds and a compact low-alpha drop shadow. Twelve nontransparent palette entries, 423 four-connected fully opaque texels, 42 separately counted shadow texels; all other 67 atlas cells and manifest entries are byte-identical.

Verified the regenerated/imported complete atlas, all inventory icon registrations and actual Equipment cells, headless and Compatibility: native inventory art 1,776/1,776; focused real Item Spawner click and Equipment icon 3/3 headless, 5/5 Compatibility including both saved actual captures. Inspected in-game screenshots at normal native pitch and the enlarged pixel grid.

Affected: asset_sources/item_icons/bake.py, abbey4/art/item_icons/{items.png,manifest.json}, abbey4/tools/{item_icons_test.gd,incense_icon_test.gd,test_inventory.json}, documentation/{item-icons.md,item-icons-contact.png,update-log.md}.

## 2026-12-25T18:52:00+01:00 — Remove dark exterior shield side strips

Reproduced the exact user-marked southwest Angel pose (left sword, right shield, wings open) in the actual detached Test renderer. The dark blue-grey strip outside the visible metal rim was not escaping heraldry: the heater painter explicitly added a second external dark bevel scanline and a second lip shadow at each side. The round shield used an analogous external strip. Removed those extra columns entirely while retaining the original stepped shield body, internal steel rim highlights, field pigment and gameplay/arm transforms. The metal rim now forms the silhouette itself. Native before/after and actual game screenshot at the specified facing show the strip gone; reviewed the reflected counterparts and profiles as well.

The regression now independently calculates the absolute projected body-row footprint rather than comparing one too-wide silhouette against another. It checks both cells just outside each rim, counts all opaque cells, and checks blank/crest/round variants. Dedicated rim audit 2,397/2,397 headless and 2,421/2,421 actual Compatibility: 896 isolated native poses, 54,240 painted cells. Right-hand, northwest, south depth 2,642, continuous aim 12,936, round 7,263, mounted 12, heraldry projection 80 and Angel equipment 226 checks passed. The manual shield-views helper retains its four previously documented Rise-frame assertions, with no added failures.

Affected: abbey4/wardrobe.gd, abbey4/tools/shield_rim_test.gd, documentation/{heraldic-inventory,update-log}.md.

## 2026-12-25T18:45:25+01:00 — Enclose native shield face pigment in the stepped rim

The metal/heater and round wooden shield rims now follow the complete projected native silhouette, including upper corners and pointed/circular taper steps. Previously each scanline reserved only its two endpoint texels; high-contrast field pigment could touch transparent diagonal corners and look as though it protruded beyond the steel rim. One-pixel full-neighborhood erosion of the actual body rows now encloses all field, charge, oak grain and strap paint inside the closed rim. Existing shield alpha silhouette and additional steel-only bevels, grip, fore/aft occlusion, reflection, mounted foreground and combat behavior retain their original geometry. Inventory heraldic overlays independently require the same native alpha-neighbor margin before drawing color.

Verification: dedicated shield rim 2,173/2,173 headless and 2,197/2,197 actual Compatibility; 896 direct native cases and 54,240 painted face cells, all enclosed. Reproduced 186 diagonal exposures in 20/32 old sample cases; zero after the change. Twelve actual lit captures reviewed. Existing right shield 16+64 comparisons, northwest 160, heraldry projection 80 assembled, round wooden shield 7,405, south depth 2,642, mounted shield 12, shield-mace/trajectory 6,492 and heraldic inventory 619 headless checks passed. The old manual shield-views helper previously required an exposed-colored bottom point; its assertion now requires the closed tapered rim. Its four pre-existing Rise-frame southwest rim assertions remain unchanged and reproduce on the exact base sources.

Affected paths: abbey4/{wardrobe,item_icons}.gd, abbey4/tools/{shield_rim_test.gd,shield_views.gd,test_inventory.json}, documentation/{heraldic-inventory,update-log}.md.

## 2026-12-25T18:45:00+01:00 — Correct Angel foreground wing occlusion

The near wing was composited before the final arms, shield and held weapon, allowing steel and heraldry to appear through opaque feathers, most obviously in the east-facing open pose. The camera-side wing in profiles and front quarters, and the rear-facing wing pair, now composite after all hand equipment, arm layers, and strike-depth resolution. The separate profile head/halo plane remains visible, and the far wings stay behind the torso. Wing geometry, illumination, physical attack masks and native pixel size are unchanged. The actual compositor audit checks 226 cases across eight headings, both handed loadouts and 14 poses; real overlap witnesses include 275 sword and 1,316 shield native texels in the profiles across sampled wing motion. All 226 passed headless and Compatibility; halo 113/113, native art 1,891/1,891, Studio 70/70 in both, self-light 12/12 headless and 26/26 Compatibility. Reviewed actual detached Test captures for both hand layouts, all eight headings, folded/open wings, guard and strike (64 frames).

Affected: abbey4/{angel_art,wardrobe}.gd, abbey4/tools/{angel_equipment_occlusion_test.gd,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T18:24:00+01:00 — Visible Angel profile halo

In exact east/west profile the solid gold edge of the disc was obscured entirely by the extended near wing (and barely visible when folded). The edge now sits slightly higher and farther toward the occiput and shares the head's compositing plane: behind the head, above projected wing roots. Frontal, diagonal and rear depth rules remain unchanged. Actual native profile renders with and without helmet show the same readable narrow gold edge folded and extended. Added sixteen final composited material-coverage checks for standing, walking, open and flapping wings in the two profiles and two outfits; headless halo audit 113/113, native art 1,891/1,891, detached Studio 70/70.

Affected: abbey4/{angel_art,wardrobe}.gd, abbey4/tools/{angel_halo_layering_test.gd,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T18:24:00+01:00 — Angel's native white self-light

The detached Angel now illuminates its own actual body, clothing, wings and equipment pixels, in addition to the existing white ground field. A broad neutral-white material-aware fill and bounded highlight shoulder use the original native pigment/reflectivity/gloss plate without modifying the Wardrobe art, alpha, independently luminous flame pixels, or ordinary-body render branches. Native pitch and steady intensity are unchanged across motion, heading and time. The actual Test before/after pair brightened 906/933 occupied opaque native body texels, with mean luminance lift 0.1233; all 14,716 changed display pixels were within the actor, zero outside. Ordinary Studio/Test display pigment stayed byte-identical; illumination stayed identical after 40 seconds. Headless 12/12 and Compatibility 26/26, including 32 native all-heading motion samples. No campaign/global shader changes. Integrated with the profile halo correction: native art 1,891/1,891, halo compositor 113/113, actual Studio/Test 70/70 in both run modes; self-light 12/12 headless and 26/26 Compatibility. Captured 408 actual Test animation frames across wing, ordinary combat and devotional/lute actions, and visually inspected the finished directional sequences with the native grid preserved.

Affected: abbey4/{angel_light,sprite_studio,sprite_test_area}.gd, abbey4/tools/angel_light_test.gd, documentation/{lighting,update-log}.md.

## 2026-12-25T18:18:00+01:00 — Correct obsolete garment regression fixture

Earlier Windows clean-launch CI stopped at an assertion that the Studio had exactly six outer head options, now invalid because the five decorative hats extend that list. Reproduced the sole headless failure. The regression now checks the independent mitre/coif/hood contract and actually selects a mitre over an ordinary tunic without altering production art or item behavior. Headless garment audit 525/525, Compatibility 530/530.

Affected: abbey4/tools/garment_test.gd, documentation/update-log.md.

## 2026-12-25T18:16:00+01:00 — Angel's steady white illumination

Added a cached, native-pitch pure-white illumination field with a soft ordered-dithered perimeter. The Angel automatically emits full-bright steady light in its detached Test area, independent of flame clocks or equipment; the smaller and subtler 38% editor field retains pale feather readability. Both fields share the same native pixel pitch. No existing dungeon shader or ordinary actor light path changed. The Angel is not yet a campaign-selectable figure.

Verification: integrated 10/10 headless and 17/17 actual Compatibility Angel light checks; 70/70 Angel Studio checks in both runtimes after combining the new halo and wing art. Measured real ground samples are neutral, bright close to the Angel, smoothly attenuated, unchanged after shifting the flame clock by forty seconds, and identical at corresponding moved positions. Ordinary Test backdrop stays exactly original grey. Reviewed actual open-wing and light captures. Test inventory now 249 discovered, 242 headless-capable and 122 graphical.

Affected: abbey4/{angel_light,sprite_studio,sprite_test_area}.gd, abbey4/tools/{angel_light_test.gd,test_inventory.json}, new script UIDs, documentation/{lighting,clothing,testing,update-log}.md.

## 2026-12-25T18:14:00+01:00 — Angel tapered feather fringe and opaque halo

The extended span shrinks from 112 to 100 native texels, with fuller downward middle primaries and individual tapered feather tips in all eight headings. Frontal and rear wrist crest heights are unchanged (the other headings are a texel lower); folded pigment and material plates remain exact. The halo is now fully opaque gold with a shaded rim, preserving the established wing/head depth ordering.

Verification: native art 1,891/1,891, halo compositor 97/97, actual Studio and Test 70/70 in headless and Compatibility; the native test measures the fuller lower vane, the unchanged crest height, individual feather tips, exact folded plates and complete opaque halo coverage. Eight-direction open art was independently inspected against the preceding version.

Affected: abbey4/angel_art.gd, abbey4/tools/angel_art_test.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T18:08:00+01:00 — Reference-guided Angel crescent wing shape

Reworked the native extended wing skeleton and remiges to rise through the wrist, arc downward into broad outer primaries, and curl forward in model-local depth around the Angel, as in the supplied reference silhouette (no copied pixels). The exact 112-native-pixel frontal/rear span and folded art remain intact; widened projected feather vanes preserve readable side views. The flapping downstroke adapts to the longer drooping feathers so the whole motion fits the established stage without cropping or reducing native pitch.

Verification: 1,885/1,885 native art in headless and Compatibility (including four new actual silhouette and forward-depth checks, all 64 original folded pigment/material plates byte-identical, every motion frame fits). Halo compositor 97/97 and actual Studio/Test 70/70 in both run modes. Reviewed assembled eight-direction open poses and actual Compatibility Studio screenshot; open wings crest high and hang down around the figure instead of staying horizontal.

Affected: abbey4/angel_art.gd, abbey4/tools/angel_art_test.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T17:58:00+01:00 — Final Angel span and depth integration

Final combined native render measures 112 pixels across the held-open Angel in both frontal and rear headings, exactly twice the previous 56 pixels at identical pixel pitch. Before/after native comparison reviewed. The widened wings and corrected halo plane order pass together: headless native 1,881/1,881, halo ordering and real overlap 97/97, Studio/Test 70/70, full enemy Studio 188/188 (19,152 poses); actual Compatibility Studio/Test 70/70 and halo 97/97. Companion native Compatibility 1,881/1,881 and Studio 70/70 at both 1280×720 and 1024×576, original folded wing samples byte-identical (64/64). Ordinary wardrobe 498/498 and lute 155/155 regression checks unchanged. Test inventory contains 248 discovered scripts (241 headless-capable; seven graphical-only) and 121 unique graphical registrations.

Affected: integrated Angel art and Wardrobe/Studio paths from the following two entries; documentation/testing.md and update-log.md.

## 2026-12-25T17:56:58+01:00 — Double the Angel’s outstretched wingspan

Extended the solved wing skeleton and feather vanes to approximately 112 native pixels across, twice the previous 56, retaining original anchored folded geometry and the uniform pixel pitch. Adjusted feather plane and flap angles for coherent rear and profile projection. Kept the Wardrobe canvas; enlarged only the Angel Studio stage, with the original scale and a fixed foot anchor for all motions. The bounded wing cache now stores occupied rectangles instead of enlarged transparent pages.

Verification: native art 1,881/1,881 headless and Compatibility; 64 old folded pigment/material plates remain byte-identical across eight headings, sides and four shoulder heights, with every phase tested against an oversized destination to prove no hidden clipping. Actual Studio/Test 70/70 headless and Compatibility at 1280×720 and 1024×576, including all wing phases inside the actual stage at unchanged texel pitch. Inspected full-size and smaller actual captures, and Test in motion, front and rear.

Affected: abbey4/{angel_art,sprite_studio}.gd, abbey4/tools/{angel_art_test.gd,angel_studio_test.gd,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T17:56:00+01:00 — Correct Angel halo depth

Placed the directional halo between the head and wings: front and profile views now draw far feather planes, then the disc, then the head. Rear views draw the head, translucent halo and then nearer wings, retaining actual foreground arms and gear ordering. A native overlap audit verifies gold blends over distant feathers, while foreground feather pigment and material fully replace occluded halo pixels; 96 all-heading/equipped and ordinary motion order checks plus native overlap witness passed. Existing native Angel art 1,463/1,463 prior to the companion span refinement.

Affected: abbey4/wardrobe.gd, abbey4/tools/angel_halo_layering_test.gd and test_inventory.json, documentation/{clothing,update-log}.md.

## 2026-12-25T17:45:20+01:00 — Combined Angel, Bard and Basilisk integration verification

Merged the original pushed Basilisk art and companion native Angel/lute/roster work without altering unrelated user art. Combined Studio exposes both angel wing and standing/seated lute clips, including real Test controls. The standing Angel's lute is solved after the taller shoulder/torso landmarks so instrument and actual wrists remain registered; movement cancels a lute performance. Oversized Basilisk preview keeps the fixed native texel pitch by increasing its stage rather than scaling the actor. Legacy clergy follower appearance is corrected on load without changing names, stats or equipment. No flight physics or combat effect from the new morale statistic is invented.

Final integrated headless: settlement 88/88, hiring 287/287, native Angel 1,463/1,463, Angel Studio 69/69 (new Angel+lute cross check), lute 155/155, Basilisk 32/32, Boss-1 27/27, bestiary 423/423, all-entity Studio 188/188 (19,152 poses), camp actions 126/126, cauldron 33/33. Integrated actual Compatibility: Angel Studio 69/69, Basilisk 35/35, lute 159/159, hiring 288/288. Additional agent actual Compatibility native Angel 1,463/1,463 and cauldron preview 42/42, and adjacent devotional, cloak, wardrobe, hair, equipment and mounted regressions passed. Corrected test inventory to 247 discovered / 240 headless-capable / 7 graphical-only, 120 unique graphical registrations. Native loop preview and current gameplay captures inspected. Windows remote CI is separate.

Affected: abbey4/{wardrobe,sprite_test_area}.gd, abbey4/tools/{angel_studio_test.gd,test_inventory.json}, documentation/{testing,playable-demo,world-travel-camp,update-log}.md.

## 2026-12-25T17:42:07+01:00 — Native modular Angel art and rig

Added the five-native-pixel taller male Angel with existing modular male equipment and poses, forced long hair in three approved colours, and articulated directional paired wings/halo. Refined grounded folded feathers and true-profile depth, tapered open primary feathers, rear translucent disc and paired material registration through iterative native scrutiny. Native audit 1,463/1,463 headless and Compatibility, including exact Cynocephalus-height body comparison and all-direction feather/halo/pose checks. Adjacent Cynocephalus height 10/10, Devotional 1,961/1,961, Studio hair/beard 24/24, and Cloak 438/438 headless.

Affected: abbey4/{angel_art,wardrobe}.gd, abbey4/tools/{angel_art_test.gd,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T17:41:10+01:00 — Angel Sprite Studio and playable wing actions

Added Angel as a separately remembered wardrobe type with pale default skin, fixed very-long male hair and named white/yellow/orange swatches. Retains the male equipment, weapon and ordinary motion choices as well as native spread, fold, flap and open-wing previews. The Test area's wing buttons use finite and reversible motion transitions; a folded flap first spreads, the flap holds its open endpoint, and normal movement/guard/strike/jump interrupts the pose cleanly without altering the campaign. Verified actual Navigation → Studio → Test, native material/pose endpoint matches, UI selectors, persistence, animations, and actual rendered preview and Test captures: 63/63 headless and 63/63 Compatibility; neighboring entity Studio 199/199, studio setup 20/20, Cynocephalus Studio 15/15, devotional 1,961/1,961, decorative hat equipment 253/253, hair/beard 24/24 and equipment preview 146/146 headless. Native Angel art is recorded in its separate companion pass.

Affected: abbey4/{sprite_studio,sprite_test_area}.gd, abbey4/tools/angel_studio_test.gd and UID/test_inventory.json, documentation/{equipment,testing,update-log}.md.

## 2026-12-25T17:41:00+01:00 — Basilisk registration and authored Boss-1 encounter

Integrated the user's exact pushed Basilisk pigment/material/palette atlas (400 unchanged native frames), matching contact mask, 64 Idle preview cells, and 50 source voxel tiles. Every preceding 1,234 shadow tile remained byte-identical. One Basilisk has a separate persistent ID in Boss-1; the existing Amphisbaena and procedural pools are unchanged. Studio and Test use the native 8-heading motion bank; expanded the preview stage for oversized native poses without reducing pixel pitch. Shared attack windup/recovery uses the authored frame 8 bite; no new speculative powers. Verified actual Campaign Navigation, clear spawn site, strike/contact, native shadow, save/death/revisit, and actual Boss-1 captures (32/32 headless, 35/35 Compatibility); original Boss-1 27/27, bestiary integration 423/423, all-entity Studio 188/188 over 19,152 poses headless. No Windows execution was possible on the disconnected desktop.

Affected: abbey4/{enemy_kind,enemy_studio_rig,sprite_studio}.gd, expedition/boss_one_layout.gd, art/{basilisk_turn*,enemy_shadow_voxels.res}, tools/{basilisk_test,bestiary_integration_test}.gd, tools/test_inventory.json, asset_sources/{basilisk/shadow-manifest.json,enemy_shadows/README.md}, documentation/{enemies,dungeon,update-log}.md.

## 2026-12-25T17:40:20+01:00 — Native medieval lute and two playing motions

Added original Vermis-style pear-shaped spruce and ribbed wooden lute art with inset rosette, bent-back pegbox, fretted neck and independently rasterized 32×32 EQ icon. The instrument is projected in anatomical left/up orientation, with a lightly tilted soundboard and darker curved bowl; its profile foreshortens realistically and the rear torso conceals the appropriate portion. The right plucking hand and left fret fingers use solved anatomical arm joints rather than a separate whole-body sheet. Both standing `Lute` and seated `SitLute` offer eight looping native frames across every heading. The instrument rests against body/lap, lies in front of sleeves with only playing fingers crossing the face, and uses registered wood/string material without hit masks or light. The actual male Studio and Test expose both motions; movement, attack, guard or jump interrupts Test playback. No audio or external music is used.

Verification: dedicated Lute art 155/155 headless and 159/159 actual Compatibility, including all 128 native pose frames, paired pigment/material, grip anchors, front/rear visibility, connected padded icon, actual Studio selectors and detached playing loops. Devotional refinement 1,458/1,458, clerical hands 723/723 and cloak art 438/438 headless. Native all-direction animated compilation and actual Studio/Test screenshots inspected. Bard follower/Tavern/camp integration is recorded separately.

Reference: Metropolitan Museum of Art, [The Lute](https://www.metmuseum.org/essays/the-lute).

Affected paths: abbey4/{lute_art,wardrobe,item_icons,sprite_studio,sprite_test_area}.gd, abbey4/tools/{lute_art_test.gd,test_inventory.json}, documentation/{equipment,update-log}.md.

## 2026-12-25T17:40:00+01:00 — Hireable town Bard and camp Music

One of the ten town burghers is now the seventh hireable candidate, a noncombatant male Bard with a historical given name, one of six musician cognomens, Music alone, and fine natural-dyed tunic plus contrasting feathered bycocket. Town remains 35 including five knights (one hireable); Village and Village D counts/rosters unchanged. The Bard's hire entry and wandering actor share the same identity/appearance; successful hiring removes him from the town. Camp uses the native eight-frame seated lute presentation in both surface/dungeon, with union-mask seat reservation and prelit frame cache for surface camps. Music raises saved party morale by 0.1 per successfully completed assigned overnight performance (neutral 0.5, maximum 1), separate from affinity and with no combat statistic modifier yet; failed saves roll back. Restoring legacy hired priests/monks normalizes only the tonsure/beard/hair fields.

Focused evidence with companion native lute renderer: 287/287 headless recruitment/actual field and dungeon camp checks (including legacy clergy migration), 287/287 graphical before the final additional migration assertion, settlement 87/87, camp actions 126/126, cauldron 33/33 headless and 34/34 graphical without screenshot assertions. Full-party eight-frame Bard pose masks clear all seated actors and cauldron rods. Actual Tavern, field and dungeon images inspected; additional preview-mode CI verification is separate.

Affected: abbey4/{settlement_wardrobes,settlement_population,surface_camp}.gd, abbey4/expedition/{follower_roster,follower_party,expedition,run_store,camp_rules}.gd, abbey4/tools/{follower_roster_test,settlement_population_test,camp_actions_test,camp_cauldron_test,mount_formation_test}.gd, abbey4/tools/test_inventory.json, documentation/{followers,world-map,update-log}.md.

## 2026-12-25T17:37:40+01:00 — Beardless clerical tonsures

All procedurally generated priests, monks and the elderly bishop use a tonsure and no beard. Male Wardrobe gains an opt-in shaved-crown hair plate with a genuine scalp surrounded by a cropped ring, foreshortened in profile and preserving the rear fringe; the Elder uses its existing tonsure. Ordinary hairstyles, saved non-clerical appearances and clerical clothing/headwear remain unchanged. Actual settlement/Tavern share the role wardrobe path. Native visual comparison of bald, ordinary hair and tonsure reviewed at all eight headings. Settlement audit 88/88 headless and 89/89 Compatibility, including a real shaved-scalp and retained hair-ring witness in all headings and walking poses.

Affected: abbey4/{wardrobe,settlement_wardrobes}.gd, abbey4/tools/settlement_population_test.gd, abbey4/tools/test_inventory.json, abbey4/Play.ps1, documentation/{world-map,clothing,update-log}.md.

## 2026-12-25T17:30:00+01:00 — Coordinated civilian women’s dress and headwear

Peasant and burgher women now coordinate selected dyeable hats, crowns, veils and lowered cowls with their dress on 85% of outfit rolls; remaining rolls choose independently. The same shared wardrobe path applies to Tavern candidates. Fixed straw, raised white cowls, linen, clerical garments, population quotas and uniform dress dye chances remain unchanged. Two 2,400-roll focused samples gave 86.78% peasant and 87.14% burgher fully matched outfits among eligible headwear, including accidental matches. Verified all eight garment colors, 88 native outfit combinations (704 directions), actual settlement count and visual turnaround; population 87/87 headless, 88/88 Compatibility, natural cloth 21/21, hiring 241/241 headless.

Affected: abbey4/settlement_wardrobes.gd, abbey4/tools/settlement_population_test.gd, abbey4/tools/test_inventory.json, abbey4/Play.ps1, documentation/{world-map,update-log}.md.

## 2026-12-25T17:23:00+01:00 — Exact town quotas and cloth-quality finishes

Town now starts with 35 inhabitants: 10 peasants (including two elders and one leper), 10 burghers, 10 clergy (one bishop, at least one priest, monk and nun), and five randomized knights. The single Tavern knight is the matching wandering knight; hiring removes only that one. Other four are never offered. Expanded bounded heraldry slots to five, preserving village and saved hired crest namespaces. Villages remain 20 including nonhireable knight visitors; Village D remains 20 approaching lepers. Burghers never roll civilian straw hats or skullcaps; priests retain prescribed black/white clerical skullcaps, and the pointed pileus is available as an item but not a generated outfit. Both classes use equal odds across all eight dyes. Rendering, not dye odds or saved identity, distinguishes faded everyday tunics/dresses/coats/cowls/skullcaps from richer fine garments, bycockets, calottes and female crowns. Neutral colors, fixed veil lining, straw, gold trim and native alpha/material geometry are preserved.

Verification: updated settlement audit 85/85 headless and 86/86 Compatibility, 2,400 sampled wardrobe rolls per role, uniform dye distribution, all 89 sampled native outfit combinations (712 headings), exact actual group quotas and five unique crests, 48-seed placement stress 83.76-unit minimum separation. Tavern audit 241/241 headless, 242/242 Compatibility. Native quality/dye 21/21, fine clothing 255/255 headless and rendered, hat art 2,205/2,205, actual Equipment 253/253, icons 1,774/1,774, spawner dye 136/136, frozen Wardrobe reference 498/498, stack render 469/469, female pose 8/8, Elder headwear 886/886. Earlier same population/roster before the final cloth-finish revision passed disease/HUD 26, Village D 19, Stinky 29, surface party 25, settlement contact 32, mounted formation 15, heraldry 8, camp actions 125, cauldron 32, encounter camp 36 and encounter flow 22, all 0 failures. Updated full-party test fixtures to create eight independent actors rather than relying on eight offerings in one Tavern visit. Actual rendered class roster and native pigment comparison inspected.

Affected: abbey4/{settlement_population,settlement_wardrobes,heraldry,natural_cloth,wardrobe,female_studio_rig,elderly_studio_rig,garment_art,elder_headwear_art,female_headwear_art,decorative_hat_art,fine_cloth_art,item_icons}.gd, abbey4/expedition/follower_roster.gd, abbey4/tools/{settlement_population_test,follower_roster_test,natural_cloth_test,fine_clothing_test,disease_status_hud_test,leper_village_test,stinky_status_test,surface_party_test,mount_formation_test,camp_actions_test,camp_cauldron_test,encounter_camp_test,encounter_flow_test}.gd, abbey4/tools/test_inventory.json, abbey4/Play.ps1, documentation/{world-map,followers,playable-demo,clothing,update-log}.md.

## 2026-12-25T17:15:00+01:00 — Lower bycocket fit

Lowered the bycocket crown, brim and feather together by two native pixels on the solved head anchor for all supported body types, headings and animations. Other hat plates and the separate inventory icon are unchanged. Checked before/after eight-facing native rig turnarounds, with actual Compatibility Equipment preview. Native headwear audit 2,205/2,205 (including directional brim bounds), real rendered equipment/Studio audit 253/253.

Affected: abbey4/decorative_hat_art.gd, abbey4/tools/decorative_hat_art_test.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T17:08:26+01:00 — Historically informed settlement wardrobe sets and population

Centralized weighted complete civilian and clerical outfits in a deterministic wardrobe registry, shared by actual settlement residents and hiring. Town begins with exactly thirty people including three matched Tavern knights, one elderly bishop with vestments/mitre/crozier, ordinary clergy/elders/leper and twenty commoners; ordinary villages have twenty including one visiting nonhireable knight (10% two), with the rest predominantly peasants. The separate Village D retains all twenty approaching lepers. New decorative hats, existing female crowns, finery, compatible outer cloth and natural dyes vary by urban/rural role; clergy retain recognizable cassock/habit/veil with appropriately weighted black/white skullcaps or matching capes/cloaks. Rare urban pointed hats imply no faith, illness or hostility. Village knight crests occupy their own bounded namespace. Historical primary catalogue/manuscript references and precise authored weights are documented.

Verification with companion native hat rigs/registry: settlement 66/66 headless, 67/67 actual Compatibility; 2,400 weighted samples per role, 100 complete sampled combinations ×8 directional poses with compatible hat visibility and material bounds verified, 48-seed Town placement stress minimum spacing 96.2 units, plus three actual full 30-person native pose builds. Town updated p95 CPU 5.0–5.3ms with original two-build budget, full initial resident poses 207–242ms in the measured headless fixture; village p95 3.8–4.0ms. Hiring 305/305 headless and 306/306 Compatibility, natural cloth 20/20 headless. Actual Town, Village, native turnaround and Tavern captures inspected. Windows headless marker and graphical test inventory updated. Final integrated adjacent checks: disease/HUD 26/26, Village D 19/19, Stinky 29/29, surface party 25/25, settlement contact 32/32 and mounted formation 15/15. Updated their former 23-person town assertions to the authorized population of 30.

Affected paths: abbey4/{settlement_wardrobes,settlement_population}.gd, abbey4/expedition/follower_roster.gd, abbey4/tools/{settlement_population_test,follower_roster_test,natural_cloth_test,disease_status_hud_test,leper_village_test,stinky_status_test,surface_party_test}.gd, abbey4/tools/test_inventory.json, abbey4/Play.ps1, documentation/{world-map,playable-demo,update-log}.md.

## 2026-12-25T17:08:03+01:00 — Five native historical decorative hats

Authored a feathered bycocket, fixed woven straw hat, low calotte, rounded-brim pointed pileus cornutus and close ear-covering skullcap with eight natural dye options except straw. Separate 32×32 native inventory icons use matching pigment and no enlarged actor pixels. Male/female/Elder/skeleton rigs use their solved head anchors through movement, resting, handed reflection and supported prostration/reassembly. The feather keeps its actual anatomical side and fixed screen-light direction even when a weapon reverses the canonical rig. Visibly exposed lower hair and beards remain beneath fitted headwear; the hood-down cowl remains compatible, and Cynocephalus anatomy is unchanged. Iteration emphasized a round folded brim with compact pointed knob, sculpted icon highlights, and removed a single feather-tip cell that became disconnected during the deep western bow. The pre-existing unhat female rear-quarter deep-bow body separation is unchanged; the audit verifies all hatted components attach to actual underlying body art. Historical sources and native material workflow recorded in clothing guide.

Native art verification 2,205/2,205 headless and 2,205/2,205 Compatibility: all 8 hues, all 8 directions, original inventory icons, mirror and actual Wardrobe part-cache comparisons, 400 male/female prostration samples and skeleton reassembly, unique native art and connected registered pigment/material. Neighboring headless devotional 1,961/1,961; Elder headwear 886/886; female headwear 242/242; Studio hair/beard 24/24. Actual selectors, item state and population are covered by the accompanying integration passes.

Affected: abbey4/{decorative_hat_art,wardrobe,female_studio_rig,elderly_studio_rig,elder_headwear_art,devotional_pose}.gd, abbey4/tools/decorative_hat_art_test.gd and UID/test_inventory.json, documentation/{clothing,update-log}.md.

## 2026-12-25T17:06:44+01:00 — Five decorative hat inventory and Studio selectors

Registered five distinct non-armoring Head items in the Armorer, spawner and Equipment. Bycocket, Calotte, Pileus cornutus and Skullcap accept independent physical natural dyes; woven Straw is fixed. Ordinary right-click equips/stows, Shift-right opens a dye palette only for dyed hats, and existing spawner color selection/Add grants each exact physical copy. Hat/coif, cap, raised cowl or raised cloak conflicts stow the displaced item with no loss; lowered cowl and lowered cloak retain compatibility. The actual conflict from raising the cowl checkpoints the affected slots and item dyes atomically. Save/restore, quick loadout, reserve replacement and the detached male/female/Elder/bandit/skeleton Studio/Test selectors are wired; veil/crown incompatibility is explicit, and the hat-specific dye controls disappear for Straw and non-hat selections.

Verification: 253/253 dedicated headless and actual Compatibility with companion art, real Item Spawner and EQ inputs, actual five compatible body types and detached Test; native UI Equipment and Studio screenshots checked. Adjacent spawner dye 136/136, item icons 1,774 checks 0 failures, layers 392/392, right-click 138/138, cloak inventory 31/31, Elder headwear 886/886, female headwear 242/242, hood 486/486, loadout 159/159 and inventory/spawner 0 failures headlessly.

Affected paths: abbey4/{equipment_data,equipment,item_dyes,item_icons,sprite_studio,studio_layer_dropdown}.gd, abbey4/expedition/expedition.gd; abbey4/tools/{decorative_hat_equipment_test.gd,decorative_hat_equipment_test.gd.uid,test_inventory.json}; documentation/{equipment,testing,update-log}.md.

## 2026-12-25T16:51:37+01:00 — Expanded wilderness arenas and asynchronous encounter picker

New wilderness encounters version their bounds to ~2x ground area (1632 x 1008), reserve 940 x 500 prop-clear middle plus collision margin and preserve old deterministic saved arenas. Move imported texture reads and exact ground-image creation off the picker callback; staged main-thread script warmup avoids known engine leaks, exact terrain worker cache and cooperative cancellation preserve seed/state. Warm tree solar masks incrementally without changing lighting. Actual cold CPU sync load was 1159.6ms; new callback <0.5ms, staged cold peak 196–255ms headless; prepared fresh 52–163ms CPU, 200ms Mesa forest. Cold software shader compilation remains driver dependent (14.44s uncached, 0.94s cached first frame); no claim it is eliminated. Actual regression 26/26 headless and 26/26 Mesa; 240 legacy plans and three untouched terrain pigment buffers exact, central clearance verified over 240 new plans. Updated real picker test waits and bounds checks. Final integrated 23/23 actual graphical and 23/23 headless without reference args; the asynchronous regression waits by elapsed wall time (not fixed-fps headless iteration count) so slow IO cannot falsely time out.

Affected paths: abbey4/expedition/{expedition.gd,wilderness_bounds.gd,wilderness_layout.gd,wilderness_floor.gd,wilderness_art.gd,wilderness_preparation.gd}; abbey4/tools/arena_expansion_test.gd and the shared encounter-picker regressions; documentation/wilderness-encounters.md.

## 2026-12-25T16:49:20+01:00 — Full caparison hood and field-only heraldry; horse armor inventory art

Extended the caparison over the actual animated neck and skull, with fitted eye/cheek apertures, exposed ears, bridle and soft muzzle. Closed the local cloth shoulder join to avoid a bright exposed-fur gap on light coats. Original model depth and material/solar coverage remain native through all 584 cells, including grazing, head shake, paw and rise/lower. Near-facing hood contributes its true foreground pixels, covered by the original steel bard when equipped; armor-only/naked art and unaffected original barrel cloth pigment are unchanged. Heraldic fabric now samples only the rectangular crest background (no charge whatsoever, including the EQ icon). Replaced the horse armor 32px EQ icon with an original side-view joined plate silhouette, articulated shaffron/neck and readable saddle recess based on the visual principle of Minecraft horse armor, not copied pixels. References recorded in horse guide.

Verification: 24/24 headless horse gear checks, all 584 hood/combined cells with correct body/material/foreground/shadow ownership, 583 visible hood silhouettes (direct rear lowered frame naturally occluded), all visible eyes retain an aperture and over 94% of original muzzle texels stay uncovered. 134,644 prior cloth texels retained identical RGB; the deliberate local shoulder join reshades 4,573 and adds 16,917 coverage texels across all frames; armor-only and naked source PNGs byte-identical. Charged and uncharged variants of the same divided/checker/chevron field are byte-identical in all eight native views and EQ icon. Actual Studio/Test, mounted/dismounted arena, town and registered shadow checks included; final Godot Compatibility Gear 25/25, Equipment 42/42, headless Coats 26/26, Idle Gestures 30/30, Mounted Charge 55/55, Settlement Horse 38/38; final mounted burn 321/321 actual Compatibility, exactly unchanged 559/559 horse pixels under rider burn.

Affected paths: asset_sources/horse/{bake_gear.py,Horse-gear.blend,gear-audit.json}, abbey4/art/horse_gear_{cloth,armor_over_cloth,shadow_cloth,shadow_both}.png, abbey4/horse_gear_art.gd, abbey4/tools/horse_gear_art_test.gd, documentation/horse.md.

## 2026-12-25T16:49:03+01:00 — Correct mounted far polearm and clerical profile depth

West/right-hand spear and halberd, plus their east/left-hand counterparts, now disappear only where the actual horse head occludes their final visible pigment. An additive 128-cell mask uses original horse geometry and each registered tack/barding combination, with the original horse pigment and material verified byte-identical by the bake. The tiny intersection pass copies actual equipped color and material, including visible hood ownership when supplied; unchanged rider/horse poses reuse textures, source cache is separate from the gear atlas cache, all other views and near shields retain their original layering. World/town/village and arena share the same logic. Croziers in west/right-hand or east/left-hand views restore only previously visible upper shaft cells covered by final head/mitre paint. Reproduced 20 missing-shaft mitre poses before the correction; all 60 profile Idle/Walk/AtEase and headwear variants now retain exact upper staff art.

Headless mounted-depth 12/12, native paired 3,184 far polearm overlap cells and 4,801 existing shield overlap cells; final Compatibility mounted-depth 16/16, including paired framebuffer changes confined to 14 ink/material cells west and 16 east, both actual sustained charge headings/cache reuse, and both actual equipped settlement profiles. Clerical hands 723/723 headless and 738/738 graphical; mounted charge 55/55 graphical with all handed headings; horse gear art 21/21 graphical. Actual arena, town, held charge and Studio screenshots visually reviewed. No gameplay or lighting algorithm changes.

Affected: abbey4/{wardrobe,horse_art,painting,travel_view}.gd, abbey4/art/horse_profile_depth.png and import, abbey4/tools/{mounted_shield_foreground_test,clerical_hand_test}.gd and test_inventory.json, asset_sources/horse/{bake,bake_gear,bake_profile_depth}.py, documentation/{equipment,horse,update-log}.md.

## 2026-12-25T16:47:34+01:00 — Mounted obstacle recovery and held charge profiling

Reproduced a completely blocked east-to-northwest pivot alongside a real generated forest tree (seed 421). Mounted clearance now rejects occupied samples directly against the same physical footprints, avoiding nearest-free-point searches for intentionally invalid poses. A conservative intermediate-angle sweep and bounded low-speed back/side step let the mount find turning room while preserving ground collisions and retiring forward momentum. The original fixture moved zero world units in 90 ticks; corrected it travels 283 with legal clearance and correct heading. Four further generated obstacle witnesses passed. The direct query never admitted a placement rejected by the old resolver in 1,500 sampled forest/prop/edge placements, with p95 0.017–0.027ms -> 0.007ms.

Held polearm contact uses the same swept quadrilateral without temporary array allocation (4,096 distance comparisons matched). The invisible mounted Jab ribbon is no longer rastered or uploaded, and its unchanged visible pose/solar identity no longer rebuilds when sharpness changes on contact. Native pigment, material and projected shadow remain byte-identical across both weapons, all eight headings/hand layouts. The real 85-frame 12-target charge retained all kills, gore and momentum. Local Compatibility software rendering p95 204.7ms -> 63.6–95.9ms, maximum 635.0ms -> 101.95–115.7ms; hit CPU max 4.29ms -> 1.11–1.55ms. These are local comparative timings, not a hardware FPS guarantee.

Verification: expanded focused 16/16 headless, expanded 16/16 real Compatibility; existing horse 70/70, mounted charge 55/55, mounted shield foreground 4/4 and horse gear art 20/20 headless. Actual forest screenshot inspected. No lighting shader or ordinary on-foot/mounted tap balance changes.

Affected paths: abbey4/expedition/wilderness_floor.gd, abbey4/{painting,wardrobe}.gd, abbey4/tools/{mounted_obstacle_perf_test.gd,mounted_obstacle_perf_test.gd.uid,test_inventory.json}, documentation/{horse,update-log}.md.

## 2026-12-25T16:47:20+01:00 — Item Spawner color picker and physical garment dyes

Right-clicking a dyeable catalogue item opens a compact adjacent golden-rimmed color chooser, native 32-pixel preview and Add button. Selecting Add grants one distinct item with the chosen pigment; clicking another item closes the box. Existing normal and Ctrl-stack grants stay unchanged. Natural garments, gambeson and habit use their authored color choices; heraldic items keep their crest-derived patterns. Dyes travel with exact physical items and reserve aliases through equipment, state toggles, quick loadouts, save/restore and dungeon loot recovery, preventing a new colored spare from altering the currently worn item. Native tunic/gambeson recoloring retains belt and metal pixels. The Horse EQ box gains six pixels of internal spacing per side, visible names become Caparison and Barding, and equipment hover omits redundant hand-slot, sharpness, weapon damage, price and resale (actual shop prices and mechanics remain unchanged).

Verification: dedicated 104/104 headless and actual Compatibility, real right-click/preview/Add and dungeon drop/recovery; compact panel and Horse EQ 1280×720 captures inspected. Item Spawner quantity 17/17, inventory/spawner integration 0 failures, right-click 138/138, cloak 31/31, horse EQ 41/41 headless and 42/42 graphical, loadout 159/159, hood 486/486, cape 202/202 and loot/drop 45/45. Existing icon audit fixed obsolete raised-cloak duplicate expectation and explicitly verifies state toggle/distinct icon in live Equipment, 1,754 checks with zero failures.

Affected paths: abbey4/{item_dyes,item_icons,equipment_data,equipment,camp_follower_inventory,quick_loadouts,tuning,sprite_studio}.gd and new item_dyes UID; abbey4/expedition/{expedition,run_store}.gd; abbey4/tools/{spawner_dye_test.gd,spawner_dye_test.gd.uid,item_icons_test.gd,test_inventory.json}; documentation/{equipment,testing,update-log}.md.

## 2026-12-25T16:45:03+01:00 — Fit the cloak hood to the wicker screen and enclose shoulder seams

Raised cloaks now paint the actual fitted Beekeeper’s Hat frontal screen over a closed wool shell, rather than painting the full wicker cylinder under a generic face aperture. The round frontal screen, compressed diagonal, edge-on rim and entirely hidden rear views match the established raised cowl; no wicker flecks protrude from the rear hood. The mantle’s upper rows cover the actual projected shoulders and the underlying garment collar envelope, removing the disconnected red, alb and padding texels at the shoulder corners while preserving arm emergence, clasp, open triangle, full back and wind-blown hem. Male/female Studio, Test, Equipment and lit game use the same material-registered art.

Verification: expanded cloak art 438/438 headless and 448/448 actual Compatibility, including exact independent fitted screen pigment/coverage on all directions, varied garments, walking, underlying collar envelope, male/female Studio/Test and equipped paper doll. Existing cape 202/202, cloak inventory 31/31, beekeeper 205/205, female beekeeper 10/10 and combined horse/cloak 18/18 headless. Native before/after contact sheets and actual captures inspected.

Affected paths: abbey4/{cloak_art,wardrobe,female_studio_rig}.gd, abbey4/tools/cloak_art_test.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T16:45:00+01:00 — Walk into the new mount formation

Reproduced synchronous follower repositioning via the settlement mount-contact reset. A live mount toggle now rebuilds only the trail targets, preserves all actors' feet, facing/animation/cache and uses bounded terrain-checked walking until the new spacing is reached. The dismounted path detours around the exact projected parked horse capsule with a tiny visibility graph; no direct path crosses it. Scene arrival or genuine teleport still initializes positions.

Verification: actual Town/Village Q toggle, immediate feet identity for eight followers, mid-transition remount, per-frame displacement and valid positions, stationary settling, all eight capsule orientations and both tie-break sides. Focused 15/15 headless, 21/21 actual Compatibility; native formation 25/25, target-cache 14/14 and settlement horse 38/38 headless. Six actual game captures reviewed.

Affected: abbey4/{surface_party,travel_view}.gd, abbey4/tools/{mount_formation_test.gd,test_inventory.json}, documentation/{horse,update-log}.md.

## 2026-12-25T16:21:45+01:00 — Mounted burn material ownership and compact receiver fix

Reproduced exact 5fe864e graphical CI failure: old mounted regression selected hero B tags for the independent equine receiver and reported 0/0 horse pixels (341/341 rider tinted). Strengthening it to use actual registered equine pixels and live coat/gear geometry exposed two real rendering problems: compact 88px dressed horse cells and small foreground shield overlays skipped the old atlas-width gate. Horse material owner now applies at all widths; only the mounted shield foreground call carries an explicit compact hero marker, decoded to ordinary alpha. No change to pigment, geometry, physical light functions, or any unrelated small material sprite.

Verification: previous exact baseline 321/1, corrected full suite 321/0 graphical, 305/0 headless. Bare right 521/521, barded SW 556/556, mirrored bare SE 435/435 unobscured horse pixels unchanged exactly; all registered source coverage matches, 341/341, 316/316, 322/322 rider tint samples, both shield overlay hands 212/212 correct owner, zero unrelated pigment/material differences. Each case rejects an injected single horse tint pixel and restores pigment/material/lit buffers byte-identically on extinguishing at the exact same frozen calendar and pose. Controlled paired real 5fe864e/new arena captures: 12/12 bare horse and ordinary foot noon/night lit/material/pigment images exact (11,059,200 pixels). Barded noon/night pigment exact, only 769 intended owner blue bytes change (557 horse, 212 shield; all other channels unchanged), and all 766 noon / 649 midnight changed lit texels lie strictly inside those corrected owners. General arena lighting 16/16 and 13/13 before/after raw/material/CRT images pixel-identical. Adjacent headless horse gear 20/20, idle 30/30, settlement horse 38/38.

Affected paths: abbey4/{ink.gdshader,painting.gd}, abbey4/tools/burn_enemy_tactics_test.gd, documentation/{combustion-and-tactics,lighting}.md.

## 2026-12-25T16:18:42+01:00 — Bee lifecycle regression and old tactic migration

Corrected the outdated animal-tactics test, which still expected the former wounded flee/rage behavior from the finite hive cloud. Both stable low-HP seeds now prove actual pursuit, unchanged native flight and sting timing, follower sword immunity, finite fade without further stings, and no subsequent live actor. A real backward-compatibility edge was also corrected: obsolete bee flee/enrage state from pre-specialization saves is cleared on actual floor restore and runtime dispatch, without modifying sting budget, remaining pursuit time, committed fade heading or cooldown. Generic wounded eligibility explicitly excludes bees; bats and other existing animals remain unchanged.

Verification: updated animal tactics suite 105/105 headless and 108/108 Compatibility graphical; dedicated bee swarm art, contact, and lifecycle suite 354/354 headless and 364/364 Compatibility graphical, including final real dungeon pursuit/fade captures reviewed. No art, lighting, or damage balance changes.

Affected paths: abbey4/{abbey,bee_swarm,enemy_tactics}.gd, abbey4/expedition/floor.gd, abbey4/tools/{animal_tactics_test.gd,test_inventory.json}, documentation/{enemies,update-log}.md.

## 2026-12-25T16:18:00+01:00 — Correct Compatibility verification evidence

CI's clerical hands and Elder headwear cases completed successfully but were rejected solely because their manifest expected obsolete assertion totals (716 and 901). The exact success evidence now matches the complete real suites (736 and 903); nonzero exit, engine errors, explicit failures and missing evidence continue to fail CI, with distinct reasons reported. Reproduced both actual software Compatibility runs with the production arguments and checked the manifest: 736/736 and 903/903, plus headless 722/722 and 886/886. No rendering, art, or gameplay changes in this fix.

Affected: abbey4/tools/{test_inventory.json,run_graphical_tests.py}, documentation/{testing,update-log}.md.

## 2026-12-25T16:17:08+01:00 — Verify the actual Elder coat palette instead of an unrelated quick chip

Reproduced the Windows natural-cloth audit's 8 checks / 1 failure in the clean 5fe864e checkout. Its unrestricted last-ColorPickerButton search selected a collapsed quick chip instead of the expanded Body coat dye row. The production selector and eight natural dyes were already correct, so no UI/art change was needed. The corrected test opens the real Body popup via its trigger, checks the keyed coat dye row, eight visible enabled swatches and layout, exercises all eight preset buttons, checks expanded and compact color-chip synchronization and distinct native repaints, and verifies that the fixed bishop garment hides the dyes while returning to the coat restores them unchanged. Updated the exact Windows launcher audit count to 20 without weakening the assertion.

Godot 4.8 headless audit 20/20; actual Compatibility 22/22, with visually inspected white and black coat captures showing the rendered eight-choice row. Adjacent Elder clergy 1,968/1,968 and headwear 903/903 graphical. Windows PowerShell itself is not present on the local Linux test host; the exact launcher Godot arguments and result marker were verified.

Affected paths: abbey4/Play.ps1, abbey4/tools/natural_cloth_test.gd, documentation/update-log.md.

## 2026-12-25T15:20:30+01:00 — Integrated horse equipment, armor and held polearms

Combined the two persistent Horse slots, native horse coverings/solar material maps, and mounted combat. The upper cell accepts either plain or heraldic caparison; the lower accepts barding. Art is modular over 584 original poses, leaving bare horses byte-identical. Barding adds a further 75% reduction to the already-halved mounted incoming HP damage, 50% greater ram damage, 12% lower maximum movement speed and 15% lower acceleration.

Holding Attack with spear or halberd lowers the shaft and locks the sustained stance; release returns to normal. Brief taps and alternate double-taps still execute the previous attacks, on or off horseback as appropriate. Aim is limited to ±20 degrees of actual travel with bounded direction steps; the seated torso retains the horse's native heading. The forward swept contact corridor uses the existing thrust hit, wear and armor pipeline once per contact batch, no visual strike ribbon rebuild, no repeated hit until the target leaves the corridor. Stamina controls startup and still permits exhaustion. Pending first-tick inputs, equipment replacement, menu pause and remount boundaries cannot generate ghost strikes.

Final integrated local evidence: mounted charge 55/55 headless and Compatibility (real high-speed pass, scenery obstruction, both hands and weapons, all directions, tap/hold/alternate and unmounted timing), horse gear 20/20 and 21/21, Horse EQ 41/41 and 42/42, combined cloak/horse 18/18 in both modes, cloak art 251/251 and 260/260. Legacy horse 70/70, horse coats 26/26, horse idle 30/30, settlement horse 38/38, mounted shield foreground 4/4, cloak EQ 31/31, loadout 159/159, right-click 138/138, censer inventory 54/54 and ambient scheduler 13/13 headless. Actual all-direction equipped rider, Horse Studio, settlement and Equipment panels inspected. Registered the additional tests and regenerated only new Godot source UIDs. No changes to the previously approved ordinary light/shadow engine.

Affected: abbey4/{abbey,painting,horse_drive,travel_view,world_view}.gd, abbey4/expedition/wilderness_floor.gd, abbey4/tools/{horse_test,horse_equipment_test,mounted_charge_test,combined_mount_cloak_test}.gd and relevant UIDs/manifest, documentation/{combat,horse,testing,update-log}.md, and the separately documented horse inventory/gear art files.

## 2026-12-25T15:15:00+01:00 — Native horse caparison and barding art

Added optional model-depth-resolved draped cloth (eight natural dyes or the actual full heraldic field and charge) and medieval steel barding (open shaffron, neck lames, breast, flank and croup plates) to every existing horse animation, including all idle gestures and grazing transitions. Exact saddle/stirrup and mounted neck ownership; material and solar coverage are native and independent of coat/dye. Detached Studio/Test and production mounted/parked arena, world and settlement paths use the same gear; three native EQ icons. Packed six maps total 1.1 MB compressed, lazy loaded only when used; bounded 128-cell cache averaged 7–9 µs warm. Naked horse unchanged.

Verification: 584 combined poses have exact paired pigment/material/shadow coverage and mounted foreground; no detached silhouette components in any of 1,752 cloth/armor/both coverage cells. All 5 horse coats, all 8 dyes, actual divided/checker/chevron field pixels in every direction, actual isolated Studio and Test, attached inventory, mounted/dismounted arena, settlement and solar shadow passed 20/20 headless and 21/21 actual Compatibility. Adjacent headless horse 70/70, coat 26/26, idle 30/30, settlement 38/38, cape 202/202 and surcoat 51/51. Actual screenshots inspected. Historical model references recorded in horse guide. Original horse atlas files unchanged.

Affected paths: asset_sources/horse/{bake_gear.py,Horse-gear.blend,gear-audit.json}, abbey4/art/horse_gear*.png and imports, abbey4/{horse_gear_art,horse_art,horse_studio_rig,item_icons,painting,sprite_studio,sprite_test_area,travel_view}.gd, abbey4/expedition/wilderness_floor.gd, abbey4/tools/horse_gear_art_test.gd and new UIDs, documentation/horse.md.

## 2026-12-25T15:12:28+01:00 — Pinned hooded cloak art and Studio

A new single native wool mantle combines a full broad rear drape with opposed front panels pinned at the breast. Their widening triangular opening reveals base clothing. Its attached hood has two art states, lowered into a folded nape panel or raised outside the headgear, including the helmet, without a separate cowl or cape. The outer drape follows the solved cape's walking, attack, jump, resting and mounted pose, with shoulder clipping protecting the arms and heavier female kneeling coverage. Both male and female Studio rigs expose the cloak in the Body selector, with eight natural colors and the existing Test workflow; their ordinary capes and cowls are unchanged. The native EQ icon includes a matching folded or raised hood and small chest pin.

Verification: cloak art 251/251 headless and 260/260 actual Compatibility; all eight directions, both hood states, female and male, helmet/headwear, mapped material coverage, mounted gait, gestures/taunt/fall, dual-state dyes, actual Studio selectors and detached Test, and three lit arena directions. Existing cape audit 202/202 headless. Native contact sheets and actual Test/arena captures visually inspected. Inventory control and compatibility implementation is tracked separately.

Affected paths: abbey4/{cloak_art,cape_art,wardrobe,female_studio_rig,sprite_studio,studio_layer_dropdown}.gd, abbey4/tools/{cloak_art_test.gd,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T15:11:59+01:00 — Remove canine head shake and refine bishop's vestments

Removed Cynocephalus head shake from the shared scheduler, native art and both Sprite Studio/Test actions. Stale action names are safely cleared; the independent yawn, near-shield ordering and other species' ambient gestures are unchanged. Reprojected mitre rear-quarter infulae along the back of the head/neck: a foreshortened far ribbon ends higher than the near ribbon, which drapes behind the shoulder. The Elder's drape follows the stooped shoulder first. Twelve non-diagonal native male/Elder pose comparisons were pixel-identical before the subsequent vestment change. Both bishop's vestment rigs now expose a pale alb stripe beyond the red/gold panel, adding one native texel at each narrow waist edge while keeping existing shoulder breadth, sleeves and hems. One west-facing Elder walk frame where the extra alb obscured the cane was caught and corrected; the fringe cannot erase existing cane/crozier pixels.

Headless Cynocephalus 949/949; scheduler 13/13; garment 524/524; Elder headwear 887/887 before the robe width update; Elder clergy 1,960/1,960 after it. Actual Compatibility Cynocephalus 956/956, Elder headwear 903/903, and final garment 529/529 with actual dungeon capture plus Elder clergy 1,968/1,968 with Studio/Test captures. Native all-direction art, both rear-quarter views, and real viewport images inspected.

Affected: abbey4/{ambient_idle,cynocephalus_art,elder_headwear_art,elderly_studio_rig,garment_art}.gd, abbey4/tools/{ambient_idle_test,cynocephalus_idle_test,elder_clergy_test,elder_headwear_test,garment_test}.gd, documentation/{clothing,cynocephalus-studio,update-log}.md.

## 2026-12-25T15:11:31+01:00 — Horse equipment ownership and attached EQ panel

Registered normal and heraldic caparisons (8/12 gold) and horse armor (45 gold) as unique Armorer and spawner stock. The owned horse receives two separate saved slots, shown in a small attached left panel: cloth above, armor below; both squares snap compatible gear to the correct layer. Plain cloth uses the eight natural dye swatches. The existing inventory draft transaction handles swaps, physical reserve copies, stowing and ground/discard transfers. Legacy saves migrate to empty horse slots; explicit modern loadouts atomically include horse equipment, old presets leave it unchanged. The separate armor predicate leaves human damage multipliers untouched.

Verification: 41/41 focused headless including actual Armorer purchases, real Equipment mouse interactions and persisted dye/preset; legacy loadout 159/159, equipment columns 1,069/1,069, item quantities 17/17 and loot/drop 45/45. Actual Compatibility layout reviewed (attached gold rim, two equal cells, balanced main window). Final native icon verification belongs to the integrated horse art branch; this isolated source change deliberately does not author or stub the visuals.

Affected paths: abbey4/{equipment,equipment_data,game_flow,quick_loadouts}.gd, abbey4/expedition/run_store.gd, abbey4/tools/{horse_equipment_test.gd,horse_equipment_test.gd.uid,test_inventory.json}, documentation/{horse,equipment,update-log}.md.

## 2026-12-25T15:10:27+01:00 — Cloak inventory, attached hood and dye controls

One canonical cloak shop/spawner listing equips in the outer Body layer, using attached hood raised/lowered IDs and a separate natural dye. Equipping either cloak state safely stows cowl and cape, and equipping either incompatible garment reverses that replacement. Raising the hood stows a mitre, while ordinary helmet/coif/cap protection stays equipped. A mitre may be worn with the lowered cloak. Single right-click toggles the hood; Ctrl-right/rapid double right equips or stows without toggling; Shift-right displays the eight native-color swatches. The actual tooltip identifies hood state and dye shortcut. Hoodie state and dye checkpoint with rollback on write failure; separate stored physical copies retain their own hood state; presets resolve the same owned cloak through hood changes.

Verification: dedicated 31/31 headless and actual Compatibility with companion cloak art, blue raised cloak EQ preview and tooltip inspected; existing right-click 138/138, layers 392/392, hood 486/486, cape 202/202 and loadout 159/159 passed headlessly.

Affected paths: abbey4/{equipment_data,equipment,item_icons,quick_loadouts,game_flow}.gd, abbey4/expedition/expedition.gd, abbey4/tools/{cloak_inventory_test.gd,cloak_inventory_test.gd.uid,test_inventory.json}, documentation/{equipment,testing,update-log}.md.

## 2026-12-25T14:58:00+01:00 — Censer charge runtime and candle-class lighting

Held switched-on censer charges now follow the actual campaign calendar: one charge lasts one full day of use, including accelerated overland travel, normal dungeon/town/encounter time and daylight smoke. Menu pauses, stowed or throwing hands, and camp time skips do not burn fuel. The same charge gate controls particle births and peaceful hive exposure; spent/disabled vessels neither disperse bees nor light the player. A lit censer with no other lit equipment uses the preexisting 94-unit, 0.38-power centered candle falloff plus attenuated local body reflection. A torch or enabled lantern supersedes the censer source, including a mounted lantern, without removing its smoke. Normal lighting remains on the existing shader branch and daylight suppresses artificial arena light as before.

Verification: candle runtime 23/23 headless and 26/26 Compatibility; actual normal torch framebuffer comparison changes only 36 local smoke pixels in a 7×7 box, no surrounding lighting difference. Actual candle relative to torch: 4,582 vs 37,585 pixels above minimal intensity threshold. Live hive smoke audit 1,392/1,392 headless, 1,401/1,401 Compatibility; inventory 54/54, ordinary player area lighting 864 poses zero failures, hero self-light 2,818/2,818, ground light 110/110, lantern toggle 1,089/1,089, outdoor night 8/8, clerical art 722/722 and ambient scheduler 11/11 headless. Both natural hive types and dungeon snapshots inspected.

Affected paths: abbey4/{abbey,painting,censer_smoke,enemy_tactics,travel_view}.gd, abbey4/lantern.gdshader, abbey4/expedition/{expedition,floor,wilderness_floor}.gd, abbey4/tools/{censer_light_test,censer_bees_test}.gd and manifest/UID, documentation/{lighting,wilderness-encounters,testing,update-log}.md.

## 2026-12-25T14:56:00+01:00 — Southwest cross pendant projection

Corrected the southwest chest anchor for the gold, silver and bronze worn crosses and the cassock's own cross. One native texel toward the projected front (two for tattered robes) retains both arms of the three-cell crossbar while keeping actual equipment occlusion. Cardinal side and rear rules and inventory art are unchanged. Focused 183/183 headless, 199/199 actual Compatibility dungeon checks, eight SE/SW renders visually reviewed; legacy jewelry 1,832/1,832 and cassock walking 309/309 passed.

Affected paths: abbey4/{wardrobe,garment_art,jewelry_art}.gd, abbey4/tools/{cross_projection_test.gd,cross_projection_test.gd.uid,test_inventory.json}, documentation/{jewelry,clothing,update-log}.md.

## 2026-12-25T14:54:30+01:00 — Physical censer fuel inventory and controls

Censer loads one Incense, Amber, dried herb or registered botanical/fungus unit by dropping it onto the vessel's cell. The loaded ingredient, remaining one-day charge and switch are tracked per physical vessel, including independently stored copies and exact equipment replacement; right-click toggles, Ctrl/quick double-right equips or stows, Ctrl-left discards loaded fuel. A fresh charge starts off and replacement retains the previous switch. The tooltip and native bar expose charge without a popup. Explicit mutations checkpoint atomically alongside spent stacks and roll back failed saves. Dropping/recovering vessels carries the physical charge on the actual loose loot ledger; old saves default empty/off. The model exposes calendar-day consumption with a concealed-hand exemption for runtime use.

Verification: dedicated 54/54 headless and actual Compatibility (real E menu input, inspected Amber tooltip screenshot, actual checkpoint failure and loose-item dungeon recovery); existing Equipment right-click 138/138, loot/drop 45/45, loadout 159/159 headless.

Affected paths: abbey4/{equipment_data,equipment,game_flow}.gd, abbey4/expedition/{run_store,expedition}.gd, abbey4/tools/{censer_inventory_test.gd,censer_inventory_test.gd.uid,test_inventory.json}, documentation/{equipment,testing,update-log}.md.

## 2026-12-25T14:54:16+01:00 — Gentler Cynocephalus head shake and yawn depth

Kept the native compass-facing head steady with only a one-texel upper-skull shake; muzzle, lower jaw, neck, body and equipment stay fixed. Corrected the near-side shield order for the west-facing yawn and reflected east-facing counterpart without changing neutral idle, other gestures or human art. The new exact visibility/material regression reproduced 32 near-shield overlap failures before the fix; all 432 shield checks and 64 constrained-motion checks now pass. Final idle audit 1,341/1,341 headless and 1,354/1,354 actual Compatibility; Studio 15/15 headless and 18/18 graphical; height 10/10 headless. Reviewed actual west/east Studio and detached Test captures and native-scale animated previews.

Affected paths: abbey4/{cynocephalus_art,wardrobe}.gd, abbey4/tools/cynocephalus_idle_test.gd, documentation/{cynocephalus-studio,update-log}.md.

## 2026-12-25T14:53:15+01:00 — Compact dark steel censer

Replaced the bulky three-chain vessel with a five-native-texel-wide dark steel bowl supported by exactly two slender opposing chains. The open suspension gap, quieter metallic highlights, narrower rim and smaller Equipment icon maintain the shared native pitch. Red and green material response are lowered locally for the steel; crozier, background lighting and existing censer swing and smoke lid anchor are unchanged. The vessel remains suspended just above the local ground.

Verification: clerical hands 723/723 headless and 736/736 actual Compatibility, including all headings, both hands, connected pigment/material geometry, two-chain aperture, exact lid anchor and actual Equipment, Studio, Test and dungeon captures. Censer bees 1,382/1,382 headless and 1,391/1,391 actual Compatibility, confirming the unchanged smoke and hive behavior. Native pose sheet and subdued dungeon-lit appearance inspected.

Affected paths: abbey4/clerical_hand_art.gd, abbey4/tools/clerical_hand_test.gd, documentation/{equipment,update-log}.md.

## 2026-12-25T14:25:00+01:00 — Integrated ambient idle runtime, atlas and regressions

Combined the authored prey and predator action banks with the shared interruptible cosmetic scheduler and the previously published horse, Cynocephalus and censer systems. Every supported entity waits a deterministic independent 7–19 seconds of safe idle before a random finite action, with heading fixed and immediate cancellation for threats, movement, attacks, injury, status or warning. Existing AI, world physics, saves, and combat RNG are unaffected. The two native manifests register 132 additional physical shadow frames; the 18 hare replacements fit their original slots, existing deer and all unrelated caster tiles are unchanged. The final caster atlas contains 1,234 frames. Updated the older passive Studio expectation to list the new authored actions while retaining its explicit no-attack contract.

Integrated headless 11/11 new scheduler/caster checks, 75/75 prey, 120/120 animal art, 33/33 shadow binding, 182/182 broad Studio registration (18,752 poses), 405/405 bestiary, 36/36 canine, 32/32 canine actions, 51/51 woodland, 17/17 rat coats, 30/30 horse idle, 842/842 Cynocephalus, 1,382/1,382 censer, 52/52 wilderness hives and 36/36 encounter camp. Final integrated Compatibility also passed ambient 11/11, prey 95/95, animal idle 150/150, horse idle 31/31, Cynocephalus 852/852 and censer 1,391/1,391. New tests are registered in CI. Earlier independent all-angle native and rendered reviews preserved exact art and confirmed the requested gestures.

Affected paths: abbey4/art/enemy_shadow_voxels.res, abbey4/tools/{ambient_idle_test,enemy_shadow_binding_test,enemy_studio_registration_test,test_inventory}.gd and relevant UID/manifest, documentation/{enemies,testing,update-log}.md, asset_sources/enemy_shadows/README.md.

## 2026-12-25T14:20:50+01:00 — Native animal idle actions

Original articulated 8-heading canine and bear yawns with hinged jaws, narrowed eyes and visible teeth; boar snout rooting with planted hooves and alternating root sweeps; rat rearing into a planted hind-haunch grooming sequence with bilateral and alternating moving forepaws. All 15 coat/species banks append their registered pigment/material/palette cells (2,208 new), native hit masks, fixed pivots and 92 additive canonical shadow poses. Verified 27,552 original source cells and 1,102 previous caster tiles byte-identical; all added raster components connected/no clipping. Kept prior dog wag, all locomotion and combat geometry untouched. The actual detached Test buttons include the six new idle names (including the separately authored prey actions), finite real-time playback, immediate movement/attack interruption, and per-action physically projected near-floor contacts rather than a disconnected center blob. Headless focused audit 120/120; real Compatibility 150/150 after footprint binding, plus legacy canine 36/36, canine actions 32/32, woodland 51/51 and rat coats 17/17. Original editable rigs, separate five shape-key sources, source references and independent native shadow append manifest documented.

Affected: abbey4/art/{wolf*,dog*,bear_turn*,boar_turn*,giant_rat*}, abbey4/{enemy_studio_rig,sprite_test_area}.gd, abbey4/tools/{animal_idle_art_test,bake_enemy_masks,canine_asset_test,woodland_beast_art_test}.gd and test_inventory.json, asset_sources/{animal_idles,beasts/bake.py,canine/bake.py}, documentation/{asset-pipeline,update-log}.md.

## 2026-12-25T14:19:00+01:00 — Censer smoke and peaceful honeycomb harvesting

Each held censer now emits bounded expanding/fading native-pixel ash-gray plumes from its actual swinging lid, on either anatomical hand and all eight headings; particles drift independently from the player's subsequent motion and remain pigment-only. Live Dungeon/wilderness, surface, Studio and Test drawing share that source. An intact reachable wild hive gradually disperses its passive bees after five seconds of held censer exposure within 58 world units. Partial exposure pauses on interruption and survives existing encounter checkpoints; completed exposure creates a single ordinary honeycomb marker without breaking the hive or releasing a hostile swarm. Old states start unsmoked; already broken hives keep their original hostile-swarm and loot behavior. No duplicate reward or swarm can be created by breaking an emptied hive or resuming it.

Verification: dedicated audit 1,382 checks, zero failures headless; native pigment/relief and exact hand source checks, actual Studio and Test, natural standing and fallen hives, unobstructed physical walking approach, blocked approach, backpack-only, interrupt/re-equip, exact checkpoint/reload and one-time loot. Actual Compatibility 1,391/1,391; wilderness hive 52/52 headless and 60/60 Compatibility, clerical hand 702/702, bee swarm 354/354, poison flask 27/27 and devotional refinement 1,458/1,458 headless. Actual smoke and both hive stages inspected.

Affected paths: abbey4/{censer_smoke,clerical_hand_art,painting,sprite_studio,sprite_test_area,travel_view,wardrobe}.gd, abbey4/expedition/{expedition,wilderness_floor,wilderness_hives,wilderness_layout}.gd, abbey4/tools/{censer_bees_test.gd,test_inventory.json}, documentation/{equipment,wilderness-encounters,update-log}.md.

## 2026-12-25T14:18:31+01:00 — Cynocephalus head-only idle motions

Native wide yawn opens a distinct foreshortened jaw in all directions with ivory fangs, dark mouth and tongue, and lifts the rear cranium subtly without visible rear teeth. Quick head shake alternates directional anatomical plates about the nape, preserving fixed body, clothes, weapon and ground anchors. Original neutral endpoints and human idle remain pixel-identical; repeated head holds reuse their identical cache plates. Actual Cynocephalus Sprite Studio offers Idle Yawn and Idle Shake and the detached Test performs each once with ordinary movement/combat cancellation. Shared Bandits pose dispatch samples the same normalized runtime phase for visible and physical body rigs. Focused 842/842 headless and 852/852 Compatibility, original Cynocephalus Studio 15/15 headless and 18/18 graphical, height 10/10. Native and actual Studio/Test sheets inspected. Live automatic scheduling belongs to the shared idle runtime, so the isolated fixture directly exercises that dispatch contract without claiming whole-game automatic-idle verification before integration.

Affected paths: abbey4/{cynocephalus_art,wardrobe,bandit_enemy,sprite_studio,sprite_test_area}.gd, abbey4/tools/{cynocephalus_idle_test.gd,cynocephalus_idle_test.gd.uid,test_inventory.json}, documentation/{cynocephalus-studio,update-log}.md.

## 2026-12-25T14:17:00+01:00 — Horse idle one-shots

Added original native orthographic Paw, Head shake and Tail flick poses plus a seven-frame grazing lift/lower transition. One working foreleg with three planted supports, curved neck and attached mane with loose-tip lag, and raised curved tail rooted at the dock. All five coat variants and materials preserve the original grid and anchor; original idle/run/walk/graze files were not edited. A quiet-time cosmetic scheduler plays one varied parked gesture at a time; the mounted variant is tail-only with original seat, stirrup, approved neck/foreground and collision placement. Remount/locomotion/committed rider actions interrupt appropriately. Sprite Studio and actual detached Test offer all actions. Native action pages lazy-load, and outdoor shadow/material drawing selects the exact animated atlas with the existing independent horse lighting tag.

Verification: 360 action cells (1,800 across every coat) have exact native alpha/material registration and 100% matching transition endpoints; a rear-view occluded paw was improved by coordinated poll movement. Focused actual Studio/Test/arena/settlement 30/30 headless and 31/31 Compatibility; old horse 70/70, coat 26/26 and 27/27 Compatibility, settlement 38/38 and 43/43 Compatibility. Actual unobscured mounted/parked arena, town and Studio/Test screenshots inspected. Original horse art remains unchanged.

Affected paths: asset_sources/horse/{bake_idle_actions.py,Horse-idle-actions.blend,horse-idle-actions-poses.png,idle-actions-audit.json}, abbey4/art/horse_idle_actions*.png and imports, abbey4/{horse_art,horse_idle,horse_studio_rig,sprite_studio,sprite_test_area,painting,travel_view,world_view}.gd, abbey4/expedition/wilderness_floor.gd, abbey4/tools/{horse_idle_actions_test,horse_coats_test}.gd and new UIDs, documentation/horse.md.

## 2026-12-25T14:07:31+01:00 — Combat calendar top-right placement

The shared campaign date and native celestial globe now occupy the same top-right position in wilderness combat as on surface maps. Regional names remain in the V chooser and internal encounter identity, but the live combat HUD no longer draws a title. Default and alternate styles reserve the same calendar space; Your Debt Is Paid moves its stamina panel beside health, and optional God mode status remains separate. Dungeon/arena titles and the existing day/night, clock, and camp logic remain intact.

Verification: updated actual V-to-camp regression 36/36 headless and Compatibility at standard and reduced viewport sizes; verified the Default, Your Debt Is Paid, Darkwood and Cyclopean HUD captures. Regional encounter 25/25, seasonal calendar 37/37 and UI polish 18/18 headless. No renderer or gameplay changes.

Affected paths: abbey4/expedition/expedition.gd, abbey4/overlay.gd, abbey4/styles/hud.gd, abbey4/tools/{encounter_camp_test,regional_encounter_test}.gd, documentation/{game-flow,world-map,wilderness-encounters,update-log}.md.

## 2026-12-25T14:02:00+01:00 — Boss-1 projected wall verification

The actual authored tenth dungeon floor already uses the shared expedition floor scene, physical wall rectangles, projected wall shader, masonry atlas and material/light blocker arrays. No production rendering changes are needed: the wide Regent chamber can simply place walls beyond the camera's immediate field. A new permanent audit enters Boss-1 through the live Navigation button and compares opposite walls at the same camera distance and zoom as an ordinary monastery floor, plus the north passage. It checks projected height, matching shader/material identities, collision and doorway-lintel fade. Actual Compatibility material samples use independent physical ray intersections and exclude only registered opaque hero texels; all 1,413 unobscured receiver samples match with maximum normalized height error .0026. Dedicated 21/21 headless and 26/26 Compatibility, original Boss-1 28/28 Compatibility. Matched-angle actual screenshots were reviewed.

Affected paths: abbey4/tools/{boss_wall_projection_test.gd,boss_wall_projection_test.gd.uid,test_inventory.json}, documentation/{dungeon,lighting,testing,update-log}.md.

## 2026-12-25T13:58:16+01:00 — Elder bishop vestments and crozier

Added an independent Elder Body choice for native fitted bishop vestments with the existing red, gold and white alb palette, unpadded shoulders, narrow gilt orphreys and ankle-length drape. The separately saved coat dye remains exclusive to the ordinary coat. A Staff selector replaces his normal right-hand cane with the same Bishop’s crozier in either anatomical hand, upright against the local ground on support frames and raised with the existing shuffle; a bent elbow and projected head clearance keep the hand connected without crossing the face or mitre. Both staff choices are set aside in Sit; the previously supported foot/contact shadows use the selected planted tip. The headwear, town defaults, player inventory and existing combat roles remain independent. Actual Studio, reopened selection and detached Test use the unchanged native Elder rig. Focused headless 1952/1952 and final Compatibility 1959/1959; original Elder Studio 21/21, Elder headwear 886/886 and Studio hair/beard 33/33 actual Compatibility passed. Native all-direction sheet and actual Studio/Test images inspected and label truncation corrected.

Affected paths: abbey4/{elderly_studio_rig,sprite_studio,studio_layer_dropdown}.gd, abbey4/tools/{elder_clergy_test.gd,elder_clergy_test.gd.uid,test_inventory.json}, documentation/{elderly-studio,clothing,update-log}.md.

## 2026-12-25T13:56:46+01:00 — Regional outdoor scenery placement

New encounters use independent seed-local prop and obstacle chance tables. Roadside has sparse standing trees, common trade wagons/grain/empty supplies and very rare fallen timber. Open plains favor physical rocks and larger boulders, with rare wagons and trade supplies. Forest has a dense standing canopy, fallen trunks and low stumps, with no manufactured cargo or indoor furniture. Cargo variants share weighted existing assets and retain native shadows, obstacle geometry, approach clearance and harvestable hive attachment rules. No art, lighting shaders, enemy composition or legacy encounter identities change.

Verification: 24/24 headless and actual Compatibility; 1,800 generated layout checks with measured roadside wagon 73%, grain 52%, supply 62%, fallen 3.5%, plains wagon 2.2% and forest zero manufactured cargo. All paths/hive attachments and actual native owner slots valid; cargo destructive and empty, exact checkpoint restoration. Independent pre-v6 comparison across 3,000 complete historic plans (including regional v5) returned zero mismatches; adjacent regional encounter 25/25, wilderness encounter 100/100, wilderness props 99/99, hive 28/28 headless. Actual Compatibility regional encounter 25/25 and wilderness no-preview 106/106; in-game roadside, plains and forest frames inspected.

Affected paths: abbey4/expedition/{expedition,wilderness_layout}.gd, abbey4/tools/{regional_props_test,regional_encounter_test,wilderness_encounter_test}.gd and new UID; documentation/wilderness-encounters.md.

## 2026-12-25T13:55:30+01:00 — Finite hive swarm and natural dispersal

Bee clouds are no longer physical attack targets. Native contact traces, follower hits, bashes and mounted ram skip them without condition loss, gore, recoil or knockback; bat clouds retain their normal behavior. An eligible sting deals two raw damage through the existing protection path, with at most three sting opportunities and an eight-second pursuit limit even if the target cannot be reached or wears a beekeeper hat. Then the existing native flying loop retreats and fades over 2.4 seconds, including the matching material, contact shadow, outdoor sun shadow and only the bee's own fractional dungeon shadow. Active fading cannot sting, shove a guard, or block dismount placement. The original sprite atlas is unchanged. The two counters, remaining fade and committed retreat heading persist across re-entry; final disappearance retires the actor/caster, ends combat, and never creates gold, meat, gore, a corpse or an upper-floor Stinky site.

Verification: final bee 354/354 headless and 364/364 Compatibility; wilderness hive 52/52 headless and 60/60 Compatibility including real standing/fallen hives, exact mid-fade serialized and restored state, exit availability and upper-floor absence of corpse sites. Independent review caught the guard/dismount overlap edge; corrected and tested. Native bee voxel proof 7/7 GPU and paired exact prior/new shader proof 12/12: ten 64×64 rendered comparisons for bat, bee, boar, drake and wolf are byte-identical with fade zero, two half/clear bee ray comparisons passed. Other suites: bestiary 405/405, beekeeper 205/205, bat 317/317, shadow binding 33/33 and Stinky 29/29 headless.

The combined regression also exercises the V chooser and real bee dispersal as the gate to Calm camping.

Affected paths: abbey4/{bee_swarm,bat_swarm,abbey,painting}.gd, bee_swarm.gd.uid, abbey4/lantern_visibility.gdshaderinc, abbey4/expedition/{floor,follower_party,wilderness_floor}.gd, abbey4/tools/{bee_swarm_test,bestiary_integration_test,wilderness_hives_test,enemy_shadow_voxel_test}.gd and test_inventory.json, documentation/enemies.md.

## 2026-12-25T13:54:00+01:00 — Regional encounters and biome-specific V picker

Outdoor encounters now classify the world-map contact point from exactly the same terrain mask and feather that accelerates travel. Roadside selection strongly favors bandits, alone or with dogs; open plains favor wolves, boars and ordinary giant snakes with other suitable animals and rare brigands; the deep wilderness allows exotic snakes and rare dragons, but excludes rats and brigands. V now opens a paused native-theme chooser offering Random or a local enemy family, without spending an encounter seed until a choice is confirmed. New fights freeze their region/family recipe and show the matching biome title. Existing encounter recipes and active older battles retain their original seed results, IDs, terrain, loot and return behavior.

Verification: 25 focused headless and 25 actual Compatibility checks; 120,000 seeded weighted draws, 30,577 terrain cells, actual mouse clicks on picker controls and remapped Shift/Back/Escape, regional entry/exit/checkpoint restoration and dungeon-ledger preservation. A separate complete-plan comparison over 2,400 older terrain/seed/heading/version combinations found zero differences. Adjacent encounter flow, wilderness, wildlife, loot drag/drop, loadout, calendar and surface navigation checks passed, including Compatibility wilderness 116/116.

Affected paths: abbey4/world_region.gd, abbey4/expedition/{expedition,wilderness_floor,wilderness_layout,wildlife_pool}.gd, abbey4/tools/{regional_encounter_test,encounter_picker_input,encounter_flow_test,wilderness_encounter_test,wildlife_pool_test,loot_drag_drop_test,loadout_test}.gd and new UIDs; documentation/{playable-demo,enemies,wilderness-encounters,world-map}.md.

## 2026-12-25T13:52:15+01:00 — Wilderness combat calendar and Calm camp

The outdoor encounter displays the same right-hand native date and moon globe at the ordinary clock rate, below existing combat title/status and alternate style panels. The remappable Camp action now opens the established transient field camp only in a live, unpaused Calm encounter after a successful checkpoint. The separate Camp action hint does not replace Ctrl loot/return. Existing Leave, Pray, Sleep, follower skills, exact recovery and full-black rollback preserve the same active encounter stage and save record, including mounted or parked horse, party, uncollected loot, corpse state and overland return; no dungeon anchors or new persistence format. Actual dedicated 33/33 headless and Mesa Compatibility, including reduced window geometry, living opponent/bee gating, remapped Camp, mounted/dismounted camp, failed checkpoint/Sleep rollback, exact recovery and resumed encounter. Native screenshots inspected. Seasonal calendar 37/37, world day/night 20/20, camp actions 125/125, dungeon camp 55/55, encounter flow 22/22, outdoor night 8/8 and surface/action-hint suites passed headlessly.

Affected paths: abbey4/expedition/expedition.gd, abbey4/overlay.gd, abbey4/tools/{encounter_camp_test.gd,encounter_camp_test.gd.uid,seasonal_calendar_test.gd,test_inventory.json}, documentation/{game-flow,world-map,testing,update-log}.md.

## 2026-12-25T13:30:48+01:00 — Independent horse lighting, settlement parking and overland-only time

- `abbey4/travel_view.gd`, `expedition/expedition.gd`, `settlement_population.gd`, `horse_drive.gd`: Q dismount/remount in towns and villages, safe projected near-flank placement and alternate headings with real resident/scenery/horse clearance, locally persistent parked horse and three-second standing delay, grazing and ground shadow. Remapped Shift and legacy owned-horse saves retain their established behavior. Normal time in Town, Village, dungeon and outdoor encounters; only actual World Map displacement advances the calendar tenfold.
- `abbey4/horse_art.gd`, `painting.gd`, `lantern.gdshader`: separate the horse's native material tag and real ground anchor from the rider's self-wick, preserving physical sunlight, night grade, and local lamp visibility. Standing and grazing solar passes use their correct atlas pages. Five frozen 1280 × 720 before/after no-horse cases (outdoor noon, midnight and lantern; dungeon night and noon lantern) retain byte-identical pigment, material and lit buffers.
- `abbey4/tools/settlement_horse_test.gd` and UID, `seasonal_calendar_test.gd`; `documentation/horse.md`, `world-map.md`, `lighting.md`: focused settlement/lighting headless 38/38 and actual Compatibility 43/43; calendar 37/37 and 38/38, existing outdoor night 13/13, horse 70/70, settlement contact 32/32, population 28/28, Village D 19/19, surface navigation 22/22, party 25/25, surface travel, horse coat 26/26 and parked art 396/396. Actual town/village near-flank and on-foot screenshots show distinct knight and parked horse. In the actual arena, 530 mounted and 679 parked native material cells visibly dim and blue at midnight, and the distant hero wick changes no parked horse mean color.

## 2026-12-25T13:29:55+01:00 — Pending equipment action identity audit

After flushing a different pending contextual action, resolve the authoritative item in the clicked physical slot again, including legacy pairs of cowls whose state IDs exchange in place. Synchronize both renamed cowl cells so same-frame input remains correct; bind left-drag presses even before their first motion to the refreshed item and defer layout rebuild until release, cancelling stale external mutations. Added actual rapid Ctrl/double/single, alternating-slot and press/refresh/drag regressions. Final 138/138 headless and Compatibility right-click checks, including the coalesced-input cases. Headless gesture, column, gutter, layer, loadout, spawner and lantern regressions remain green.

Affected paths: abbey4/equipment.gd, abbey4/tools/{equipment_right_click_test.gd,test_inventory.json}, documentation/update-log.md.

## 2026-12-25T13:29:09+01:00 — Deer gallop and defensive stag charge

Reused the horse bake’s proven transverse gallop hoof timing and planar leg IK with deer-specific body, stifle and hock dimensions; calibrated stance sweep against actual travel, preserved every accepted deer Idle pixel and voxel, and drove ordinary running phase from swept distance instead of sliding on blocked geometry. The Stag adds a head-lowering, direction-locked Charge with 18 native frames in all eight headings, matching hit masks and physical shadow poses. Close or wounded Stags can rush and then cool down/flee; hare and doe remain fully passive. Contact respects ordinary body separation, shield, armor, stun and invulnerability, and cannot retarget a sidestep. Studio/Test exposes Charge while keeping nonattackable wildlife’s Idle/Run contract. New shadow frame registrations extend only the old final Stag range; 1,030 unrelated model frames remain byte-identical.

Verification: final wildlife audit 48/48 headless and 60/60 actual Compatibility (game, Studio and Test screenshots); adjacent enemy spawner 97/97, shadow binding 33/33, equipment previews 146/146 and bestiary integration 404/404. Independent art/code review identified healthy charge distance and body separation corrections; both are tested and included.

Affected paths: abbey4/{abbey,painting,enemy_kind,enemy_studio_rig,enemy_spawn_cell,sprite_test_area}.gd, abbey4/art/{doe_turn*,stag_turn*,enemy_shadow_voxels.res}, abbey4/tools/{append_bestiary_shadows,bake_bestiary_previews,bake_passive_wildlife_masks,enemy_shadow_binding_test,enemy_spawner_test,equipment_preview_test,passive_wildlife_test}.gd and test_inventory.json, asset_sources/passive_wildlife, documentation/enemies.md.

## 2026-12-25T13:28:10+01:00 — Devotional, ceremonial and throwing depth refinement

Raised the censer grip and extended its three native chains so the swinging bowl stays two to three texels above the local ground. Both standing and kneeling male/female northeast signs now place the active right arm beyond the torso. Taunt uses independent bowl depth behind the body south/southeast and in front north, while preserving the original remaining headings. Throw poses solve anatomical shoulder/hand depth across all directions and both hands; the near casting hand and native flask draw after the head with a continuous grip anchor, far arms behind the torso. Airborne flasks use the existing depth-sorted ground projection and matching material, including near/far release-hand ties, with physics, trajectory and inventory rules unchanged. Prostration no longer warps the worn cape or metal lantern with the body: a separate gravity-draped cape exposes its upper back progressively, and the mounted lantern rotates a rigid harness post while keeping its cage upright and clear of the body and ground. Native and actual Compatibility QA: new refinement 1458/1458 and 1474/1474; clerical 702/702 headless, 716/716 Compatibility; devotional 1961/1961 both; throwables 44/44 headless, 66/66 Compatibility; mounted lantern, cape 202/202, cowl lantern 5217/5217, fine clothing 255/255 and female clothing 19/19 passed. Actual Studio/Test and game captures inspected.

Affected paths: abbey4/{wardrobe,devotional_pose,clerical_hand_art,cape_art,female_studio_rig,painting,throwables}.gd, abbey4/tools/{devotion_refinement_test.gd,devotion_refinement_test.gd.uid,clerical_hand_test.gd,test_inventory.json}, documentation/{equipment,combat,update-log}.md.

## 2026-12-25T13:25:59+01:00 — Wicker profile, integrated crown linen and rear Elder beards

Raised Beekeeper's Hat now uses a face-plane screen against a closed cowl shell rather than projecting the unhooded cylinder through cloth. The circular face foreshortens on diagonal headings; true profiles show a tapered two-native-pixel rim, and rear headings conceal it. The standalone and lowered-cowl turnaround rows are byte-identical to the previous native sheet. Male, female and Elder all share the new plane, preserving their own neck anchors and materials. The hennin and embroidered cap retain their compact crowns and fixed linen dye, with an integrated forehead band and fitted neck/breast wimple completely covering the exposed neckline. Rear Elder beards reveal collar wisps in north and a progressively longer jaw-side lock in the rear quarters while full-face gear still conceals them. Native sheets and actual Compatibility dungeon/Studio/Test captures inspected, with independent criticism. Beekeeper 205/205 headless and 206/206 graphical, female headwear 242/242 and 248/248, Elder beard 24/24 and 33/33; female wicker 10/10 and 16/16, Elder headwear 886/886 and 901/901, cowl point 50/50 and 68/68.

Affected paths: abbey4/{beekeeper_art,garment_art,wardrobe,female_studio_rig,female_headwear_art,elder_headwear_art,studio_hair_beard_art}.gd, abbey4/tools/{beekeeper_test,female_headwear_test,studio_hair_beard_test}.gd, documentation/{equipment,clothing,update-log}.md.

## 2026-12-25T13:25:46+01:00 — Launcher discovery shortcut

Both Play.cmd entry points forward optional arguments, including -GodotPath. The PowerShell launcher now version-checks configured executables first and searches fallback folders only until one valid engine is found. Full import/cache attestation and unconditional -Verify import are unchanged. Documented a direct Godot shortcut only for a successfully imported, unchanged checkout; normal Play.cmd remains the safe path after updates. The isolated Linux native cache regression passed 18/18; measured median warm cache-probe process 1.746 s, direct headless game process through two simulated frames 1.478 s, warm editor import 4.270 s on the shared cloud host. Windows executable discovery and wrapper execution were not locally available, so no Windows timing claim.

Affected paths: Play.cmd, abbey4/{Play.cmd,Play.ps1}, documentation/{game-flow,update-log}.md.

## 2026-12-25T13:25:30+01:00 — Symmetric right-click equipment

Ordinary right-click on a backpack item now equips it through the same validated move/swap transaction as drag and drop. Correct head/body layers, mirrored hand replacements, legal free hand preference, mounted lantern fallback, first-free accessory slots, physical reserve identity, condition, and ring/exclusive-wear limits remain intact. Actionable items defer a single right-click for the existing 0.30-second window in either placement; Ctrl or a second quick press equips/stows without toggling or opening a palette. Read-only and rejected inputs remain inert. Actual headless and Mesa Compatibility right-click 108/108, equipment gestures 28/28, columns 1069/1069 and gutter 46/46 in both; headless layers 392/392, spare copies 35/35, loadouts 159/159 and lantern 1089/1089. Actual Equipment screenshots inspected.

Affected paths: abbey4/{equipment,equipment_data}.gd, abbey4/tools/{equipment_right_click_test.gd,equipment_consumption_test.gd,test_inventory.json}, documentation/{equipment,update-log}.md.

## 2026-12-25T13:25:00+01:00 — Studio leper variants and detached reopening

Added one Leper entity with nine native resident Type choices and a missing-side selector for the six single-limb variants. All fifteen appearance-side combinations sample the unchanged settlement pigment/material atlases; Test uses only native Idle/Walk and role-appropriate movement. The editor now stores a detached, in-session value snapshot in Tuning when closed, restoring independent body looks, layers and dyes, selected enemy variants and custom palettes, and paused pose/heading/frame on reopening. No active inventory or save is written. Fixed general enemy registration and locomotion tests to use actual Run/Walk and only declared non-empty actions, with explicit missing-motion/picker failures. Focused 20/20 headless and 22/22 Compatibility-renderer checks passed; broad registration 182/182 headless and 242/242 Compatibility (16,080 native poses), entity Studio 199/199 and existing live-save isolation 29/29 headless. These baseline checks precede the concurrent stag charge integration.

Affected paths: abbey4/{sprite_studio,sprite_test_area,tuning}.gd, abbey4/tools/{studio_setup_test,enemy_studio_registration_test,entity_studio_test}.gd, abbey4/tools/studio_setup_test.gd.uid, abbey4/tools/test_inventory.json, documentation/{game-flow,update-log}.md.

## 2026-12-25T13:23:39+01:00 — Stinky and upper-floor death sites

Lift Stinky fly orbits by seven native texels. Add noninteractive death traces on floors 1–3, reconstructed from existing dead enemy and corpse records; only returning to a floor activates its old sites' sparse native flies. Loot, save format, combat, and all other environments stay unchanged. Raised/orbit and exact persistent site checks use actual Game Demo transitions. Focused 29/29 headless and 32/32 Compatibility, including exact restoration of the paired native buffers.

Affected paths: abbey4/{stinky_status,painting}.gd, abbey4/expedition/floor.gd, abbey4/tools/{stinky_status_test.gd,test_inventory.json}, documentation/{world-map,dungeon,update-log}.md.

## 2026-12-25T04:29:30+01:00 — Shared snake/passive wildlife shadow atlas integration

Regenerate passive wildlife's 54 appended shadow slots on top of the freshly updated serpent atlas. The scoped append audited all 1,030 existing tiles as byte-identical (including recently rebaked snakes), and yields 1,084 total registered frames. No other caster changed.

Affected paths: abbey4/art/enemy_shadow_voxels.res, documentation/{testing,update-log}.md.

## 2026-12-25T04:28:10+01:00

Add cosmetic Stinky status as a reusable dictionary/object helper: four independently seeded fluttering dark native-pixel flies track the affected actor's real cropped body, with occasional muted wing pixels. Apply only to every ordinary and Village D leper; no icon, health, disease, collision, RNG or inventory changes, and phases freeze with the paused simulation. Actual Town and Village D rendered; exact native dark fly-pixel difference and reversible framebuffer verified. Focused 17/17 headless, 18/18 Compatibility; disease/HUD 26/26, settlement population 28/28, settlement contact 32/32 and Village D approach 19/19.

Affected paths: abbey4/{stinky_status.gd,settlement_population.gd,tools/stinky_status_test.gd,tools/test_inventory.json} and documentation/{world-map,update-log}.md.

## 2026-12-25T04:26:10+01:00 — Crozier and censer

Added Bishop’s crozier and censer as two real unique hand objects sold at the Armorer and included in Item Spawner and Sprite Studio, with their own native inventory icons. The wooden crook is planted by the corresponding ground contact; the iron vessel hangs above the floor from three chains held together in a bent-elbow grip. Its low-amplitude five-position pendulum repeats independently of the body animation. Either hand uses native directional occlusion and can hold a distinct companion item. Clerical items alone never attack, guard or emit light; existing weapons and shields retain behavior alongside them. Idle and AtEase use the same relaxed carry, also following normal locomotion. Focused native 703/703; actual full Compatibility 716/716 before final silhouette/ground-contact polish, final Studio/Test/Equipment Compatibility 710/710 after that polish (final ring connectivity corrected and checked headless). A second complete dungeon run was killed by the shared cloud host while other render tasks were active. Equipment layers 392/392, Loadout 159/159, Item Icons 1734/1734, AtEase 1918/1918 and actual Item Spawner all passed. Native and actual screenshots inspected.

Affected paths: abbey4/{clerical_hand_art,wardrobe,equipment_data,item_icons,at_ease,sprite_studio}.gd, abbey4/clerical_hand_art.gd.uid, abbey4/tools/{clerical_hand_test.gd,clerical_hand_test.gd.uid,test_inventory.json}, documentation/{equipment,item-icons,update-log}.md.

## 2026-12-25T04:26:00+01:00 — Multi-target impact latency

Optimize the halberd and other head-based contact traces with stable chronological rank ordering, and flying fragment collision by short-lived conservative clear-sector proofs in real dungeon and outdoor encounters. Full native contact, earliest recoil, collider resolution, pigment and physical marks remain exact. Loaded-floor 12-target headless trace median 3.225→1.333 ms, worst debris tick median 10.827→0.249 ms, 45 debris ticks 65.072→8.224 ms; actual Compatibility CPU debris workload 53.545→9.296 ms. Full GPU-fenced rendering not claimed improved. Four paired lit gameplay/pigment/material/lit buffer captures byte-identical, 309/309 headless focused tests, existing combat and loot regressions pass.

Affected paths: abbey4/{abbey,painting}.gd, abbey4/expedition/{floor,wilderness_floor}.gd, abbey4/tools/{multihit_performance_test.gd,test_inventory.json}, documentation/{combat,performance-gauntlet,update-log}.md.

## 2026-12-25T04:25:22+01:00 — Devotional and taunt Studio motions

- `abbey4/devotional_pose.gd`, `wardrobe.gd`, `female_studio_rig.gd`: shared anatomical right-hand sign of the cross standing/kneeling, grounded kneeling prostration and return, male taunt with upright held weapon and forearm-strapped shields; native pigment/material and pose-dependent layer registration retained.
- `sprite_studio.gd`, `sprite_test_area.gd`: corresponding motion choices, scrubber frame counts and detached Test action buttons; no gameplay control binding or inventory mutation.
- `tools/devotional_test.gd` and existing female pose test expectations, `documentation/equipment.md`: all headings/frames, joint touch sequence, exact kneeling endpoints, layered outfit tests and real menu captures.

## 2026-12-25T04:25:00+01:00 — Mounted shield and horse foreground

Protect the final left-shield face in SW-mounted poses and right-shield face in mirrored SE-mounted poses from horse-head occlusion. Repaint only visible native shield pigment and material pixels after the horse foreground, including exact handedness, strike occlusion, and burn/poison tint. Surface and arena share the same compact pose-local layer. Focused native/dungeon audit 4/4 headless and 6/6 real graphical; actual left and right horse-head pixel intersections verified in both pigment and material.

Affected paths: abbey4/{wardrobe,painting,travel_view}.gd, abbey4/tools/{mounted_shield_foreground_test.gd,horse_test.gd,test_inventory.json}, documentation/{horse,update-log}.md.

## 2026-12-25T04:24:02+01:00

Refine the four serpents from their original editable physical meshes. Published kingsnake kinematics informed reversing the traveling wave toward the tail and restraining its lateral amplitude; the gait duration increases to 1.58 seconds with gameplay movement/strike stats unchanged. The actual folded wing spars follow the flank; the opened wing membrane fan rotates with the heading in the perpendicular lateral/upright plane, with true thin side profile. Increase King Cobra hood from 17.98 to 23.97 native texels at spread, assign warm red/orange pigment to its inner cervical flap faces. Rebuilt 1,600 directional poses with exact pigment, material, palette, masks and native ground anchors; scoped 200 shadow tile replacements verified the unrelated 830 tiles byte-identical. Direct geometry audit, snake art 115/115, Cobra 23/23, Studio registration 20/20, Motion 12/12 headless and Compatibility, venom 28/28, Animal Tactics 89/89 and Bestiary Integration 404/404. Inspected actual lit dungeon and Studio sprites.

Affected paths: asset_sources/snakes (source/Blender models, native review sheets and audit output), asset_sources/enemy_shadows/creature_tiles/{giant_snake,two_legged_snake,winged_snake,king_cobra}.*, abbey4/art corresponding native snake atlases/masks, enemy_shadow_voxels.res, king_cobra_turn_preview.res; abbey4/enemy_kind.gd, tools/{snake_art_test,snake_motion_test}.gd, test_inventory.json, documentation/enemies.md, update-log.md.

## 2026-12-25T04:23:56+01:00 — Startup resource and Play-list refinement

Remove the redundant high-resolution heraldry source atlas from all runtime dependency paths; generate lossless exact metadata snapshot with the offline bake and lazily read it on use. Read lightweight validated slot summaries instead of expanding decorative marks for all saves on Play; real Resume retains the full existing path, formats and Codex safety. Ordinary v2 import attestation validates Godot source/product provenance and SHA from identical bytes when stamping; matching complete byte fingerprints no longer repeat MD5 scans. Old stamps deliberately miss and -Verify still always imports. Interleaved warm graphical first menu median 1.572→1.248 s, Play 2.077→1.661 s, full first dungeon 4.346→3.967 s; independent cold menu 2.425→1.686 s, complete route 16.004→14.624 s. Three heavy slots read 42.937→1.595 ms; native cache hit 1.175→1.087 s. Cold software-renderer first dungeon still 11.258 s (no shader change). Startup 12/12 headless and actual Compatibility; import 18/18 incl. mid-stamp product race, actual native editor/cache HIT; save 24/24; 495 heraldic native plates and 495 rendered historical references passed; Creator and actual Game Flow passed. Reviewed final actual title, town, unlit first floor captures. No shader/pixel, save schema, setting or input changes. Windows wrapper and hardware timing unmeasured.

Affected paths: abbey4/Play.ps1, abbey4/arms_pixel_catalog.gd, abbey4/art/heraldry/catalog_metadata.res, abbey4/art/heraldry/README.md, abbey4/expedition/{expedition,run_store}.gd, abbey4/tools/{bake_arms,heraldry_pixel_test,launcher_import_attestation,launcher_import_cache_test,run_store_latency_test,startup_loading_test}.gd, documentation/{asset-pipeline,game-flow,update-log}.md.

## 2026-12-25T04:23:00+01:00 — Celestial HUD direction, moon tooltip and encounter clock

Reverse the rotating globe's east/west direction without changing noon/midnight or lunar-phase orientation. A small non-blocking HUD tooltip names the current phase only over the visible native moon disk. Wilderness combat scenes advance at the normal calendar rate even when moving; surface and dungeon movement retain the established acceleration. Audit real map inputs and both floor scene types.

Affected paths: abbey4/expedition/{day_night_dial,expedition}.gd, abbey4/tools/seasonal_calendar_test.gd, documentation/{world-map,update-log}.md.

## 2026-12-25T04:07:00+01:00 — Fine dress dyed sleeves

The Fine female dress uses the matching five-shade dress-cloth palette for both sleeve segments while retaining the narrow gold cuffs, native limb coverage, material registration, and all poses. Ordinary dress linen and nun habit remain unchanged.

Affected paths: abbey4/female_studio_rig.gd, abbey4/tools/fine_clothing_test.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T03:57:12+01:00 — Fine garment trim refinement

- `abbey4/wardrobe.gd`, `fine_cloth_art.gd`, `female_studio_rig.gd`: male belt is a narrow single native row, female sleeve cuff is a slim gold ribbon, male bottom hem gains exactly one connected texel per side; the tunic inventory icon follows the thinner belt and enlarged hem.
- `tools/fine_clothing_test.gd`, `tools/garment_test.gd`: verify exact intended pixels and retain all other garment coverage, native pigment/material registration and production menu/Studio entry points.

## 2026-12-25T03:52:30+01:00

Integrate the Fine Helmet gold ornament with the newly hatted Elder rig at the same native stamp, while preserving equivalent silhouette and face concealment. Fine garment and armor caches retain separate identity.

Affected paths: abbey4/elder_headwear_art.gd, abbey4/wardrobe.gd, documentation/{testing,update-log}.md.

## 2026-12-25T03:51:00+01:00

Replace the former reinforced armor labels with Fine Helmet and Fine Plate Armor while preserving catalog IDs, save instances, existing prices and equipment compatibility. Helmet/plate protection is 30/45% versus the standard 20/30%; fine items have 160% condition capacity and live combat wear respects that capacity on player and bandit armor. Add subtle native gold lining and rivet ornamentation in every directional wardrobe pose, registered metallic material, and deterministic inventory icons; unrelated icon cells, silhouettes and ordinary armor remain unchanged. Actual Compatibility graphics and headless 21/21, including real hit damage/wear, mounting, all-layer occlusion, saves, purchases, spawner and detached Studio. Update the durability regression fixture for current starter funds and removed potion shop button (no gameplay change).

Affected paths: abbey4/{equipment_data,bandit_enemy,wardrobe,fine_armor_art}.gd, abbey4/art/item_icons/{items.png,manifest.json}, asset_sources/item_icons/bake.py, abbey4/tools/{fine_armor_test,durability_test}.gd, abbey4/tools/test_inventory.json, documentation/{equipment,asset-pipeline,update-log}.md.

## 2026-12-25T03:49:45+01:00 — Integrated Elder beard and headwear

Ensure open headwear and cowls draw beneath the visible beard while closed masks/helms hide it in every direction; rear views remain unchanged. Preserve both added controls and register both test suites.

Affected paths: abbey4/elderly_studio_rig.gd, abbey4/tools/studio_hair_beard_test.gd, documentation/{testing,update-log}.md.

## 2026-12-25T03:49:40+01:00

Detailed heraldic surcoats now sample the complete rectangular cape field on every native cloth texel, including checkered, angled and multiple tincture patterns; the independently projected crest charge stays separate and material registration stays exact. Add simple heraldic surcoat with dominant field-only dye, deterministic crest-specific tie handling, native EQ icon, separate shop/spawner ownership, loadout/save and mutually exclusive Studio choice. Plain starter and historic detailed item IDs are preserved. Focused 51/51 headless and 55/55 actual Compatibility checks, 560 animated pose pairs, eight headings and both handednesses; old divided 320 pairs, heraldic inventory 619, projection 80, cape 202, Studio 53, Equipment 1069 and UI polish 18 pass. Inspected actual Equipment, Studio, and lit dungeon screenshots.

Affected paths: abbey4/{surcoat_art.gd,heraldry.gd,wardrobe.gd,equipment_data.gd,item_icons.gd,sprite_studio.gd,expedition/hire_preview.gd,tools/surcoat_styles_test.gd,tools/test_inventory.json} and documentation/{clothing,equipment,heraldic-inventory,update-log}.md.

## 2026-12-25T03:47:45+01:00 — Elder headwear

Expose the elderly Sprite Studio's Head dropdown with the complete existing male headwear stack, the female crowns and veil, and shared wicker Beekeeper's Hat. All hats are registered on the Elder's own moving head/shoulder anchors at the native pitch, with compatible base/coif/outer ordering, natural cowl/veil/crown dyes, hair concealment, no alterations to bare-head pixels or locomotion/cane joints, and exact outfit copies in detached Test. Wicker and raised/lowered cowl can coexist; integrated crowns replace other headwear; rigid helm hides the hood shell. The native contact sheet and actual Compatibility Studio/Test were inspected. Native headwear audit 886/886 headless and 899/899 Compatibility; Elder studio 16/16, front hair 4/4, braid overlap 11/11, natural cloth 10/10, female headwear 240/240, female wicker 10/10.

Affected paths: abbey4/{elderly_studio_rig,elder_headwear_art,sprite_studio}.gd, abbey4/elder_headwear_art.gd.uid, abbey4/tools/{elder_headwear_test.gd,elder_headwear_test.gd.uid,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T03:47:00+01:00 — Fine tunic and Fine dress

- `abbey4/fine_cloth_art.gd`, `wardrobe.gd`, `female_studio_rig.gd`: add gold-woven neckline, cuff, hem and belt on ordinary silhouettes with matching material coverage, preserved dye and pose-dependent edges.
- `equipment_data.gd`, `item_icons.gd`, `garment_art.gd`, `sprite_studio.gd`: Fine tunic as normal non-protective garment with native dye-aware EQ icon, shop/spawner/reserve/save support; Fine dress in female Studio and Test.
- `tools/fine_clothing_test.gd` plus existing clothing/habit tests: all directions and supported garment poses, same native silhouette, ordinary garment comparison, actual EQ/dungeon/Studio/Test routes; document in clothing and equipment guides.

## 2026-12-25T03:46:09+01:00 — Group enemy colour variants in Sprite Studio

Wolf, Dog and Giant Rat have one Entity row each and a separate Variant picker for exact baked coat variants. Preserve existing independent per-ID palette files, native art, heading/motion on variant change, remembered edits and selected variants when browsing, and detached Test copying. Gameplay spawn cards and actor IDs remain unchanged. Actual Studio audit 184/184 headless, 194/194 Compatibility; complete 15,648-pose native registration 135/135 and gameplay enemy-spawner audit 87/87 pass. Rendered Wolf, Dog, Rat and Test area inspected.

Affected paths: abbey4/enemy_studio_rig.gd, abbey4/sprite_studio.gd, abbey4/tools/entity_studio_test.gd, documentation/entity-studio.md, documentation/enemies.md, documentation/update-log.md.

## 2026-12-25T03:38:50+01:00

Per review, the burning icon becomes a kneeling figure with raised arms in a full-bleed yellow-orange flame field, with near-black limited to the silhouette. No blank interior pixels or change to the native frame, scale and other conditions. Actual revised HUD comparison: 29/29 checks; all exact native pixel copies matched.

Affected paths: asset_sources/status_icons/bake.py, abbey4/art/status_icons/burning.png, documentation/update-log.md.

## 2026-12-25T03:34:30+01:00

Redraw all three native 20×20 condition icons: dark humanoid surrounded by layered orange flames, fully fleshy inflamed field with a round, wide-open eye, and full skin field with connected green vascular branches. Preserve antialiased-free native pitch, narrow gilt rim and unchanged combat behavior/placement. All 26 headless and 29 Compatibility disease/status HUD checks passed; exact 4800 texel copy comparison and actual gameplay capture inspected.

Affected paths: asset_sources/status_icons/bake.py, abbey4/art/status_icons/{burning,diseased,poisoned}.png, documentation/update-log.md.

## 2026-12-25T03:33:10+01:00

Reserve Village D (stable eastern map POI) for exactly twenty leper sprite/AI residents. All fifteen unique appearance/side combinations are guaranteed with five extra varied rolls; no normal locals or hire candidates, existing party and ordinary village rosters remain untouched. Navigation goes directly to D, the new open entrance point avoids the path-marker footprint, and saved identity/exact overland returns work via both world entry and direct Navigation. Each test leper starts in retriggerable Approaching action: static shared route grid, slow capped gait, bounded lateral crowd steering, final step shortened to the actual projected contact plane, then ordinary wandering after contact to let remaining residents approach. No new disease mechanic, popup or remote contact. Focused 19/19 headless and actual Compatibility graphics, including 100/100 contacts across five deterministic 20-member real-layout crowds with no overlapping or out-of-bounds pivots, mounted/crawler established contact geometry, blocked-house/wall routes, save, party and hire isolation. Reviewed real D entry, pursuit and contact captures. Existing population 28/28, collision 32/32, disease 26/26, surface travel, follower roster 304/304 and UI polish 18/18 all pass.

Affected paths: abbey4/{settlement_population,travel_view,village_view,world_view,tuning}.gd, abbey4/expedition/expedition.gd, abbey4/tools/{leper_village_test.gd,test_inventory.json}, documentation/{world-map,combustion-and-tactics,testing,update-log}.md.

## 2026-12-25T03:31:45+01:00

Compact hennin and embroidered cap retain authored natural dye, fixed linen, eight headings and all motion anchors; both are reduced in width/height per user feedback. Female wicker headwear now shares the male basket, preserves either cowl state and its dye, excludes other crowns/veil, and hides hair. Female headwear 246/246 graphical, female wicker 10/10 headless and 16/16 graphical. Register both male and female Beekeeper tests.

Affected paths: abbey4/{female_headwear_art,female_studio_rig,sprite_studio,studio_layer_dropdown}.gd, abbey4/tools/{female_headwear_test,female_beekeeper_test,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T03:29:10+01:00

Per user review, revert only the 32×32 cowl Equipment icon to its exact pre-point implementation; the new short directional raised cowl on actors remains. Both hood states still share the same ordinary raised equipment texture. No change to apparel dye or worn cowl layering.

Affected paths: abbey4/garment_art.gd, documentation/{clothing,update-log}.md.

## 2026-12-25T03:27:00+01:00 — Beekeeper's Hat
- `abbey4/beekeeper_art.gd`, `wardrobe.gd`, `item_icons.gd`, `sprite_studio.gd`: native horizontal woven wicker mask/cylinder, matching material response, 32×32 inventory illustration and head-slot Studio selection; raised-cowl mesh sits in front of the cloth.
- `equipment_data.gd`, `abbey.gd`, `bat_swarm.gd`, `expedition/follower_party.gd`: exclusive head item except for the two cowl states, transactional displacement and save normalization, no Bee Swarm damage, guard wear or injury for wearers.
- `tools/beekeeper_test.gd`, `tools/garment_test.gd`, `documentation/equipment.md`: focused behavior, eight headings and native pigment/material verification.

## 2026-12-25T03:25:40+01:00 — Short pointed hood refinement

Raised cowls gain a short rearward cloth point descending toward the nape, derived from the medieval hood reference. Pure profiles have the strongest extension; the diagonals foreshorten the point and the back shows a restrained cloth fold. Male and female native geometry follows the moving neck; the female has a narrower point that is concealed by an overlying veil. The shared raised inventory icon gains the same short rear profile (the folded state remains the same separate generated geometry and shares the raised EQ icon). No change to coif/helmet shell concealment, cape width, garment dye, lighting registration or mounted-lantern depth. Native eight-direction Idle and walking frames and actual Studio views audited. Focused cowl point 52/52 headless and 68/68 Compatibility; original hood 486/486 headless and 492/492 Compatibility, female pose refinement 8/8, mounted-lantern depth 5217/5217.

Affected paths: abbey4/{garment_art,female_studio_rig}.gd, abbey4/tools/{cowl_point_test.gd,cowl_point_test.gd.uid,test_inventory.json}, documentation/{clothing,update-log}.md.

## 2026-12-25T02:58:45+01:00

Final integrated regression pass: all shared AI, shader registration, travel and inventory paths retain the audited behavior. Headless/Compatibility: animal tactics 89/92, wolf pack 22/23, disease + actual crawler contact 26/29, celestial dial 33/33, hive 28/32, UI viewport 18/18 and startup 10/10. Merged bestiary 404/404, Entity Studio 173/173, snake registration 20/28 and all-enemy registration 135/189 with 15,648 exact source poses, shadow binding 33/33, wilderness 100/100, tongue 38/38, bear 57/57, venom 28/28, Camp 125/125, starter and spawner tests pass. Production import cache writes and returns a hit on the exact current project after a real import; isolated cache audit 14/14, Game Flow and floor loading pass. No shader code changes; actual graphical checks retained the exact canonical solar mask and all 918 original voxel tiles. Register 198 discovered test scripts, 191 headless-capable / seven graphical-only and 69 graphical registrations. Windows hardware and remote CI remain separate and unverified.

Affected paths: abbey4/tools/test_inventory.json, documentation/{testing,update-log}.md.

## 2026-12-25T02:57:50+01:00

Optimize actual title startup: defer combat scene dependency graph, offscreen dungeon shader compilation, invariant weather field, Sprite Studio/Test script and both hidden spawn catalogs until requested. First descent paints the existing preparation panel before the on-demand main-thread PackedScene load; layout generation still uses its worker, and the unchanged weather page is reused. Rejected a threaded-scene trial that produced engine-owned RefCounted shutdown leaks. Final synchronous path has no leak warnings. Same-cloud Godot/Mesa cold first rendered menu 13.162→2.386 s, immediate Play→Creator→Town→Studio→first dungeon full route 24.039→17.051 s; cold descent itself 9.924→13.304 s because necessary driver work moved to actual dungeon use. Warm first menu 3.046→1.277 s; warm editor import 6.220 s versus exact native cache probe 1.270 s. Ordinary Windows Play.ps1 skips editor import only on complete executable/input/cache byte attestation, Godot source/product MD5 validation and stable pre-import input inventory; -Verify always imports, and missing/damaged/changed inputs or uncertain provenance force ordinary import. Actual startup 10/10 headless and graphical; isolated import attestation 14/14; Game Flow, floor loading, game pointer 84/84, enemy spawner 87/87, inventory spawner, Equipment preview, Studio isolation, title tapestry and starter regression pass. Main menu rendered artwork inspected; independent direct-arena weather backing image first/second frames byte-identical. No shader material/pigment or gameplay behavior changed. Windows launcher wrapper itself awaits actual Windows CI/desktop execution.

Affected paths: abbey4/{Play.ps1,game_flow.gd,tuning.gd,enemy_spawn_cell.gd}, abbey4/expedition/expedition.gd, abbey4/tools/{launcher_import_attestation,launcher_import_cache,launcher_import_cache_test,startup_loading_test}.gd and corresponding UIDs, documentation/{game-flow,update-log}.md.

## 2026-12-25T02:57:00+01:00 — Stable enemy Sprite Studio preview registration

- Original-palette previews now draw the exact production atlas via a persistent AtlasTexture and integer registered transparent margins; all 27 non-modular enemy IDs have one stable native union-of-extents canvas. This avoids changing texture sizes or uploading image crops during turns/walks/strikes, including the reported four snake variants and bear. Edited palette poses reuse one unchanged texture allocation, then return to the production atlas on reset. Original color/material/map/atlas/physics assets unchanged. Test locomotion/attack stepping retains the whole long/tall body at the stage edge; the giant toad's separate tongue stays unchanged but its Studio presentation accounts for the ribbon's full visible extent.
- Paths: `abbey4/{enemy_studio_rig,sprite_studio,sprite_test_area,toad_tongue}.gd`, `abbey4/tools/{snake_studio_registration_test,enemy_studio_registration_test}.gd`, `documentation/asset-pipeline.md`. Focused native crop/render checks covered 1,600 serpent motion frames (20/20 headless and 28/28 actual GL) and 15,648 total enemy poses across all 27 IDs (135/135 headless and 189/189 actual GL), fixed source atlas texture identity, all heading/clip extents, real palette edits/reset, and actual rendered Studio/Test pixel comparisons. Existing snake art 114/114, King Cobra 23/23, Entity Studio 173/173 and canine 32/32 passed. The reported desktop corruption was not reproducible on Mesa, but the per-pose texture churn and isolated edge clipping have been removed.

## 2026-12-25T02:52:30+01:00

Refine the prone leper’s player contact after independent review: project the authored narrow torso, crosswise bandaged knee capsule and two off-axis planted hand-stroke capsules across all eight directions, including exact mounted capsule witnesses. A bounded transactional correction moves the entire prone body out of contact without turning it on passive shoves. Both tips and both off-axis limbs transmit disease; the narrow body does not infect on a nearby side pass. All 32 directional hand/stump approaches, stationary contacts, paired side misses, 24 actual baked low-profile ground-pixel contacts and mounted tests pass. Focused 26/26 headless; existing resident population 28/28, settlement contact 32/32, vitals 17/17 and venom 28/28 unchanged. Standing resident and ordinary NPC crowd/path behavior remain unchanged; no rendering change.

Affected paths: abbey4/settlement_population.gd, abbey4/tools/disease_status_hud_test.gd, documentation/{world-map,combustion-and-tactics,update-log}.md.

## 2026-12-25T02:50:30+01:00

Integrated the independent native sprite, wildlife AI, seasonal clock, starter inventory, disease HUD and hive passes, preserving shared floor and expedition state. Registered actual graphical UI viewport, canine action, starter kit and leper art regressions alongside the new animal tactics, celestial dial and disease checks. 194 discovered tests, 187 headless-capable, seven graphical-only and 66 graphical registrations. The merged headless menu, starter, leper, canine, Entity Studio, shadow binding, season, disease, camp and world-day/night checks all passed before the final follow-up integrations. Further checks below are separate from CI.

Affected paths: abbey4/tools/test_inventory.json, documentation/{testing,update-log}.md.

## 2026-12-25T02:50:00+01:00

Adaptive natural wildlife and canid combat. Real wolf/dog warning bows and dog play-wag, distinct perpendicular head-turn stalking walks, varied continuously moving pack arcs that shorten safely in cramped corridors, rear-opportunity preference, a committed native leaping wolf bite and up to two faster grounded follow-ups. All ordinary natural animal types/variants choose at 28% HP a single stable 90% retreat/10% terminal rage roll; a caught or repeatedly cornered fugitive turns and fights faster. Reused the existing bounded route budget, guard, damage, obstruction and persistence paths. Swarms keep their contact method; an injured low-HP toad keeps its current hop through landing, including an actual stunned hit. New native canine frames bind their corresponding appended model shadows, while all unrelated caster IDs are untouched. Exact individual flee, warning, leap and attack state survives save/resume. Final focused headless 89/89 (including actual hit-stunned toad); preceding actual Mesa Compatibility 91/91 before the final added stunned-hop assertion, with reviewed clean torch-lit warning, dog play, leap and group stalking screenshots. Pack 22/22 headless and 23/23 graphical (13 staggered attack starts across all four wolves, 3.91 rad final angular spread); bestiary 404/404, adaptive dragon/burn 305/305, bear 57/57, toad 38/38, King Cobra 23/23, bats 317/317 and bees 321/321 headless. The legacy bear roundtrip watchdog now freezes the restored scene immediately rather than allowing load-dependent extra physics ticks between the exact save check.

Affected paths: abbey4/{abbey,bat_swarm,canid_tactics,enemy_kind,enemy_tactics,painting,wolf_pack}.gd, abbey4/expedition/floor.gd, abbey4/tools/{animal_tactics_test,bear_double_attack_test,bestiary_integration_test,wolf_pack_test}.gd and test_inventory.json, documentation/{enemies,update-log}.md.

## 2026-12-25T02:49:10+01:00

Calendar solar-cache refinement: prewarm exactly one canonical 15-minute projection slot ahead regardless of seasonal daylight duration. Final actual Compatibility wilderness preview verified 116/116, including the original exact 18,375/18,375 shade-core pixels and lit confirmations, 53,230/53,230 unaffected clear cells and 838/838 attached root links. Actual calendar 32/32 including foot/mounted surface and floor/encounter movement, longest date text and full moon; no threshold relaxation, no shader change. Added direct seasonal prewarm slot regression (focused headless now 33/33) and mean lunar phase provenance.

Affected paths: abbey4/expedition/{wilderness_art,wilderness_floor}.gd, abbey4/tools/seasonal_calendar_test.gd, documentation/{world-map,lighting,update-log}.md.

## 2026-12-25T02:48:00+01:00

Add three hand-authored, native 20×20 status medallions (flame, diseased eye and dripping poison fungus), drawn at the same two-logical-pixel pitch as vitals without moving the bars, crest or throwable slots. Active icons compact in fire/disease/poison order; peaceful maps display the disease icon over the terrain. One standalone non-hireable leper replaces one ordinary resident in each settlement; all nine appearance variants and both missing-side options roll, with appropriately slower one-leg/crawl locomotion and the existing bounded projected-contact/pose cache. Actual player or resident contact emits a one-time disease checkpoint; the Boolean survives surface, floor and saved-game transitions and sleep without inventing damage or treatment. The condition art and original status effects remain independent. Final focused headless 21/21, graphical 24/24 (every surface icon and combat active-icon texel exact before screen compositing, 0 mismatches), including actual nine-variant idle/walking settlement captures; existing population 28/28, contact 32/32, vitals 17/17 and venom 28/28 headless. No shader changes.

Affected paths: abbey4/{abbey,overlay,status_icons,disease_status,travel_view,settlement_population}.gd, abbey4/styles/hud.gd, abbey4/expedition/{expedition,floor}.gd, abbey4/art/status_icons/, asset_sources/status_icons/, abbey4/tools/{disease_status_hud_test.gd,test_inventory.json}, documentation/{world-map,combustion-and-tactics,testing,update-log}.md.

## 2026-12-25T02:47:50+01:00

The completed graphical Mesa Compatibility Camp audit also passed all 125 assertions; inspected actual five-row right-hand inventory, centered gutters, and unobscured Skills/bottom action boxes. Refined the starter dye's admin reroll edge: persist the new cloth pigment in the previously explicit surcoat key so live Wardrobe instances which merge appearance cannot retain an obsolete starter tint. Added the focused check (35/35 starter/recovery headless); existing live admin randomizer and Studio isolation 29/29 pass.

Affected paths: abbey4/equipment_data.gd, abbey4/tools/starter_recovery_test.gd, documentation/update-log.md.

## 2026-12-25T02:47:15+01:00

Correct a pre-existing Camp follower inventory viewport regression reproduced on untouched main: the five native rows required 495 logical pixels, but the default action-panel bound supplied only 492.2. Reduce only the vertical heading/scroll/Back separation by 2 pixels per gap, restoring five complete 68px rows while retaining both established pane anchors, matching left/right scrollbar gutters and exact native slot pitch. The full headless Camp actions audit now passes 125/125 (previously 124/125), including 55.0/55.8 logical outer margins and full-row cropping checks.

Affected paths: abbey4/camp_follower_inventory.gd, documentation/{world-travel-camp,update-log}.md.

## 2026-12-25T02:47:00+01:00

Surface calendar and travel: the compact top-right two-line date and native brass celestial globe use the same persistent calendar with gold day, blue night, dithered dusk and a mean synodic moon. Actual Gregorian-season sunrise and sunset at a temperate latitude drive the existing outdoor photographic palette, roof fissures and canonical wilderness solar slots without changing the slot vector or shader code. World Map foot/mounted travel halves; local settlement travel rises 15%; actual player displacement alone accelerates the campaign clock tenfold, with dungeon/arena moving physics seconds accounted independently of combat dt. Sleep, freeze, mounted multipliers, terrain speeds and save format are preserved. Added focused actual input and graphical regression and retargeted previous fixed-hour photographic and wilderness shadow checkpoints to their seasonal solar equivalents without weakening the original pixel thresholds. Headless calendar 32/32, world day/night 20/20, roof 675/675, wilderness 100/100, rest 23/23, and horse, surface travel, world-v4 pass; actual native top-right layout visually checked in all three views, graphical world day/night 26/26 and roof pass.

Affected paths: abbey4/expedition/{run_calendar,day_night_dial,expedition,floor,wilderness_art}.gd, abbey4/{outdoor_light,roof_fissures,travel_view,world_view}.gd, abbey4/tools/{seasonal_calendar_test,world_daynight_test,roof_fissures_test,rest_clock_test,surface_travel_test,wilderness_encounter_test}.gd, abbey4/tools/test_inventory.json, documentation/{world-map,horse,lighting,update-log}.md.

## 2026-12-25T02:46:15+01:00

Replace the fresh expedition's old plate/metal-shield kit with equipped nasal helm, coif, natural-dye tunic, torso mail, plain dominant-field surcoat, sword and heraldic wooden shield; one full torch and ration in the backpack, ten gold and full 65-point wooden guard. Count actual field regions without charge ink, preserve true 50/50 divisions despite plate aliasing, persist independent tunic/surcoat dyes and share the latter with the native inventory icon. Existing saved expeditions and the independent arena loadout remain untouched. Starter/recovery 34/34 headless and 34/34 actual Mesa Compatibility, actual Creator → town → Equipment → save/resume, Game Flow 32/32, Equipment gestures 28/28, right-click 50/50, spawner 40/40, selective loot 44/44, loadouts 159/159, HUD 17/17 and first expedition 39/39. Updated legacy test fixtures to explicitly select or grant the equipment needed by each separate mechanic.

Affected paths: abbey4/{equipment_data,heraldry,item_icons,wardrobe}.gd, abbey4/expedition/run_store.gd, abbey4/tools/{starter_recovery_test,game_flow,expedition,inventory_spawner_test,equipment_consumption_test,equipment_right_click_test,selective_loot_test,camp_actions_test,loadout_test,major_expansion_integration,oil_drag_test,hud_vitals_test}.gd, documentation/{equipment,playable-demo,character-creation,update-log}.md.

## 2026-12-25T02:45:54+01:00 — Standalone directional diseased resident figures
- Added source `asset_sources/lepers/bake.py`, native color/material atlases `abbey4/art/lepers/`, resident rig `abbey4/leper_art.gd`, and `tools/leper_art_test.gd`: nine distinct tattered-robed variants, true independent left/right amputations, supported hobbling and crawling. All 1,440 poses have registered alpha, connected silhouettes, fixed pivot and distinct animation; 7/7 headless and 8/8 GL checks passed.

## 2026-12-25T02:45:00+01:00

Reproduced the Windows native-viewport Sprite Studio overflow at a 1,240px panel width: the longest species label was forcing the Entity control and whole fixed panel wider than the viewport. Bound the Entity and Motion selectors without clipping their popup contents; added an artificial long selected name and whole-rectangle regression. Headless/Compatibility UI audit 18/18. Re-baked a 65%-linear-size standing-tree wax hive using native color, material and real mesh solar samples. Original fallen-tree and honeycomb data remain byte-identical. Added five to seven independently orbiting black native bee texels to intact hive owner passes, without new AI actors, hit targets, or save fields. Both hosts retain true hit trace, one bee-cloud release and loot, exact re-entry and model shadow anchors. 28/28 headless and 32/32 Compatibility, actual standing/fallen screenshots inspected.

Affected paths: abbey4/{sprite_studio.gd,expedition/wilderness_hives.gd,expedition/wilderness_floor.gd,tools/ui_polish_test.gd,tools/wilderness_hives_test.gd,art/wilderness_props/beehive_standing*}, asset_sources/wilderness_beehive/, documentation/{game-flow,playable-demo,lighting,update-log}.md.

## 2026-12-25T02:44:00+01:00 — Canine bow, play, stalking and leaping-bite art

- Added 56 native frame poses per wolf/dog, with eight headings and all nine physical coat palette variants. Warning/play bow share grounded forepaws and a raised hindquarter silhouette; the Play action wags its raised tail. Left/right stalk uses independent ±90° cervical/head yaw while retaining the body direction and original gait. Leap shows a real gather, airborne tuck, bite and planted descent.
- Preserved every original native sprite, material, palette, preview crop, and 44 shadow pose per species. Added separately registered 56-frame model occupancy streams at shadow IDs 918..1029; regenerated the matching native contact masks. Editable Blender tracks, source recipe and the expanded studio/test selection are supplied.
- Paths: `asset_sources/canine/`, `asset_sources/enemy_shadows/bestiary_manifest.json`, `abbey4/art/{wolf*,dog*,enemy_shadow_voxels.res}`, `abbey4/enemy_studio_rig.gd`, `abbey4/sprite_test_area.gd`, and `abbey4/tools/{canine_asset_test,canine_actions_test,bake_enemy_masks,enemy_shadow_binding_test}.gd`.
- Audited all 7,200 aligned native frames, all 1,600 canonical-family silhouettes and 896 new exact Studio crops; all 27 original atlas planes and both old voxel streams were compared pixel/byte-for-byte against the previous commit. Headless checks 36/36 native art and 32/32 action tests, shadow binding 33/33 and actual GL renderer 112/112 including all eight headings per new action. Direct original-versus-final shadow resource comparison confirmed all 918 old tiles and complete model metadata remain byte-identical. Leap first/final pose exactly matches standing Idle in all eight headings.

## 2026-12-24T23:54:00+01:00

Combined cargo, jewelry, rat/wolf coats, toad tongue, bee swarm and wild hive integration. Three new directional cargo props (24 native views) increase the scenery registry to 129 views; an exact 756-case comparison of v3 legacy geometry against the original asset registry confirmed no changes to older saved encounters. All 540 new hive layouts preserve host attachments, clear loot ground and the twelve-enemy cap; two actual sword traces release one aggressive cloud each, and save/re-entry and honeycomb pickup are exact. Real gameplay captures confirmed wax nest, bees and collectible honeycomb, loaded wagons, and gem pendants. The merged shadow resource appends 60 bee frames while preserving all 858 already integrated caster tiles byte-for-byte, including the revised toad body. Focused headless/graphical: cargo scenery 99/129, hives 23/27, toad tongue 38/44, bee swarm 321/329, rat coats 17/18, gem pendants 2843/2861, all zero failures. Existing bestiary 395/395, wilderness 100/100 headless and 106/106 graphical (18,375/18,375 shadow-core and 53,230/53,230 clear ground pixels), wildlife pool 39/39 and enemy-spawner 87/87; 189 discovered tests, 182 headless-capable / seven graphical-only and 59 graphical registrations. Retained existing UI and all previous dungeon enemy tiers.

Affected paths: abbey4/expedition/wilderness_floor.gd, abbey4/tools/{wilderness_hives_test,wilderness_props_test,wilderness_encounter_test,test_inventory.json}, art/item_icons/honeycomb.png.import, art/wilderness_props/beehive*.png.import, documentation/{enemies,lighting,testing,update-log}.md.

## 2026-12-24T23:50:45+01:00

Giant toads settle after their native hop at a 102-world-unit attack range instead of lunging into melee. A 0.60-second planted windup, independently rasterized and depth-sorted mouth-anchored tongue, finite locked ray, first terrain/guard/body interception, 0.58-second retraction and exact per-actor save/re-entry retain normal combat damage and dodge rules. The scrubbed Studio motion and mouse-directed detached Test area reuse the ribbon and underside palette. Rebaked toad-only body pigment/material/palette, editable model, contact mask and occupied body shadow geometry; 820 unrelated shadow tiles remained byte-identical. The dynamic thin tongue receives the normal local light and casts into the outdoor solar union; night voxel casting remains body-only. Focused Godot checks 38/38 headless, 44/44 actual Mesa Compatibility; bestiary 325/325 and Entity Studio 153/153 headless. Reviewed final actual dungeon, wilderness and detached Studio captures. No shader changes.

Affected paths: abbey4/{abbey,painting,toad_tongue,enemy_kind,enemy_studio_rig,sprite_studio,sprite_test_area}.gd, abbey4/expedition/floor.gd, abbey4/tools/{toad_tongue_test,bake_enemy_masks}.gd, abbey4/art/{giant_toad_turn*,enemy_shadow_voxels.res}, asset_sources/beasts/{bake.py,README.md,giant_toad*}, documentation/enemies.md.

## 2026-12-24T23:49:00+01:00

Add versioned rare wild beehives attached to standing and fallen tree pigment, with model-native wax shading and solar projection; accurate native weapon trace contact, one hostile bee cloud and one honeycomb reward on a successful break. Hive records preserve host geometry, reserve the enemy cap, and persist the broken flag, spawned actor and loot through the encounter save. Honeycomb participates in normal stackable inventory and item icon rendering. Tests and final captures follow.

Affected paths: abbey4/expedition/{wilderness_hives,wilderness_layout,wilderness_floor,expedition}.gd, abbey4/{equipment_data,item_icons}.gd, documentation/{equipment,playable-demo,update-log}.md, tools/test_inventory.json.

## 2026-12-24T23:49:00+01:00

Add a native hostile bee swarm for wild hive release. Twenty-one individually banded-bodied, fluttering-wing bees are baked to 60 matched frames with real surface-voxel geometry, fixed cloud heading, and fractional shadow opacity. Shared bat pursuit accepts species contact data; bee stings use ordinary armor/guard/path/stun/God Mode and do not produce a fictional blood pool, meat or corpse loot. Register the separate atlas and spawn preview in the actual game and Sprite Studio, retaining bat behavior and excluding bees from ordinary wilderness compositions. 321/321 focused headless, 329/329 actual Compatibility graphical checks, existing bat 317/317 and complete bestiary 341/341 headless (before other agents' added variants).

Affected: abbey4/{abbey,bat_swarm,enemy_kind,enemy_studio_rig,sprite_test_area}.gd, abbey4/expedition/corpse_loot.gd, abbey4/art/{bee_swarm_turn*,enemy_shadow_voxels.res}, abbey4/tools/{bake_bee_swarm,bee_swarm_test,bestiary_integration_test,enemy_shadow_voxel_test}.gd, asset_sources/enemy_shadows/{bestiary_manifest.json,creature_tiles/bee_swarm.*}, documentation/{enemies,update-log}.md.

## 2026-12-24T23:48:31+01:00

Added all 108 native worn gem amulets (27 exact sampled polished stone pigments in each bronze, silver, gold and bare cord mounting) to the existing modular player chest. One core texel and a four-texel shaded setting follow the animated torso; direct profiles narrow to an edge, back poses hide it, and armor, hands and cape/cowl depth follow the established cross rule. Multiple worn renderable necklaces select the highest catalog value independent of accessory order, preserving cross-only results and all inventory art, prices and rules. Cassock decoration is replaced rather than duplicated. Compact fall/throw plates clip to the body, while skeleton assembly keeps its canonical cached part. Headless final 2,843/2,843 checks, original jewelry 1,832/1,832; Mesa Compatibility actual dungeon and noon wilderness 2,853/2,853 before the eight final independent skeleton cache assertions. Reviewed finished actual close gameplay views and matching native poses. No shader or inventory save-format changes.

Affected paths: abbey4/{jewelry_art,wardrobe}.gd, abbey4/tools/gem_pendant_test.gd, documentation/{jewelry,update-log}.md.

## 2026-12-24T23:46:06+01:00

Added native dark-grey, black and white Giant Rat pigments with original flesh/eyes and exact shared geometry, alpha, material, palette, hit masks and shadows. Detached Studio and Enemy Spawner load every coat. Versioned rat swarms roll individual coats at 50/30/15/5; wolf packs choose one dominant coat on the same hierarchy with a single different animal in one quarter of packs. Selection uses a separate RNG, keeping old active v2 seeds, HP, identity and scenery stable. Focused 17/17 headless and 18/18 graphical Mesa, actual unobscured mixed-swarm capture inspected; full bestiary 379/379 headless; 46,032 rat rolls and 2,982 wolf packs sampled.

Affected paths: abbey4/art/giant_rat_{grey,black,white}_turn*, abbey4/{enemy_kind,enemy_studio_rig}.gd, abbey4/expedition/wildlife_pool.gd, abbey4/tools/{bake_bestiary_previews,rat_coats_test}.gd, asset_sources/beasts/{README.md,rat_coats.py}, documentation/{enemies,update-log}.md.

## 2026-12-24T23:45:00+01:00

Version fresh wilderness encounters for grain cargo scenery and weighted pack coat rolls. Keep the 21 original version-three scenery choices exact for previously saved encounters; new encounters can roll grain piles, hay wagons and grain wagons, with cargo biased toward roads. Placement uses existing physical radii, capped six scenery records, and preserves each approach corridor. Expanded terrain test to cover the new asset registry, original placement version, all cargo variants in naturally generated road fixtures and production placement/shadows/save-resume.

Affected paths: abbey4/expedition/{expedition,wilderness_layout}.gd, abbey4/tools/{wilderness_props_test,test_inventory.json}, documentation/{playable-demo,update-log}.md.

## 2026-12-24T22:29:30+01:00

Added low, solid wilderness scenery to newly generated combat encounters: ten fallen tree species with hollow, torn ends and broken branches (eight headings each), intact and wrecked open ladder wagons (eight headings each), five irregular stumps and four large boulders. Native pigment/material atlases retain the existing pixel pitch; editable Blender sources and deterministic bakes preserve the 105 unique views. Seeded placement protects the original enemy and horse approach corridors and does not change legacy saved encounter geometry. Oriented collision capsules and the existing navigation solver use the physical ground footprints. Real sampled model surfaces feed the existing unioned sun shadow layer, while bounded night boxes append to the existing analytic table without changing its original bytes. Focused Godot checks 70/70 headless and 79/79 graphical (before three additional night-owner binding assertions); 108 versioned layouts sampled. Existing wilderness 100/100 headless, 106/106 graphical without optional preview captures, wildlife 39/39 and overnight 30/30. Reviewed the rendered forest, road and plains captures at the actual game pixel pitch. No shader changes.

Affected paths: abbey4/art/wilderness_props/, asset_sources/{fallen_trees,wilderness_wagons,wilderness_stumps_boulders}/, abbey4/expedition/{expedition,wilderness_floor,wilderness_layout,wilderness_props}.gd, abbey4/tools/{wilderness_props_test,wilderness_encounter_test}.gd, tools/test_inventory.json, documentation/{lighting,playable-demo,testing,update-log}.md.

## 2026-12-24T22:25:09+01:00

Authored five irregular tree stumps and four larger boulders as native orthographic physical meshes, with palette-reduced color and matching height/normal material maps, anchored footprint capsules and actual surface shadow samples. The editable Blender source, deterministic generator and nine-asset connected-silhouette/alpha/sample audit accompany the assets. Runtime integration and in-game validation are separate.

Affected paths: abbey4/art/wilderness_props/{stump_*,boulder_*}, asset_sources/wilderness_stumps_boulders/, documentation/update-log.md.

## 2026-12-24T22:16:35+01:00

Final combined wilderness and venom gauntlet verified at Godot 4.8 headless and actual Mesa Compatibility. Wildlife pool 39/39 headless, 44/44 graphical over 2,880 seed/terrain/heading combinations (12-rat maximum and preserved terrain counts); full wilderness 100/100 headless, 116/116 graphical, including 18,375/18,375 fully shaded tree-core cells, 53,230/53,230 correctly sunlit clear cells and exact real return/loot/re-entry. Snake venom and bubbles 28/28 headless, 32/32 graphical; original pigment restored exactly when inactive and material buffer unchanged. Prior poison flask 27/27, burn/tactics 305/305, overnight 30/30, bandit 98/98 and corrected parked horse 396/396. Independent live-physics review found all 12 rats move and attack with zero invalid positions; mixed bandits/dogs and wolves also clear. Final captures show natural irregular groups rather than ranks. 183 discovered tests, 176 headless-capable / seven graphical-only and 53 graphical registrations. Editor import clean; public/Windows verification is separate and not claimed. Existing dungeon tables and the older active encounter generation remain unaltered.

Affected paths: documentation/testing.md, documentation/update-log.md.

## 2026-12-24T22:13:52+01:00

Version new wilderness composition: seed-local saved random difficulty chooses one bear/dragon, two to five medium opponents (wolves, boars, snakes, poor bandits or brigands with dogs), or a larger group of weak rats, feral dogs/toads or bat clouds, at most twelve live actors. Terrain weights plausible themes, deterministic irregular footprint packing reserves every entry approach/foe location before scenery placement, bandit grade cap zero and encounter-local lower HP; no edits to dungeon distribution, previous active encounter version or existing loot economy. 2,880 generated seed/terrain/heading cases and 39/39 focused headless, initial 44/44 actual graphical, independent production AI stress all 12 rats move/strike with no obstructed positions; 100/100 legacy wilderness headless and 98/98 bandit plus 30/30 overnight integration. Expanded tree shadow fixture now parks unrelated pack sprites (exact 53,230/53,230 clear pixels; all core and root links still exact); actual retreat regression chooses a clear interior site out of loot priority range. Final combined graphical rerun follows.

Affected paths: abbey4/expedition/{wildlife_pool,wilderness_layout,expedition,floor,corpse_loot}.gd, abbey4/{abbey,bandit_enemy}.gd, tools/{wildlife_pool_test,wilderness_encounter_test,overnight_integration_test}.gd, tools/test_inventory.json, documentation/{enemies,playable-demo,update-log}.md.

## 2026-12-24T22:11:26+01:00

Added rising native green bubbles above exact poison liquid pixels and poisoned actors. Four snake species can now introduce player venom on genuine unblocked hits; protection is based on functional worn layers (100% unarmored, 5.2% normal plate and helmet). Six one-second raw pulses preserve original poison timings, save/resume, God Mode and rest; native pigment preserves materials and non-poison appearance. Focused snake venom audit 28/28 headless and 32/32 actual Mesa Compatibility; prior poison flask 27/27, burn/tactics 305/305, bestiary integration 325/325 headless.

Affected paths: abbey4/{abbey,painting,poison_status,poison_visuals}.gd, crest.gdshaderinc, expedition/{expedition,floor}.gd, tools/{snake_poison_test.gd,test_inventory.json}; documentation/combat.md, combustion-and-tactics.md, update-log.md.

## 2026-12-24T22:09:10+01:00

Correct one historical Windows CI fixture that still expected mounted horse poses to have no texture after the approved coat support. Assert the original brown mounted Art.COLOR and Art.FORE, exact east-facing idle frame/side, rider offset (-2,-18) and exact stirrup points (3,-2)/(3,-9) rather than the obsolete missing-field assumption. Focused parked horse audit 396/396 headless; no production artwork, horse behavior, or cache changes. Full Windows verification remains separate.

Affected paths: abbey4/tools/horse_grazing_test.gd; documentation/update-log.md.

## 2026-12-24T21:57:45+01:00

Integrated final wildlife/poison gauntlet. Combined canonical shadow atlas is 858 frames with 404 unrelated prior tiles byte-identical; existing species indices unchanged. Godot 4.8 editor import clean, integrated bestiary 325/325 headless and 359/359 Mesa Compatibility, actual spawner 79/79 headless and graphical (25 entries), Studio palette 153/153, shadow binding 33/33. Wolf pack 20/20 headless and 21/21 graphical; Poison Flask 27/27 and 31/31; bear 57/57 and 61/61; king cobra 23/23 and 26/26; folded dragons 249/249 and 345/345; snakes 114/114 and 67/67 scoped real renderer, woodland 51/51; existing throwables 44/44 and burn/tactics 305/305 headless. Six independent pre/post normal/burn pigment/material/lit PNGs byte-identical. Studio regression now tests zero visible membrane in idle and positive material-specific recoloring in full strike, preserving exact coverage/relief. All new creature IDs available in the existing debug spawner and Studio; ordinary encounter tables unchanged. 181 discovered checks, 174 headless-capable / seven graphical-only, 51 graphical registrations. Local Windows and remote CI not rerun by this cloud work.

Affected paths: abbey4/art/enemy_shadow_voxels.res, abbey4/tools/bake_snake_masks.gd, entity_studio_test.gd, test_inventory.json; documentation/testing.md, lighting.md, update-log.md; asset_sources/enemy_shadows/README.md.

## 2026-12-24T21:55:13+01:00

Both dragon species now gather wing fingers close to the torso and conceal the membrane in zero-area pleats. Drake has zero exposed membrane tags in every resting/action endpoint cell; the archived two-headed fan morph asserts all 80 membrane triangles are degenerate at fold one. Both retain identical fully open attacks (80 Amphisbaena directional cells and sampled full-flare Drake cells). Same-GPU paired old/new render preserved 1,136,372 approved Amphisbaena opaque texels outside changed geometry. Native atlas/material/mask coverage and exact voxel sources rebaked; max/median projection error 0.90/0.61 and 1.61/0.63 texels respectively. Focused headless dragon wings 249/249 and Drake native atlas 0 failures. Production graphical render audit runs independently.

Affected paths: abbey4/art/{amphisbaena,drake_turn}*, abbey4/tools/{bake_amphisbaena,shadow_archive_poses,extract_enemy_shadow_geometry,dragon_wings_test}.gd, asset_sources/workshop, asset_sources/enemy_shadows/creature_tiles, documentation/drake-assets.md, documentation/enemies.md, documentation/drake-native-preview.png.

## 2026-12-24T21:54:02+01:00

King Cobra final gameplay review: move the capture to the open central hall, with the player clear of the raised hood, and use the existing global-light control for a legible in-game reference. This changes only the test camera setup; no production renderer or gameplay changes. Repeated actual Mesa graphical run 26/26, full folded and both flared orientations visually reviewed.

Affected paths: abbey4/tools/king_cobra_test.gd, documentation/update-log.md.

## 2026-12-24T21:53:06+01:00

Bear upright double attack: re-authored 12 native Strike poses with planted hind feet and separate descending right/left paw contacts at frame 5 and 9. New transparent headroom 96×96, pivot (48,70), retains all 288 non-strike native pigment/material/palette poses exactly in world coordinates and all 36 non-strike 3D occupancy tiles byte-identically. The real AI/Studio share a 0.70s wind, 0.65s second-paw gap, two 14-raw-damage contacts with normal guard/armor/i-frames, and interruptible grounded recovery; persisted queued contact survives floor re-entry. Local Godot headless 57/57, llvmpipe Compatibility graphical 61/61, woodland art 50/50. Shared atlas packing is integrated separately with the other creature revisions.

Affected paths: abbey4/abbey.gd, painting.gd, enemy_kind.gd, enemy_studio_rig.gd, sprite_test_area.gd, expedition/floor.gd, art/bear_turn*, tools/bear_double_attack_test.gd, woodland_beast_art_test.gd, test_inventory.json; asset_sources/woodland_beasts/; documentation/enemies.md.

## 2026-12-24T21:52:50+01:00

Independent wolf-pack gauntlet review: cache legal ring waypoints for 0.20 seconds, align finite wolf-only alert sharing with local pack radius, reject a dead common target and preserve the last bite interval through a temporary singleton split. Independent split/reform falsifier preserves the exact original deadline. Final focused headless 20/20: four distinct attackers in six seconds, no overlapping windups, terrain clearance, real shield contact, actual seeded-floor alerts, split/reform, dead and stunned lead handling. Register pack and king cobra graphics audits and appended cobra shadow metadata; combined global atlas to be packed with all final geometry.

Affected paths: abbey4/wolf_pack.gd, abbey4/expedition/floor.gd, abbey4/tools/wolf_pack_test.gd, abbey4/tools/test_inventory.json, asset_sources/enemy_shadows/bestiary_manifest.json, documentation/enemies.md.

## 2026-12-24T21:51:50+01:00

King Cobra native variant: expand the actual cervical rings into a distinct hood during the shared upright bite (6.45→17.98→6.45 native texels), retain the revised long ground-hugging tail and unchanged contact timeline; add muted patterned scales, all eight headings, registered color/normal/palette, exact hit mask, and native idle thumbnail. Independent creature/Studio identity uses ordinary bite damage and existing save registration; ordinary natural spawn tables unchanged. 400-frame bake, exact lossless packing; zero detached texels. Focused test passed 23/23 headless, 26/26 real Mesa OpenGL, including actual windup/contact, Studio action and exact flared shadow binding. New 50 canonical shadow tiles verified append locally with all 808 existing tiles identical; combined runtime atlas integrated separately.

Affected paths: abbey4/art/king_cobra_turn*, abbey4/enemy_kind.gd, abbey4/enemy_studio_rig.gd, abbey4/tools/king_cobra_test.gd*, asset_sources/snakes/{bake_cobra.py,KING_COBRA.md,king_cobra*,audit_king_cobra.json}, asset_sources/enemy_shadows/creature_tiles/king_cobra.*, documentation/enemies.md, documentation/update-log.md.

## 2026-12-24T21:51:48+01:00

Added the collectible and throwable Poison Flask with native green equipment/held/airborne art, existing R/HUD/stack/spawner and saved projectile route. Green liquid uses exact deterministic water puddle shapes, shadowed/reflected material, wet footsteps and wall-clipped contact, with up to eight persistent splash records. Enemy-only poison refreshes a six-second clock, ticks once per second at 0.20 monster HP or 3 human-scale HP without armor/guard wear, retains exact pulse phase, coexists with burning, and uses the existing death/loot hook. Green silhouette tint changes pigment only, preserving all paired material pixels and inactive actor/background pigment. Real Game Demo save/re-entry passed; final Godot 4.8 headless 27/27 and llvmpipe Compatibility graphical 31/31, existing throwables 44/44 and combustion/tactics 305/305 headless. Graphical capture verified actual grey wolf green tint with adjacent unaffected wolf and item HUD; Windows hardware verification remains separate.

Affected paths: abbey4/abbey.gd, poison_status.gd, throwables.gd, equipment_data.gd, item_icons.gd, wardrobe.gd, ink.gdshader, painting.gd, expedition/floor.gd, tools/poison_flask_test.gd, tools/test_inventory.json; documentation/combat.md, equipment.md, combustion-and-tactics.md, update-log.md.

## 2026-12-24T21:50:30+01:00

Research-inspired wolf pack coordination: local shared pursuit target, safe ring and tangential approaches, alternating ordinary bite permissions with no overlapping committed windups, death/stun reallocation and finite expedition group alert. All four fur variants cooperate; dogs and lone wolves retain ordinary AI. Six simulated seconds began with a packed single-sided group, produced eight native windups among all four wolves, and maintained terrain clearance. Focused 18/18 headless on actual Godot 4.8, preliminary 15/15 graphical in Mesa Compatibility before adding seeded expedition assertions. No spawn distribution or global lighting change. Sources and game adaptation described in enemies.md.

Affected paths: abbey4/wolf_pack.gd, abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/tools/wolf_pack_test.gd; documentation/enemies.md.

## 2026-12-24T21:50:25+01:00

Lengthen the Giant, Two-Legged and Winged Snake posterior by approximately 40% centreline arc length using eighteen extra native model rings and longer independent slither waves. Preserve the body pivot, front reach, original neck rise, head/leg geometry and fully flared wing geometry. The winged model now geometrically tucks the membrane beneath folded spars following the upper flank; all closed Idle/Walk and first/final Strike views have zero visible membrane texels. Rebuild all 1,200 native color, material and categorical poses, exact trimmed cells and masks, compact spawner previews, editable sources and canonical shadow tiles. Original 4-unit shadow grid remains sufficient; shadow integration will pack the new matching tiles at their existing indices. Native audit passed 114/114 and lossless packed atlas checks passed for all three families.

Affected paths: abbey4/art/{giant_snake,two_legged_snake,winged_snake}_turn*, abbey4/tools/snake_art_test.gd, asset_sources/snakes/, asset_sources/enemy_shadows/creature_tiles/{giant_snake,two_legged_snake,winged_snake}.*, documentation/enemies.md, documentation/update-log.md.

## 2026-12-24T21:50:12+01:00

Corrected the boar's downward-looking ivory wedges into continuous lower-canine hooks: mandible-attached, outward and forward at the root, rising and curling back above the muzzle. Updated the editable model and all 384 native directed poses, exact registered material/palette/weapon masks, compact Idle bank, source shadow geometry (same 48 frame count/index), and added scoped rebuild flags. A raster A/B changed 11,503 pigment pixels exclusively within the old/new ivory tusk masks; all other body pixels were identical. The scoped shadow repack checked all 760 unrelated caster tiles byte-for-byte. The new imported art check requires two continuously visible ivory shapes spanning at least five native rows in all 304 upright poses. Final headless woodland art 51/51 and actual integrated bestiary headless 307/307; graphical audit runs separately.

Affected paths: asset_sources/woodland_beasts/Boar.blend, bake.py, README.md, boar source sheets/audit/shadow bytes; abbey4/art/boar_turn*; tools/bake_enemy_masks.gd, bake_bestiary_previews.gd and woodland_beast_art_test.gd.

## 2026-12-24T17:43:29+01:00

Correct the frozen wardrobe regression for the already accepted south-facing shoulder geometry correction from 21eeab28f7ddb5fa0bf0f810da3f9ea7cf066b84. Clean 012ea2d reproduced twelve failures, exactly six south poses in both shading treatments; temporarily disabling only the south pauldron mirror and one axilla texel restored all 491 original checks. Preserve the original frozen A/B fixture unchanged, and add an exact supplementary six-row south-only fixture with pose identity checks, preserved crest digests and recorded provenance. Final 498/498 headless; no production art, geometry, material, cache or gameplay changes.

Affected paths: abbey4/tools/wardrobe_review_test.gd, wardrobe_approved_south.json; documentation/update-log.md.

## 2026-12-24T17:42:10+01:00

Dungeon camp regression fixture: bounded transition waits count 240 process frames under the verifier's fixed 60 FPS simulation instead of four seconds of wall time; slower software rendering cannot prematurely fail re-entry or the following rollback check. All transition and blackout assertions unchanged; no production mechanics changed. Two repeated headless runs passed 55/55. Remote graphical rerun remains separate.

Affected paths: abbey4/tools/dungeon_camp_test.gd.

## 2026-12-24T17:41:58+01:00

Final bestiary visual gauntlet: refined bat-only true-geometry shadow opacity after an actual bright-point-source closeup, replaced dense grazing disagreements with exact independent 3D voxel-box checks (all 122 actual GPU checks pass; no substantive mismatch), normal lighting 18/18 file hashes identical to 012ea2d. Integrated bestiary 307/307 headless and 341/341 graphical, enemy spawner 73/73 in both modes, EQ 146/146, Studio 147/147 headless, exact old-caster shadow binding 33/33. Native wolf/dog 36/36, snake 100/100, woodland 50/50, folded dragons 248/248 headless and 344/344 graphical, swarm 317/317 headless and 325/325 graphical, Cynocephalus real Studio 18/18 + height 10/10, warning 14/14 headless and 29/29 graphical. Registered 177 discovered tests, 170 headless-capable / seven graphical-only and 47 production graphical registrations. The final screenshots use the genuine Game Demo/Studio renderer, including swarming, toad hop and snake raise. Existing generated encounter distribution is not changed.

Affected paths: abbey4/abbey.gd, lantern_visibility.gdshaderinc, touch_sense.gd, tools/bestiary_integration_test.gd, enemy_shadow_voxel_test.gd, test_inventory.json; documentation/enemies.md, lighting.md, testing.md, asset_sources/enemy_shadows/README.md.

## 2026-12-24T17:32:50+01:00

Baked the complete 808-pose, 768×2448 shape-voxel registry; old Penitent/Cantor 180 poses byte-identical while both dragon blocks replaced at their exact original indexes. Generated all 17 exact-alpha contact masks and compact native spawner Idle banks, including deduplicated swarm headings. Fixed loaded metadata typed-array assignment, made toad land before new attack/idle in AI and Studio, aligned moving animal facing with actual navigated tangent, and used real shield extents for swarm front contact. Actual integrated bestiary headless 290/290 covers full wind, front/rear shield, low/flying native player sword contact/death, per-family shape slots and all variants; visual spawner 73/73 and EQ 146/146. Updated former immediate-toad-attack Studio test for intentional landing queue. Extended actual GPU ray oracle to all new geometry families; graphical runs follow.

Affected paths: abbey4/abbey.gd, bat_swarm.gd, enemy_kind.gd, enemy_spawn_cell.gd, expedition/floor.gd, sprite_test_area.gd, art/enemy_shadow_voxels.res, art/*_turn_preview.res, newly generated contact masks and imported texture metadata, tools/bestiary_integration_test.gd, enemy_shadow_voxel_test.gd, entity_studio_test.gd and registered test UIDs.

## 2026-12-24T17:31:02+01:00

Added the requested subtle bottom-center nightvision warning, exact text 'You need a light source to explore deeper.' using the native menu font with a five-second opacity pulse. Samples the existing GPU exposure cell (no readback), vanishes completely near a normal light, does not overlap loot slots, and leaves true lit rendering identical. Actual darkness navigation regression 14/14 headless, 29/29 Intel GL, 1,804 native glyph pixels and verified smooth pulse range.

Affected paths: abbey4/touch_sense.gd, touch_warning.gdshader, tools/darkness_navigation_test.gd; documentation/lighting.md.

## 2026-12-24T17:26:00+01:00

Aligned the compiled game and Sprite Studio profiles with the final native model's bite/contact pose, real pigment ramps and hop gait. Deduplicated repeated bat-cloud heading rectangles in the compact Idle bank, preserving the exact native crop and physical pivot. Palette controls expose only the authored material categories per creature.

Affected paths: abbey4/enemy_kind.gd, enemy_studio_rig.gd, tools/bake_bestiary_previews.gd.

## 2026-12-24T17:25:11+01:00

Final bear silhouette refinement following peer review: rounded, wider face and ears; broad shoulder mass and thicker plantigrade limbs/paws; attached small claw tips retained in material mask. All 384 bear pose/finish/palette cells and 48 canonical shadow tiles regenerated. The boar assets and boar geometry definitions remain unchanged.

## 2026-12-24T17:25:02+01:00

Created production 8-heading Giant Snake, Two-Legged Snake and Winged Snake art with actual animated editable swept-body meshes, 50 poses/400 directional frames each, low slither, chest-height rising telegraph, articulated bite, recoil, fall, grounded front legs and folded/flaring wing membranes. Generated native pigment/material/palette planes and exact compressed alpha contact masks; losslessly packed 2-texel padding and native anchors, reducing padded atlas texels by about 80%. Exact posed source triangle shadow tile streams delivered to integration, not a circle proxy. All 1,200 poses alpha registered; native projected-bounds errors below 2.41 texels; all 400 frames per species reconstructed exactly from trim across all three pages. Internally iterated anatomy, wing visibility, shading and clipping; independent critic PASS; actual arena painting imported asset audit 100/100. Registry and combat behavior belong to the separate integration work.

Affected paths: abbey4/art/{giant_snake,two_legged_snake,winged_snake}_turn assets, abbey4/tools/bake_snake_masks.gd, abbey4/tools/snake_art_test.gd, asset_sources/snakes/*, documentation/asset-pipeline.md, documentation/update-log.md.

## 2026-12-24T17:23:06+01:00

Integrated bat swarm behavior without fictional solid-body pushback, canonical family geometry/material sharing for canine variants, and comprehensive actual arena and detached Studio checks. Added exact little-endian voxel tile manifest and old-caster equality guard; production mask/preview and shadow-resource packing follows after final character revisions. Existing health, armor, warding, collision and committed-contact systems retained.

Affected paths: abbey4/abbey.gd, painting.gd, tools/bestiary_integration_test.gd, append_bestiary_shadows.gd; asset_sources/enemy_shadows/bestiary_manifest.json and creature_tiles.

## 2026-12-24T17:22:05+01:00

Created original native Wolf (grey, brown, black, white) and smaller short-haired Dog (grey, brown, black, white, blond) from editable articulated meshes. Each fixed pigment variant has 352 native directional frames, with matching specular and tagged Fur/Eyes/Teeth palette data; five clips cover idle, anatomical walk, wound-up bite, recoil, fall. Mature wolf chest and skull widened after independent review; eye geometry corrected in front/side and rear occlusion, five detached dog tail-tip pixels corrected after full-pose connectivity audit. Generated per-family 44 actual posed mesh-voxel shadow columns and bounds for the common runtime resource. Corrected Cynocephalus southeast/southwest and northeast/northwest head masters while keeping cardinal heads, native scale and exact five-texel crown difference. Native canine 36/36 (3,168 paired frames), actual graphical Studio 18/18 and height 10/10; combined gameplay registration is owned by runtime integrator.

Affected paths: asset_sources/canine, abbey4/art/{wolf,dog}*_turn*, abbey4/cynocephalus_art.gd, abbey4/tools/{canine_asset_test,cynocephalus_studio_test}.gd, documentation/{asset-pipeline,cynocephalus-studio}.md.

## 2026-12-24T17:21:56+01:00

Drake gathers its articulated wing fingers/membranes in a new editable morph during idle, walk and recoil, and flares progressively before the existing contact moment before folding during recovery. Amphisbaena tucks its wings with its original rig and preserves all sixteen source directions. Rebuilt native color/material/palette, integer pivots and contact masks, and exported exact matching per-pose 48x48 RGBA voxel tiles for shared registry integration; the old original models remain available. Projection checks dragon max/median 0.97/0.61, Drake 1.61/0.67 native pixels. Actual Dungeon Demo regression 248/248 headless and 344/344 Intel GL, including runtime pose/heading/shadow binding and color/material/alpha contact coverage; existing Drake atlas regression passed. The two-headed hinge is shared between the archived native renderer and geometry extractor. No attack mechanics, timing or creature scales changed.

Affected paths: abbey4/art/{amphisbaena*,drake_turn*}, abbey4/tools/{bake_amphisbaena.gd,bake_enemy_masks.gd,dragon_wings_test.gd,extract_enemy_shadow_geometry.gd,shadow_archive_poses.gd}; asset_sources/workshop/{Drake Animated.blend,drake_animated.py,drake_export.py}, asset_sources/assets/drake_animated.glb, asset_sources/enemy_shadows/{bake_voxels.py,README.md}; documentation/{enemies.md,drake-assets.md,drake-native-preview.png}.

## 2026-12-24T17:18:44+01:00

Prepared additive bestiary runtime integration on isolated gauntlet branch: native profiles, actual bite/gore contact phases, hopping toad locomotion, palette-aware detached Studio test actions, lazy visual spawner thumbnails, per-family shape bindings, deterministic save IDs and scalable audit coverage. Existing generation pools intentionally unchanged pending placement design; every new creature will be explicitly spawnable in both demos. Native asset and voxel imports, real render and combat checks follow before merge to main.

Affected paths: abbey4/abbey.gd, enemy_kind.gd, enemy_spawn_cell.gd, enemy_studio_rig.gd, expedition/floor.gd, painting.gd, sprite_test_area.gd, tuning.gd, tools/append_bestiary_shadows.gd, bake_bestiary_previews.gd, bake_enemy_masks.gd, enemy_shadow_binding_test.gd, enemy_spawner_test.gd, equipment_preview_test.gd.

## 2026-12-24T17:17:34+01:00

Native woodland beast art: editable, procedural brown bear and wild boar with 384 poses each at two-world-unit texel pitch, matching finish, exact anatomy palette mask, and canonical per-frame conservative shadow tiles. Refined visible paw, head and ear proportions, boar tusks and bristling ridge after eight-direction and motion-sheet review. Source and regeneration: asset_sources/woodland_beasts/README.md. Runtime registration and scene QA are in integration.

## 2026-12-24T17:16:47+01:00

Generated giant rat and giant toad native eight-heading art: 304 registered frames per beast (Idle, Walk, Strike, Recoil and Fall), editable Blender source, independent pigment/material/palette maps, and canonical geometry shadow tiles. Rat uses a low four-foot gait and articulated scaly tail; toad crouches, hops and lands, with tongue contact at the middle Strike frame. Reviewed directional contact sheets and refined rounded rat ears and muscular toad hind limbs. Every bake frame passed alpha registration and padding assertions; runtime registration and actual scene-lit verification belong to the integrated enemy pass.

Affected paths: asset_sources/beasts/, abbey4/art/giant_rat_turn*, abbey4/art/giant_toad_turn*, documentation/update-log.md.

## 2026-12-24T17:08:24+01:00

Integrated playtest-feedback gauntlet verified: 18/18 exact SHA-256 normal-light PNGs across day/night, distant and near fires, repeated night, and blood reflection on real Intel Compatibility. New intentional two-tone view 25/25 graphical and 11/11 headless; flask 66/66 graphical and 44/44 headless (late image delta 0.61% of full, final 0); bonfire/C and loot 58/58 graphical and 55/55 headless; field camp 125/125 and cauldron 40/40 graphical, 32/32 headless; skeleton balance 62/62, skeleton expedition 70/70, surface route cache 14/14 and 25/25 surface party. Expedition smoke and fresh-process resume both pass after fixing legacy fixed-strength attack test for current bandit weapons. Previous remote Compatibility passed; Windows had stale 6-enemy thumbnail assertion corrected and retested. Registered all 171 tests, 164 headless-capable / seven graphical-only, 43 production graphical registrations. Final source import exit 0. Major restructuring remains unapproved and unchanged.

Affected paths: abbey4/tools/expedition.gd, lighting_optimization_audit.gd, test_inventory.json, darkness_navigation_test.gd.uid, surface_party_target_cache_test.gd.uid; abbey4/touch_sense.gd.uid, touch_sense.gdshader.uid, touch_sense_probe.gdshader.uid; documentation/lighting.md, testing.md, update-log.md.

## 2026-12-24T17:04:26+01:00

Reworked the camp follower window into native-pitch per-person portraits and skill buttons, with a fixed Skills/Affinity tab bar, neutral saved recruitment affinity and five-point colored meter/tooltips. Healing displays exact player/follower thumbnails; healthy followers stay visibly disabled with Fully healthy hover. Each assignment is owned by its actual follower and revalidated at sleep; prior transactional rollback, player recovery care and the symmetrical right-hand inventory grid remain intact. Visual audit corrected long-name wrapping, compact card height, balanced grid margins, distinct affinity ticks and dungeon HUD clearance. Field camp native Compatibility 125/125, with explicit per-owner, hover, tab anchor, full eight-person roster, and caption/meter geometry assertions.

Affected paths: abbey4/camp_follower_card.gd, surface_camp.gd, expedition/camp_rules.gd, expedition/follower_roster.gd, expedition/expedition.gd, tools/camp_actions_test.gd, tools/camp_cauldron_test.gd; documentation/world-travel-camp.md.

## 2026-12-24T17:03:44+01:00

Dungeon no-light contact vision replaces the fictitious candle with a local native two-tone chalk impression, keeps physical light sources and visibility authoritative through a one-cell GPU probe, preserves ordinary tactile fixture ignition, and leaves combat/movement normal. Actual Game Demo audit passed 11/11 headless and 25/25 Intel graphical; exact 58,506-pixel binary oval, unchanged normal fixture/equipped torch frames, real skylight, wall occlusion and other sources.

Affected paths: abbey4/expedition/floor.gd, expedition.gd, lantern.gdshader, touch_sense.gd, touch_sense.gdshader, touch_sense_probe.gdshader, tools/expedition.gd, tools/darkness_navigation_test.gd; documentation/lighting.md, playable-demo.md.

## 2026-12-24T17:00:53+01:00

Refined throwable HUD cells to Equipment scale, replaced circular fire disks with seeded asymmetrical charred lobes and sparse tongues, orange embers/smoke, shared pigment/material dither fades and independent source fade. Water Flask now scatters four to six differently sized actual dungeon puddles using shared Weathering rows and a dedicated live wet-material tag, preserving reflected light, real wet-footstep ripples, and exact wall/corner clipping. Saved seeds reconstruct the same splash, throw trajectory/spent units, 12-second hazard and burn status are unchanged. Added focused actual native/graphical checks and a capture-only lighting parity mode. Strict base A/B: 18/18 exact images and 16,588,800 unchanged RGBA pixels.

Affected paths: abbey4/throwables.gd, weathering.gd, abbey.gd, overlay.gd, lantern.gdshader, tools/throwables_test.gd, tools/lighting_optimization_audit.gd, documentation/combat.md, documentation/lighting.md.

## 2026-12-24T16:56:21+01:00

Previous optimization-pass remote Compatibility workflow completed successfully. Windows CI reported an outdated six-thumbnail assertion after Skeleton Warrior expanded the catalog; corrected it to require the exact seven supported enemy IDs (not just a count). Equipment preview 146/146 and real enemy-spawner audit 31/31 pass headlessly. No production spawner behavior changed.

Affected paths: abbey4/tools/equipment_preview_test.gd.

## 2026-12-24T16:53:37+01:00

Reduced skeleton base health from 4.5 to 3.25 (-27.8%) in both modular expedition and legacy Dungeon Demo variants, retaining the existing depth multiplier, reanimation, art, shields, armor mitigation/wear, and attacks. Actual Floor 5 native sword-body hits with full-start weapon condition: bare and helmet skeleton 7 to 5, rare full-plate skeleton 13 to 9, small demon 4 and dragon 10 unchanged. Mace 5 to 4, spear 3 unchanged at this depth. Optional per-skeleton saved cap migrates old wounds proportionally once and preserves dead actors, gear and claims. Focused actual Floor 4-6/attack/save/spawn regression 62/62; existing skeleton expedition 70/70, fixed warrior 35/35, enemy tiers 131/131, floor persistence 49/49. Independent critic passed; no art or shadow changes.

Affected paths: abbey4/enemy_kind.gd, abbey4/skeleton_enemy.gd, abbey4/expedition/floor.gd, abbey4/tools/skeleton_balance_test.gd and UID, documentation/enemies.md, documentation/dungeon-progression.md, documentation/update-log.md.

## 2026-12-24T16:52:36+01:00

Optimized stationary surface-companion raw trail sampling only: reuse exact arc-length targets when the leader polyline, roster count and horse lead gap remain unchanged, while validity, mounted detour and pose checks still run every frame. Alternating full eight-member updates 507.80→128.24 ms (2,000 frames on foot) and 535.15→176.86 ms mounted. All 20 baseline A/B exact assertions, 14 target-cache regression checks, actual Surface Party 25/25 and Horse 70/70 passed. No moving speedup claimed, no visual or geometry changes, no larger batch-walk or background architecture implemented. Affected paths: abbey4/surface_party.gd, abbey4/tools/surface_party_target_cache_test.gd, documentation/world-travel-camp.md, documentation/update-log.md.

## 2026-12-24T16:51:43+01:00

Updated the pre-existing corpse-loot audit to expect no C prompt at a lit Alert hearth. The dedicated dungeon camp audit verifies the positive Calm hint and the exact nearby-loot preference. Corpse-loot, Controls (37 checks), and action-hint headless regressions pass.

Affected paths: abbey4/tools/corpse_loot_test.gd.

## 2026-12-24T16:50:40+01:00

Separated Alert-floor bonfire ignition (Left Ctrl with a working equipped light) from resting (C near a lit hearth only when Calm). A lit hearth cannot block Ctrl loot or conceal a reachable loot preview. No threat warning on ignition, no unlocked anchor until clearance, and no new popup. Actual input, saved fire, no-light rejection, and co-located loot checks pass in the 55-check headless dungeon camp audit. Graphical 56-check initial ignition/camp audit passed; final integrated graphical check follows.

Affected paths: abbey4/expedition/expedition.gd, abbey4/tools/dungeon_camp_test.gd, documentation/playable-demo.md, documentation/world-travel-camp.md.

## 2026-12-24T16:42:43+01:00

Final integrated Godot import and lighting image gate passed: 18/18 decoded RGBA files, 16,588,800 pixels, zero differences against original e61a03a. Outdoor night 13/13 and real graphical combat latency 40/40; corrected the former recreation-based Equipment regression to require retained cells plus true authoritative armor wear and tooltip, then also passed the headless 40/40. Registered new audit script UIDs. Documented final verification and approval-only architectural candidates.

Affected paths: abbey4/tools/combat_latency_test.gd, lighting_optimization_audit.gd.uid, lighting_image_diff.gd.uid; documentation/performance-gauntlet.md.

## 2026-12-24T16:38:06+01:00

Registered four new performance regressions and the real graphical UI audit (168 discovered, 161 headless-capable, 7 graphical-only; 41 graphical registrations). Integrated 513 contact, 18 native cache, 49 floor, 25 UI and 50 follower checks passed; actual Intel UI and surface-party 25/25 each. Added consolidated performance measurements, scope limitations and larger architecture proposals awaiting owner approval.

Affected paths: abbey4/tools/test_inventory.json, world_cpu_probe.gd.uid; documentation/README.md, testing.md, performance-gauntlet.md.

## 2026-12-24T16:36:21+01:00

Conservative lighting visibility work reduction: omit irrelevant flat-renderer source scans in perspective, stop the flat scan at its first positive result, and reject rocks strictly outside the finite ray plus maximum 24-unit penumbra. No output formulas or light/geometry/material registration changed. Final deterministic production GL captures match all 18 native buffers exactly (16,588,800 pixels, zero differences), including reflected blood, daylight roof, and dense nearby fire scenes. Arena 16/16, roof 689/689, wet 24/24, throwables 38/38, wilderness 116/116, enemy shadows 15/15. Quieter observed median near-fire frames 27.842 to 19.450 ms; concurrent-work repeats noisy and reported as such. Broad screenshots identify pointer, random spill and upstream animated material differences separately rather than presenting them as exact. Added reusable exact RGBA capture/comparison tools and documented the larger unimplemented spatial-index proposal.

Affected paths: abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/tools/lighting_optimization_audit.gd, abbey4/tools/lighting_image_diff.gd, documentation/lighting.md, documentation/update-log.md.

## 2026-12-24T16:27:55+01:00

Avoided eager navigation grid construction for absent expedition enemies and disabled debug exit routes, while prewarming the exact radius of each live spawned enemy, preserving follower navigation and all previous collision/prop/save semantics. Repeated warm seed-42 entry medians on the Windows development PC: floor 1 396.35 to 59.25 ms; floor 5 206.26 to 100.40 ms. Deep/boss floors still require their existing radii, with no speedup claimed. Focused floor persistence performance 49/49 (including actual legacy migration and cleared-floor/admin/follower cases), existing floor loading and seven-family prop-runtime zero failures, boss 27/27, irregular generation 693/693, store 13/13, follower party 50/50 after correcting the verified stale standing-versus-seated test expectation. The current synchronous atomic compact save remains authoritative; documented measured options for future redesign without implementing them.

Affected paths: abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/tools/floor_persistence_performance_test.gd, abbey4/tools/follower_party_test.gd, documentation/playable-demo.md, documentation/floor-performance.md.

## 2026-12-24T16:25:57+01:00

Optimized noncombat world CPU work without changing behavior or native pixels: fixed road sample offsets, hoisted exact day/night grade and terrain loop invariants, conservative distant settlement pair and throwable mask rejection. Same-process alternating baseline A/B showed 44% road-query, 56% native field-camp ground, 44–64% wilderness ground, 30% resident AI and 58% dense puddle-query reductions, with full outputs identical. Actual Surface Travel, Wilderness 100/100, Settlement 28/28, Horse 70/70, Throwables 34/34 passed. Authored world geometry caching/preloading remains a proposal, not implemented. See documentation/world-cpu-audit.md for timing, scope and limitations.

Affected paths: abbey4/world_region.gd, abbey4/outdoor_light.gd, abbey4/surface_camp.gd, abbey4/expedition/wilderness_art.gd, abbey4/settlement_population.gd, abbey4/throwables.gd, abbey4/tools/world_cpu_probe.gd, documentation/world-cpu-audit.md, documentation/update-log.md.

## 2026-12-24T16:25:34+01:00

Measured production UI paths and optimized persistent inventory slot reuse, unchanged technical tooltip/quantity work, indexed hover geometry, static spawner membership, and in-place Armorer stock updates. Preserved physical item identity, read-only camp selection, snapped drops, and saved purchases. Final headless real-entry profiler 25/25: heavy refresh 93.66 to 12.08 ms average; heavy hover 0.567 to 0.057 ms; spawner opens 203.64 to 7.45 ms; stock refresh 0.89 ms rather than rebuilding the 35 ms dialog. Exact geometry, pixels and text checks passed. Larger virtualization and asynchronous cold Studio preparation remain proposals.

Affected paths: abbey4/equipment.gd, equipment_data.gd, camp_follower_inventory.gd, expedition/expedition.gd, tools/ui_performance_test.gd; documentation/equipment.md.

## 2026-12-24T16:23:54+01:00

Fixed a real bandit contact regression: publish named world-space aim/settle inputs from Wardrobe rather than indexing its private changing cache key. Repaired stale mounted-lantern expiry test to derive its tiny remaining fill from the real cycle, corrected the skeleton renderer audit indentation, and allowed the deferred Equipment cell refresh between two distinct drag gestures. Verified headless mounted lantern 0 failures and bandit 98/98; actual Intel Compatibility bandit 69/69, skeleton render 280/280 and loot sweep/drop 48/48. No lighting equations or art altered.

Affected paths: abbey4/wardrobe.gd, painting.gd, tools/mounted_lantern_test.gd, tools/skeleton_warrior_render_test.gd, tools/loot_drag_drop_test.gd.

## 2026-12-24T16:22:59+01:00

Measured native sprite/cache CPU reductions: immutable signature bytes cached until actual appearance/material changes; structural outdoor rig shadow keys avoid decimal string allocations; surface resident/party caches store native nearest pixels and map knight reuses its native texture. Removed unused doubled crest GPU resource while retaining diagnostic image. Exact pixel/material/depth/anchor audit 18/18; actual settlement 28/28, surface party 25/25, AtEase 65/65 headless. Paired timings and cold-pose caveat in asset-pipeline.md; no gameplay timing or shared cache cap changes.

Affected paths: abbey4/wardrobe.gd, painting.gd, settlement_population.gd, surface_party.gd, travel_view.gd, tools/native_pose_cache_test.gd, tools/settlement_population_test.gd, tools/at_ease_runtime_test.gd; documentation/asset-pipeline.md, documentation/update-log.md.

## 2026-12-24T16:22:13+01:00

Optimized player sword/straight-thrust native contact queries with conservative occupied bounds and packed mask bytes; retained physical pixel centers, body/tip and inner precedence, torch nearest-rank and point, and unchanged head-sweep logic. Exact paired 513/513 audit of 1,050 contacts measured legacy p50 11.344 ms versus optimized 0.880 ms; actual 12-target sword trace+damage median improved 16.110 to 10.670 ms. Existing follower and shared wardrobe caches remain bounded and intact. Actual current follower baseline: warm contact 0.845ms median; synchronized eight-knight actual floor attack p95 19.40ms under shared CPU load.

Affected paths: abbey4/painting.gd, abbey4/tools/player_trace_profile_test.gd, documentation/combat.md.

## 2026-12-24T16:12:17+01:00

Registered fatigue, modular skeleton expedition and throwable graphical regressions, bringing automatic discovery to 164 scripts (157 headless-capable, 7 graphical-only; 40 graphical registrations). Audited the final integrated application: throwable 38/38 and fatigue 373/373 on actual Intel Compatibility, enemy tier 131/131, skeleton expedition 70/70, camp 94/94. Combined throw and fatigue clip cache keys are distinct; new tier skeleton and canine gear initialization retained together.

Affected paths: abbey4/tools/test_inventory.json, enemy_tiers_test.gd.uid, throwables_test.gd.uid; documentation/testing.md.

## 2026-12-24T16:09:11+01:00

Implemented Water Flask and Fire Flash with saved accessory stacks, remappable R, native two-handed-direction throw poses, parabolic swept wall collision, half/quarter clipped puddle/fire mask, native airborne flask and brief impact fragments, separate bonfire-power lights, real wetness and burn status, and saved projectile/zone records. Focused 34/34 headless after final fixes; 37/37 graphical at previous pass (before extra migration check and transient impact fragments). Burn/Tactics 305/305, Camp Actions 86/86. Actual expedition re-entry restores spent count and exact zone. Affected paths: abbey4/abbey.gd, throwables.gd, wardrobe.gd, painting.gd, paving.gd, overlay.gd, lantern.gdshader, equipment_data.gd, input_bindings.gd, sprite_studio.gd, expedition/floor.gd, expedition/follower_party.gd, expedition/camp_rules.gd, tools/throwables_test.gd, tools/camp_actions_test.gd, tools/controls.gd, tools/studio_combat.gd, documentation/combat.md, documentation/equipment.md, documentation/world-travel-camp.md, documentation/update-log.md.

## 2026-12-24T16:04:05+01:00

Stamina now slows only windup and recovery below half a bar, reaching 32% rate at zero without making any stamina action unavailable. Preserved active hit and bash displacement speed, jump flight physics, shield barrier/ordinary guard, God mode and existing equipment restrictions. Added modular grounded jump pre-load and landing braces across eight directions; fatigue-aware input and mount/loadout protections. Updated previous low-stamina bash fixture and added focused timing/pose/input checks. Headless fatigue audit 370/370 and actual Intel Compatibility 373/373; shield bash 1384/1384, God mode 26/26, spear/mace live 186/186, weapon expansion 2180/2180, horse 70/70, continuous aim 12936/12936.

Affected paths: abbey4/abbey.gd, painting.gd, iron_rig.gd, wardrobe.gd, expedition/wilderness_floor.gd, tools/stamina_fatigue_test.gd, tools/shield_bash_test.gd, documentation/combat.md.

## 2026-12-24T16:03:27+01:00

Added independently randomized modular skeletons for tier-versioned middle dungeon floors and expedition debug spawns. Poor gear, actual sword/helmet/shield selection, condition and armor protection, hostile reanimation on approach, exact equipped loot, bone-specific articulated shadows. Rare existing deep explorer remains now render a native collapsed skeletal warrior with deterministic richer jewelry/gold. Legacy fixed-atlas dungeon/demo sources remain unchanged. Focused actual expedition audit 70/70 headless and 72/72 Compatibility.

Affected paths: abbey4/skeleton_enemy.gd, abbey.gd, painting.gd, lantern_visibility.gdshaderinc, expedition/floor.gd, expedition/corpse_loot.gd, expedition/layout.gd, tools/skeleton_expedition_test.gd; documentation/enemies.md, documentation/update-log.md.

## 2026-12-24T16:03:08+01:00

Applied the exact enemy pools to new expedition floors: bandits (rare cynocephali) in 1-3; black demon majority, skeleton warriors and rare Amphisbaena in 4-6; mixed black/Leaping/Sorcerer Demons and Amphisbaena with rare Drake in 7-9. Authored Boss-1 is unchanged. Versioned the floor-plan worker cache and kept every prior visited roster, ID, death, and loot record. Canine variants reuse native taller wardrobe/contact geometry, remove incompatible invisible headwear and retain actual outfit/condition in saves. Full isolated Godot 4.8 audit 131/131, including 4,608 deterministic roster draws, 27 real layout plans, actual all ten floor spawns, 192 native contact mask comparisons, save/revisit/old version compatibility. Runtime skeleton wardrobe implementation is supplied by the separate skeleton branch.

Affected paths: abbey4/expedition/layout.gd, floor_plan_cache.gd, expedition.gd, floor.gd, follower_contact_rig.gd, abbey4/bandit_enemy.gd, painting.gd, tools/enemy_tiers_test.gd, tools/bandit_enemy_test.gd, tools/floor_loading_test.gd, tools/irregular_layout_test.gd, tools/nine_floor_test.gd, tools/recovered_enemy_test.gd; documentation/dungeon-progression.md, bandits.md, update-log.md.

## 2026-12-24T16:02:46+01:00

Simplified field and dungeon camp controls to uniform three-column rows of available player actions, with Leave and no duplicate follower toggle. Explicit Cook/Mend/Sharpen/Eat/Craft and Heal picker headings and name-only inventory hover tooltips preserve read-only assignment behavior. A genuinely available seventh action occupies a left-aligned overflow row. Updated the actual camp and dungeon layout regressions.

Affected paths: abbey4/surface_camp.gd, camp_follower_inventory.gd, equipment.gd, tools/camp_actions_test.gd, tools/dungeon_camp_test.gd, tools/test_inventory.json; documentation/world-travel-camp.md.

## 2026-12-24T15:58:46+01:00

Renamed the two demon entries to Leaping Demon and Sorcerer Demon in the visual spawner, spawn confirmation and Studio. Warden is no longer selectable in Studio; all archival art and stable internal IDs remain compatible. Widened the Entity selector to fit both full labels. Actual Intel Compatibility Studio audit 66/66 and real spawner flow 31/31; verified the finished labels are untruncated.

Affected paths: abbey4/abbey.gd, enemy_spawn_cell.gd, enemy_studio_rig.gd, sprite_studio.gd, tools/entity_studio_test.gd, tools/enemy_spawner_test.gd; documentation/aesthetics.md, asset-pipeline.md, combustion-and-tactics.md, enemies.md, entity-studio.md, game-flow.md, lighting.md, recovered-enemies.md.

## 2026-12-24T15:46:58+01:00

Moved Skeleton to the detached humanoid Wardrobe in Sprite Studio. Native bone landmarks and directional skull replace skin while equipment, headwear, attacks, block and clothing dyes use the ordinary modular rig. Fall/Reanimate now assemble the actual chosen equipment from grounded parts, not the fixed enemy atlas. Removed skeleton palette controls and retained existing dungeon enemy, assets and behaviors. Actual Game Flow Studio/Test Compatibility audit 22/22; existing Entity Studio headless 65/65.

Affected paths: abbey4/wardrobe.gd, sprite_studio.gd, sprite_test_area.gd, enemy_studio_rig.gd, tools/skeleton_body_test.gd, tools/entity_studio_test.gd; documentation/enemies.md and documentation/update-log.md.

## 2026-12-24T15:39:51+01:00

Centered the camp follower inventory grid relative to the gold window edges; reserve a matching gutter opposite the scrollbar without resizing the cells or cropping rows. Verified actual rendered margins differ by less than one logical pixel; all 86 camp checks passed in Intel Compatibility. Retained the generated native cape bake script UID after local project import.

Affected paths: abbey4/camp_follower_inventory.gd, abbey4/tools/camp_actions_test.gd, abbey4/tools/test_inventory.json, abbey4/tools/bake_cape_fields.gd.uid, documentation/world-travel-camp.md.

## 2026-12-24T15:35:42+01:00

Keep the skeleton renderer audit Godot UID beside its renamed test entry.

Affected paths: abbey4/tools/skeleton_warrior_render_test.gd.uid.

## 2026-12-24T15:35:11+01:00

## 2026-12-24T15:34:00+01:00

Expanded combined entity Studio deterministic audit with actual skeleton guard, strike, fall and reanimation flow, skeleton material-specific palette masks, and detached human, Cynocephalus, Bandit, Horse and civilian action checks. Verified 72 headless and 78 graphical checks, no failures. Legacy Cynocephalus, Horse, female, elderly, new-weapon and layered Studio regressions passed.

Affected paths: abbey4/tools/entity_studio_test.gd, documentation/update-log.md.

## 2026-12-24T15:31:30+01:00

Project heraldic cape field patterns across the entire anatomically turning cloth, using a reproducible 232-pattern unmasked rectangular vector bake and separate transparent charge mounted about three native texels higher. Advanced compositions keep field and ordinary layers independent. Capes now lift/stream by gait, jump and real mounted travel/gallop axis and phase while preserving native material and foreground depth; only cape/covered arm part caches depend on horse phase. Cape audit passed 202 checks headless and 210 on actual Intel Compatibility, including all directions, four full-field patterns, mounted/air poses and actual dungeon captures.

Affected paths: abbey4/art/heraldry/cape_fields.res, abbey4/tools/bake_cape_fields.gd, abbey4/heraldry.gd, abbey4/cape_art.gd, abbey4/wardrobe.gd, abbey4/painting.gd, abbey4/travel_view.gd, abbey4/item_icons.gd, abbey4/tools/cape_test.gd, documentation/clothing.md, documentation/update-log.md.

## 2026-12-24T15:30:08+01:00

Aligned the flattened camp inventory viewport to whole native-size rows, with five visible at standard field-camp resolution and reserved space for dungeon anchor controls. Added full eight-follower sidebar toggle and row geometry checks against the integrated Equipment input implementation.

Affected paths: abbey4/camp_follower_inventory.gd, surface_camp.gd, tools/camp_actions_test.gd; documentation/world-travel-camp.md.

## 2026-12-24T15:28:19+01:00

Expanded detached Sprite Studio to all native enemy entities and distinct Cynocephalus/Bandit wardrobes. Added real atlas clips and anchors, detached movement/attack/guard/reanimation controls, and saved per-enemy palette variants. Drake has a geometry-baked anatomy-ID map; legacy atlas groups use pigment ramps. Added native/rendered regression audits and separated Cynocephalus from human headwear choices.

Affected paths: abbey4/sprite_studio.gd, abbey4/sprite_test_area.gd, abbey4/enemy_studio_rig.gd, abbey4/art/drake_turn_palette.png, asset_sources/workshop/drake_animated.py, abbey4/tools/entity_studio_test.gd, abbey4/tools/cynocephalus_studio_test.gd, abbey4/tools/test_inventory.json, documentation/entity-studio.md, documentation/update-log.md.

## 2026-12-24T15:26:56+01:00

Equipment releases in narrow gutters and adjacent padding now snap to the nearest legal visible square, including Head, Body and hands. Explicit invalid square drops, figure consumption, and actual outside-window ground/drop discard retain their previous semantics. The snap calculation clips every grid square to its scroll pane and judges both distance to visible edges and ties to the visible center. Actual expedition input audit passes 46/46 in both headless and Intel Compatibility renderer.

Affected paths: abbey4/equipment.gd, abbey4/tools/equipment_gutter_snap_test.gd, documentation/equipment.md.

## 2026-12-24T15:25:51+01:00

Separated follower skill assignments into a persistent left sidebar with a right-hand flat inventory chooser and independently selectable skills. Preserved item identity, follower capacities, transactional sleep processing, player action selectors and modal key priority. Added focused actual camp input regression coverage.

Affected paths: abbey4/surface_camp.gd, camp_follower_inventory.gd, game_flow.gd, tools/camp_actions_test.gd; documentation/world-travel-camp.md.

## 2026-12-24T15:25:46+01:00

Registered current camp, cape, equipment gestures and skeleton rendering in the automatic graphical regression inventory; discovered 159 scripts including 36 graphical runs. Updated the test inventory documentation.

Affected paths: abbey4/tools/test_inventory.json, abbey4/tools/skeleton_warrior_render_test.gd, documentation/testing.md.

## 2026-12-24T15:25:46+01:00

Added original eight-heading Skeleton Warrior with 480 native poses, edit-ready Blender source and bone/wood/steel palette IDs. Wired reanimation on debug spawn, sword attack, frontal guard, dry bone-debris death and worn equipment drops; unchanged seeded procedural spawn tables. Added focused skeleton animation/behavior regression and extended enemy spawner coverage.

Affected paths: abbey4/abbey.gd, enemy_kind.gd, enemy_spawn_cell.gd, painting.gd, expedition/corpse_loot.gd, expedition/floor.gd, art/skeleton_turn*, tools/bake_enemy_masks.gd, tools/enemy_spawner_test.gd, tools/skeleton_warrior_test.gd; asset_sources/skeleton; documentation/enemies.md, documentation/update-log.md.

## 2026-12-24T15:24:42+01:00

Parked horses now keep a raised-head standing pose for three seconds after dismount, then graze and resume ordinary short walks. Persisted remaining delay survives a checkpoint, with no change to physical horse clearance or remount. Horse checks passed 70/70 headless and an independent 70/70 actual Intel graphical run; first concurrent graphical invocation had two remount fixture failures not reproduced in the independent run.

Affected paths: abbey4/expedition/wilderness_floor.gd, abbey4/tools/horse_test.gd, abbey4/tools/test_inventory.json, documentation/horse.md, documentation/update-log.md.

## 2026-12-24T15:24:22+01:00

Restore one native pigment per world texel on shield and surcoat crests, with native 9x13 and 9x9 source reductions and no separate world zoom-shader overlay. Creator and separately authored inventory artwork retain their own target dimensions. Native heraldry projection 80 assembled poses, 495 catalog plates, and 320 divided-garment pose pairs passed without failures.

Affected paths: abbey4/heraldry.gd, abbey4/wardrobe.gd, abbey4/painting.gd, abbey4/tools/heraldry_pixel_test.gd, abbey4/tools/heraldry_projection_test.gd, abbey4/tools/hud_vitals_test.gd, documentation/asset-pipeline.md, documentation/update-log.md.

## 2026-12-24T15:24:08+01:00

Repaired two stale or intermittent prior graphical QA fixtures without changing gameplay: the outdoor shadow comparison now toggles the actual production CanvasGroup and checks the real sunlight-scaled opacity; camp entry finds a reachable visible foot position and permits a bounded software-rendered transition. Actual Windows Compatibility renderer passed all 116 wilderness checks and 39 camp cauldron checks; 31 headless cauldron checks passed. Registered imported Cynocephalus regression UID.

Affected paths: abbey4/tools/wilderness_encounter_test.gd, camp_cauldron_test.gd, test_inventory.json, cynocephalus_height_test.gd.uid, documentation/update-log.md.

## 2026-12-24T15:20:55+01:00

Added ordinary right-click stowing and the shared 0.30-second contextual right-action discriminator for the lantern, cowl and cape. Ctrl or a second press stows without executing the action; ordinary actions still run once, including a stored reserve lantern's own wick. Existing fixtures await the contextual action, assert a transparent in-EQ pixel instead of a ground drop, and use the two-day lantern duration. Actual right-click audit passes 50/50 in both headless and Intel Compatibility renderer; lantern 1089/1089, cape 135/135 and consumption 28/28.

Affected paths: abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/tools/equipment_right_click_test.gd, equipment_consumption_test.gd, lantern_toggle_test.gd, cape_test.gd, documentation/equipment.md.

## 2026-12-24T15:20:41+01:00

Allow the equipped highest-value cross pendant to show over exposed base clothing including habits, tattered robes and bishop vestments; a personal cross replaces the cassock decoration while avoiding duplicate drawing. Preserve armor, rear-facing and head-cover suppression. Jewelry audit passed 1832 headless and 1850 real Compatibility checks with dungeon captures.

Affected paths: abbey4/garment_art.gd, abbey4/wardrobe.gd, abbey4/tools/jewelry_test.gd, documentation/jewelry.md, documentation/update-log.md.

## 2026-12-24T15:19:50+01:00

Cynocephalus now has a distinct dark-brown male-derived anatomy. Two extra native leg texels accompany the existing taller head to produce an exact five-texel standing height increase at the same ground anchor. All eight headings, modular clothing, armor, resting and attack geometry retain the native pixel/material grid and attack contact masks. Dedicated Windows Godot height audit: 10/10 checks.

Affected paths: abbey4/wardrobe.gd, abbey4/tools/cynocephalus_height_test.gd, documentation/cynocephalus-studio.md.

## 2026-12-24T15:17:02+01:00

Gave only the Play launcher button a dim resting gold fill and warmer hover treatment using the existing native pointed menu rim. Verified 20 headless and 23 actual rendered title-menu checks with no failures; inspected the idle screenshot with pointer outside the button.

Affected paths: abbey4/tuning.gd, abbey4/tools/menu_tapestry_test.gd, abbey4/Play.ps1, abbey4/tools/test_inventory.json, documentation/game-flow.md, documentation/update-log.md.

## 2026-12-24T14:49:49+01:00

Recorded acceptance evidence and explicitly provisional camp systems; aligned exact graphical success strings with the final camp framing, seated cowl, cape and keyboard audits. Independent integration checks completed; exhaustive remote workflows remain separate.

Affected paths: abbey4/tools/test_inventory.json, documentation/gauntlet-2026-12-24.md, documentation/update-log.md.

## 2026-12-24T14:48:44+01:00

Independent integrated regression audit: refreshed three stale test fixtures for the campaign clock suffix, the tenth-floor progression mask, and the shorter Play menu (synthetic hover now enters from outside). No production behavior changed. Exact Windows Godot native tests passed: Tavern rest clock 23/23, mouse sensitivity 26/26, dungeon progression 33/33; independent integrated Boss-1 28/28 and outdoor night 13/13 graphical, nine-floor legacy matrix 4398/4398, horse Studio 27/27 and horse encounters 68/68 graphical, menu 22/22 graphical, and global pointer 84/84 headless.

Affected paths: abbey4/tools/rest_clock_test.gd, abbey4/tools/mouse_sensitivity_test.gd, abbey4/tools/dungeon_progression_test.gd, documentation/update-log.md.

## 2026-12-24T14:48:03+01:00

Visual integrated camp audit found foreground seated followers obscured by the enlarged action menu. Widened the complete scene uniformly from 176×99 to 240×135 native pixels with the old seating bounds, player and hearth translated together, keeping all relative anchors and opaque sprite collision checks intact. Extra native grass now leaves the actual camp panel below every seated follower. Verified all nine figures clear the visible menu with zero actor/rod overlaps, 30/30 headless and 38/38 Compatibility cauldron checks; 25/25 surface party, surface travel zero failures and 66/66 headless camp-action checks. Inspected full-party, one-companion day and midnight actual game screenshots; no asset was individually rescaled.

Affected paths: abbey4/surface_camp.gd, tools/camp_actions_test.gd, camp_cauldron_test.gd, surface_travel_test.gd; documentation/world-travel-camp.md.

## 2026-12-24T14:44:22+01:00

Integrated camp modal audit: physical Escape now backs out the top camp overlay even if the Pause binding is remapped, and Equipment toggles only the camp-local EQ selector. The Heal target submenu returns to Follower actions instead of skipping its parent. Active blackouts ignore Escape. Real key input and all actual camp operations passed 65/65 headless and graphical Compatibility checks, preserving the exact previous world point.

Affected paths: abbey4/game_flow.gd, surface_camp.gd, tools/camp_actions_test.gd; documentation/world-travel-camp.md.

## 2026-12-24T14:44:01+01:00

Expanded post-integration civilian motion QA found a twelve-texel-wide raised cowl on the south-east seated female because adjacent projected shoulder/crown centers round differently. Cap relaxed seated shoulder cape width at four texels on each side so the established 11/13-pixel cowl/veil limits hold in all 112 motion/heading frames and 448 headwear combinations. Preserve standing, walking and prayer silhouettes. Female pose-refinement 8/8 and civilian sitting 10/10 headless, 13/13 actual Intel graphics including the added SE cowl capture. Additional AtEase 1918/1918, cowl lantern 5217/5217, female neckline 7/7 and elderly Studio 16/16 pass. Affected paths: abbey4/female_studio_rig.gd, tools/civilian_sitting_test.gd, documentation/clothing.md.

## 2026-12-24T14:42:47+01:00

Registered five actual-renderer gauntlet checks for Boss-1, nighttime combat, camp actions, cape layers and shoulder symmetry. Updated the ground-light and bandit test launch markers to reflect their additional assertions.

Affected paths: abbey4/Play.ps1, abbey4/tools/test_inventory.json, documentation/testing.md, documentation/update-log.md.

## 2026-12-24T14:42:38+01:00

Integrated cape review on c12b139: the seated civilian female cape now pools around the heel joint and preserves its full back drape instead of shortening into a shoulder cowl; standing, walking, kneeling and male cape rendering are unchanged. Expanded the Cape regression to all eight female Sit headings and ground-plane cape coverage (135 headless checks, 0 failures). The actual integrated expedition/Studio GPU probe passed 47 checks after this change, including the shortened female silhouette, sitting capes, horse selector, six Body squares and south shoulders; captured finished screenshots in the expedition rather than the retired standalone scene.

Affected paths: abbey4/cape_art.gd, abbey4/tools/cape_test.gd, documentation/update-log.md.

## 2026-12-24T14:41:24+01:00

Corrected directly south-facing plate/surcoat shoulder layering in Wardrobe: both anatomically mirrored pauldrons and upper arms are composed below the sleeveless surcoat seam, whereas active/raised lower arms, weapons, shields and hands retain their prior depth. The material reflection remains upper-left instead of being mirrored. Filled the one asymmetric native axilla texel on the old front plate stamp, without changing other headings or heraldry art. Audited all fourteen tunic, clergy, hood and armor combinations at south Idle, Walk, Pray and Sit; all fourteen standing upper silhouettes are symmetric and both inner surcoat seams retain cloth. Final actual Intel graphical south clothing regression 7/7; native south shield 2642/2642, NW 160/160, wardrobe near arm 355/355, rest poses 2840/2840, garment 394/394. Affected paths: abbey4/wardrobe.gd, tools/south_clothing_test.gd and UID, documentation/clothing.md.

## 2026-12-24T14:39:36+01:00

Field camp ambient now follows the same smoothly changing outdoor sky hue and brightness, retaining the exact 50/50 legacy/combat terrain blend, responsive hearth warmth, native pixel pitch and continuous flame/sparks. Every timed action updates the field camp composition and whole-hour calendar without shifting the frozen map or relighting the same grass twice; cauldron shading now shares the gradient and caches each finite native frame at the current calendar time. Actual dusk, noon and midnight camp captures reviewed. World/camp integration 20/20 headless and 26/26 Intel Compatibility; surface travel native grass/cache and complete camp transitions zero failures.

Affected paths: abbey4/surface_camp.gd, abbey4/camp_cauldron.gd, abbey4/tools/world_daynight_test.gd, documentation/world-map.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-24T14:38:25+01:00

Field and dungeon camp followers use their native Sit clip and face the hearth, with unchanged persistent records and real combat rigs. Field seating preserves the existing ring of intended anchors, nudging the exact seated opaque masks only where a guest overlaps the settled player, another guest or the compact cooking rig. Dungeon seats begin farther from the hearth so the projected knees/boots do not extend into the flames; wall and actor clearance still use the existing resolver. The full eight-person actual camp audit has zero actor/actor and actor/tripod overlap, with 22-native-texel minimum tripod foot spacing; headless cauldron 29/29 and real Intel graphical cauldron 36/36, surface party 23/23 before the separate mounted-reversal assertions. Reviewed finished field and dungeon visuals. Affected paths: abbey4/surface_camp.gd, expedition/follower_party.gd, tools/camp_cauldron_test.gd, tools/surface_party_test.gd, documentation/cauldron-camp.md.

## 2026-12-24T14:38:24+01:00

Wilderness encounters now use the real campaign daylight/dusk/night phase, with no sun at midnight, dim blue moon fill and warm native dungeon-style lamp illumination and moving tree/prop/actor shadows at night. Solar shadow union fades away smoothly, fuel use fades through twilight and follows the same dusk/night light output, and daytime stays neutral with no equipped lamp emissions; peaceful surface conservation is unchanged. Actual Intel native night rendering passed 13/13, headless 8/8; native ground checks show local heat and distant blue unchanged. Bandit 98/98, wilderness 100/100 and ground-light 110/110 passed.

Affected paths: abbey4/expedition/wilderness_art.gd, abbey4/expedition/wilderness_floor.gd, abbey4/lantern.gdshader, abbey4/painting.gd, abbey4/tools/bandit_enemy_test.gd, abbey4/tools/ground_light_habit_test.gd, abbey4/tools/wilderness_encounter_test.gd, abbey4/tools/outdoor_combat_night_test.gd, abbey4/tools/outdoor_combat_night_test.gd.uid, documentation/equipment.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-24T14:38:17+01:00

Promoted the former standalone arena into Boss-1, the authored tenth persistent expedition floor. Its fixed southern rooms, narrow passage, huge Regent ossuary, positions and six existing enemies do not depend on seed or procedural generation. Shared volume walls, fixtures, props, route/clearance, survey, ordinary loot, inventory and floor-state snapshots use the same main-game paths. Nine-to-ten stairs and terminal completion are real, and the Navigation option is reachable. Developer-only limitless mode and arena-style instructions are omitted from Play. Focused Boss-1 tests passed 27 headless and 28 Intel Compatibility checks, including spawned breakables, destruction, chest and corpse rewards, lit fixtures, exact saved revisits and terminal reload. Final southern room, full Regent chamber and Darkwood captures inspected. Exact previous generator source comparison passed all nine old procedural plans (10/10 including script compilation). Final launcher graphical audit 22/22. Affected paths: abbey4/expedition/boss_one_layout.gd, layout.gd, floor.gd, expedition.gd; abbey4/abbey.gd, tuning.gd, styles/hud.gd, tools/; documentation/game-flow.md, dungeon.md, dungeon-progression.md, playable-demo.md.

## 2026-12-24T14:38:06+01:00

Implemented the shared camp action loop with recovery-dependent Sleep (normal 06:00, minimum four hours, daytime refusal and long wound recovery), one-hour Pray/Sharpen/Cook/Craft, actual read-only 50% shaded EQ selector with golden eligible item cells, hunger timestamp stub and minimal three recipe families. Added a 32-native-texel unlit Flame Flask icon; no throw behavior yet. Separate follower actions schedule maternal meal prep, one mend per skilled follower, care and healing supplies per healer and selected party member, Music and Confess future-effect stubs. All timed player action and overnight commits respect the full-black save boundary; failure restores clock, inventory, meal, medicine, exact item wear, follower HP and burn state. Existing Tavern 08:00 behavior and dungeon anchors remain. Follow-up visual audit centered both camp button rows and checked actual rendered menus and golden slots. Focused 48/48 actual graphical camp-action checks passed, prior 42/42 headless, dungeon camp 43/43, surface travel 0 failures, burn 305/305.

Affected paths: abbey4/expedition/camp_rules.gd, expedition.gd, floor.gd; abbey4/surface_camp.gd, equipment.gd, equipment_data.gd, item_icons.gd; abbey4/tools/camp_actions_test.gd, dungeon_camp_test.gd, surface_travel_test.gd, burn_enemy_tactics_test.gd; documentation/equipment.md, game-flow.md, playable-demo.md, world-travel-camp.md.

## 2026-12-24T14:37:06+01:00
Implemented plain and heraldic decorative capes as the outermost sixth Body layer, sold by the Armorer and available in the Item Spawner. Native directional fabric curves around the rear feet, covers the shoulders/back, uses separately painted gold pin and matching material tags, and flares with walk/attack poses. The heraldic back and EQ illustration use dedicated crest reductions; the eight natural plain dyes are available in male/female Studio and via right-click swatches in Equipment. Head and Body columns are raised and have consecutive uniform 68px cells; Gold remains right-aligned and is vertically centered in the clear gap above Accessories. Saved equipment, duplicate grants and old numbered loadouts retain their existing semantics; legacy saves receive an empty cape slot. Actual graphical audit includes four verified player headings under torchlight and a full 3/6-layer EQ preview. Focused cape regression passed 126 headless and 130 graphical checks; equipment column 1069, equipment layer 392 and loadout 159 checks passed with zero failures.

Affected paths: abbey4/cape_art.gd, wardrobe.gd, female_studio_rig.gd, heraldry.gd, item_icons.gd, sprite_studio.gd, equipment_data.gd, equipment.gd, quick_loadouts.gd, expedition/run_store.gd, expedition/hire_preview.gd, tools/cape_test.gd, tools/equipment_columns_test.gd, tools/equipment_layers_test.gd; documentation/clothing.md, equipment.md, update-log.md.

## 2026-12-24T14:35:25+01:00

Aligned verification success markers with the expanded launcher, surface party, horse and day/night audits, and registered four new actual-renderer checks covering the launcher and civilian/horse Studio changes.

Affected paths: abbey4/Play.ps1, abbey4/tools/test_inventory.json, documentation/testing.md, documentation/update-log.md.

## 2026-12-24T14:34:07+01:00

Added native eight-heading seated heel-sit poses for female and elderly rigs with both folded legs and hands resting across the lap. Elder retains characteristic hunched shoulders while cane is not visible; female dress/apron/nun headwear and hair respect rest joints and rear arms stay occluded behind the dress. Updated Studio motion selector expectations and expanded directional garment/headwear audits. The new civilian sitting test passes 10 headless and 12 Intel graphical checks, including 48 connected/material-aligned pose variations and eight unique headings per body; final actual Studio views reviewed. Affected paths: abbey4/female_studio_rig.gd, elderly_studio_rig.gd, tools/civilian_sitting_test.gd, tools/female*_test.gd, tools/elderly_studio_test.gd, documentation/asset-pipeline.md.

## 2026-12-24T14:32:27+01:00

Trimmed one native texel from the female dress's upper-back edge in north-east (screen-left) and north-west (screen-right) views, with the original skirt, hair, head and sleeve silhouettes and all six other headings retained. Exact source-edge tests cover 96 composed idle/walk frames, and actual Intel Compatibility Studio captures for both headings and both motions were reviewed (12 checks, 0 failures). Affected paths: abbey4/female_studio_rig.gd, abbey4/tools/female_back_trim_test.gd and UID, documentation/asset-pipeline.md.

## 2026-12-24T14:32:12+01:00

Renamed the interim Bard skill Music in recruit skills and retained the legacy Bard alias for old records.

Affected paths: abbey4/expedition/follower_roster.gd, abbey4/tools/follower_roster_test.gd, documentation/playable-demo.md.

## 2026-12-24T14:32:04+01:00

Added detached Horse body in Sprite Studio with five coat swatches, all eight headings, idle/walk/run/graze playback, and an isolated movable horse in the Test area. Explicit native TextureRect size fixes the otherwise invisible preview when switching between the native horse atlas and the double-density Wardrobe. Verified all 224 native poses per palette, actual controls, actual rendered viewport visibility and save isolation; horse coat audit passed 26 headless and 27 graphical checks, 0 failures. Finished Studio idle, graze and test-area captures inspected.

Affected paths: abbey4/horse_studio_rig.gd, sprite_studio.gd, sprite_test_area.gd, tools/horse_coats_test.gd and new UIDs, documentation/horse.md, update-log.md.

## 2026-12-24T14:31:54+01:00

Added the shared smooth outdoor sky grade to World, Town and Village: dim desaturated morning, unchanged noon, warm sunset, and deep blue night. The same saved clock controls both color and wash strength; map editor/standalone colors, calendar glyphs, landmark labels and pointer are not graded. Verified actual world/town/village rendering (23 checks, zero failures), smooth time transitions and save reload (17 checks headless, zero failures).

Affected paths: abbey4/outdoor_light.gd, abbey4/outdoor_light.gd.uid, abbey4/travel_view.gd, abbey4/world_view.gd, abbey4/village_view.gd, abbey4/expedition/expedition.gd, abbey4/tools/world_daynight_test.gd, documentation/world-map.md, documentation/update-log.md.

## 2026-12-24T14:29:27+01:00

One lantern oil refill now lasts two in-game days of active fuel consumption, using the expedition's actual configured day cycle rather than a fixed real-time duration. Torch duration, manual extinguishing, unused reserves and single-oil refill remain unchanged; bandits use the same calendar-aware lamp duration. Actual durability and ground-light tests passed (107 ground-light checks, zero failures).

Affected paths: abbey4/abbey.gd, abbey4/bandit_enemy.gd, abbey4/equipment_data.gd, abbey4/expedition/floor.gd, abbey4/expedition/run_store.gd, abbey4/tools/ground_light_habit_test.gd, documentation/equipment.md, documentation/update-log.md.

## 2026-12-24T14:29:10+01:00

Added five persistent named horse coat palettes selected randomly when bought; the material-selective native recoloring preserves all original tack, material response, alpha, pose registration, shadows and rider alignment, with matching mane/tail color. Legacy owned horses stay brown. The dismounted near-horse prompt now says Q to Mount. The real purchase, checkpoint/reopen, parked rendering, and mounted combat regression passed 68/68 both headless and Intel Compatibility; inspected final real Town/outdoor rendering and the native directional contact sheet.

Affected paths: abbey4/horse_art.gd, painting.gd, travel_view.gd, expedition/expedition.gd, expedition/wilderness_floor.gd, tools/horse_test.gd, art/horse_turn_* and horse_grazing_* palette variants; asset_sources/horse/bake_coats.py, horse-coat-poses.png; documentation/horse.md, update-log.md.

## 2026-12-24T14:28:32+01:00

Retired the standalone Dungeon Demo launcher button (the developer-only test fixture remains), renamed the saved-run entry Play, and tightened the menu around its three actions. The main menu now renders the monastery stone at the inventory pixel pitch, softly lit from below with a shared warm flicker and two independently swaying, top-anchored millefleurs textiles. Moved all eleven dungeon styles into Visuals; the active expedition applies its selection without changing underlying lighting/collision. Actual launcher tests: 19 headless and 21 Intel Compatibility checks, 0 failures; game flow passed including live Floor 2 style and navigation. Affected paths: abbey4/tuning.gd, abbey4/menu_backdrop.gdshader, abbey4/abbey.gd, abbey4/expedition/expedition.gd, abbey4/tools/ and documentation/game-flow.md.

## 2026-12-24T14:27:08+01:00

Visual audit refinement: widened and extended the compact civilian preview to hold wrapped skills inside the gilded border; moved the knight portrait down slightly to clear long spear tips. Re-ran actual graphical recruitment (304 checks, 0 failures) and inspected both finished screenshots.

Affected paths: abbey4/expedition/hire_preview.gd, abbey4/tools/follower_roster_test.gd.

## 2026-12-24T14:25:35+01:00

Shortened the female standing and walking art at native pitch: the hip and upper-body landmarks sit four additional native texels lower, while head/sleeves retain their anatomy and the skirt terminates at the original planted foot plane. Across all 96 comparative poses the crown is three to six texels lower than an unhelmeted male. Reviewed native eight-heading comparison and actual Intel Compatibility Studio captures; female studio, apron/idle, clothing, neckline, hair and pose-refinement checks pass. Affected paths: abbey4/female_studio_rig.gd, abbey4/tools/female_studio_test.gd, documentation/asset-pipeline.md.

## 2026-12-24T14:25:02+01:00

Added the requested skills list to recruitment preview portraits. Seeded civilian interim skills use an independent RNG stream, knights always have Combat, and recruited skills persist. Verified actual recruitment through 303 headless and 304 graphical checks without changing appearance, naming, prices or placement.

Affected paths: abbey4/expedition/follower_roster.gd, hire_preview.gd, abbey4/tools/follower_roster_test.gd, documentation/playable-demo.md.

## 2026-12-24T14:24:07+01:00

Added the shared whole-hour AM/PM calendar readout to travel and both camp presentations, including time/calendar rollover and camp art cache invalidation when a completed action advances the calendar. Actual surface travel and camp transition regression passed (zero failures).

Affected paths: abbey4/expedition/run_calendar.gd, abbey4/surface_camp.gd, abbey4/tools/surface_travel_test.gd, documentation/game-flow.md, documentation/update-log.md.

## 2026-12-24T14:23:17+01:00

Prevent horse-followers snapping on a directional reversal: walk toward recomputed surface trail positions with a bounded displacement and a detour around the mount, while preserving ordinary foot formations. Surface party regression passed 25 checks including full-speed reversals and settled clearance.

Affected paths: abbey4/surface_party.gd, abbey4/tools/surface_party_test.gd, documentation/horse.md, documentation/update-log.md.

## 2026-12-24T14:04:26+01:00

Recovered the earlier audited refinements onto current main 9d96050, preserving the newer arena offscreen-light optimization, Gold alignment/unlimited Gold, stackable-only Ctrl+10 grants, one physical gear copy per normal or Ctrl click, scrollable backpack and saving surface discard. Redrew the compact cauldron and tripod at native pitch (roughly 25% smaller, unchanged bonfire), moved the south-facing cynocephalus eyes one pixel outward each and used vivid red eye ramps in visible headings, and tinted actual burning body/gear pigment orange with a 50–75% smooth cycle and more simultaneous small native fire tongues. Preserved original alpha, material/lighting behavior and the unburned horse. Added click-hold swept looting of fixed source slots and saved ground drops in dungeon and outdoor encounters, retaining exact quantity, independent gear condition, marker contents and partial overflow; World Map/Town/Village continue to discard and checkpoint rather than create markers. Restored exact name-only custom-pointer Item Spawner hover, and repaired canonical/spare cowl transitions when quick loadouts change hood state. Added contextual remappable Q dismount/nearby remount with persistent parked horse, collision-safe bounded grazing/walking moves, native directional grazing and walk atlases, normal on-foot combat and mounted half HP damage including fire. Restored safe dynamic clearance for live actor radii; dismount does not bypass combat recovery. Fixed the separate Codex test isolation bug (unique fixture and byte-identical save/outcome checks on repeated runs; no production Codex changes), and registered the generated item-spawner test UID needed by clean import. Targeted native and actual-renderer checks were rerun, including the other agent's lighting and quantity proofs, and independent visual/inventory/horse criticism was addressed. The preserved stash itself, including unrelated research/font files and tuning, remains untouched.

Affected paths: abbey4/abbey.gd, burn_status.gd, burn_visuals.gd, camp_cauldron.gd, crest.gdshaderinc, cynocephalus_art.gd, equipment.gd, expedition/expedition.gd, floor.gd, follower_party.gd, wilderness_floor.gd, game_flow.gd, horse_art.gd, ink.gdshader, input_bindings.gd, overlay.gd, painting.gd, quick_loadouts.gd, tuning.gd, art/horse_grazing*, tools/; asset_sources/horse/; documentation/.

## 2026-12-24T13:04:35+01:00

Removed the generic item-stack ceiling from Item Spawner Gold. Gold remains available for single or Ctrl-bulk grants at balances above the material/provision stack limit; actual material stacks still grey out at their cap. Updated the quantity regression to verify Gold stays bright/available at and above that generic threshold. Headless item-spawner quantity passed 17 checks and 0 failures; rendered Intel Compatibility preview confirmed Gold remains bright while capped material icons are grey.

Affected paths: abbey4/expedition/expedition.gd, abbey4/tools/item_spawner_quantity_test.gd, documentation/equipment.md, documentation/update-log.md.

## 2026-12-24T13:00:46+01:00

Restored repeated single-piece grants for unique gear: every Item Spawner click adds one physical copy, including when Ctrl is held; Ctrl still adds ten only for stackable items and Gold. Existing copies remain individually condition-bearing inventory items. The menu only greys grants that cannot succeed due to stack or shared physical-spare limits. Updated integrated and quantity regressions to verify repeated shield/weapon/armor-style gear grants, non-stackable bulk rejection, and single-copy dragging. Inventory/spawner passed with 0 failures, quantity/surface passed 17 checks with 0 failures, loadouts passed 159 checks with 0 failures, and the Intel Compatibility preview showed usable repeated-gear cells plus greyed capped stacks.

Affected paths: abbey4/expedition/expedition.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/item_spawner_quantity_test.gd, documentation/equipment.md, documentation/update-log.md.

## 2026-12-24T12:53:33+01:00

Restricted Item Spawner Ctrl-click batches to stackable items and Gold; a unique item grants at most one copy and cannot be granted again while owned, including when its only physical copy is a reserve. Added a preflight availability check so owned unique entries and capped stacks are disabled and greyed out in the live menu, with Ctrl-aware stack-limit checks. Fixed the spawner inventory audit to include Gold as its own entry and verify unique-item rejection. The quantity test now covers one-copy Ctrl grants, capped/greyed stack cells, reserve ownership, and surface discard of a unique item. Verified the integrated inventory/spawner test (0 failures), quantity/surface test (16 checks, 0 failures), loadout test (159 checks, 0 failures), and rendered Compatibility captures on Intel UHD. Backpack overflow is scrollable and has no hard capacity, so the UI disables each item whose current grant cannot succeed rather than inventing a fixed bag limit. The full `Play.ps1 -Verify` run did not complete: it stopped earlier at two unrelated `ui_polish_test.gd` Codex-outcome assertions; the spawner tests were run independently and passed.

Affected paths: abbey4/expedition/expedition.gd, abbey4/tuning.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/item_spawner_quantity_test.gd, documentation/equipment.md, documentation/update-log.md.

## 2026-12-24T12:33:26+01:00

Bound the indoor arena's extra-light shader path to lamps that can reach each fragment, while keeping the existing full path for projected expedition walls and outdoor lighting. Off-screen lamp probes with 0, 1, 3 and 8 sources remain byte-identical; an in-range source still brightens the floor. In an Intel UHD sample, fenced render/readback medians for 1/3/8 off-screen sources fell from 19.6/19.9/24.7 ms to 11.2/11.4/11.9 ms. Added a reusable GPU lighting audit, exact multi-target sword stress timing, and cold/warm enemy navigation-prewarm checks. The cold drake grid remains a one-time ~341 ms setup cost and then reuses in ~0.04 ms; no speculative persistent-floor or trail restructuring was introduced. Focused lighting, shadow, combat, floor, follower, settlement, save, and encounter checks passed. The full `Play.ps1 -Verify` suite remains blocked by three pre-existing Item Spawner assertions (visual icon coverage, exact one-at-a-time grants, and input validation); these changes do not touch that subsystem.

Affected paths: abbey4/lantern.gdshader, abbey4/tools/lighting_render_test.gd, abbey4/tools/combat_latency_test.gd, abbey4/tools/floor_loading_test.gd, abbey4/tools/test_inventory.json, documentation/asset-pipeline.md, documentation/combat.md, documentation/dungeon.md, documentation/lighting.md, documentation/testing.md, documentation/update-log.md.

## 2026-12-24T11:02:10+01:00

Added persisted physical spare support so Ctrl-click can grant ten copies of unique equipment as well as ten stack units. Repositioned the Equipment Gold amount onto the Accessories heading row and aligned it to the last accessory slot, so larger balances extend left. Dragging inventory items outside Equipment deletes them on World Map, Town Map and Village while preserving dungeon loot drops. Added focused live-menu regression checks and a Play.ps1 entry.

Affected paths: abbey4/tuning.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/run_store.gd, abbey4/game_flow.gd, abbey4/tools/item_spawner_quantity_test.gd, abbey4/Play.ps1, documentation/equipment.md, documentation/update-log.md.

## 2026-12-24T03:24:22+01:00

Overnight implementation: added 36 native harvested/dried botanical EQ illustrations accounting for the V2 herb workbook (excluded research ingredients remain art-only), pure-white black-outlined amount digits, persistent ten-slot Ctrl+number equipment presets with a 0.5-second combat preparation cancelled by actual damage or gear loss, armor-bypassing one-second fire status pulses and mobile brazier-equivalent lighting, and the animated iron tripod cauldron for camps with eligible female followers. Added permanent Tavern horse ownership, eight-heading mounted sprites/material/foreground layers, surface travel, momentum-based drive-by combat and weak-enemy rams without upkeep; authored dodge, bash and weapon self-lunge cannot manufacture momentum. Added modular human bandits in newly generated first three upper floors and new road encounters, with peasant/rare equipment, plain heraldry, native attack/contact and guard, group flanking, retreat, finite light fuel, articulated human shadow volume and condition-preserving gear loot. Existing visits and historical layouts retain their original population. Added eight-heading cynocephalus to all three body types in isolated Sprite Studio, and shadow-seeking Penitents, slower range-maintaining Cantors and low-health dragon retreats/rare persistent enrage. Rest at dawn extinguishes fire and restores exact state on a failed checkpoint. Project contributor rules now explicitly prohibit unrequested popups and flavor text. The independent builder/critic/revision process, actual integrated gameplay, complete clean Windows Godot 4.8 headless checks (135 scripts, zero failures), complete Intel Compatibility graphical suite (19/19), and clean post-import metadata were verified. No changes were made to the user's local tuning, untracked research or saves.

Affected paths: AGENTS.md; abbey4/abbey.gd, painting.gd, burn_status.gd, burn_visuals.gd, enemy_tactics.gd, bandit_*.gd, horse_*.gd, camp_cauldron.gd, cynocephalus_art.gd, herb_art.gd, quick_loadouts.gd, equipment*, menu_theme.gd, overlay.gd, wardrobe.gd, Studio and surface views, expedition/, art/item_icons/, art/horse_turn*, art/bandit_idle_preview*, shaders, tools/; asset_sources/horse/, asset_sources/item_icons/bake_herbs.py; .github/workflows/dungeon-shader-check.yml; documentation/.

## 2026-12-24T02:29:31+01:00

Repair the clean-headless HUD crest source mutation exposed by Windows CI: the downsampling path now copies the returned Image before resizing, and rim conversion likewise owns its Image. The shared 128px Creator source is never altered by building the reduced HUD icon. Reproduced the exact CI failure on the old commit, then verified in an isolated clean checkout: headless 17/17 and graphical 23/23, all framebuffer comparisons unchanged.

Affected paths: abbey4/hud_art.gd, abbey4/tools/hud_vitals_test.gd, abbey4/tools/test_inventory.json, documentation/update-log.md.

## 2026-12-24T02:04:27+01:00

Correct the obsolete continuous-aim test assertion after the atlas allocation optimization: verify reuse and ownership of the exact one-frame aim page, matching ink/material dimensions and actual byte/page bounds throughout the angle sweep, not its former fixed 256x256 height. No runtime cache behavior changed. Continuous aim 12,936 checks and shared-cache pressure 28,201 checks passed locally.

Affected paths: abbey4/tools/continuous_aim_test.gd, documentation/update-log.md.

## 2026-12-24T02:01:15+01:00

Close residual light gaps without enlarging the tree shadow into a convex blob: within each real basal root column, fill the native vertical span between the bottom of the opaque source root and the first texel of its existing shifted shadow. Limit the search to the measured local root region and stitch only one-column slits enclosed by real links. All shade stays in the same feathered mask union; the original cast and directional sun are unchanged. Replace the conspicuous sinusoid-thresholded forest grass circles and randomly swapped full-brightness pixels with a smooth, seeded domain-warped blend of subdued meadow and forest pigments, at the same native pixel pitch. Plains, road and camp ground are unchanged. Independent regression probes verify source-to-cast gaps rather than merely testing the already-generated mask: 1,924 gap cells across seven directions, 838/838 actual exposed ground samples shaded and all four willow gap probes shaded in the production renderer.

Affected paths: abbey4/expedition/wilderness_art.gd, abbey4/tools/wilderness_encounter_test.gd, documentation/wilderness-encounters.md, documentation/update-log.md.

## 2026-12-24T01:54:51+01:00

Replaced the oversized convex basal tree-shadow fill with a small three-native-pixel upward offset of the original directional cast. Preserve connected, irregular source root cells and a short solar sweep, and repair only tiny enclosed pinholes near the lower trunk. Retain the single feathered opaque-mask union, native pixel pitch, source tree art and time-dependent solar direction. Regression probes compare the compact mask against the original translated silhouette, physical root grains and real ground pixels in the production renderer.

Affected paths: abbey4/expedition/wilderness_art.gd, abbey4/tools/wilderness_encounter_test.gd, documentation/wilderness-encounters.md, documentation/update-log.md.

## 2026-12-24T01:41:09+01:00

Closed the remaining light patches inside the root-to-trunk solar shadow: the already registered basal ground footprint now joins the exact projected position of every native basal flare pixel in a single supported convex connector. This closes only the root/lower-trunk transition, leaves legitimate canopy openings intact, and keeps one opaque mask before the common feathered translucency pass. Added a production-rendered audit covering the marked willow interior positions and species-specific basal contact regions.

Affected paths: abbey4/expedition/wilderness_art.gd, tools/wilderness_encounter_test.gd, documentation/wilderness-encounters.md, documentation/update-log.md.

## 2026-12-24T01:34:53+01:00

Corrected the remaining visible slit under outdoor tree roots by deriving the exact native downward-facing contact cells from the original sprite, retaining image-space root coordinates instead of compressing them, and rasterizing an opaque contact core within the same solar mask. Shadow origin now comes from the same snapped sprite rectangle and anchor as the tree pigment. The field camp grass is an exact 50/50 native-channel blend of the previous seeded clearing and the current combat plains terrain after each receives its camp lighting, before adding the shared campsite decal; no additional light pass or changed pixel scale.

Affected paths: abbey4/expedition/wilderness_art.gd, expedition/wilderness_floor.gd, surface_camp.gd, tools/wilderness_encounter_test.gd, tools/surface_travel_test.gd, documentation/.

## 2026-12-24T01:27:27+01:00

Refined the outdoor solar projection by fitting a native ground footprint to the connected basal root flare of each tree and stump, compressing it into the ground plane, and sweeping a short distance along the sun vector. The filled polygon is allocated and rasterized into the same opaque shadow image as the existing caster projection, so gaps between roots are shaded without adding a separate disc or increasing overlap opacity. Replaced the repeating upper and middle dungeon paving pages with deterministic, larger toroidal native pigment/material fields; retained bevel direction and the two-world-unit texel grid, correct wall material elevation, and unchanged deep scree. Field camps reuse the same native plains grass baker as outdoor combat, with camp daylight and hearth illumination applied to the shared pigment before compositing the campsite.

Affected paths: abbey4/expedition/wilderness_art.gd, paving.gd, masonry.gd, surface_camp.gd, art/dungeon_props/depth_floor_0* and depth_floor_1*, tools/, asset_sources/dungeon_props/bake_progression.py, documentation/.

## 2026-12-24T01:04:09+01:00

Refined the outdoor sun shadow pass: ground-level caster geometry stays attached to roots and feet, all opaque masks are unioned before a single translucent solar shade is applied, and a native one-cell soft filter feathers boundaries without introducing darker overlap. Removed redundant actor contact discs outdoors; dungeon shadows unchanged. Camps and tavern sleeping now advance to the following calendar day at exactly 08:00, with full-black recovery, daylight refresh, atomic save and rollback on failure; camp and Tavern menus retain only functional controls and essential state. Default HUD preserves the full native 128-pixel heraldic presentation source (same as Character Creator), displayed at half size, plus equal-height, closely stacked, weathered gilded red and green meters emerging behind the crest, preserving the visible percentage and right taper. Character Creator seed field fits ten digits with pointed-border padding. Follower weapon masks, exact aimed thrust masks, contact-pixel indexes and ribbon textures now use bounded immutable signature caching, with one exact committed-attack contact frame prepared in spare ticks to distribute cold raster cost; shared bounded modular part pages reduce duplicate sprite rendering and packed atlas memory. God mode defaults off in source, reset and the committed preset; intentional local settings remain intact. CI discovers additional test scripts with explicit real-renderer classifications, and obsolete geometry/loot/projection test fixtures were corrected. Fixed the enemy spawn message encoding.

Affected paths: abbey4/expedition/, painting.gd, wardrobe.gd, overlay.gd, hud_art.gd, heraldry.gd, character_creator.gd, tuning.gd, abbey.gd, Play.ps1, tools/, combat-tuning.json, .github/workflows/, documentation/.

## 2026-12-24T00:42:00+01:00

Implemented daylight-only wilderness lighting and native solar silhouettes for trees, rocks, props, knight and enemy actors; all cast along the same quarter-hour sun vector with longer morning/evening shadows. No carried-light or contact flash environmental glow in encounters, and the original dungeon lighting remains independent. Grass uses the World Map's native repeat pigment without dungeon weathering. Added a tattered white ground boundary at the exact collision perimeter and a smooth deep-blue nighttime wash for the overland map, leaving the HUD, pointer and labels unchanged. New dungeon cells are open (rusty bar assets and previously visited layouts retained for save compatibility); all eight altar/pew facings and material maps verified. Town and village residents now have pushable foot hitboxes, with bounded chain pushes and safe separation. Hiring portraits face south (idle civilians, at-ease knights), and the name pool uses 1,327 eligible male and 295 female medieval saints' names, with role-appropriate titles and shared town knight identities retained. All enterable landmarks now enter directly with Space, Enter, Ctrl, F/Q or a click; Ctrl chords cancel and floor loot keys retain their original scope. Admin Navigation works from uncleared encounters, preserving the run and clearing only the active encounter when leaving. Armorer purchases use the Provisioner's in-place modal and plain gold prices; removed item descriptions, potion sales and direct lantern refill at the Provisioner. Added focused actual gameplay, save-compatibility and graphical regressions.

Affected paths: abbey4/expedition/, input_bindings.gd, painting.gd, lantern.gdshader, settlement_population.gd, travel_view.gd, world_view.gd, data/hire_names.json, tools/, Play.ps1, generate_hire_names.ps1, documentation/dungeon-props.md, followers.md, game-flow.md, wilderness-encounters.md, world-map.md, world-travel-camp.md.

## 2026-12-24T00:32:00+01:00

Removed combat hitches from repeated native trail generation and transparent trail shading: baked exact immutable canonical sword and head motion, compact frame data, charged wake candidates, and bounded wear-specific frame caches; reused exact deterministic grain and age curves, and used sparse motion bounds before prop pixel collision. Fractional recoil impacts use the same alpha and pigment math via one RGBA buffer. Added a 313-check pre-bake/fallback and frame timing audit across all six weapons, fixed the legacy enemy test fixture to explicitly opt out of irregular generation, and extended the compatibility geometry validator to cover all three new special-room shapes. No attack-strength, trajectory, pose, condition, save or animation timing changes.

Affected paths: abbey4/wardrobe.gd, painting.gd, lantern.gdshader, expedition/floor.gd, art/attack_geometry.res, tools/bake_attack_geometry.gd, tools/combat_frame_cost_test.gd, tools/recovered_enemy_test.gd, Play.ps1, asset_sources/dungeon_props/validate_shadow_shapes.py, documentation/combat.md.

## 2026-12-24T00:17:30+01:00

Extended mace and battle-axe inventory hafts by two to three diagonal native steps, preserving the heads and common tilt while keeping the spear longer. All inventory and loot-slot stack quantities use the same pure-white lower-right glyphs with fixed padding. No in-world weapon geometry or combat behavior changed.

Affected paths: asset_sources/item_icons/bake.py, abbey4/art/item_icons/, pole_weapon_art.gd, equipment.gd, overlay.gd, menu_theme.gd, tools/item_icons_test.gd, documentation/item-icons.md.

## 2026-12-24T00:12:30+01:00

Reworked native weapon directional carries and geometry: cutting faces of axe and halberd project down in end-on and diagonal views, spear and halberd retain full length with a longer shaft behind the grip, mace matches the compact axe carry and north-facing axis. Updated matching attack, recovery, contact and reach data without changing damage, and shortened/re-profiled the inventory mace head with aligned diagonal sides. Rounded pendant-chain arches, kept ring artwork, selected the highest-value equipped cross, refined scroll flare/tattering and removed both uninterrupted diagonal edge stripes. The EQ preview is full opacity and fixed south; town, village, map and camp actors share the dungeon's two-layer contact shadow at 25% opacity. New generated floors use deterministic irregular branching room unions, true non-walkable black exterior, exterior-only gates, chapel, three-cell block, and native physically lit pew/altar/rusty gate assets. Independently breakable bars remove collision and shadow and persist without loot. Legacy visited floors preserve exact layout and IDs; cache key tracks generator version, and fast navigation stamps exterior/uses analytic single-contact checks while retaining exact resolver fallback. QA includes independently generated seed matrices, actual gameplay screenshots, a 135-plan comparison of old generator data, and a material namespace clamp preventing filtered wall relief from flashing as hero embers.

Affected paths: abbey4/wardrobe.gd, blade.gd, pole_weapon_art.gd, equipment.gd, jewelry_art.gd, actor_contact_shadow.gd, surface views, expedition/, dungeon_prop_art.gd, prop_shadow_data.gd, painting.gd, paving.gd, ink.gdshader, lantern.gdshader, roof_fissures.gd, tools/, Play.ps1, asset_sources/item_icons/ and dungeon_props/, documentation/.

## 2026-12-23T23:44:59+01:00

Reduced the native pendant disks, bezels, embedded gems and Christian crosses by approximately 25%, preserving the elongated Latin-cross shape. Redrew metallic chains and fibre cords as the user's asymmetrically laid-out reference loop, with a much longer arch and a loose rounded turn on the right. Bare cord pendants now use the same individually patterned polished cabochons rather than irregular raw specimens. Redrew plain and gem-set ring bands from exactly the same north-near camera orientation, with physically consistent near-outer and far-inner-wall reflections. Preserved item IDs and the native 32-pixel grid. Removed the heavy dark parchment outline from the sealed scroll in favor of restrained warm edge shading. Expanded icon audit for the revised connected silhouettes and palette.

Affected paths: abbey4/art/item_icons/, abbey4/tools/item_icons_test.gd, abbey4/tools/jewelry_test.gd, asset_sources/item_icons/bake.py, asset_sources/item_icons/bake_jewelry.py, documentation/item-icons.md, documentation/jewelry.md, documentation/update-log.md.

## 2026-12-23T23:39:44+01:00

Re-rendered ring bands from native projected rounded metal geometry and specular reflections, narrowed gem-setting shoulders, rebuilt front-facing pendant bezels and chain loops with correct Latin-cross proportions, and added 27 unmounted gemstone cord pendants. All 198 jewelry icons have clean connected alpha silhouettes, save-safe unique IDs and native inventory cells. Cleaned sealed-scroll corner pixels; added an alpha/perimeter inspection rule to the art checklist. Shortened battle-axe total length by about 25%, extended six native shaft pixels behind the grip, and moved normal carry to near-horizontal; all attacks, visible contact geometry, inventory icon and reach marker reflect the shorter shaft. Bishop vestments share the tunic shoulder fit with monk habits, preserving cuff flare and embroidery. Updated the older mounted-lantern regression to expect preservation of oil above ground in accordance with the preceding user-requested change.

Affected paths: abbey4/wardrobe.gd, blade.gd, pole_weapon_art.gd, equipment_data.gd, jewelry_art.gd, garment_art.gd, item art atlases and bake sources, tools/, Play.ps1, documentation/.

## 2026-12-23T23:27:47+01:00

Reworked single-sided axe and reference-based halberd heads to turn their blades downward in carry and follow the swing during attacks. Grounded full-length polearms and corrected At Ease shield layers in both hands and eight directions. Rebuilt 171 jewelry icons around plain wedding bands and rounded gem settings, revised diagonal chains, elongated Christian crosses in icons and native clothing, standardized weapon icon angle and remade sealed scroll. EQ and hiring portraits use normal ready poses, non-knight hover panes are compact and row-aligned, town hire offers exactly match all three wandering knights (recruits leave the wandering pool and retain saved crests), village offers exclude knights. Settings keeps a consistent frame across tabs, Studio uses one fixed pixel pitch. Lit torches and lanterns consume condition only underground, monk shoulders use the tunic cut, and wilderness trees use complete smooth opacity with silhouette-projected shadows and fixed daytime lighting. Added focused ground-light/habit regression plus expanded direction, icon, UI, roster and wilderness tests.

Affected paths: abbey4/abbey.gd, garment_art.gd, equipment.gd, expedition/, settlement_population.gd, heraldry.gd, item art sources/atlases, jewelry_art.gd, pole_weapon_art.gd, wardrobe.gd, sprite_studio.gd, tuning.gd, painting.gd, lantern.gdshader, tools/, Play.ps1, documentation/.

## 2026-12-23T20:57:00+01:00

Implemented halberd and battle-axe with independent native single-edge head geometry, 32px item icons, exact sweep-facing blade direction and contact-aligned trails, both hands and eight headings, rest/carry/guard/walking/air/action poses and detached Studio testing. Halberds use sword body slash and spear thrust damage at higher stamina cost; battle-axes use lower damage than mace for normal and charged pass-through swings. Both smash large dungeon obstacles on contact, integrate shop/spawner and a backward-compatible rare chest pool. Mace and torch recoil at first enemy contact with orange sparks from the real collision point; shield block and bash use orange impact particles. Added 171 reproducible native jewelry icons covering all 27 stones and plain ring/disk/cross in bronze, silver and gold; preserved old icon atlas, wired equipment, spawner, save-safe ten-ring cap and native worn metal crosses over bare body/tunic, hidden by armor. Simplified recruitment rows, seeded role titles and cognomens, right-side actual portrait and knight-only EQ details with fixed native pitch and clearance. Expanded focused verification for new weapons, Studio, follower rasters, jewelry and hiring; existing gameplay and persistence tests retained.

## 2026-12-23T20:33:00+01:00

Corrected the far-side rear-diagonal AtEase weapon depth and ground anchor: north-west/right hand and reflected north-east/left hand now plant sword, mace and spear beside the actual foot, with the torso and near leg occluding most of the far-side weapon. Other headings, authored weapon lengths and approved B normal artwork are unchanged. Expanded native pose and actual dungeon runtime audits with foot-plane and body-occlusion assertions.

## 2026-12-23T20:29:00+01:00

Promoted the user-approved B visual treatment to the shared production Wardrobe: consistent screen-left native highlights across handedness, distinct rear/profile armour pigment and unchanged silhouettes, shield/crest projection, weapon contacts and AtEase art. Retained A only as an explicit review fixture, with frozen exact approved A/B raster, relief and crest hashes and bounded handedness-cache checks. Corrected elderly frontal braided hair so both braids overlay sleeves where they cross, preserving cane and gripping hand pixels exactly; side/rear and adult female hair are unchanged. Added focused braid overlap regression for all three lengths and front headings plus actual Studio/Test capture.

## 2026-12-23T20:22:00+01:00

Refined the follow-up feedback. Town/Village map titles use the larger Alagard heading while dates and location/interaction text remain the small native font. Plain dropdown X controls have fixed 50% opacity and unchanged click targets. Replaced application cursor warping with Godot captured relative gameplay motion at non-default sensitivity; combat and Sprite Studio Test use a bounded virtual pointer, while menus, inventory, popups and World Map use native absolute desktop movement. Release capture on pause/focus/menus and preserve click alignment, including selective loot. Native reticle shape/pitch unchanged. See pointer-input.md for research and physical latency limitations. Female hair choices now Short/Medium/Long and braided, with elderly female options carrying (F); the elderly rig wears front-parted hair in all headings, layers locks under arms, and solves the cane elbow on the actual shoulder-to-grip chain. Reworked AtEase only with even planted feet, screen-left mirrored lighting, rear/profile armor, directional shield depth and foreshortening, straight grounded sword and flanged mace, pointed upright spear, lowered palm and subtle ground projection. No added dark outlines. Added an opt-in ordinary wardrobe review subclass and A/B harness for fixed-screen metal highlights and differentiated profile/rear plate pigment; existing ordinary gameplay sprite silhouettes, contact masks, and default renderer remain unchanged pending user selection. New tests cover map headings, elderly native gait/hair and ordinary-wardrobe comparison; existing tests expanded for captured motion and loot clicks.

## 2026-12-23T19:52:00+01:00

Moved the read-only run Codex directly to the main menu and kept Game Demo slot navigation intact. HUD and World Map text use the same small native menu font; Hair color labels use the same typography. Native and custom dropdown close controls are plain inset X glyphs with no empty header padding; wide swatch strips fit the available columns. Added the common eight natural cloth colors (brown, beige/yellow, white, black, red, green, blue, grey), including black and white elderly coats; fixed ritual clothing and arbitrary saved dyes remain intact. Female and elderly loose/plaited hair follows the posed back plane in the rear diagonal headings; all Studio body types have a neutral-grey swatch. Added native AtEase poses for sword, spear and mace in both hands and eight headings, activated after more than ten seconds of inactivity and immediately interrupted by movement or input. Existing wandering town knights pause in this pose for 5–18 seconds at randomized intervals; ordinary residents and recruited formations are unaffected. Male Sprite Studio Test can also exercise the idle pose. Reworked the custom pointer to keep adjusted motion authoritative, coalesce native cursor synchronization, and avoid treating warp echoes as physical movement; all body types in the Studio test area face the adjusted cursor. Added focused pose, runtime, hair, cloth, UI and pointer stress checks to the verification script. See the accompanying combat, natural-clothing and rear-hair documentation.

## 2026-12-23T19:33:00+01:00

Repainted Heliotrope into a slanted green bloodstone slab with irregular inclusions and waxy reflection; added branching red seams to metallic Hematite. Only those two atlas digests changed. Clarified lesser-known gem display labels with Stone suffix (including Pyrite Stone); kept every save/material ID. Updated contact sheet and name regression.

## 2026-12-23T19:26:00+01:00

Added the 22 approved new lapidary inventory illustrations, excluding Magnet and preserving all 46 existing atlas entries byte-for-byte. Individually authored native crystals, matte specimens, layered stones and metals based on the Gemcyclopedia and specimen photographs. Registered inert inventory material IDs and spawner coverage without altering natural loot or implementing supernatural powers. Extended the source atlas and native icon audit; added real EQ/save regression and the labeled contact sheet. See gem-icons.md.

## 2026-12-23T19:12:00+01:00

Moved the native Habit dye row immediately below its matching Monk or Nun habit selector in the Body dropdown. Added explicit control ordering checks to habit_palette_test.gd.

## 2026-12-23T19:04:00+01:00

Consolidated the black, brown and white monk and nun clothing choices in Sprite Studio into one garment each with three exact native fabric dye palettes. The male Monk's habit is one new inventory/shop/spawner/wardrobe-drop item; legacy owned colored robes and old save/settlement/roster IDs remain compatible and retain their original rendering. No changes to the existing native garment geometry, materials or silhouettes, and Sprite Studio remains detached from live inventory. Added habit_palette_test.gd coverage for visual parity, selectors, icons and save compatibility.

## 2026-12-23T18:58:00+01:00

Implemented hireable persistent parties in Town and Village Taverns (`expedition/follower_roster.gd`, `expedition/expedition.gd`, `run_store.gd`): randomized equipped knights and future specialist roles, upfront gold, eight active members maximum. Native directional followers trail on the world and settlement maps; all living members stand around campfires. Dungeon knights fight autonomously with native contact, shared enemy loot and persistent HP; noncombatants wait by the entrance until Calm and then regroup using navigable routes. Added outdoor forest, road and plains encounters on V (`expedition/wilderness_*.gd`, scene, `world_region.gd`): single existing enemy, native trees and stump with collision/lighting, fading canopies, natural props and soft daytime sunlight, shared combat and one-time loot, separate checkpoint and exact World Map return anywhere after clearing the encounter. Added five focused integration checks and the 288-case native contact regression to Play.ps1, with separate follower stress profiler. Actual graphical follower (51), wilderness (74) and surface party (19) checks passed; stress walking physics p95 reduced to 1.29 ms with eight knights; intentionally synchronized eight-knight strikes remain costly on Intel UHD (48.46 ms physics p95). See followers.md and wilderness-encounters.md. Cooking, herbalism and clerical specialist abilities remain future mechanics.

## 2026-12-23T18:43:00+01:00

Alchemy design review only: created alchemy/herb_powers_roguelike_V2.xlsx (43 reviewed, 13 recommended, 30 excluded) and alchemy/gem_powers_roguelike_recommendations_V2.xlsx (207 reviewed, 28 recommended, 179 excluded, 113 archived). Preserved historical source evidence, mapped powers to current or proposed game mechanics, marked exclusions and overlapping effects with rationales, and excluded undescribed gems from the active list. Verified both new Excel files on reopen. No effects wired into gameplay.

## 2026-12-23T18:28:00+01:00

Reverted the Cairn title trial to the previous native Alagard display title, leaving the local specimen file untracked. Sprite Studio now has real independently checkable Head and Body dropdowns for male/female clothing. Group alternatives replace only their own layer, optional layers can be unchecked, exclusive mitre/vestments retain their clearing rules, the primary color picker sits beside each closed field and per-layer swatches/pickers remain inside. Scrollable popup, gold native checkmarks and a working X; Studio remains detached from the live player. Unified standard and compact tapered UI silhouettes at four native steps, safe dropdown text/arrow gutters and reserved close header on native option menus. Refined female apron continuity, projected bust coverage, profile neckline, rear-draped hairstyles, moving slim cowl/veil and edge-on nun pendant; Brown veil replaces Tan. Male armored cape covers pauldrons, rear mounted lantern post is outside the hood/head, cassock pendant follows profile and coherent cloth rows follow the neck and gait. Added female_pose_refinement_test.gd, cassock_walk_test.gd and cowl_lantern_depth_test.gd to Play.ps1; retained existing exercise and isolation checks. Native/actual Studio layers 53/53; female refinement 8 headless and 13 actual plus five prior female audits; cassock 309/309 and general garment 582/582; male cowl/lantern 5025 native and 13 actual, plus mounted light, hood, lantern toggle, camp, shield depth and hero light regressions. Real game-flow, Creator, Heraldry, settlement population and isolated Studio also passed.

## 2026-12-23T18:12:00+01:00

Main-menu title-only local Cairn Specimen Study font trial: uses the supplied 20px-native study at 40 logical pixels, nearest sampling, no antialiasing and fixed oversampling. Buttons, other headings and body fonts unchanged. The optional local study is not redistributed because its source notes a commercial specimen; fresh checkouts and exports retain Alagard. The menu resize audit tests the local font when present and portable fallback otherwise.

## 2026-12-23T18:06:00+01:00

Town and Village now each reroll 20 Pale-skinned native residents on entry: common men and women with the requested independent clothing/headwear probabilities, one bareheaded priest, one monk in matching explicit cowl and habit, one nun with white cowl, habit, matching veil and apron, and two elderly residents with male/female haircut families. Town adds three armed randomized knights with guaranteed tunics and transient rerolled crest pigments. Native rig poses are cropped at their real foot anchors, ground-Y sorted with scenery and the player, spread through walkable space and wander/idle without blocking the player or altering save/inventory state. Bounded pose cache, rolling diagnostics, staggered maximum two builds/one expensive raster per frame. Optimized CPU stress median 3.08ms Town/2.86ms Village (p95 15.48ms/10.42ms); actual Intel UHD median ~16.6ms with active residents, versus ~16.6ms with population updates paused; 28/28 headless and actual GL, surface travel, action hints, Studio isolation and game flow regressions passed. World map, Shop and isolated Studio Test remain unpopulated. See world-map.md.

## 2026-12-23T18:00:00+01:00

Heraldry Colors panel now has aligned, equally spaced field/charge pickers, omits the Bronze swatch (legacy color/index remains available via picker), uses three separately pointed native palette chips and omits the 48px preview/Credits buttons; source and attribution records retained. Added bounded three-slot randomized native town crest helper, preserving the player crest cache. Heraldry palette audit 8/8 headless and actual. Female medieval dress gains exposed neck and lightly lowered neckline with a single native dress-color row, preserving nun coverage and apron strap margins; all 104 frames audited, neckline 11 actual/7 headless. Corrected stale elderly Studio assertion to accept the deliberately introduced female Idle while preserving look, 16/16 headless.

## 2026-12-23T17:46:00+01:00

Female apron narrowed to a five-native-pixel fall and lowered three-pixel bib, exposing dress all along the sides and upper chest with two one-pixel shoulder straps; rear shows straps/waist tie rather than front panel. Added four distinct grounded female Idle poses in all eight headings, 3fps Studio playback and detached Test Idle/Walk/Pray transitions. Apron/Idle audit 10 headless /12 actual, clothing 19 headless /26 actual, female body 7/7, hair 11/11, isolated Test 29/29. Settings tab/spawner margins doubled to 24px with 14px row spacing; actual native viewport remains fitted. Native ColorPickerButton subclass paints the chosen color continuously to the pointed rim with transparent corner mask, without changing built-in popup, signals or selected dye; shared tint mask avoids arbitrary color cache growth. Actual picker+padding audit 11/11, headless 8/8, menu theme 38/38 and actual resize/fullscreen 58/58, enemy spawner 26/26 and inventory 671/671.

## 2026-12-23T17:35:00+01:00

Simplified Character Creator: omit unrecorded patronage, always use Edit Crest, remove unlocked cognomen and roll-explanation text, widen identity fields, maintain a no-replacement cognomen deck across appearance changes and avoid repeats across refresh boundaries. Compact pointed Seed field accepts only ten ASCII digits, left-pads short nonempty values, preserves empty/random behavior and validates positive signed-32-bit range. Removed Wear and Studio trail tattering sliders from both Visuals and Mechanics; existing persisted runtime values and explicit reset defaults remain intact. Creator UI audit 12/12 actual plus 14/14 headless including hidden settings save/reset, patronage regression 0 failures, menu theme 38/38, resize/fullscreen 58/58, sword tattering 249480 monotonic samples and 3456 pose variants with 0 failures.

## 2026-12-23T17:31:00+01:00

Female Studio wardrobe now supports white rectangular waist-tied apron, dyeable lined veil, raised/lowered dyeable cowl, and black/brown/white nun habit with flared sleeves, rope belt and Christian pendant. Hood-up fully occludes every hair length/braid, the veil layers over the cowl, its lining remains white, and the pendant stays visible atop the apron. All eight headings and Walk/Pray clips share native material/pigment masks and are available in isolated Studio Test. Pointed compact color swatches now used in Sprite Studio. Female clothing actual audit 22/22, original female 7/7 and hairstyle native audit 11/11; live player and inventory unchanged.

## 2026-12-23T17:29:00+01:00

Completed the pointed-control audit beyond standalone buttons: Name, Cognomen, world seed and patron search inputs, all normal/read-only/focus styles, Settings and Heraldry tabs, selector highlights, dropdown hover rows, Heraldry color swatches, and enemy-spawn cards now share the pointed look. Added a 16x13 native compact shape with four-pixel taper and 10-logical-pixel tiled nine-patch margins instead of compressing the taller button mask. Preserve flat unornamented centers, exact 2x2 logical texels, existing fonts and state colors. Retain the intentionally rectangular inventory cells, window panels and slider tracks. Shared theme 38/38 headless and actual, 58/58 actual resize/fullscreen, Creator patronage 0 failures.

## 2026-12-23T17:20:00+01:00

Selected C pointed-tab button frames applied throughout shared standalone menu buttons and Creator/Heraldry custom actions. Fixed 16x17 native source with symmetric tapered ends, gold bevel rim, no interior ornament pixels, two logical pixels per texel and 14px tiled nine-patch margins. Normal, hover, pressed, disabled and transparent keyboard-focus variants share cached textures; input wells, tabs, item cards, sliders and panels retain appropriate geometry. Menu theme graphical audit 29/29 verifies every button type and state against the exact silhouette, flat interior and pixel blocks. Actual resize/fullscreen 58/58; Creator patronage, Studio isolation, and inventory art passed.

## 2026-12-23T17:15:00+01:00

Replaced the all-Alagard trial with a deliberate two-tier hierarchy. Large game/menu titles, enlarged main-menu choices, Creator and character titles, patron selector, Equipment, expedition dialogs, Armorer, camping and Sprite Studio/Test titles use Alagard at 28–44 logical pixels. Ordinary labels, controls, item names, values, small buttons, tabs, help and tooltips use the restored native manuscript serif, subtly redrawn with curved bowl joins and wedge-like serif details on fifteen ASCII letters, preserving the original x-height, counters and spacing. The existing pre-trial HUD and map fonts are restored to preserve the established legibility/layout. Both menu faces retain exact two-logical-pixel glyphs and fixed 1.0 oversampling. Native two-face audit 11/11; actual menu resize/fullscreen 58/58; menu theme, Creator patronage, inventory, action hints and Studio isolation passed.

## 2026-12-23T17:05:00+01:00

Reversible Alagard typography experiment: Hewett Tsoi's supplied 16px bitmap Gothic font is now the shared menu, default Godot Control and gameplay/HUD typeface, including all HUD style variants, quantities, travel labels and bottom-right interaction hints. Native glyph masks are rasterized and baked as identical 2x2 logical pixel blocks (8–64 logical size caches); fixed 1.0 oversampling preserves text at non-native window and fullscreen scaling. Compacted shelf-packed pages share native-size/outline images; previous font assets retained solely for uncovered characters and easy rollback. Source credit in abbey4/art/menu_ui/ALAGARD-CREDIT.txt. Eight grid and font-coverage checks plus 58 actual resize/fullscreen checks passed; existing patronage layout passed.

## 2026-12-23T16:58:00+01:00

Expanded Sprite Studio hair to six female styles (three lengths and three braided), vibrant orange-red dye, plus male and female hairstyles for the elderly. Removed the female shaved option. Rebuilt symmetrical north/south female arms and rear diagonal bodice, separated cardinal elderly feet, added foot/cane contact shading. Pointer-directed preview heading matches combat. Character Creator short portrait now uses medieval bowl cut; tonsure derives from the same style with a shaved crown. Female audit 19 actual/0 failures; elderly 16 headless and 21 actual/0 failures; Creator bowl audit 8 headless and 10 actual/0 failures. See female-hairstyles.md, elderly-studio.md and character-creation.md.

## 2026-12-23T16:45:29+01:00

Fixed disappearing shared menu bitmap text at non-native resolution. The generated authored FontFile had viewport-dependent default oversampling; at 1.125x, 1.25x and 0.8x its exact bitmap glyph caches were missing. Set the custom menu FontFile alone to fixed oversampling 1.0 and rebake; retain native glyph art, HUD and global project scaling. Actual graphical resize audit 58/58: launcher, settings, character creator, heraldry, equipment, save slots, pause, provisioner and Sprite Studio at multiple fractional scales, maximized 1920x974 and fullscreen 1920x1080. Removed live gauntlet pointer and dropdown gutter, restored conventional warm gold highlights (pressed/selected/disabled/focus remain separately styled); retain source art only. Native main-menu art and gilded borders unchanged. Menu theme 23/23, graphical title 17/17 and headless resize 11/11.

Added Elderly Body type in Sprite Studio: distinct shortened, stooped commoner, grey hair, muted dyeable wool coat, right-hand wooden cane, anatomically consistent layered sleeves and planted/support-lift cane motion. Native 8 headings x (8 walk + 4 idle) = 96 authored material-matched frames, 26-35 native pixels overall depending on view and cane position. Isolated Test stage moves at slow shuffle speed and only plays supported walking/idle. No new live inventory/loot/combat, male/female looks unchanged. Elderly audit 9 headless /12 actual, all passed; see elderly-studio.md.

Also aligned the isolated Test area's remapped attack input with live first-down/last-up semantics: overlapping attack bindings cannot charge a special until all are released and pressed again; GUI Return buttons never start an attack. Real root input tests now exercise simultaneous alternative presses and subsequent true double tap, retaining exact stage/vitals/saved-slot isolation. Studio audit 29/29 headless and actual, female 10 actual checks/0 failures.

## 2026-12-23T16:13:39+01:00

Sprite Studio is now an isolated appearance workshop instead of an equipment grant/save path. Removed live apply callback and Save & Equip action; Return to game resumes the exact previously paused stage. Test opens a Town-derived plain-grey playground with a detached clone of the currently assembled rig, isolated movement and animation clocks, and 2x sandbox-only camera zoom (no scaling of source art). Normal movement/remapped controls, male attack/alternate, guard/jump and C prayer are available; female Walk/Pray only. Escape or Return to Studio returns to the unchanged assembled preview; no real inventory, profile/crest, item acquisition, health, stamina, world location, supplies or slot file is affected. Admin R retains its separate explicitly named live loadout transaction. Updated tests for former Studio gear grants to exercise intentional independent gear transactions instead.

Female Studio body and Medieval dress outfit registry: original native 144x162 joint-driven pixel rig with shaped bodice/waist, shoulder-length hair, pale linen sleeves, cinched leather belt, floor-length overdress with shoe tips, separately dyeable overdress and matching material pixels. Eight headings × eight walking frames, plus eight distinct kneeling prayer poses following existing IronRig anchors. Female body/motion/clothing selectors preserve the separate male preview. No new equipment is registered in the live economy. See female-studio.md.

Expanded antique-gold window ornaments using medieval illuminated manuscript studies (Met Belles Heures, Getty Gothic acanthus and punched filigree). Original repeating 44×44-native frame uses fixed 10-native-texel corner slices and 24-native-texel repeated edge with a 7-native-row decorated band; content remains clear. Dropdown hover renders the gauntlet in its own reserved gutter, preserving selection/keyboard focus without ordinary hover fills and suppressing parent marker. HUD font remained unchanged.

Final actual Intel UHD Godot capture and isolation audit 28/28, including exact saved slot bytes and all live state; male layer audit 43/43, R randomizer and torch 896 pose/43,440 material pixel checks pass. Female 10 actual checks/0 failures across all 72 source frames, fixed white sleeve dye behavior and male preservation; final shared menu 23/23 actual and title 17/17 actual after frame revision. All final captures inspected; added isolated Studio and female audits to full verifier.

## 2026-12-23T16:05:00+01:00

Menu UI overhaul, without replacing the existing gameplay HUD: shared charcoal-grey window theme with faded gold tiled rim, sparse corner filigree, an original native 2-logical-pixel bitmap serif (363 glyphs, independently baked 12–48 size caches; full-width small master glyphs), and a passive native metal gauntlet pointing at actual hovered actionable controls. Ordinary hover fills remain unchanged; selected/pressed/keyboard focus remain distinguishable. Applied to launcher, pause/settings/navigation/controls, both spawners, equipment, creator/patron selector, heraldry, Sprite Studio, expedition save/pause/shops and camp/travel menus. Main menu gets two independent original 104×252 transparent, palette-reduced millefleurs wall hangings, shown at exact 2× and with worn lower edges, inspired by studied late medieval textiles. Asset generation, reference links and reproduction of theme glyph/frame art are documented in menu-art.md and menu-ui.md.

Creator: no redundant recognition or choose-any message, larger character-name title replacing Identity, selected full saint name, feast and patronage below Patronage and at selector bottom. Patronage button reads Choose Patron Saint when none; dice next to it rolls within matching names, or entire eligible pool for unrecognized names. Selector Roll previews appropriate pool without search bias, with explicit confirmation; details scroll for longer records. Wider Name/Patronage field fits actual full button label at 1280×720.

Controls tab adds primary/alternate physical key or mouse remapping with inline capture and conflict detection, Escape cancel, optional clear and reset controls, saved in the existing settings. Both attack and guard count only logical first press/final release across multiple held bindings; native menu click/drag/context controls remain usable. F/Q by default silently collect the nearest reachable loot-only target, including an unlocked chest; never trigger stair, light fixture or camp. Ctrl remains the printed primary action by default, display follows only remapped primary (not F/Q). World Map road/track proximity feather doubled from 7 to 14 native cells; movement speed factors and free interior traversal preserved.

Mace ordinary and special strikes now smash an entire breakable barrel/crate stack with one contact, using the existing collision/loot/debris/shadow and checkpoint path; no effect on locked or indestructible props. A successful enemy hit adds 180ms real cooldown after recoil, including buffering of next action; no cooldown from whiffs/prop hits or other weapons.

Right-clicking owned Lantern in any EQ placement toggles its existing wick state. Off changes native item art and held/mounted flame/material state, stops carried lighting and oil burn, and preserves remaining fuel; manual off survives moving, refill and save/load, old saves default to legacy lit-positive-oil behavior. Right-click cannot light an empty lantern. Game Demo checkpoints the switch atomically.

Focused verification: title 15 headless/17 actual checks; shared frame/font/hover/UI and HUD isolation 21 actual checks; Creator 29 actual checks; Controls 35 headless/actual, world route/radius tests, attack hold actual, shield bash 1,372 and selective loot 43 checks; mace combat 186, exact recoil 660, performance 36, six-stack and persistence regressions; lantern 1,089 headless/actual with equipment and lighting tests. Actual Godot screenshots inspected and delivered. Full verifier includes the new theme, title, remap and lantern regressions.

## 2026-12-23T15:37:22+01:00

Visuals now includes Mouse sensitivity (0.50-2.00x, default 1.00x). It adjusts only game-local relative motion and replays one corrected input for GUI/combat, preserving click, hover, drag, popup, focus and native reticle alignment rather than changing OS settings. World-map movement uses a feathered native road-field lookup: rough terrain 0.75x; near dirt paths 1.15x; cobbled roads and town paving 1.30x. All interior terrain remains traversable; local settlement and dungeon movement and collision are untouched.

Enemy gore fragments now choose world-space landing destinations within the actual blood pool ellipse, accounting for the existing flight and damped hops. Size-scaled burst quantities, native species pigments, blood, sparks and loot are retained. Across five tested species, every settled ground chunk lands within 85% of its pool radius (graphical test); no persistent visible bodies return.

Fixed both causes of Ragged Flare camp fire stutter: the old camp transition clock rewound on exit, and the previous baked bank phase advanced nonmonotonically near seams. The shared fire now uses a continuous independent clock and dedicated bonfire fixture time, fixed 21 FPS cadence, four 48-frame banks over the same bank duration, smooth bank-specific turbulence with no reversal, and a cached surface compositor. All three original candidate appearances are retained; Ragged Flare remains selected. World camp uses a slightly wider 176x99 native view, full original campsite art, seated knight northeast facing southwest, and no Field Camp title. Actual 96-frame lit viewport temporal capture spans a bank handoff; all 95 adjacent transitions changed 111-173 visible native pixels, with 188 distinct frames per selected atlas. Surface compositor averaged 0.418 ms/frame on the Intel graphical test.

Destructible performance: exact indexed native alpha/motion byte overlap replaces per-pixel repeated calls and allocations; flying chunks reuse original immutable atlas subregions rather than independent textures; prop and rubble route cells update incrementally; debug-only route preview rebuilds on demand. Live settled marks are bounded at 4,800; saves retain blood marks and up to 768 solid decorative fragment texels, preserving critical hit/destruction, loot/claims, damage, world and floor identity; cosmetic fragment placement may vary on reload. The atomic slot writer now recognizes the old ConfigFile text format and writes native binary Variants with packed typed mark arrays, cached immutable historical floor marks, temporary file plus flush and rename. Retains actual synchronous commits and compatible old run/profile load, failed-write behavior and death codex precedence. Eight-floor test with 34,400 marks: previous text checkpoint 226.793 ms, warm packed checkpoint 9.766 ms, file 3.24 MB to 1.14 MB. Actual native late-floor impact CPU 14.631-21.728 ms (crate 17.38, barrel 21.728) vs previous 30-55 ms headless; completed-frame readback 29-41 ms in the artificial simultaneous seven-prop stress run. Measured, not guaranteed frame rates. Actual prop and save/reload audit passed.

Added Round wooden shield, separate native eight-direction circular oak face, metal rim and boss, backside grip and independent 32x32 EQ art. Shares the wooden shield's exact functional guard, 65 barrier capacity, 0.58 movement multiplier, knockback and durability including both hands. Never accepts heraldic art. Registered for shops, spawner and eligible new loot pools; separate revision flag preserves already visited floor rewards and partially collected piles exactly. All previous inventory atlas pixels unchanged.

Character Creator now exposes every historical source record in the existing pre-1500 male saint catalog (2,043 exact unique IDs), plus existing reviewed supplemental names and aliases. Dice samples 1,399 distinct eligible given names and chooses a matching patron from the available identities; recognized John and its aliases permit selection among more than 40 Johns. A separate Patronage field beneath the name opens a bounded searchable selector; unknown names require explicit patron choice from the full medieval catalog, rather than automatically continuing without one. Blank names cannot begin a run, and existing forbidden-name rule remains. Manual selection is preserved in compatible or unknown-name edits and saved profile reopens.

Verification: patronage 20 actual checks and 10 hair regression; gore 322 headless/actual; round shield 7,405 headless including actual save and 256 legacy-seed cases, 7,144 actual rendered checks and 1,372 shield bash plus all existing equipment/icon regressions; camp 43 headless/46 actual checks plus surface and candidate audits; mouse sensitivity 25 headless/29 actual checks, World Map 34 actual checks; typed save 13/13, actual dungeon props runtime and independent exact-mask oracle passed. Five explicit checks registered in Play.ps1. Finished in-game captures and actual frame handoff clip delivered; all testing uses disposable saves.

Affected paths: abbey4/Play.ps1, abbey4/art/dungeon_props/flame_candidates/camp_flame_flare.png, abbey4/art/dungeon_props/flame_candidates/camp_flame_forked.png, abbey4/art/dungeon_props/flame_candidates/camp_flame_rolling.png, abbey4/camp_flame.gd, abbey4/character_creator.gd, abbey4/equipment_data.gd, abbey4/expedition/corpse_loot.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/expedition/run_store.gd, abbey4/game_pointer.gd, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/painting.gd, abbey4/paving.gd, abbey4/surface_camp.gd, abbey4/tools/bonfire_alternatives_preview.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/dungeon_props_test.gd, abbey4/tools/enemy_gore_test.gd, abbey4/tools/shield_bash_test.gd, abbey4/tools/surface_travel_test.gd, abbey4/tools/world_v4.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, abbey4/world_region.gd, abbey4/world_view.gd, asset_sources/dungeon_props/bake_campfire_alternatives.py, documentation/bonfire-candidates.md, documentation/dungeon-props.md, documentation/equipment.md, documentation/field-camp-preview.png, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md, documentation/world-map-assembly.md, documentation/world-travel-camp.md, abbey4/data/patron_catalog.json, abbey4/round_shield_art.gd, abbey4/round_shield_art.gd.uid, abbey4/tools/creator_patronage_test.gd, abbey4/tools/creator_patronage_test.gd.uid, abbey4/tools/mouse_sensitivity_test.gd, abbey4/tools/mouse_sensitivity_test.gd.uid, abbey4/tools/round_wooden_shield_test.gd, abbey4/tools/round_wooden_shield_test.gd.uid, abbey4/tools/run_store_latency_test.gd, abbey4/tools/run_store_latency_test.gd.uid, documentation/character-patronage.md, documentation/gore-pool.md, generate_patron_catalog.ps1, documentation/update-log.md.

## 2026-12-23T15:12:22+01:00

Selected the requested C: Ragged Flare campfire animation as the production default for both dungeon and surface camps. The shared hearth anchor, pixel pitch, seeded 128-frame playback, spark cadence, material identity and actual physical light are unchanged; all prior and alternate atlases remain available for comparison. Updated the native flame audit to enforce the measured broader, bright-cored and ragged silhouette of the selected fire rather than the obsolete ribbon-specific perimeter limits.

Selected default and preview reset verified in headless Godot, followed by 41 actual Compatibility dungeon camp checks and the complete actual surface travel camp audit; all passed. Updated the field camp renderer preview with the chosen flame.

Affected paths: abbey4/camp_flame.gd, abbey4/tools/bonfire_alternatives_preview.gd, abbey4/tools/dungeon_camp_test.gd, documentation/bonfire-candidates.md, documentation/field-camp-preview.png, documentation/world-travel-camp.md, documentation/update-log.md.

## 2026-12-23T15:09:13+01:00

Unified the screen-space mouse reticle at two logical display pixels per native cell in the launcher, menus, popups and every gameplay zoom, retaining the shared pointer style, precise input and the separate scaled native world guard/motion indicators. The loot-marker pulse now repeats every seven seconds, retaining its exact 38-native-pixel height, longer pulse, tattered pattern sequence, and persistent base shimmer. World-map paths now cross all interior water, architecture and scenery; only the outer territory outline/image boundary blocks movement. Map editor placement and dungeon/local settlement collision rules remain distinct. Removed the Lantern refilled and Rested until dawn success notices.

First-floor fissures use finite roof-to-floor 3D shaft volumes instead of any forced screen-space direction or extrapolated top edge. Native eye/ground rays intersect fixed shaft cylinders in world space with foreground-height occlusion; opposing camera viewpoints rotate and foreshorten naturally. White steady bonfire-strength lighting, day/night fade, puddles and feathered Wear are unchanged. Strict rendered optical-only checks cover six approach angles, including passage north of the source and near axial projection.

Combat: separate the original RMB bash 0.20-second input window from a wider 0.30-second LMB alternate-attack window (speed-adjusted). Normal sword/torch/mace windup increases by 0.09 seconds to allow late conversion before release and without undoing a hit; release/recovery and special gestures remain unchanged. Identified hit-frame CPU spikes from rebuilding hidden inventory controls, drawing all previously accumulated blood/debris, scanning a broad mace motion plane and constructing the full charged visual wake before a pending impact; also first-kill source image readback/palette scanning. Hidden inventory refresh now returns without rebuilding, reopening rebuilds from authoritative gear. Persistent paired stain canvases append only new native marks and rebuild on removal/pruning/resume. Sparse exact ranked head-mask contacts, cached authored trajectories, lazily built visual charged wake and background source pigment decode with imported-image fallback preserve visible results, precise collision, recoil, tattering, gore and save behavior. Actual CPU timing on Intel UHD game: hidden equipment refresh 8.208 to 0.003 ms; ordinary first lethal mace hit 43.997 to 6.264 ms; charged nonlethal 28.834 to 13.192 ms; charged lethal 25.612 to 10.345 ms. Existing synchronous prop-destruction checkpoint retained to avoid persistence regressions (about 30 ms with 4,300 saved marks). Timings are logged, not machine-dependent test thresholds.

Camp rest now fades fully to black before the health/stamina and simulated-dawn transaction. Failed checkpoint rolls back time/vitals and returns to the seated menu; successful rest fades back to gameplay after restoration, reversing the existing seated transition. Field camps composite the full native dungeon campsite base (ring of stones, bedrolls and debris) using the existing center anchor and flame, not a lone floating fire. Seated left support palm is nearer the hip, with a shorter, nearly straight arm and slight torso lean; all eight directions, robes, armor and transition frames audited.

Created three optional original native flame animation alternatives: A Forked Updraft, B Rolling Hearth and C Ragged Flare. Each 36x30 cell atlas includes 128 frames, 125 distinct, four seamless banks and consistent native binary alpha. Candidate previews use the actual Compatibility camp renderer at identical camera, clock and physical light, with reproducible generation scripts and sprite GIFs for selection. The existing default is unchanged pending the user's choice.

Validation: 117 actual pointer checks, 27 actual world-map checks, 32 oil/refill checks, 13 loot-marker checks; 675 headless/689 actual GL roof checks and exact cache-disabled Linux cold shader link 1.17s (complete audit 10.84s); 2,841 actual rest-pose checks; dungeon camp 39 headless/41 actual and surface travel passed including blackout and exact bedroll texel tests. Combat latency 36, live spear/mace 126, recoil 660, gore 272, wet footsteps 18 and inventory preview 88 passed. Candidate atlas and live-render audits 8 headless/13 actual passed; original default retained. Three focused regressions registered in Play.ps1. Finished in-game captures and native frame animation proposals recorded. No user save changes.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/blade.gd, abbey4/camp_flame.gd, abbey4/equipment.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/game_pointer.gd, abbey4/iron_rig.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/roof_fissures.gd, abbey4/surface_camp.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/game_pointer_test.gd, abbey4/tools/loot_marker_test.gd, abbey4/tools/oil_drag_test.gd, abbey4/tools/rest_poses_test.gd, abbey4/tools/roof_fissures_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tools/surface_travel_test.gd, abbey4/tools/world_v4.gd, abbey4/wardrobe.gd, abbey4/world_region.gd, documentation/aesthetics.md, documentation/asset-pipeline.md, documentation/combat.md, documentation/corpse-loot.md, documentation/equipment.md, documentation/field-camp-preview.png, documentation/game-flow.md, documentation/lighting.md, documentation/world-map-assembly.md, documentation/world-travel-camp.md, abbey4/art/dungeon_props/flame_candidates/camp_flame_flare.png, abbey4/art/dungeon_props/flame_candidates/camp_flame_flare.png.import, abbey4/art/dungeon_props/flame_candidates/camp_flame_forked.png, abbey4/art/dungeon_props/flame_candidates/camp_flame_forked.png.import, abbey4/art/dungeon_props/flame_candidates/camp_flame_rolling.png, abbey4/art/dungeon_props/flame_candidates/camp_flame_rolling.png.import, abbey4/tools/bonfire_alternatives_preview.gd, abbey4/tools/bonfire_alternatives_preview.gd.uid, abbey4/tools/combat_latency_test.gd, abbey4/tools/combat_latency_test.gd.uid, asset_sources/dungeon_props/bake_campfire_alternatives.py, documentation/bonfire-candidates.md, documentation/update-log.md.

## 2026-12-23T14:37:38+01:00

Moved the exposed-loot item preview from a world-attached tooltip into a fixed bottom-left HUD strip. Each stack remains clickable and independently collectible; remaining stacks stay in place, item names appear on hover above the strip, and the existing fade, Ctrl to Loot All, LOS/reach and no-click-through safeguards remain. Exceptional unusually large piles wrap upward. The standing knight's maximum opaque body height was measured over eight headings and four idle frames: 38 native pixels. The shaft reaches that exact height, and all sixteen masks retain their uppermost tip at pulse peak.

Added eight-direction native rig poses for kneeling prayer with joined palms and relaxed asymmetric sitting (one knee raised, other leg folded, supporting palm planted, free hand resting on the knee). Both poses and a reversible nine-frame SitDown/StandUp transition use the original pixel pitch, separate joint projections and material-aware arm/leg ordering. Existing wardrobe layers and headwear remain configurable; handheld items and their visual light are stowed without changes to inventory, while an accessory-mounted lantern remains attached. All four motions are available in Sprite Studio. Dungeon and field camp views now play the sitting transition during entrance, settle before menu interaction, and reverse it on exit; the originating position, facing, equipment, save/checkpoint and camp physiology remain intact. Verified live bonfire illumination of seated actor material pixels; no global brightness change.

Updated the raw layout cache regression to compare the exact live post-loot-policy plans across a revisit, while separately verifying raw cache immutability and unique IDs. Fixed a CI timeout observed after all Mesa graphics cases had passed: the full cold-render audit now has 35 seconds including EGL setup/draw/teardown; a separate strict 8-second bound applies to the actual cold shader compile/link, measured at 0.99s on independent cache-disabled Linux llvmpipe. Full independent Mesa audit took 10.94s. Retained the real Compatibility foreground shield render gate.

Focused verification: bottom-left selective loot 43 headless and actual, tattered marker 13 headless/15 actual (165/165 expected compositor pixels), existing loot persistence passed; resting rig 2,137 actual Godot checks covering eight directions, eight outfits, native joint/gear masks and reversible motion; dungeon camp 37 headless/38 actual (290/296 seated pixels measurably brightened by the bonfire) and field/surface travel passed. Floor loading 17, major expansion, prop loot, chest loot and nine-floor 4,397 checks passed. Finished actual Sprite Studio/camp captures plus labeled native-pixel comparison sheets. New resting-pose verifier registered. No user save changes.

Affected paths: .github/workflows/dungeon-shader-check.yml, abbey4/Play.ps1, abbey4/expedition/floor.gd, abbey4/garment_art.gd, abbey4/iron_rig.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/sprite_studio.gd, abbey4/surface_camp.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/floor_loading_test.gd, abbey4/tools/loot_marker_test.gd, abbey4/tools/selective_loot_test.gd, abbey4/tools/surface_travel_test.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/validate_shadow_shapes.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/equipment.md, documentation/field-camp-preview.png, documentation/playable-demo.md, documentation/world-travel-camp.md, abbey4/tools/rest_poses_test.gd, abbey4/tools/rest_poses_test.gd.uid, documentation/update-log.md.

## 2026-12-23T14:27:07+01:00

Loot-marker energy now rises in a slower, broader cycle with sixteen fixed height-tapered shaft masks, independently seeded per marker and advanced only once per pulse. The circle and feathered lower shaft retain their continuous shimmer. The bottom-right exposed-pile hint reads Ctrl to Loot All; selective click and partial persistence remain intact.

The Equipment paper doll uses a fixed native crop and ground pivot, without weapon-dependent bounding boxes or scaling. All shield, spear and mounted lantern changes preserve the same character position; long weapons fit. Removed settings tab overflow arrows and both redundant spawner tabs, retaining the dedicated visual spawners through Navigation in the appropriate demos.

First-floor fissures use the same shadow-aware illumination and radius as the bonfire, neutral white and steady except for smooth calendar daylight. Projected shafts reach the top of the view, with depth-aware architecture and actor occlusion. Several small, independently sized pools are dispersed near each shaft, not tied to the landing point; feathered wear and grounded liquid reactions remain active at night.

Mace trails are capped at the first actual native contact sample and fade at the impact point through recoil rather than completing a fictional sweep after contact. Whiffs retain the full authored trail; contact masks, stamina and durability tattering are unchanged.

Rebalanced object loot independently of placement: 25% chance of loot for breakable container families, wardrobe and mineral outgrowths, no loot from ordinary furniture or cocoons. New upper floors retain one guaranteed accessible chest and occasionally a second locked iron-braced chest with guaranteed premium contents reserved for future unlocking. Locked chests have native eight-direction iron overlays, normal/material maps and dedicated shadow geometry, remain solid and cannot be smashed or looted until unlocking is implemented. Legacy visited floors preserve chest positions and already-exposed/partially collected loot.

Enemy deaths return to immediate blood and debris bursts instead of visible persistent bodies. Burst area, count and chunk size follow species size; solid pigments are sampled from existing native enemy atlases so distinct flesh/scale colors survive. Blood, debris, legacy loot records and already-claimed states persist without replaying old deaths. Static archaeological remains are separate props and unchanged.

Focused checks: marker 11 headless/13 actual GUI and selective loot 42; equipment pivot 88 actual, pointer 68 headless and enemy spawner 26 actual; roof 360 headless/369 actual GL including hard occlusion and daytime/dusk/night; wet footsteps 18 headless/24 actual; mace 660 headless/664 actual; species gore 272 headless and actual, recovered enemies 372, shadow binding 33, persistent loot and fresh-process resume passed; 52,000 deterministic balance samples and 16 focused prop loot/locked chest checks. Integrated spear/mace live 126, shield bash 1,146, combat polish 1,023, continuous aim 12,936 checks passed. Five new regressions registered in Play.ps1. Verified finished gameplay captures; no user saves modified.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/dungeon_prop_art.gd, abbey4/equipment.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/prop_shadow_data.gd, abbey4/roof_fissures.gd, abbey4/tools/chest_loot_test.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/dungeon_prop_expansion_test.gd, abbey4/tools/dungeon_props_test.gd, abbey4/tools/enemy_spawner_test.gd, abbey4/tools/game_pointer_test.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/nine_floor_test.gd, abbey4/tools/puddle_footsteps_test.gd, abbey4/tools/recovered_enemy_test.gd, abbey4/tools/roof_fissures_test.gd, abbey4/tools/selective_loot_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/validate_shadow_shapes.py, documentation/combat.md, documentation/corpse-loot.md, documentation/dungeon-props.md, documentation/dungeon.md, documentation/enemies.md, documentation/equipment.md, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md, abbey4/art/dungeon_props/chest_locked.png, abbey4/art/dungeon_props/chest_locked.png.import, abbey4/art/dungeon_props/chest_locked_material.png, abbey4/art/dungeon_props/chest_locked_material.png.import, abbey4/tools/enemy_gore_test.gd, abbey4/tools/enemy_gore_test.gd.uid, abbey4/tools/equipment_preview_test.gd, abbey4/tools/equipment_preview_test.gd.uid, abbey4/tools/loot_marker_test.gd, abbey4/tools/loot_marker_test.gd.uid, abbey4/tools/mace_recoil_trail_test.gd, abbey4/tools/mace_recoil_trail_test.gd.uid, abbey4/tools/prop_loot_balance_test.gd, asset_sources/dungeon_props/bake_locked_chest.py, documentation/update-log.md.

## 2026-12-23T14:08:20+01:00

Loot-marker tooltip items are directly clickable: a click takes the displayed stack only, preserves the other rewards and the marker, and removes the marker when empty. Partial selections persist across the floor ledger, fresh process resume and corpse/chest persistence. Ctrl continues to collect the remaining pile; expired, hidden or stale tooltip inputs cannot collect or strike.

Double-tap RMB with a shield for a stamina-intensive (30 stamina) 0.24-second grounded guard dash. Existing shield poses and reticle are reused; the actual shield-contact mask gates the zero-damage knockback, with buckler/wood/iron strengths of 245/355/485, and each target can be pushed only once per bash. A successful contact triggers amplified block flash/sparks; misses do not, and holding RMB returns to ordinary guarding. Collisions and interruptions remain respected.

Water and pooled blood respond to grounded footfalls from both player and enemies: short material-clipped waves and sparse native-pixel droplets, distinct liquid speed and damping, with bounded transient state and unchanged categorical materials. Floor 1 alone has deterministic roof fissures, three separated sites per plan where clearance permits, with pale shafts illuminating the floor in daytime, fading smoothly near sunset and returning at dawn. The pools remain beneath the fissures at night, with smoothly feathered local floor Wear (up to +1.25) and no alterations to collision or saved layout. Fixed the first-draw ordering of static relief and dynamic material canvases, so baked flagstone and liquid tags survive the first real render.

Focused checks: selective loot 42 actual GL checks, shield bash 1,149 actual GL checks, roof fissures 118 headless/124 actual GL checks, wet footsteps 18 headless/24 actual GL checks (40 water and 29 blood native wet texels changed, zero dry changes; material buffers byte-identical). The southern shield foreground audit now also runs against the real Compatibility framebuffer in Linux CI; 33/33 actual local graphics checks passed, and deliberately suppressing the seam correction produced the six expected failures. Four new tests are registered in Play.ps1. Captured finished gameplay framebuffers, including dusk/night behavior and actual liquid detail crops. No user saves modified.

Affected paths: .github/workflows/dungeon-shader-check.yml, abbey4/Play.ps1, abbey4/abbey.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/roof_fissures.gd, abbey4/wet_motion.gd, abbey4/weathering.gd, abbey4/tools/puddle_footsteps_test.gd, abbey4/tools/roof_fissures_test.gd, abbey4/tools/selective_loot_test.gd, abbey4/tools/shield_bash_test.gd, abbey4/tools/south_shield_depth_test.gd, corresponding Godot UID files, documentation/combat.md, documentation/corpse-loot.md, documentation/dungeon-props.md, documentation/dungeon.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-23T04:16:00+01:00

Fixed the recurring SE left-hand shield torso seam and mirrored SW right-hand case with an explicit foreground shield-rim invariant; all shields retain their real depth in idle, walk, guard and strikes. Rebuilt north idle sword axis in both hands and both lateral spear profile axes without changing blade or shaft length. Southern sword sweeps composite onto the final visible shield face only, including the fine heraldry correction. Other actor pixels, physical contact masks, and weapon/arm depth remain unchanged.

Loot marker pixels now shimmer between dim translucent gold and their original full gold, with deterministic independent phases and a smooth ascending pulse on the shaft; occlusion, tooltip, fade and pickup remain independent. Corrected the small demon shadow bug at its root: contact shadows darken pigment, not categorical surface IDs, avoiding false flame-colored pixels over blood. A creature's recoil locks to the exact previous presented heading instead of a stale strike vector; Drake retains native pigment during hit and its heading survives saved recoil and death. Boulder candles are drawn as attached host-stone sprites at credible upper-facet contact points; native wax collars/drips, light wick and ground anchors agree.

Reversed the visual Head/Body columns (outer layers first) while keeping internal canonical order and drag routing. Mitres and bishop vestments now automatically stow all displaced column items safely. One stock cowl has a shared dyed raised icon regardless of state; right-click toggles its existing slot, with old saved cowl items retained. Removed Refill Lantern and Drink Potion buttons. Rations and potions consume through a double-click or drop on the actual wearer silhouette; counts, restoration, and checkpoint are atomic with rollback on failed writes. Oil-on-lantern behavior is unchanged.

Enemy Spawner moved to Navigation, including arena access; Navigation and spawners have no global Back/Reset/Save footer. Removed stack remaining-hits notices and gratuitous spawner feedback; formalized the minimal interface rule in aesthetics.md. God mode now honours the same Admin setting on all expedition floors and prevents health/stamina depletion including hunger/fatigue caps; protection and durability remain independent. The shared reticle uses event-driven cached geometry, unbatched raw mouse updates and subpixel aim-motion detection; it stays aligned to input rather than altering OS pointer speed.

Targeted validation: 2,660 actual shield/weapon depth checks plus 8 actual carry checks, existing 16 + 64 right-hand, 160 north-west and 12,936 continuous aim checks; 67 headless/23 GPU loot marker checks (126/126 native pixels matched); 4 headless/11 GPU enemy visual, 372 recovered enemy/save and 20 shadow checks; 547 actual candle checks; 392 equipment model, 1,035 actual equipment column, 28 actual consumption, 667 inventory icons, 486 hood, 87 actual/67 headless pointer checks; 22 God mode, 26 actual spawner, 31 oil drag, 39 durability, 28 camp, full inventory/spawner, prop stack and launcher navigation regressions. Five new regression scripts registered in Play.ps1. Every launch-verifier check passed across the complete initial run and targeted tail reruns; revised the obsolete dual-stock cowl assertion and cleaned off-tree candle-test viewport ownership so strict logs exit cleanly. Nine-floor audit 4,397 checks, combat polish 1,023, heraldic inventory 619. Screenshots captured from actual game rendering; no user saves modified.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/crest.gdshaderinc, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/game_flow.gd, abbey4/game_pointer.gd, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, abbey4/tools/boulder_candles_test.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/dungeon_prop_expansion_test.gd, abbey4/tools/durability_test.gd, abbey4/tools/enemy_spawner_test.gd, abbey4/tools/enemy_visual_regression.gd, abbey4/tools/equipment_columns_test.gd, abbey4/tools/equipment_consumption_test.gd, abbey4/tools/equipment_layers_test.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, abbey4/tools/game_flow.gd, abbey4/tools/game_pointer_test.gd, abbey4/tools/god_mode_test.gd, abbey4/tools/hood_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/recovered_enemy_test.gd, abbey4/tools/south_shield_depth_test.gd, abbey4/tools/starter_recovery_test.gd, documentation/aesthetics.md, documentation/combat.md, documentation/corpse-loot.md, documentation/equipment.md, documentation/game-flow.md, documentation/enemies.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-23T03:48:00+01:00

Removed the ordinary drag-instruction label from Equipment. Enlarged the two grids to show 14 Accessories (7x2) and 48 Backpack (6x8) squares at the existing uniform 68x68 size. Expanded and repositioned the panel to fit all baseline rows without clipping at the 1280x720 logical resolution; existing overflow scrolling and read-only status remain supported. Extended actual input tests to audit all baseline cell positions and drag into the last square of both grids.

Affected paths: abbey4/equipment.gd, abbey4/tools/equipment_columns_test.gd, documentation/equipment.md, documentation/update-log.md.

## 2026-12-23T03:42:00+01:00

Rebuilt Equipment into two dynamic, independently expandable ordered columns with flanking Right/Left arm squares. All item cells use a uniform 68x68 square and native 64x64 icon display. Head expands from cap or cloth cowl, to mail coif, to helmet; an equipped mitre is exclusive. Body expands from optional clothing, to gambeson, to chainmail, to plate, to plain/heraldic surcoat; bishop's vestments prohibit additional Body layers. Dragging to any square in a column routes to the corresponding canonical item category and reorders the visible stack automatically. Show one legal vacant target, only when another layer is possible; full or exclusive columns have no surplus square. Incompatible drops are rejected, replacements and save migration preserve distinct items/condition; prior direct programmatic and Studio choices remain supported. Backpack and Accessories use only their own individual cell borders, no enclosing section box. Sprite Studio has independent head-base, coif, helmet, padding, mail, plate and surcoat selectors, with exclusive-item handling and a scrolling wardrobe pane.

Corrected the large left-hand dark slab in the original tunic icon and derived robe icons without changing the registered native silhouette. Slimmed cassock sleeves and softened brown habit shoulder seams. The cowl head is smaller, and entirely concealed under any coif or helmet; the shoulder cape stays visible. Mail collar, garment and padded hems are retained where compatible with overlying geometry. Raised/folded cowl EQ icons now include readable textured folds and shaded cloth planes. Lifted the existing rations/raw/cooked rough bone pigments again toward aged ivory without changing silhouette or quantity positions. Only the four intended native atlas cells changed, and whole-atlas alpha is identical.

Validation: 379 canonical layer, migration and preservation checks (all 120 body and 54 head order permutations), 472 headless and 472 actual framebuffer/drag UI checks, 39 layered Studio checks, 474 actual ordered wardrobe-stack checks, 355 near-arm checks, 588 actual garment and 489 cowl graphical checks, 668 actual inventory-art checks. Existing 39 durability, 31 oil drag, 619 heraldry, live spawner and inventory regressions passed. Actual full, empty and exclusive Equipment UI captures and layered actor renders were inspected. No user save edits. Four new tests integrated into the launch verifier.

Affected paths: abbey4/Play.ps1, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/run_store.gd, abbey4/garment_art.gd, abbey4/sprite_studio.gd, abbey4/tools/equipment_columns_test.gd, abbey4/tools/equipment_columns_test.gd.uid, abbey4/tools/equipment_layers_test.gd, abbey4/tools/equipment_layers_test.gd.uid, abbey4/tools/garment_test.gd, abbey4/tools/hood_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/studio_layers_test.gd, abbey4/tools/studio_layers_test.gd.uid, abbey4/tools/studio_save.gd, abbey4/tools/wardrobe_stack_render_test.gd, abbey4/tools/wardrobe_stack_render_test.gd.uid, abbey4/wardrobe.gd, asset_sources/item_icons/bake.py, documentation/clothing.md, documentation/equipment.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/update-log.md.

## 2026-12-23T03:27:55+01:00

Fixed an orphaned Sprite Studio feedback label in read-only/standalone preview mode. Create feedback only alongside the actual Save & Equip action. The strict headless garment and independent hood audits now exit cleanly, with 583 and 478 checks and no renderer/resource leaks; no visual or gameplay changes.

Affected paths: abbey4/sprite_studio.gd, documentation/update-log.md.

## 2026-12-23T03:20:00+01:00

Loot preview proximity increased from 22 to 56 world units (corpse edge 15 to 44), independently of existing pickup reach. The marker stem now spans 34–37 native texels, about player height; material masking, 25% occluded visibility, fade, hover and bottom-right hint remain intact.

Added a visual Enemy Spawner under Admin Commands for Dungeon Demo and Game Demo dungeon floors. Five native idle atlas thumbnails rotate slowly through existing headings with fixed pivot and scale. Clicking the tile spawns the chosen species at the nearest collision-safe point to the knight, retaining the 12-enemy capacity and persistent expedition actor IDs. The root GamePointer autoload now provides the same native reticle across the game, pause, inventory, launcher, travel, settings, spawners and embedded popup menus; it cannot consume GUI input or reveal the OS arrow.

Removed the black panel from the tunic palette (soft wool tone floor), corrected west-right/east-left spear profile to a shallow horizontal carry with constant tip and butt length, and added a one-texel northward walking bob. Near-side sleeves and weapons in the E/NE and mirrored W/NW views render above the sleeveless surcoat for gambeson and mail, including attacks, without changing the existing shield-depth resolution. Native rations, raw meat and cooked meat use inset irregular coarse broken bone ends with slightly brighter muted aged-ivory pigments, not polished white knobs, retaining the same raw/cooked silhouette and cooked score marks; all other 43 existing atlas cells are unchanged. Food stack quantities use the clear top-left corner rather than covering the bone at bottom-left. No inner border or clip was added.

Added six independent Clothing (formerly Tunic) items: black priestly cassock with cross pendant, black/brown/white hoodless habits, red-and-gold episcopal chasuble over a pale alb, and patched tattered beggar robes. The bishop's mitre is a separate non-protective head-slot item. The generic raised and folded cloth hoods are independent non-protective headwear in a dedicated Hood layer beside Head; the broad reference cowl ends mid-chest and flares over the shoulders with an independent reusable hood dye. Hoods are compatible with coifs or helmets, not leather caps. Saved test-era habit variants remain available as legacy robe IDs without built-in hoods. The original dyeable tunic remains. Each revised clothing EQ icon uses the exact original native 32x32 tunic-alpha silhouette; joint-driven actor art removes the dark shoulder seam while retaining the authored fabric shading. All garments are registered for shops, item spawner and Sprite Studio, equip normally, survive save/reload, and remain compatible with existing armor and headgear. Historical recreation/museum references are documented in clothing.md.

Focused validation: 63 corpse-loot headless and 18 real GPU checks; 22 enemy spawner headless and GPU each; 38 pointer headless and 56 real graphical checks; 355 native and 365 real rig checks, 10,472 thrust, 160 NW shield and 1,023 combat polish checks; 667 real inventory-art checks; 583 native and 589 actual GPU garment checks; 478 native and 484 actual GPU independent hood checks. Actual finished game framebuffer captures inspected. Added five new regression scripts to the launch verifier, and resolved headless preload timing for the global reticle by binding the already-existing root node at runtime. No user save edits.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/enemy_spawn_cell.gd, abbey4/enemy_spawn_cell.gd.uid, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/run_store.gd, abbey4/game_flow.gd, abbey4/game_pointer.gd, abbey4/game_pointer.gd.uid, abbey4/garment_art.gd, abbey4/garment_art.gd.uid, abbey4/iron_rig.gd, abbey4/item_icons.gd, abbey4/overlay.gd, abbey4/project.godot, abbey4/sprite_studio.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/enemy_spawner_test.gd, abbey4/tools/enemy_spawner_test.gd.uid, abbey4/tools/game_pointer_test.gd, abbey4/tools/game_pointer_test.gd.uid, abbey4/tools/garment_test.gd, abbey4/tools/garment_test.gd.uid, abbey4/tools/hood_test.gd, abbey4/tools/hood_test.gd.uid, abbey4/tools/item_icons_test.gd, abbey4/tools/wardrobe_near_arm_test.gd, abbey4/tools/wardrobe_near_arm_test.gd.uid, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, asset_sources/item_icons/bake.py, documentation/README.md, documentation/asset-pipeline.md, documentation/clothing.md, documentation/corpse-loot.md, documentation/equipment.md, documentation/game-flow.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/update-log.md.

## 2026-12-23T02:46:50+01:00

Corrected the Amphisbaena shadow-frame metadata return indentation after final review. The live actor binding regression passes all 33 checks. No change to model geometry or art.

Affected paths: abbey4/painting.gd, documentation/update-log.md.

## 2026-12-23T02:45:00+01:00

Replaced rounded mobile enemy shadow proxies with true animated model-derived surface occupancy. Recovered the Cantor and Amphisbaena GLBs and original poses from commit 4e08491; reused the Penitent GLB and current pose bake, and the animated Drake GLB. Baked 338 live model poses, 2,704 actual directional projection comparisons, median sub-native-pixel alignment for all four species. One compressed 113 KB Godot resource encodes the model-derived 4-world-unit surface voxels; the finite vertical bit-range ray traversal preserves wings, legs, horns, arms, tail and gaps. Frame, eight-way heading and snapped ground pivot match the existing sprite's exact selection. The small black demon alone uses a cylinder; old synthetic-only compatibility fixtures retain their test proxy. No sprite re-bakes, movement/collision changes, new 3D viewport or user-save changes.

Verification: 33 actor binding checks, 36 actual GPU model-volume checks across 16,384 CPU/GPU ray comparisons (over 99.8% correspondence), 20 live arena shadow checks and 15 existing physical-light GPU assertions passed on Intel UHD GL Compatibility. Also corrected a stale floor-loading test oracle to include the new-game recovered enemy-pool flag, which had caused the preceding Windows CI comparison to fail even though runtime cache copies were correct.

Affected paths: abbey4/abbey.gd, abbey4/painting.gd, abbey4/lantern_visibility.gdshaderinc, abbey4/art/enemy_shadow_voxels.res, abbey4/tools/enemy_shadow_binding_test.gd, abbey4/tools/enemy_shadow_gameplay.gd, abbey4/tools/enemy_shadow_voxel_test.gd, abbey4/tools/extract_enemy_shadow_geometry.gd, abbey4/tools/pack_enemy_shadow_voxels.gd, abbey4/tools/shadow_archive_poses.gd, abbey4/tools/floor_loading_test.gd, asset_sources/enemy_shadows/, documentation/lighting.md, documentation/asset-pipeline.md, documentation/update-log.md.

## 2026-12-23T02:33:00+01:00

Added moving, height-aware dynamic shadows for every live enemy type (Penitent, Cantor, Amphisbaena, Drake and Small Demon). Oriented soft-edged body volumes are evaluated against each physical light source and updated from native actor poses; the winged Drake uses a broader footprint and attack flare. Enemy shadows affect terrain and other actors but not their own receiving sprite. No changes to collision, encounter balance, player equipment-relief lighting, corpse appearance or existing environment shadow geometry. At most twelve active actor slots share the renderer's existing capacity.

Verification: 23 headless actor binding assertions, 15 actual Intel UHD shader checks and 20 live arena rendering checks passed across all five species. Actual game framebuffer comparisons confirm moving directional floor shadows. The Linux GLSL audit now includes moving caster, moving source, self-exclusion, finite ray and height checks, plus source-relative dark garment luminance rather than a brittle absolute brightness threshold.

Affected paths: abbey4/abbey.gd, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/Play.ps1, abbey4/tools/enemy_shadow_binding_test.gd, abbey4/tools/enemy_shadow_binding_test.gd.uid, abbey4/tools/enemy_shadow_render_test.gd, abbey4/tools/enemy_shadow_render_test.gd.uid, abbey4/tools/enemy_shadow_gameplay.gd, abbey4/tools/enemy_shadow_gameplay.gd.uid, asset_sources/dungeon_props/validate_hero_lighting.py, documentation/lighting.md, documentation/update-log.md.

## 2026-12-23T02:28:12+01:00

Imported and developed both recovered enemies from the explicitly provided Windows checkout, leaving the original recovered GLB, reference PNGs, original Drake.blend and generator unchanged. The separate single-headed winged Drake uses the exact original colored mesh pieces, separated into 22 editable animated articulated regions (jaw, four legs, wing meshes, tail, body/head). Kept its olive hide, red wing membrane, ivory horns and distinctive tail. The reproducible native raster bake evaluates the animated Blender timeline, orthographic eight-heading projection and the same woodcut 7-level dither/edge treatment as Abbey4's existing art. Created 624 tight native color and camera-normal/gloss cells across Idle 12, Walk 16, Strike 30, Recoil 8, Fall 12, 2048x1882 paired atlas pages, with integer ground anchors, no scaling, clipping or alpha mismatch. The separate editable animated Blender file and GLB expose five named tracks; contact is Strike frame 16/29, 29 native texels ahead of ground anchor. The separate reconstructed Small Demon uses editable low-poly geometry and named animated shape-key poses informed by the original 48x48 sheet, preserving the hunched, near-black silhouette, thin reaching hand, short legs and small red eyes. Baked 304 native directional cells (48x48 fixed cell, 24/35 ground anchor, 768x912 paired page), Idle 8, Walk 8, Strike 10, Recoil 4, Fall 8. The red lens texels remain readable on face-visible gameplay poses only; the tiny species-specific material flag adds no scene light or body emission. Death withdraws the eyes. Both include registered Godot metadata, alpha-derived native contact masks, source and reproducible scripts.

Integrated distinct native creature definitions, shared physical collision/navigation with species-specific radius grids, and real hit/guard/stun/recovery timing. Drake radius20, base HP8, walk56, 0.62s telegraph, 0.64s recovery, damage26; small demon radius10, base HP2.5, walk83, 0.28s telegraph, 0.36s recovery, damage12. Single contact tick calibrated to actual rendered forward reach plus hero body radius (Drake 70 world; small demon 35), no extra invisible hit beyond reach. New curated Dungeon Demo wave-two small demon and wave-three Drake alongside distinct Amphisbaena; random debug and limitless include both. Newly entered middle/deep nine-floor plans add them by weight, Floor 4 guarantees a Drake, Floor 7 a small demon, Floor 9 still guarantees the original two-headed dragon. Additive recovered_enemy_pool_v1 flag keeps previously visited populations and saved IDs exact, independently from geometry flags, and normal health-by-depth/cap remain. Drake leaves a persistent native fallen body with beast loot, small demon disperses. Both existing enemies and their AI, art and mask resources remain unchanged.

Restored warm reflected fill across the complete registered hero silhouette and weapon while preserving directional equipped-only lighting, independent flame, actual scene lighting and moving environmental light. Wick-local gold haze replaces the former center halo. Enlarged individual loot slots to 72x73 (native icon drawn exactly 2x into 64px), with slightly greater marker offset, hover labels and fade intact; pointer renders in a root-viewport layer above the HUD and item cells, with no input interception or double cursor. Game proximity action prompts share the same logical bottom-right alignment for dungeon, town, village and world map. Retained normal confirmation dialogs and menu controls. Corrected the corrupted tutorial separator characters.

Local Godot 4.8 Windows regressions: 369 recovered enemy checks, 117 actual nine-floor runtime checks, exact prior committed nine-floor layouts for all nine depths for seed 42, standalone 624-cell Drake atlas audit, 568 actual scene-lit/material GPU checks on all eight headings and all five states using Intel UHD GL Compatibility, including front/rear demon red eye visibility. Verified actual rendered gameplay captures at normal lighting and CRT, not illustrative mockups. 246 actual hero lighting GPU assertions, 2,818 hero binding and 864 area-light/9 doorway checks, 61 loot/UI, 16 action hints and six fresh process save resume checks. Existing launch, actual game-flow, major expansion and original Amphisbaena bite/wave regressions pass. Plus reproducible Blender atlas validation for both creatures. Actual 1280x720 final gameplay examples and original sources were inspected; optional GPU test exports real rendered crops. No user save edits. Linux shader revalidation delegated to GitHub CI.

Affected paths: abbey4/abbey.gd, abbey4/action_hint.gd, abbey4/action_hint.gd.uid, abbey4/art/drake_turn_hit_mask.res, abbey4/art/drake_turn_spec.png, abbey4/art/drake_turn_spec.png.import, abbey4/art/drake_turn.png, abbey4/art/drake_turn.png.import, abbey4/art/drake_turn.tres, abbey4/art/small_demon_turn_hit_mask.res, abbey4/art/small_demon_turn_spec.png, abbey4/art/small_demon_turn_spec.png.import, abbey4/art/small_demon_turn.png, abbey4/art/small_demon_turn.png.import, abbey4/art/small_demon_turn.tres, abbey4/enemy_kind.gd, abbey4/enemy_kind.gd.uid, abbey4/expedition/corpse_loot.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/Play.ps1, abbey4/tools/action_hint_test.gd, abbey4/tools/action_hint_test.gd.uid, abbey4/tools/bake_enemy_masks.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/drake_atlas_test.gd, abbey4/tools/drake_atlas_test.gd.uid, abbey4/tools/hero_relief_render_test.gd, abbey4/tools/hero_relief_render_test.gd.uid, abbey4/tools/nine_floor_test.gd, abbey4/tools/recovered_enemy_render.gd, abbey4/tools/recovered_enemy_render.gd.uid, abbey4/tools/recovered_enemy_test.gd, abbey4/tools/recovered_enemy_test.gd.uid, abbey4/travel_view.gd, abbey4/village_view.gd, abbey4/world_view.gd, asset_sources/assets/drake_animated.glb, asset_sources/dungeon_props/validate_hero_lighting.py, asset_sources/recovered/demon_sheet.png, asset_sources/recovered/demon-sheet-preview.png, asset_sources/recovered/dragon-preview.png, asset_sources/recovered/dragon.glb, asset_sources/recovered/README.md, asset_sources/small_demon/audit.json, asset_sources/small_demon/bake.py, asset_sources/small_demon/README.md, asset_sources/small_demon/Small Demon.blend, asset_sources/small_demon/small-demon-all-poses.png, asset_sources/small_demon/small-demon-animation-preview.png, asset_sources/workshop/Drake Animated.blend, asset_sources/workshop/drake_animated.py, asset_sources/workshop/drake_export.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/drake-assets.md, documentation/drake-gameplay-render.png, documentation/drake-native-preview.png, documentation/enemies.md, documentation/lighting.md, documentation/playable-demo.md, documentation/recovered-enemies.md, documentation/small-demon-gameplay-render.png, documentation/update-log.md.

## 2026-12-23T02:09:05+01:00

Expanded Game Demo expeditions from four procedural floors to nine, grouped as Upper monastery (1–3), Middle catacombs (4–6), and Deep cavern (7–9). Each tier uses its existing matching floor and wall art and depth-specific prop/loot pool. New/unvisited floors generate exactly 3, 4, 5, 6, 7, 8, 9, 10 and 11 initial enemies respectively, with maximum HP increasing by 9% of the original creature-specific health for every descent (+72% on Floor 9). Existing enemy kinds/art are reused: monastery pools gradually introduce stronger possessed/cantors, middle pools include reanimated and dragons, deep pools favor demons and dragons with at least one dragon on Floor 9. Population uses a separate deterministic RNG stream after physical room and prop placement. Bodies are spread across room groups, kept away from entry, stairs, doorways, fixtures, camps, walls and props, and routes to camp/exit remain viable even with initial occupancy. The 12-actor cap is retained, leaving one admin slot even on Floor 9. Stairs still work while enemies are alive; only the lowest floor marks a new run's completion; cleared floors unlock the same Calm camp anchors.

Navigation now groups all nine Floor buttons by tier in three-column rows inside a scrollable panel; existing map, town and editor shortcuts remain available. Warm background generation prefetches adjacent floors and eventually all nine, including the additional layout-selection bitmask in the immutable cache. Added `nine_floor_v1` on first visits: already visited original floors 1–4 preserve exact original geometry, prop and monster IDs, old environment variants, enemy stats, corpses, loot and completion status. New visits use the expanded progression. Old completed expeditions can continue into the added floors without losing recorded completion. No save reset or generator/schema version bump.

Validation: full combined 4,397 checks (90 plans across 10 seeds and all nine depths: 4,280 procedural checks; 117 actual Navigation/viewport, actor spawn, completion and save/revisit checks). Independent comparison of 120 serialized old/new original floor plans (10 seeds including signed extremes × four floors × three legacy progression/coffin variants) produced identical SHA-256 hashes. Actual cold/warm floor loading, progression 33 checks, prior corpse/loot and durability, nine-floor traversal, chest loot, camp, oil drag, mount, hero self-light, game-flow, surface travel, spawner, major expansion and clean launch regressions passed. The Windows verifier now executes the full nine-floor audit as well. Full live GPU visuals on the user's hardware remain unverified.

Affected paths: abbey4/Play.ps1, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/layout.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/dungeon_prop_placement.gd, abbey4/tools/durability_test.gd, abbey4/tools/expedition.gd, abbey4/tools/floor_loading_test.gd, abbey4/tools/nine_floor_test.gd, abbey4/tools/nine_floor_test.gd.uid, abbey4/tuning.gd, documentation/dungeon-progression.md, documentation/dungeon-props.md, documentation/game-flow.md, documentation/playable-demo.md, documentation/update-log.md.

## 2026-12-23T02:04:59+01:00

Sword and spear Jab/AirJab now retain the main eight-direction low-arm body poses while the actual weapon is rerasterized at the exact continuous mouse aim direction relative to the grip. The active native contact mask and visible tapered thrust share the same real noncardinal direction (frames 4–12), and the final non-contact frame settles back toward carry with fractional phase. Keep existing grounded aim lock, aerial retargeting, durations, damage, push and late-entry thrust contact. Every carry heading and every thrust frame maintains the same weapon length: sword 25 native texels ahead of grip plus three pommel texels; spear 48.0928 ahead plus eight behind. Fixed the eastward left-hand shield’s exposed torso-side steel rim while preserving active weapon layering and the west/southwest exceptions. No enlarged/invisible damage region or upscaled sprite. The registered trace proof now shows the entire 162px actor canvas instead of cropping the long southern spear.

Player-only native material lighting is now computed separately from the real environmental area emitter. The original central eight-sample disk and its physical visibility/occlusion remain unchanged for all non-player receivers. Removed the additive center halo and centered beam ONLY on the hero material; virtual projected sources use actual equipped torch, handheld lantern and overhead accessory wick positions, signed facing depth, close-range attenuation, existing flicker and material gloss. Independent placed/fixture lights still illuminate the hero, and the independent flame/ember pixels remain emissive. After three finished native mount proposals, selected the existing Lantern accessory’s curved forward iron stem, suspended brass cage and overhead wick exactly as option A. Same lantern item/condition, no variant IDs or naming in the game; handheld lantern unchanged. All sixteen lit/unlit directional idle sprites match the selected render and the full rigid-fall test passes.

Restored the original seven curling bonfire ribbons with 29% rougher native edges, tattered flakes and 128 frames in four coherent banks (125 unique), replacing the disfavored turbulent mass. Retain the shared native anchor, seven spark streams, both camp scenes, physical lighting and ground art. Field-camp proof uses its actual native renderer; all artwork and material previews in docs are native rig or software shader captures, not live GPU gameplay screenshots.

Oil (legacy fuel ID) dragged onto the current Lantern in a backpack cell, either hand or mounted accessory consumes exactly one unit and fills its condition without swapping, moving or changing equipment. Full/invalid/locked drops are harmless. Count and provision cell save in the same checkpoint; failed writes roll back, and existing Equipment/camp refill works. Loot markers remain visible regardless of light or line of sight; apply 25% opacity when authoritative physical wall/void LOS is blocked, one native draw per pixel to avoid alpha stacking and retaining the player mask. Exposed drop item cells fade in and out with 180ms smoothstep at their world anchor, reverse on re-entry, and lose hover/interaction immediately when inactive or claimed. No wrapper/connector added.

Merged local regressions passed: 12,936 continuous-aim cases, 10,472 thrust pose checks, 184,750 spear/mace checks (14,464 native poses, no clipping), 1,023 combat polish checks, 67,200 attack-depth poses (21,037 overlapping; 507,421 restored pixels; unchanged 60 Hz durations), 2,688 sword sweeps, 3,616 mounted poses and 240 outfit combinations, 2,818 hero light checks with 320 poses, 864 area-light poses and nine doorway levels, 896 torch cases, 31 oil drag cases, 55 corpse/loot cases plus six fresh-process resumes, 28 camp cases, game flow, major expansion, durability, surface travel, heraldry and clean launch. Cold Mesa/GLES passed 29 actual prop shapes, 14 native marker material samples, directional hero response and unchanged nonhero/independent/external-light pixels; complete lighting linked in .58s. Updated both CI verifiers. No save schema change. The older standalone shield_views audit already had four baseline right-hand SW Rise6/7 rim assertions conflicting with deliberate foreground strike overlap; unchanged from 279e750, not a new regression.

Affected paths: .github/workflows/dungeon-shader-check.yml, abbey4/Play.ps1, abbey4/art/dungeon_props/camp_flame.png, abbey4/camp_flame.gd, abbey4/equipment.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/continuous_aim_test.gd, abbey4/tools/continuous_aim_test.gd.uid, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/hero_equipment_light_test.gd, abbey4/tools/hero_equipment_light_test.gd.uid, abbey4/tools/mounted_lantern_test.gd, abbey4/tools/oil_drag_test.gd, abbey4/tools/oil_drag_test.gd.uid, abbey4/tools/thrust_pose_test.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, asset_sources/dungeon_props/validate_hero_lighting.py, documentation/asset-pipeline.md, documentation/combat.md, documentation/continuous-thrust-native.png, documentation/corpse-loot.md, documentation/dungeon-camp-preview.png, documentation/equipment.md, documentation/field-camp-preview.png, documentation/hero-equipment-light-preview.png, documentation/lighting.md, documentation/mounted-lantern-preview.png, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-23T01:51:42+01:00

Corrected both anatomical hands’ northern spear carry silhouettes: the north stance points almost vertically with a slight outward lean, northwest/northeast point along their respective headings, and the rear projections retain the long narrow shaft and eight native texels behind the grip. Refined the seven-row iron spearhead to a slender three-texel-wide leaf from the old five-wide head. Replaced the sword and spear Jab arm motion with independent shoulder/elbow/wrist articulation: draw low behind the body through frame 3, extend the arm forward below shoulder height through frames 6–9, return to the exact carry by frame 13. Once oriented, the projected length stays constant through draw and thrust rather than visibly elongating. The same canonical pose mirrors correctly for the opposite hand and works on the ground and in the air; the thrust trail/contact mask uses the actual grip and tip. Original action timing and damage, push, sweep geometry, shield ordering rules and other weapons remain intact.

Replaced the earlier eight looping, ribbon-like bonfire sprites with 1,536 native 36×30 fire frames (1,533 unique) in four coherent banks of 384. A connected turbulent hot volume with torn tips, cooler folds and negative-space pockets evolves at a variable cadence around 14 FPS. Seeded bank selection avoids adjacent repeats and all banks share a coherent seam. Both dungeon and field camp use the same anchored atlas, with native uniform pixels and seven independent spark streams. Retains the 360-radius, 1.65× physical dungeon light at height 30 and ground/bedroll art without altering other lights or save data. Updated native camp and thrust previews; these are sprite/render captures, not a live GPU gameplay recording.

Merged regressions: 9,544 focused pose/length/bounds checks, 184,750 spear/mace checks (14,464 native poses, zero clipped pixels), 1,023 combat polish checks, 67,200 attack-depth poses (21,013 overlaps, 507,198 restored pixels and unchanged 60 Hz timings), 2,688 sword sweep poses, 896 torch attack cases, 80 heraldry projection poses, held torch, launch and major expansion, 28 camp checks and surface travel. Cold GLES passes 29 physical shape and 14 native loot marker cases; lighting linked in .56s. Added the focused low-thrust audit to the Windows clean-launch verifier. No changes to player saves or inventory schema.

Affected paths: abbey4/Play.ps1, abbey4/art/dungeon_props/camp_flame.png, abbey4/camp_flame.gd, abbey4/camp_flame.gd.uid, abbey4/expedition/floor.gd, abbey4/surface_camp.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/thrust_pose_test.gd, abbey4/tools/thrust_pose_test.gd.uid, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, documentation/combat.md, documentation/dungeon-camp-preview.png, documentation/field-camp-preview.png, documentation/low-thrust-native.png, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-23T01:38:27+01:00

Refined nine native inventory atlas sprites based on historical medieval bindings and game-scroll visual references. The grimoire is now a taller closed codex with rounded and banded spine, visible pale page fore-edge, tooled leather boards and metal clasps. The rolled sealed scroll narrows at its central seal and flares into irregular curled ends. Bandages have ivory woven textile shadows/folds/marks. Gem cuts preserve hard facet geometry with mottled native shading and sparse highlights/inclusions. Currency is now a small group of shiny gold coin stacks, not a purse; the display-only gold ID remains unchanged. Verified only the nine targeted atlas cells changed, the other 37 cells are byte-identical. Source/manifest retain all stable native 32×32 cells; comparison and historical references in item-icons.md.

Added distinct plain heater shields and plain single-color surcoats alongside existing heraldic item IDs; legacy shield, wooden_shield and surcoat remain heraldic, with saved conditions/ownership unchanged. Plain variants are separately grantable, purchasable, equipable and dungeon-drop candidates. Their metal/wood guard masks, recovery and wear match corresponding originals, while their actual wardrobe pixels stay unmarked and plain surcoats use the selected cloth dye. New humanoid death rewards can include plain equipment; previously persisted corpse loot never rerolls. Per-floor additive plain_gear_pool_v1 preserves each previously visited floor's existing deterministic chest bonus pool. Existing crest pigment pipeline now creates a native 22×25 inventory shield plate and 14×13 cloth emblem and masks them onto the original 32×32 inventory item silhouettes. Maintains bevels, native shade/weathering and per-pale/fess splits, proper cache invalidation when editable crest or cloth changes, generic fallback for missing/invalid arms and separate icon IDs for plain gear. Both hands, all headings, Sprite Studio loadout choices, EQ cells, Spawner's 46 active icons and loot previews share the updated equipment model. Static source atlas ordering unchanged. Native crest comparison included.

Simplified exposed-drop loot previews to only individual item slots with icon and quantity, closer beside/below the marker; removed outer wrapper and connector. Hovering over an actual occupied cell displays its real item name (including Gold) in a small screen-clamped hover label. Uses actual game root pointer, no input-consuming Control, no hover from gaps or beyond window. Existing Ctrl to loot, through-wall marker and player silhouette masking remain intact.

Reworked both native 72×48 camp ground states with two oppositely diagonal bedrolls at 45 degrees, natural material-colored shadow/facet edges and no solid black contours. After review, reduced the flame to eight independently authored 36×30 native frames with a hearth anchor at row26, seven overlapping, irregular depth-spanning flame ribbons, restrained pale cores, tattered amber/red edges and transparent gaps, with seven staggered world-space spark streams emitting more than four times a torch's sparks over the test interval. The ground art's material tag has zero projected height; player feet remain in front. Independent of smaller flame appearance, the bonfire casts a stronger light than the brazier (360 world unit radius vs 200; 1.65× power for a single indexed fixture at height30), and reserves one of eight fixture slots without changing other emitters. Actual native flame sprites maintain bright pigment and dynamic animation during the shared camp zoom. Native reference/animation previews remain art captures, not gameplay GPU screenshots.

Merged final regressions passed: 602 inventory icon checks, 619 heraldic gear checks, 320 existing divided-surcoat pose pairs, 80 heraldry projection poses, 26 camp checks, 47 corpse/loot/actual-root-hover + 6 fresh-process resume checks, wooden guard, combat polish, actual icon/drag spawner, major expansion integration, area lighting (864 poses/9 door sweeps), world travel, Game Flow, floor loading, dungeon progression, destructibles, chest loot, randomizer, launch and full expedition/resume. Actual cold Mesa/GLES passed 29 shape cases and 14 loot marker material mask cases, complete lighting linked in .54s. Added heraldic inventory audit to Windows verifier. No save reset, no unrelated combat or layout modifications.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/camp_flame.png, abbey4/art/dungeon_props/camp_flame.png.import, abbey4/art/dungeon_props/camp_lit.png, abbey4/art/dungeon_props/camp_unlit.png, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/equipment_data.gd, abbey4/expedition/corpse_loot.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/heraldry.gd, abbey4/ink.gdshader, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/sprite_studio.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/heraldic_inventory_test.gd, abbey4/tools/heraldic_inventory_test.gd.uid, abbey4/tools/item_icons_test.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/dungeon-camp-preview.png, documentation/equipment.md, documentation/heraldic-inventory-native.png, documentation/heraldic-inventory.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons-refinement.png, documentation/item-icons.md, documentation/lighting.md, documentation/playable-demo.md, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-23T01:11:52+01:00

Windows CI reported a false failure after all 1,023 combat polish assertions passed: the optional native preview tried to write a Linux-only /tmp path. Standard verification now performs the same raster and live gameplay assertions without file export. Explicit `-- --preview` exports to Godot's writable `user://combat-polish-native.png` and checks the result. No gameplay, asset, or save changes; cold lighting/loot mask CI already passed.

Affected paths: abbey4/tools/combat_polish_test.gd, documentation/update-log.md.

## 2026-12-23T01:01:26+01:00

Polished inventory interaction and the active catalogue. Item art fills the available square (nearest-filtered UI fit at roughly 58–74 pixels depending on slot; original art remains true native 32×32). Canvas-aware hit testing makes real drag/drop work at stretched window sizes and scroll positions, including accessory gutters and replacement shields; dropping a replacement shield on the opposite weapon arm may route to the currently equipped shield. Explicit torch+shield improvised weapon pairing is legal in either hand. Mounting a lantern stows the active handheld torch while preserving its exact condition/reserves, allowing sword+wood shield+lantern. Item Spawner is now a simple visual grid of 43 active icons; click grants one item/unit and checkpoints, with duplicate unique items refused. Removed extra search/quantity controls and flavor/generic material text from tooltips, retaining technical info. Copper ring and locked greatsword no longer appear in new grants/shop/loot options; existing saved instances and source art are retained.

Reworked the requested inventory art (crisp hard-faceted gems and specular highlights, three white bandage rolls and loose strip, leather-bound book with spine and visible pages, longer bright scroll with central wax seal, one exact silhouette for raw and cooked meat with distinct pigment, consistent generic glass bottle anatomy for oil/potion/water/blood). Added native 32×32 display-only gold purse with visible, stacked and scattered coins. Atlas keeps stable prior IDs and adds gold at the end (46 total art cells). Plain wooden shield face now has native wood planks, grain, central boss and rivets whenever the crest is absent or invalid; future enemy rigs may set plain_wooden_shield=true. Existing crest styling, shield backs, visible rims and directional depth remain intact.

Left Ctrl is the interaction key (old F and right Ctrl do not activate, standalone tap on release; chords cancel). Closed chests and exposed drops use small bottom-right Ctrl to loot text; standing on a reachable exposed drop reveals an anchored icon and quantity tooltip, including the gold purse. Closed chests do not expose contents. Removed successful loot/light notices and generic smashed-container F hint. Native pulsing pickup markers remain visible through walls regardless of illumination or line of sight; separate post-light mask uses the actual knight/material silhouette to suppress overlapping pixels, not walls, and the aim cursor remains unaffected. Existing interaction reachability and saved drop claim transactions remain intact.

Dungeon bonfire now uses handmade 72×48 native flat ground art for unlit/lit charred firebeds, uneven ring of stones, bedrolls and debris; ground pigment/material draws before knight feet and shadows. Only animated tongues and world-space embers participate in standing depth ordering. Tap Left Ctrl to light the fire; press C near a lit camp on a Calm floor for a 1.15s live-scene zoom into the same shared field camp UI, with retained meal, sharpen, refill, potion, anchor/rest actions. No teleport, no artificial scene when underground, no permanent camera change; exit reverses zoom and resumes exact position. Rest preserves the current hunger/stamina cap and checkpoints to dawn.

Themed dungeon masonry now uses each floor's exact matching native tile pigment/material rather than just tinting the old texture; the side strip repeats a full 256 world units including height registration. No default wall vines/sprouts/moss, ordinary dirt remains. Standing coffin removed from new normal and random Admin pools; existing visited floor IDs and placements remain unchanged (additive coffin_pool_v2 flag/cache mask), assets/shape rows preserved. Compared 56 original/new compatibility plans across seven seeds and all depths, exact legacy equality.

Existing no-shield weak guard (weapon+held light) now absorbs 75% of raw damage; the remaining quarter follows normal armor factor, armor wear, injury and HP handling. Actual shield blocking unchanged; bare/sword-only aim remains aim. Charged double-click mace duration extended .79s→1.12s (74 ticks with hold versus 54); ordinary swing unchanged. Charged overhead has a much broader durability-weathered visual force wake but actual active head contact remains exact. A successful first target contact emits gold sparks and a shield-like light flash before the existing recoil/retirement. No duplicate damage or broadened invisible mask.

Merged actual UI and combat, loot, camp, progression, launcher, floor cache, saves and legacy audits passed: 590 native art checks, 1023 combat polish checks, 126 live spear/mace checks, 3616 mount poses, 33 progression, 38 corpse + 6 fresh-process resume, 19 dungeon camp, original props/stacks, chest/starter/durability/surface travel, inventory spawner, wooden guard, Game Flow, major expansion and full expedition/resume. Actual cold Mesa/GLES validated 29 prop shapes and 14 native loot material mask tags, including hero occlusion while walls remain visible. Complete lighting linked in .64s. Windows verifier now invokes combat/camp checks in addition to prior suites. Native preview files are authored art/pose sheets, not claims of GPU gameplay capture.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/camp_lit.png, abbey4/art/dungeon_props/camp_lit.png.import, abbey4/art/dungeon_props/camp_unlit.png, abbey4/art/dungeon_props/camp_unlit.png.import, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/blade.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/layout.gd, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/loot_marker_mask.gdshader, abbey4/loot_marker_mask.gdshader.uid, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/surface_camp.gd, abbey4/tools/chest_loot_test.gd, abbey4/tools/combat_polish_test.gd, abbey4/tools/combat_polish_test.gd.uid, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/dungeon_camp_test.gd.uid, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tuning.gd, abbey4/wall_projection.gdshaderinc, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, asset_sources/dungeon_props/validate_shadow_shapes.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/combat-polish-native.png, documentation/combat.md, documentation/corpse-loot.md, documentation/depth-wall-preview.png, documentation/dungeon-camp-preview.png, documentation/dungeon-progression.md, documentation/dungeon-props.md, documentation/equipment.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/playable-demo.md, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-22T23:22:18+01:00

Replaced the first-floor object showcase with a simplified three-environment dungeon progression for all newly visited floors. Floors 1–2 have native weathered monastery slabs and wooden objects; floor 3 has ashen catacomb paving, urns and sarcophagi; floor 4 has slate scree, sparse breakable mineral outgrowths and cocoons, and occasional F-searchable explorer remains. Three repeatable 128×128 pigment/material pairs and 24 true-direction 64×64 deep-prop cells retain the two-unit native pixel pitch. The three additional analytic shadow rows use the existing compact table interpreter; opened-chest shape row 23 is unchanged. No new enemies or AI, population, room, gate, camp or core combat changes. Old visited floors retain their exact prior geometry and prop IDs; unvisited floors (including those in old runs) automatically acquire the new theme. Per-floor progression flag and asynchronous plan-cache mask preserve the choice; no destructive migration or save reset.

Non-demonic enemy deaths now create a stable persistent corpse/loot ledger at the actual death position, with ground-reprojected native prone frames from the existing three enemy art families and deterministic condition-bearing gear/loot. Demons disperse without drops. Dungeon Demo retains its arena kill rewards; Game Demo loot is collected once via F and bodies stay visible after searching. Gold/red native pulsating rings and stems are composited post-light, respecting opaque wall sightlines, for unclaimed corpse/prop drops and unsearched explorers. Existing items never have condition overwritten by duplicates; duplicate worn equipment converts to condition-weighted coin value. Legacy dead records migrate to visible remains without retroactive rewards. Persisted state includes admin-spawned enemies, additional live actor movement/recovery fields, direct stage-transition snapshots guarded by active floor/run identity, and in-flight blood/fragment settlement using cached CPU images and the bounded 4800-mark budget. No actual enemy inventory or recipe-gated harvesting yet.

Redrew all 45 inventory art cells with darker hand-authored material-specific contours, hard dramatic shading, individual engraved details, stepped highlights and a one-texel transparent margin, at unchanged native 32×32. Corrected weapon proportions (mace with a long slender haft and compact head, spear with slender shaft and distinct leaf, sword and greatsword silhouette/handle) without modifying actual combat geometry. Replaced the wearable lantern's curved hook with a rigid straight iron post, back socket, brass bands and hooded cage seated directly on top just clear of the head. All eight headings/active clips preserve native registration and three emissive wick pixels; falling poses move the rigid post with the body. The torso-centred area light, depletion/refill, inventory identity and legal combinations are unchanged.

Merged regression results: themed depth 25/25, corpse 26/26 and fresh-process resume 6/6, native art 575/575, lantern 25 checks/3616 poses and 240 outfit combinations, combined combat/equipment 20 checks, floor loading, game flow, original destructibles and stacked props, chest loot, starter/recovery, durability, surface travel, and inventory spawner passed. Cold GLES compatibility validation passed 29 shape cases and linked the complete shader in 0.75 seconds. Added depth, corpse and fresh-process resume, art and lantern audits to Windows verifier. Native preview images are generated asset sheets rather than gameplay GPU captures; Intel/graphical verification remains separate. Updated ideas.md implementation tracking while preserving original appendix.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/depth_floor_0.png, abbey4/art/dungeon_props/depth_floor_0.png.import, abbey4/art/dungeon_props/depth_floor_0_material.png, abbey4/art/dungeon_props/depth_floor_0_material.png.import, abbey4/art/dungeon_props/depth_floor_1.png, abbey4/art/dungeon_props/depth_floor_1.png.import, abbey4/art/dungeon_props/depth_floor_1_material.png, abbey4/art/dungeon_props/depth_floor_1_material.png.import, abbey4/art/dungeon_props/depth_floor_2.png, abbey4/art/dungeon_props/depth_floor_2.png.import, abbey4/art/dungeon_props/depth_floor_2_material.png, abbey4/art/dungeon_props/depth_floor_2_material.png.import, abbey4/art/dungeon_props/depth_props.png, abbey4/art/dungeon_props/depth_props.png.import, abbey4/art/dungeon_props/depth_props_material.png, abbey4/art/dungeon_props/depth_props_material.png.import, abbey4/art/enemy_corpses.png, abbey4/art/enemy_corpses.png.import, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/dungeon_prop_art.gd, abbey4/equipment_data.gd, abbey4/expedition/corpse_loot.gd, abbey4/expedition/corpse_loot.gd.uid, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/layout.gd, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/prop_shadow_data.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/corpse_loot_test.gd.uid, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/dungeon_progression_test.gd.uid, abbey4/tools/dungeon_prop_expansion_test.gd, abbey4/tools/dungeon_props_test.gd, abbey4/tools/floor_loading_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/mounted_lantern_test.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_corpses.py, asset_sources/dungeon_props/bake_progression.py, asset_sources/dungeon_props/depth_shape_rows.json, asset_sources/dungeon_props/validate_shadow_shapes.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/dungeon-depth-props.png, documentation/dungeon-progression.md, documentation/dungeon-props.md, documentation/enemy-corpse-preview.png, documentation/equipment.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons-weapon-comparison.png, documentation/item-icons.md, documentation/lighting.md, documentation/mounted-lantern-preview.png, documentation/playable-demo.md, documentation/update-log.md.

## 2026-12-22T22:12:25+01:00

Implemented the complete one-handed spear, mace, wooden guard, wearable lantern, inventory catalogue and overland camp/village/calendar expansion. Spear is now equipable, sold by the armorer and available from the spawner/gear loot. Its shaft is one native pixel wide, with a five-pixel-wide stepped iron leaf/head; eight real directions retain the prior shield, arm and crest ordering. LMB defaults to the longer straight Jab with the registered thrust mask; double-click selects a head-only native sweep, with a wider tattered ribbon than mace and actual swept-head contacts (including skipped poses). Default timing/damage/base push: spear thrust .60s/2.2/400, spear sweep .56s/.7/330; sword stab remains .37s/1.5/304. Mace is .455s/1.4/240, double-click charged top-down .79s/4.2/420 (triple normal damage); the first valid chronological head impact ends the attack, rewinds the pose to its actual contact and recoils .18/.24s, clears further contact/trail and prevents subsequent enemy or prop hits from that swing. Sword/torch attack timing and sword full-blade body/tip gameplay remain intact; gear wear still occurs once per successful swing and edged sharpness drives tattering/damage. Actual 60Hz input frames including default 6-frame hold: sword slash/stab 36/29, spear thrust/sweep 42/40, mace ordinary/charged 34/54, torch slash/stab 36/29. Mace and spear art use native registered pose paths, not scaled bitmaps.

Wooden shield receives an authored 39x17 native collision/reticle mask, between buckler/weak 21x10 and metal 57x24. The 65-point pool costs the ordinary 34/8 guard/parry points (permanent wood condition still wears 1.55x); repair delay 2s, recharge 22/s normal or 40/s locked, broken recovery 3s versus 5s iron. Existing iron/buckler stats are preserved. Physical displacement uses the actual same mask, safely rejecting wall/prop tunnelling; swapping shield capacity clamps energy rather than refilling. Gear validation centrally rejects dual weapons, lights or shields, shield+light pairs and mount plus held light; valid weapon+shield/light (either hand) or single/empty states are transactional. Studio options, admin randomization, old hand/loadout/duplicate migration and spawner use the same validated inventory. Distinct legacy items and torches are stowed as gear/spares, including invalid synthetic hand slots. Lantern is now equipable in accessories: eight-direction back-mounted curved rod and hanging cage, cached native layers and independent luminous wick, including animation/guard/attack/fall. Mounted light leaves both arms available, drains/refills the same oil once and uses the existing stable player-centered area light. Mounted light alone does not grant physical weak guard; held light still does. Legacy `fuel` key displays only as Oil.

World Map now labels and enters all five existing villages A–E, using an intentionally provisional shared village sub-map with the actual provisioner and saved exact world return coordinate. A permanent top-centre calendar on world/town/village maps uses persisted run midnight progression and fixed Day 1 Monday 21 February 1403 epoch (year hidden). C on the active overland map checkpoints and fades into the current knight beside an animated bonfire in a native grassy clearing. Exit fades back to the exact world coordinate, Rest Until Sunrise applies the real 06:00 rest/HP/stamina and checkpoint (rollback on save failure); camp overlay is transient and old saves remain compatible. Added 21 named placeholder stackable materials (three mushrooms/herbs, incense, book/scroll, bandage, water/blood bottles, ointment/ceramic bowl, five gems, raw/cooked meat), persisted count/backpack cells, and 45 hand-authored, exact 32x32 transparent atlas illustrations for all equipment/provisions/materials; no runtime art scaling to produce native cells. Oil/water/blood share a glass silhouette; rations show meat, bread and cheese. Navigation Item Spawner searches every real registry ID and grants unique gear or quantities of actual stacks via the saved run with rollback; expanded Equipment scrolls for all items. The new materials are registered/stacked placeholders without invented consumption effects. Art source, manifests, visual proof sheets and documentation are included.

Integrated clean-import, fixed-fps and actual game-flow tests: spear/mace 14,464 native poses and 184,742 checks, 118 live-only input/first-hit/floor checks, 41,472 attack-depth poses with 287,187 audited overlapping pixels, 73,224 southward shield/head poses and 2,304 mace ribbon poses (371,772 retired contacts), 608 combined native mounted spear/mace/wooden-shield poses and 20 live/save/icon integration assertions, 40 wooden-guard checks (672 independent geometry cases), 24 mounted-lantern assertions (3,616 poses plus 240 outfits), 30 actual spawner/equipment/legacy checks, 438 exact icon audits, 53 surface travel/camp/calendar checks, 21 existing world checks. Sword sweep/tattering, weapon layer, controls/stun/leap, torch and area lighting, durability/starter recovery, game flow, floor loading, expedition and fresh-process resume, destructible/stack and chest loot, randomizer regressions passed. Corrected old tests for torch-only attacks under the new hand policy without weakening sword contacts. Added Windows verifier live weapon, combined equipment, surface travel and registry/spawner checks; all four passed with fixed-fps locally. Cold Mesa/GLES actual 23 shape cases passed and complete lighting linked in 0.77s. Native preview images are actual rasterized frames/contact sheets; full Godot GPU and Intel hardware render verification remain separate.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/item_icons/items.png, abbey4/art/item_icons/items.png.import, abbey4/art/item_icons/manifest.json, abbey4/blade.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/run_calendar.gd, abbey4/expedition/run_calendar.gd.uid, abbey4/expedition/run_store.gd, abbey4/item_icons.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/sprite_studio.gd, abbey4/surface_camp.gd, abbey4/surface_camp.gd.uid, abbey4/tools/attack_depth_test.gd, abbey4/tools/expedition.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/inventory_spawner_test.gd.uid, abbey4/tools/item_icons_test.gd, abbey4/tools/item_icons_test.gd.uid, abbey4/tools/leap.gd, abbey4/tools/major_expansion_integration.gd, abbey4/tools/major_expansion_integration.gd.uid, abbey4/tools/mounted_lantern_test.gd, abbey4/tools/mounted_lantern_test.gd.uid, abbey4/tools/shield_mace_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tools/spear_mace_test.gd.uid, abbey4/tools/studio_combat.gd, abbey4/tools/surface_travel_test.gd, abbey4/tools/surface_travel_test.gd.uid, abbey4/tools/torch_attack_test.gd, abbey4/tools/wooden_guard_test.gd, abbey4/tools/wooden_guard_test.gd.uid, abbey4/tools/world_v4.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/village_view.gd, abbey4/village_view.gd.uid, abbey4/wardrobe.gd, abbey4/world_view.gd, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/combat.md, documentation/dungeon-props.md, documentation/equipment.md, documentation/field-camp-preview.png, documentation/game-flow.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/lighting.md, documentation/mounted-lantern-preview.png, documentation/playable-demo.md, documentation/spear-mace-native.png, documentation/update-log.md, documentation/wooden-guard-native-preview.png, documentation/world-map-assembly.md, documentation/world-travel-camp.md.

## 2026-12-22T21:53:22+01:00

Corrected a launcher CI false failure exposed by asynchronous floor pre-generation: the Windows `-Verify` game-flow check previously forced Godot to quit after 600 simulated frames, even if its real layout worker was still running. Reproduced the exact premature exit locally (exit 0 with the final navigation assertion missing). Let the test quit itself under the existing 180-second process watchdog, use a 10-second real-clock completion deadline in the navigation audit, and run the separate floor-loading regression in the launcher verifier. With the identical fixed-fps flags but no premature frame cap, all 32 game-flow and 15 floor-loading checks passed cleanly. The new GitHub Linux compatibility lighting job passed on the previous commit. No gameplay or save changes in this follow-up.

Affected paths: abbey4/Play.ps1, abbey4/tools/game_flow.gd, documentation/update-log.md.

## 2026-12-22T21:43:00+01:00

Reduced Game Demo entry and floor-transition stalls while preserving deterministic layouts. A low-priority worker pre-generates pure next-floor layout data while the player is on the surface/current floor; cache copies are deep and never absorb mutable saved prop/enemy/fixture state. Cold interactive descents/resumes show a preparation modal without blocking on generation, while warmed transitions reuse the cached layout. Replaced per-cell all-obstacle route-grid tests with exact range stamping and nearest-first approach checking, and restricted the full enemy collision solver to cells within obstacle bounds. All 48 old/new seed/depth plans were exactly equal; full route-grid and enemy collision-grid oracle checks passed. For seed 42 on cloud CPU, measured floor-one synchronous entry improved from 2.08s to 0.31s with warm layouts; later floor transitions measured 0.18–0.29s versus 0.71–0.89s before. GPU optimization: reuse the invariant weather texture throughout a session, crop generated pigment and relief to 720×464 native texels each (from 864×1300), prewarm the lighting and ink shader programs in tiny offscreen pages during the launcher, and pre-bake all three enemy contact masks at the exact original alpha threshold to avoid repeated GPU readbacks. Bitmaps are byte-identical to recomputed masks. Added a cache-disabled 20-second Linux Mesa/EGL compatibility CI smoke test; the known-bad inline shader timed out under that budget, and the complete revised shader linked in 0.84s with 23/23 actual shape cases including an open chest and validated table capacity. Full Intel/Godot GPU frames and timings remain unverified.

Character Creator no longer offers or randomly rolls Shaved; legacy shaved saves remain hairless. Long portrait-only hair was redrawn with a defined crown part, layered wavy locks, tapered ends and a muted native pixel palette in all six hair colours; in-game Wardrobe art is unchanged. World rivers are fordable everywhere within the playable territory, with lakes, walls/buildings and boundaries still blocking; bridges and dry-only decoration placement are unchanged. New Game Demo runs receive one free full torch and surcoat in the backpack without replacing active gear or re-granting gifts on old saves. Passive recovery is 1 HP per ten active damage-free seconds (maximum 100), never accumulating while dead, paused, loading, in shops or modal prompts. Random deterministic bonus supplies and gear are rolled independently per prop (75% for chests, 14% for other breakables; equipment strongly favoured in chests); duplicate unique gear converts to half-price gold. Opening an intact chest leaves a solid, destructible empty chest with a raised lid in its original orientation, with eight new native pigment and normal-height sprites plus a hollow body and lifted-lid shadow volume. Smashed-before-search chests stay rubble, and no object rewards loot twice. Existing save format is unchanged. Merged tests passed floor loading (15), character creation (10), world travel (21), starter/recovery (20), chest loot (26), original props (41), prop expansion (72), durability (39), game flow (32), expedition creation and fresh-process resume, and 864 player-area-light pose checks. Added source-art previews and regeneration commands.

Affected paths: .github/workflows/dungeon-shader-check.yml; abbey4/{abbey.gd,character_creator.gd,dungeon_prop_art.gd,game_flow.gd,health_recovery.gd,health_recovery.gd.uid,lantern.gdshader,painting.gd,prop_shadow_data.gd,prop_shadow_shapes.gdshaderinc,world_region.gd}; abbey4/expedition/{expedition.gd,floor.gd,floor_plan_cache.gd,floor_plan_cache.gd.uid,layout.gd,run_store.gd}; abbey4/art/{amphisbaena_hit_mask.res,cantor_turn_hit_mask.res,penitent_turn_hit_mask.res,dungeon_props/chest_open.png,dungeon_props/chest_open.png.import,dungeon_props/chest_open_material.png,dungeon_props/chest_open_material.png.import}; abbey4/tools/{bake_enemy_masks.gd,bake_enemy_masks.gd.uid,chest_loot_test.gd,chest_loot_test.gd.uid,creator_hair_test.gd,creator_hair_test.gd.uid,dungeon_props_test.gd,durability_test.gd,expedition.gd,floor_loading_test.gd,floor_loading_test.gd.uid,game_flow.gd,starter_recovery_test.gd,starter_recovery_test.gd.uid,world_v4.gd}; asset_sources/dungeon_props/{bake_open_chest.py,validate_shadow_shapes.py}; documentation/{character-creation.md,creator-long-hair.png,dungeon-props.md,dungeon-props-open-chest.png,equipment.md,lighting.md,playable-demo.md,update-log.md,world-map-assembly.md}.

## 2026-12-22T19:34:30+01:00

Addressed the Game Demo resume freeze reported on Intel UHD/OpenGL Compatibility following the expanded prop shadow update. The desktop crash log contained no save/script error. Replaced the enormous branch-expanded analytic shape tree with a small dynamic primitive interpreter and a shared immutable RGBA float texture containing the same local box, taper, frustum, beam, coffin, cask, rotated component and wheel geometry for all 23 kinds. AABBs remain broad-phase only. The new complete lighting GLSL compiles and links on Mesa GLES in under one second; the old complete shader stalls during linking. All 19 original exact ray cases pass on the new GPU implementation, and Game Demo expedition creation, checkpoint and fresh-process resume pass without modifying save schema or replacing user data. Intel hardware confirmation remains pending.

Affected paths: abbey4/{prop_shadow_shapes.gdshaderinc,prop_shadow_data.gd,prop_shadow_data.gd.uid,expedition/floor.gd}, asset_sources/dungeon_props/validate_shadow_shapes.py, documentation/{dungeon-props.md,update-log.md}.

## 2026-12-22T19:21:35+01:00

Removed wall-snapped solid prop placement; all generated and admin-spawned solid props now keep at least 16 world units from wall footprints. Wall torches stay mounted, and rare legacy brazier positions needing clearance move minimally with the matching interaction/emitter and stable fixture ID. Replaced the previous rectangular shadow-casting slabs with true local-space oriented box, height-tapered, circular frustum, chamfered coffin and open-leg beam/capsule volumes matched to the actual mesh bake. World rays inverse-project the .70 ground depth and rotate into each prop's own facing; the AABB remains only a broad-phase reject and physical collision footprint. This fixes rectangular shadow corners under diagonal crates, narrow-foot barrel/urns and furniture/braziers with open legs. Added 15 new object families and 120 additional genuine native views: 2-, 3-, 4- (three flush base crates with offset/15° rotated top), 5-crate piles; sideways cask on V-notched wood legs; 3- and 6-cask pyramids; sideways perforated table, broken chair, fallen wardrobe, loom, broken bench, overturned stool, damaged bookstand and spindle/spinning wheel. Paired 768×672 stack and 768×768 furniture atlases have eight true headings, identical binary alpha, exact native pitch and matched normal/height maps. All 184 cells across three pairs validated. Stacks take a separate successful hit per component, preserve partial hits in saves, break the whole group on the last hit, emit component-scaled loot and debris, and expend weapon condition only once per successful swing. Ground level piles are freestanding; first floor contains all 23 families (28 objects), other floors retain 24. Added Admin Commands → Spawn Destructibles for exactly five route-safe random items across five randomized distinct rooms, enabled only on an active expedition floor; spawn records and IDs persist, with reclaimed live shadow slots. Expanded owner allocation to 48 via a one-bit material height bank, preserving one-world-unit height and exact shape indices. Final placement audit: 160 layouts, 4,000 baseline props and 800 spawned props, zero failures, all first-floor families, 16-unit wall gap and padded routes. Live 41-check original prop audit and 72-check expansion audit passed, including repeated spawn button clicks, second-bank tags, six multi-hit stacks, save/restore and exact spawn pose persistence. Independently compiled and ran the actual GLSL shape helper on Mesa software GLES (19/19 ray cases), including cylinder/urn foot, rotated/stack shapes and open furniture/tripod gaps. This is not a full Godot GPU-frame capture. Expedition creation and resume, game flow, durability, area light, torch and weapon-layer regressions passed headlessly. Updated asset and CPU shadow-comparison previews.

Affected paths: abbey4/{dungeon_prop_art.gd,painting.gd,ink.gdshader,lantern.gdshader,lantern_visibility.gdshaderinc,prop_shadow_shapes.gdshaderinc,prop_shadow_shapes.gdshaderinc.uid,tuning.gd}, abbey4/expedition/{floor.gd,layout.gd}, abbey4/art/dungeon_props/{stacks.png,stacks.png.import,stacks_material.png,stacks_material.png.import,furniture.png,furniture.png.import,furniture_material.png,furniture_material.png.import}, abbey4/tools/{dungeon_prop_placement.gd,dungeon_props_test.gd,dungeon_prop_expansion_test.gd,dungeon_prop_expansion_test.gd.uid}, asset_sources/dungeon_props/{bake_stacks.py,bake_furniture.py,validate_shadow_shapes.py}, documentation/{dungeon-props.md,dungeon-props-shadow-comparison.png,dungeon-props-stacks.png,dungeon-props-furniture.png,dungeon.md,lighting.md,playable-demo.md,game-flow.md,update-log.md}.

## 2026-12-22T18:57:33+01:00

Added eight physical dungeon prop families (crate, barrel, ironbound chest, broken furniture, ceramic urn, horizontal and upright stone sarcophagus, indestructible brazier) with 64 true fixed-view directional variants on the native two-world-unit pixel grid. The reproducible bake produces paired 512×512 RGBA pigment and physical-normal/height atlases; each 64×64 cell uses anchor (32,48), binary alpha, and independent engraved/dithered material detail. The ink pass packs two four-bit normal axes, per-texel height and a discrete prop owner; the lantern uses those to calculate face incidence and height-limited occlusion from the existing eight synchronized player-light rays and fixture emitters. A lit brazier skips its own support blocker. Rendering sorts intact objects by ground position; physical AABBs drive both movement and route/line-of-sight checks independently of tall sprite silhouettes. The separate deterministic placement stream preserves legacy geometry, chest IDs and fixture seeds while adding 24 props per floor, clustered and sometimes cardinal wall-aligned at a real flush gap, with every family on floor one and depth-appropriate wood/ceramic/stone selections thereafter. All 400 layouts (100 seeds × four floors), 9,600 props and 2,220 wall-snapped placements passed both ordinary and actual padded player-grid/approach checks, enemy-occupied exit routes and original legacy-record comparison. Seven breakable families take actual sprite-pixel sword/mace/torch contact, remove hitbox and shadow immediately, scatter textured native chunks using existing bouncing physics without blood, and expose collectible one-time loot; old chests remain directly openable. Broken, opened and remaining loot persist across reload; previously opened caches and lit braziers keep their state. Removal updates only affected enemy-grid cells, verified identical to full grid rebuild. The 41-check live headless audit passed exact alpha/normals, all 24 registered props and accessible approaches, hitboxes, seven real sword destruction cases, sampled debris, indestructible brazier/fixture support, loot pickup and persistence. Durability, weapon-layer, player-area-light, torch, game flow, full expedition and resume regressions passed. Added actual native atlas/lighting and floor placement documentation; CPU previews supplied, full GPU screenshot unavailable.

Affected paths: abbey4/{dungeon_prop_art.gd,dungeon_prop_art.gd.uid,painting.gd,ink.gdshader,lantern.gdshader,lantern_visibility.gdshaderinc}, abbey4/expedition/{layout.gd,floor.gd,expedition.gd}, abbey4/art/dungeon_props/{props.png,props.png.import,props_material.png,props_material.png.import}, abbey4/tools/{dungeon_prop_placement.gd,dungeon_prop_placement.gd.uid,dungeon_props_test.gd,dungeon_props_test.gd.uid}, asset_sources/dungeon_props/bake.py, documentation/{dungeon-props.md,dungeon-props-lighting.png,dungeon-props-floor-one.png,dungeon-props-close.png,dungeon.md,lighting.md,playable-demo.md,update-log.md}.

## 2026-12-22T18:35:11+01:00

Implemented saved equipment condition, consumable stacks and condition-driven weapon-trail weathering. Existing gear IDs remain unique; worn condition follows equipment moves and older inventories default to full. Torch burns for 180 active seconds, automatically replaces itself from purchased spares in the same hand and disappears when the last is spent; a lantern burns 360 seconds per fill, retains the dark shell at zero, no wick/emission, and accepts one Oil via Equipment, Provisioner, or Calm camp. Rations/Oil/Potions use integer stacks; potion heals 35 HP. Added independent gambeson padding and mail layers under plate: all intact armor protection applies, only outermost intact protective armor wears from the unblocked raw hit, plate→mail→padding→head. Worn out armor stops protecting, worn shields stop blocking; the renewable guard barrier remains separate. Sword/spear (and locked greatsword) sharpness spends 2% only on a successful swing, once across all targets, damage scales 50–100%, and Calm camp sharpening restores all carried edged weapons. Spear and greatsword remain animation-locked as before. Mace has structural durability rather than sharpness (1% per successful swing, full damage until unusable at zero). Armorer repairs worn armor, shields and mace for gold. Inverse equipped condition now determines 0–100% extra tattering; the former Visuals slider is a Studio preview only, with actual trail preview compositing. Full swept geometry, timing, knockback constants and torch/thrust artwork remain intact. Added per-item condition bar/tooltip, layered equipment slots, inventory refill and potion actions, spare torch quantity, oil and potion icons, and save migration. The new durability test passed 39 checks including real combat, paused equipment actions, automatic replacement via physics, layered damage, spent and restored lantern light, inverse tattering, multi-target one-wear behavior, camp sharpening, repair, and real save/reload. The 2,688-pose sword/contact audit, 3,456-pose tattering audit with inverse-condition live test and 249,480 monotonic samples, controls, game flow, expedition creation/resume and death recording, held torch, torch attack, player area light, and sustained/committed combat tests passed headlessly. No full GPU gameplay render was available.

Affected paths: abbey4/{equipment_data.gd,equipment.gd,abbey.gd,painting.gd,wardrobe.gd,travel_view.gd,item_icons.gd,tuning.gd,sprite_studio.gd,game_flow.gd}, abbey4/expedition/{expedition.gd,run_store.gd}, abbey4/tools/{durability_test.gd,durability_test.gd.uid,sword_trail_test.gd,sword_tattering_test.gd,stun.gd,expedition.gd,shield_mace_test.gd}, documentation/{equipment.md,combat.md,playable-demo.md,game-flow.md,update-log.md}.

## 2026-12-22T18:21:40+01:00

Corrected southward front shield depth: after the front striking arm, the head composes before the near shield and supporting arm, so the bowl, relief and half-texel heraldry cover the chin/helmet where they overlap. Far shields, other orientations and the existing strike-over-shield rule are preserved. The exhaustive native test covered 73,224 southward poses across six head types, all shields/weapons/hands/clips, with 8,352 intersecting poses and 28,992 correctly occluded head pixels. An independent comparison with the prior source found 75 corrected southern poses and 3,813 byte-identical body/material/crest poses. Extended the existing Extra slash tattering setting to the mace's original narrow head ribbon, with its exact head path and tail weathered by the same deterministic age-dependent grain. Capture unweathered traversed samples before filtering old ink so fresh movement (including skipped frames) preserves the previous hit geometry; the filtered mask handles only visible lingering contact. The shared physics consumer consumes fresh mace motion once, including the original inner knockback test, without converting mace damage into sword damage. Sword, torch, thrust and timing are preserved. The independent previous-source comparison matched 576 full mace motion masks exactly; the new 2,304-pose mace audit passed, with 189,520 retired old pixels, and live skipped-frame damage/expired-tail no-hit/one-hit checks passed. The existing 31,104-pose depth/timing, sword trail and slider, weapon layers, NW shield, torch flame and sparks, game flow and sustained combat regressions all passed headlessly. Updated actual native preview sheets; full GPU gameplay render not available.

Affected paths: abbey4/{wardrobe.gd,painting.gd,tuning.gd,tools/shield_mace_test.gd,tools/shield_mace_test.gd.uid}, documentation/{combat.md,south-shield-depth.png,mace-tatter-headings.png,sword-full-blade-headings.png,update-log.md}.

## 2026-12-22T17:54:53+01:00

Added the Extra slash tattering slider under Settings → Visuals, with a 0–100% readout in five-percentage-point increments. Zero exactly preserves the previous weathered claw. At +25%, +50%, +75%, and +100% the formerly solid leading band shrinks progressively; the moving leading steel remains solid at every value. Save/Reset defaults use the existing combat-tuning.json flow, legacy preferences default to zero, and each pose/cache key includes the quantized setting so even a held strike refreshes. The shared player rig receives the current option through the normal rendering path; Sprite Studio inherits it. Full physical sword motion, damage, push and timing are unchanged; lingering contact remains paired with the visual ink, with stronger weathering removing only older contacts. The new headless audit passed 249,480 monotonic samples and 3,456 pose variants, verified unchanged fresh swept steel and live menu readout, Save/reload, Reset and same-pose cache refresh; default native previews are byte-identical to the previous commit. The 2,688-pose sword/contact audit, game flow and 12 sustained combat chains/three committed attacks also passed. Added the actual native variant comparison.

Affected paths: abbey4/{tuning.gd,wardrobe.gd,painting.gd,tools/sword_tattering_test.gd,tools/sword_tattering_test.gd.uid}, documentation/{combat.md,sword-tatter-variants.png,update-log.md}.

## 2026-12-22T17:44:04+01:00

Strengthened the sword claw's V1-inspired tattered ink: larger staggered holes, overlapping diagonal cuts and deep edge notches break up the middle and older tail, while the newest 24% remains solid ivory. Native pixel pitch, taper, full fresh-steel motion, contact classification and damage/knockback are unchanged; retired ink continues to retire lingering contact. The deterministic retention audit now retains approximately 26%, 29%, 47%, 76%, 100%, 100% from oldest to newest (previously 54%, 57%, 75%, 93%, 100%, 100%). All 2,688 poses, 192 complete claw cases, 24,192 actual blade points, 816,280 body and 459,068 tip contacts, 153,860 retired pixels and live contact/knockback/wall tests passed; the sustained combat regression passed. Updated the actual native sprite previews.

Affected paths: abbey4/{wardrobe.gd,tools/sword_trail_test.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T17:29:11+01:00

Refined the V1-style claw with increasingly torn, patchy ink toward the older pointed tail. The youngest quarter just behind the moving blade is solid and uniformly ivory, with fixed bright body and tip tones. The receding arc has stable native-pixel clustered holes, short irregular grain cuts and darker aged pigment; these grow progressively without frame-random flicker. Each missing pigment pixel is also removed from the lingering contact classification. The current blade and the separate newly swept full-steel motion mask remain intact, preserving both damage regions, force, skipped-frame coverage and the existing taper and recovery. The sword audit passed 2,688 poses, 192 complete claw shapes, 24,192 actual full-bright blade points, 917,460 body and 548,280 tip contact pixels, and 124,496 retired pixels. Erosion sampling across 13,824 native coordinate/radial combinations retained approximately 54%, 57%, 75%, 93%, 100%, 100% from oldest to newest; the oldest contact cannot reappear merely through aging. Tests also confirmed skipped pose contact, no invisible late contact, wall occlusion, body/tip damage and force, and an actual late target on the still-visible arc. Weapon layer, controls, sustained/committed enemy combat, torch, NW shield, centered light, game-flow and 31,104-pose depth/timing regressions passed headlessly; native action/contact-sheet previews updated. No full GPU gameplay render was available.

Affected paths: abbey4/{wardrobe.gd,tools/sword_trail_test.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T17:13:23+01:00

Reprofiled the sword trail to match V1's clearly pointed claw instead of a filled sector: each retained blade sample grows from a single outer tip texel at the start of the arc to a flat full-length edge at its end, with the final 28% at full width. Kept the ivory outer lip and stepped shaded body, native pixel pitch, exact blade endpoints and recovery fade. The lingering hurtbox is clipped to exactly the same tapered afterimage; disappeared portions cannot hit late entrants. A separate transient full-steel motion mask covers newly traversed animation intervals (including skipped frames) exactly once before being consumed by the physics tick, so the cosmetic taper cannot create gaps in actual sword-body damage. Both body and tip retain their established damage, knockback and one-hit-per-swing precedence; mace, torch, thrust, shield depth and timing remain unchanged. The native sword audit passed 2,688 poses, 192 complete claw cases, 24,192 actual blade points, 987,168 body and 654,996 tip contact pixels, and 96,812 retired trailing pixels. Production contact probes verified full-steel skipped-frame damage once, no invisible late damage on the removed tail, wall occlusion and existing body/tip damage and force. The revised headless late-contact probe hit a target on the still-visible arc. Weapon layer, controls, sustained/committed combat, torch, NW shield, centered light and game-flow regressions passed, and the 31,104-pose depth/timing audit passed. Actual native previews updated; full GPU gameplay still unavailable on the cloud computer.

Affected paths: abbey4/{wardrobe.gd,painting.gd,abbey.gd,tools/sword_trail_test.gd,tools/slashes.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T16:56:26+01:00

Restored the whole sword's slashing contact, which had previously been reduced to a narrow strip at the tip, with two distinct native-resolution hurtboxes: crossguard-to-76% body (1 damage and 55% of standard slash push) and remaining steel tip (0.5 damage and 125% of slash push). A pending body contact supersedes a tip contact within the same physics tick; the existing swing ID prevents double hits and committed enemy motions, elite modifiers, clear-path checks, hit stun and rock overlaps still apply. The actual sword grip, crossguard, one-pixel steel taper and tip drive an exact native pixel-cell sweep from animation frames 3–9, with shared pose-path sampling and mirrored geometry. Clean V1-style ivory crescents now depict the complete body and bright tip areas, with ordered fine dithering and an aged wash that retracts its oldest 42% during recovery; any still-damaging contact remains visible. Cached canonical samples and a bounded frame cache avoid rerasterizing previously traversed steel. Mace retains its old narrow tip-slash trail; torch, independent flame, separate thrust triangle and timing remain unchanged. The exhaustive Godot headless sword audit passed 2,688 poses, 24,192 exact steel points, 1,577,760 body and 692,740 tip contact pixels, with visual support matching both classes. Real contact probes verified 1/0.5 damage, 90.75/206.25 world units/s push, outside and wall-occluded misses, one hit per swing and body precedence. The 31,104-pose depth/timing audit, 12 sustained hit chains and three committed enemy attacks, controls, weapon, torch, NW shield, centered light and game flow regressions passed. The graphical sword slash regression expectations now accept both valid damage classes; full GPU gameplay could not be run on the cloud computer. Inspect the native full-sweep and motion sheets alongside the combat guide.

Affected paths: abbey4/{abbey.gd,painting.gd,wardrobe.gd,tools/sword_trail_test.gd,tools/slashes.gd,tools/stun.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T16:42:58+01:00

Restored identical configured timing for swords, maces and torches. Right-hand attacks with a left-hand shield now retain the older behind-shield layering in west and southwest views only; all other moving strike poses keep the local foreground priority. Retrieved the original `abbey4/art/iron_trails.png` and adapted its pale ivory edge, shaded inner wash and native engraving to the current modular sword contact mask. The visual pigment plane has exactly the same contact support as the unchanged CPU mask, including formerly faint contact flecks; the sword's recovery arc stays legible at a small alpha floor until contact ends. No change to mace or torch trails, damage, geometry, flame emission, or guard poses. Headless checks passed 31,104 poses, 9,393 shield-overlap cases, 219,113 resolved pixels and equal 36/29-tick slashes/thrusts with six held ticks. Sword trails passed 2,688 pose cases with 584,184 matching contact pixels, including 35,864 formerly dim pixels. Recovery visibility and existing controls, weapon, torch, NW shield, centered light and game-flow checks passed. Native previews inspected; full GPU gameplay rendering unavailable on the cloud computer.

Heraldry: removed the editable field rim from the simple and advanced native renderer and browser editor. The Outline/Charge ink setting colors only charge linework. Field and divided tinctures reach the existing shield silhouette, with actual shield material and intentional heraldic bordures retained. A compact, lossless edge correction derived from pattern vectors updates the 232 native pattern plates without changing the historical charge plates; fresh bakes produce the corrected geometry. Known old editable projects refresh in the studio on reopening; applying saves the corrected crest, while unrelated legacy PNGs remain valid. Tests passed 464 pattern/flip pairs, 263 unchanged charge cells, 2,439 ink pixels inside shield clearance, advanced bordure and legacy reopen, 495 historical compositions and pixel plates, 320 divided-surcoat poses, 80 projection poses and 19 browser tests.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,painting.gd,arms_composer.gd,arms_pixel_art.gd,arms_pixel_catalog.gd,heraldry_studio.gd,art/heraldry/pattern_edges.res,art/heraldry/README.md,tools/attack_depth_test.gd,tools/sword_trail_test.gd,tools/sword_trail_test.gd.uid,tools/bake_arms.gd,tools/bake_pattern_edges.gd,tools/bake_pattern_edges.gd.uid,tools/heraldry_outline_test.gd,tools/heraldry_outline_test.gd.uid}, heraldry-studio/{builder.js,studio.js,tools/game-catalog.cjs,tools/game-patterns.js,tests/studio.test.cjs}, documentation/{combat.md,character-creation.md,update-log.md}.

## 2026-12-22T16:17:20+01:00

Corrected attack-side shield occlusion in the native rig. During moving poses of any ground or aerial sword, mace or torch attack, the arm, fist and weapon now composite over the visible shield and supporting arm, without forcing a far shoulder over the chest or a blade over the head. The override is local to overlapping visible shield pixels; the matching material and half-native crest detail are cleared/replaced together. Idle, Walk, Guard, Jump and Fall retain the existing draw order. A torch used for striking now advances its body attack clock at 75% of the configured rate; swords and maces (including with a carried torch) retain the original rate. The input queue and hit-stun use the effective attack rate, while the independent flame animation, area lighting, contact mask, hit damage and fixed-tick pose hold are unchanged. The new headless depth audit passed 31,104 poses, 12,519 overlaps and 327,264 resolved pixels, across three weapons, three shield types, both hands, eight headings, all attack frames and additional clothing cases. At 60 Hz with six held ticks, sword/mace slashes and thrusts took 36/29 ticks; torch slashes and thrusts took 46/36. Existing torch, weapon layer, northwest shield, wardrobe, player lighting, controls and game flow regressions passed. Actual native before/after sprite previews inspected; full GPU gameplay rendering unavailable on the cloud computer.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,tools/attack_depth_test.gd,tools/attack_depth_test.gd.uid}, documentation/{combat.md,update-log.md}.

## 2026-12-22T15:31:14+01:00

Reviewed the ideas against the guides, recent changelog entries and commit history. Updated implemented scopes, formatted their notes in muted grey and appended the full original Obsidian draft with trailing whitespace normalized.

Affected paths: documentation/ideas.md and documentation/update-log.md.

## 2026-12-22T15:12:39+01:00

Separated implemented Abbey4 features from outstanding ideas in the design backlog. Split partial features into their existing behavior and remaining work.

Affected paths: documentation/ideas.md and documentation/update-log.md.

## 2026-12-22T15:07:39+01:00

Organized the Lord’s Will ideas into thematic sections and marked implemented Abbey4 features. Kept partial features and open design decisions visible alongside the completed work.

Affected paths: documentation/ideas.md, documentation/README.md and documentation/update-log.md.

## 2026-12-22T14:39:38+00:00

Revisited the original area-light implementation in the Knightgame Main chat and commit f86930f20c448c7153458112553abf587046a24a. Restored its eight equal-weight visibility rays on a six-world-unit disk centered exactly on the player's continuous ground position, with the emitter 39 units high at the body center. The held-light binding now depends on equipment, never its sprite or wick; falloff, physical ray origin and material highlights no longer rotate or swing with the hand. All samples retain the shared power flicker and original normalized attenuation, without spatial translation. A second held emitter shares the body center while independent placed lights and world fixtures keep their locations. Native attack-specific torchheads trail short authored tongues through eight motion directions and six animation ticks (including mirrored/aerial variants), and replace only the visible white slash while retaining the combat contact mask. Every visible torch and lantern flame uses independent pigment-based emission, including wall-mounted torch flames, so physical light power/occlusion can no longer dim the flame. Metal, hands and ordinary armor remain unlit by this subtype. Existing world-space sparks and wall/collision occlusion are retained. The headless player-centered area regression passed 864 equipment/heading/pose cases and nine doorway sweep levels; torch attack regression passed 896 cases with 43,308 registered luminous pixels. Held flame/spark, weapon layers, wardrobe, northwest shield, passage-cap, expedition and game-flow checks also passed. Graphical held and wall flame emission-at-zero-brightness tests added; scripts parse, but a live GPU renderer was unavailable.

Affected paths: abbey4/{abbey.gd,painting.gd,lantern.gdshader,lantern_visibility.gdshaderinc,torch_flame.gd,wardrobe.gd,tools/player_area_light_test.gd,tools/player_area_light_test.gd.uid,tools/torch_attack_test.gd,tools/torch_attack_test.gd.uid,tools/held_torch_test.gd,tools/studio_combat.gd,tools/expedition_render.gd}, documentation/{lighting.md,combat.md,asset-pipeline.md,torch-attack-frames.png,update-log.md}.

## 2026-12-22T14:24:47+00:00

Reauthored the shared 11×16 torch flame as six bright native-pixel cells at 14 FPS, maintaining the stable physical wick and light strength while the tips lean, fork and collapse. Both wall and carried flames emit occasional one-texel embers, with randomized birth/lifetime, slow upward drift, four-step cooling and independent expiry. Carried sparks retain both their own world position and birth ground plane when the player walks, turns or attacks; mounted particles follow the projected sconce and keep the host-wall clipping. Color and material remain registered, with no fractional or oversized texels, damage, or new dynamic lights. At thresholds, selectively cut away only adjacent wall-top caps with a world-aligned ordered native mask in both ink and material passes. This prevents the eightfold projection of a nearby unlit top plane from covering the passage; genuine wall faces, light-ray blockers, collisions and distant caps remain unchanged. The focused torch and passage tests pass, including static/moving spark comparisons, bright core and six unique frames, mirrored poses and 15 generated openings from three seeds; existing weapon layering (zero drift), wardrobe (688 poses), northwest shield (160 poses), game flow and expedition integration checks also pass. Graphical renderer unavailable for live pixel verification.

Affected paths: abbey4/{art/wall_torch_flame.png,art/torch_sparks.png,art/torch_sparks.png.import,torch_flame.gd,wardrobe.gd,painting.gd,travel_view.gd,expedition/floor.gd,ink.gdshader,tools/held_torch_test.gd,tools/expedition_render.gd,tools/passage_cap_test.gd,tools/passage_cap_test.gd.uid}, documentation/{asset-pipeline.md,combat.md,lighting.md,held-torch-frames.png,update-log.md}.

## 2026-12-22T14:08:03.358Z

Refined the northwest heater view in the live wardrobe: both hands move the complete shield and connected grip five native pixels screen-left; the far anatomical right elbow is tucked behind opaque chest pixels in normal and Guard views. Isolated the adjusted NW cache variants so mirrored northeast poses cannot reuse them. Unified mounted and handheld torches around the existing three 11×16 wall-flame cells and 12 FPS clock, preserving native pixel pitch, occlusion, grip/wick placement, the stable attack emitter, and companion material data. Extended the admin R randomizer to roll an editable, rendered heraldic crest as well as existing gear/face choices; hair, beard, tunic, gambeson and plate dyes now sample the exact finite Sprite Studio swatches. Expedition roll checkpoints save the crest in the profile and inventory together, with rollback on failure; arena rolls remain session-local and ordinary Save & Equip preserves the current crest. Reviewed all 25 documentation guides; added focused regression scripts and visuals. Twelve Godot headless regression scripts passed, including 160 northwest poses plus mirrored cache isolation, 3-frame exact native torch samples and stable wick tests, 64 palette rolls and live R/save/reload checks in both demos, 688 wardrobe pose/occlusion cases, zero shield gaps/torch drift/detached weapon tips, all 495 heraldry plates, and existing game navigation and Studio save/reload. Rendered native rig contact sheets for review; full GPU lighting tests were not run.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,painting.gd,torch_flame.gd,torch_flame.gd.uid,sprite_studio.gd,travel_view.gd,expedition/expedition.gd,expedition/floor.gd,tools/shield_views.gd,tools/northwest_shield_test.gd,tools/northwest_shield_test.gd.uid,tools/held_torch_test.gd,tools/held_torch_test.gd.uid,tools/randomizer_test.gd,tools/randomizer_test.gd.uid}, documentation/{game-flow.md,asset-pipeline.md,lighting.md,combat.md,equipment.md,northwest-shield-views.png,held-torch-frames.png,admin-randomizer.png,update-log.md}.

## 2026-12-22T14:06:14.753+01:00

Integrated the V4 region into Game Demo. Added native-scale materials, biome and route fields, open water beyond the territory, directional bridge decks, grounded collision, camera zoom, castle and monastery travel, old save migration and a Navigation map editor with persistent decorative placements. Ran the reference renderer, asset validator, Godot graphical and headless region checks and game flow and expedition regressions.

Affected paths: abbey4/{art/world_map,world_ground.gdshader,world_region.gd,world_view.gd,travel_view.gd,tuning.gd,expedition/expedition.gd,tools/world_v4.gd}, Godot import and UID metadata, asset_sources/world_map/bake_fields.py, documentation/{game-flow.md,world-map.md,world-map-assembly.md,update-log.md}.

## 2026-12-22T13:51:54.483Z

Refined the non-blocking right-hand west-facing heater carry: shifted the shield and connected grip two native pixels toward screen-right, then placed the lined bowl behind the chest so the torso partially obscures it. Blocking west, southwest, other directions and falling poses retain their previous placement/depth. Compared 1,232 unaffected Idle/Walk and all Guard poses before and after; their pigment, relief and crest-detail digests are byte-identical. Verified the resting west bowl is partly visible and partly occluded, both heater materials, manual raise suppression, existing shield views, crest projection, divided surcoats and all wardrobe checks. Updated the four-pose visual reference.

Affected paths: abbey4/{wardrobe.gd,tools/right_shield_test.gd,art/heraldry/README.md}, documentation/{asset-pipeline.md,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:48:34.456+01:00

Refined the central World Map town: re-exported its original castle artwork at 33×36 native pixels, added a 21×28 Gothic cathedral, doubled the compact two-story house count to 37, and paved the interior with a native cobblestone material derived from the road palette. Added 16 independently drawn directional bridge sprites (eight headings per family), and changed all 38 crossing records to select the closest heading and native module positions without rotating bridge art. Retained the pruned waterways and prior monastery/settlements. Verified all 147 detected wet road centerline pixels are covered, town lot footprints don't overlap, and wall/gate geometry remains continuous. Updated the visual reference and Godot handoff; no gameplay integration yet.

Affected paths: abbey4/art/world_map/{props,materials,repeat_tiles,map.json,manifest.json,README.md}, asset_sources/world_map/{refine_town.py,render_region.py,validate_world_map.py,README.md}, documentation/{world-map.md,world-map-assembly.md,world-map-overview.png,update-log.md}.

## 2026-12-22T13:47:22.393Z

Removed the overhead heater-shield equipment variant and its misleading preview. The actual blocking action is the existing Guard clip (also AirGuard), not the manual Sprite Studio arm-raise flag. The manual flag no longer moves either metal or wooden heater overhead; the special raised-west grip override was removed and the west painted face is selected only by actual Guard. All other equipment retains its manual raise behavior. Audited 768 Idle/Guard poses across both hands, both heaters, coat/plate and all eight headings before and after: pigment, material relief and crest detail digests were identical. Right-hand rim/face, 64 manual-raise comparisons, crossbar, general shield views, wardrobe, divided surcoat and studio save/reload regressions passed. Corrected the preview to show only Idle and Guard poses.

Affected paths: abbey4/{wardrobe.gd,tools/right_shield_test.gd,tools/heraldry_projection_test.gd,art/heraldry/README.md}, documentation/{asset-pipeline.md,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:36:44.506+01:00

Added the editable Łódzkie-inspired World Map art/data pack and offline reproducible assembly tools. Pruned minor waterways, added native miniature castle, town walls, towers, gatehouses, two-story timber house, ruined monastery, three ruins props, stone and plank bridge sprites. Replaced the central village with a fortified town (18 houses, five gates), replaced the southeast village with monastery ruins, upgraded one house per remaining village, and populated all 38 road-water crossings with bridge modules. The indexed terrain, territory and water masks, route/POI/bridge records, reusable native materials, props, preview, source attribution and Godot integration handoff are included. Validated the reviewed map against its offline renderer, all wet road centerline pixels against bridge footprints and town enclosure continuity. No Godot integration or gameplay change yet.

Affected paths: abbey4/art/world_map/, asset_sources/world_map/, documentation/world-map.md, documentation/world-map-assembly.md, documentation/world-map-overview.png and documentation/update-log.md.

## 2026-12-22T13:36:33.483Z

Fixed detached red crossbar pixels on miniature shield and cloth crests. The reported Latin cross on a divided argent/sable shield reproduced 12 continuity failures: rounding the parent pixel position and replaying an entire source row pair caused non-monotonic sampling, while resizing the cloth UV radius from row to row broke narrow diagonal-view charges. Independently sample each half-texel center with a fixed shield inset and stable breast/back radius. The native 128px artwork, charge sizes, saved payloads, and pigment reductions remain unchanged. Also made the right-hand southwest/west heater torso-side rim visible, exposing the west shield lining at rest and the painted face when guarding or raised; adjusted the raised west grip to clear the helmet. Tested both shield materials, surcoat and armor silhouettes, 24 targeted right-hand poses, 80 assembled crest poses, all existing shield views, 688 wardrobe pose/occlusion checks, 320 divided-surcoat pairs, all 495 native plates, and studio roll/save/reload. All seven regression scripts passed.

Affected paths: abbey4/{wardrobe.gd,tools/wardrobe.gd,tools/heraldry_projection_test.gd,tools/heraldry_projection_test.gd.uid,tools/right_shield_test.gd,tools/right_shield_test.gd.uid,art/heraldry/README.md}, documentation/{asset-pipeline.md,heraldry-projection-comparison.png,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:17:24.013Z

Added full-length divided surcoat pigments for the straight Per pale and Per fess studio patterns. Vertical colors follow the knight's anatomical sides through all eight headings and mirrored equipment; horizontal colors carry from breast to hem. The existing field and charge remain editable, and a transparent charge-only overlay avoids repainting a rectangular field on the rotating torso. Original shield reduction, folds, armor, relief, and save payloads are unchanged; other patterns and advanced compositions retain their prior rendering. Verified 320 divided/solid pose pairs, legacy profile reconstruction, shield pigment equivalence, all 495 native plates, and the character creator save/reload bridge. Compared 288 existing non-divided poses before and after: pixel, relief, and crest-detail digests are byte-identical.

Affected paths: abbey4/{heraldry.gd,wardrobe.gd,tools/divided_surcoat_test.gd,tools/divided_surcoat_test.gd.uid,art/heraldry/README.md}, documentation/{heraldry-divided-surcoat.png,update-log.md}.

## 2026-12-22T13:08:53.921Z

Rebuilt the complete native Heraldry Studio catalog as 495 individual 128×128 pixel-art cells (232 patterns and 263 charges, including hidden legacy designs), with historic-reference-preserving contours, discrete engraved pigment ramps, directional relief and restrained Vermis-style wear. Added exact heater-shaped fitting with five-pixel clearance in both orientations, lossless paged atlases and an optional standalone PNG export. Wired the Godot editor and advanced composer into the new library while retaining editable tinctures, aliases and source credits; new saves include a separate clean pigment image for readable miniature shield/surcoat rendering, and legacy saved PNGs remain compatible. Validated every native plate, all 495 advanced reference compositions, and the character creator roll/edit/save/reload/cancel flow, including on the latest World Map V4 integration. Corrected repeated-charge arrangements, notably the three lions of England and the three boar heads: compose the complete group before fitting, then scale it uniformly into the tapered heater with five-native-pixel clearance; checked all three figures stay distinct and visible and reran all 495 reference renders.

Affected paths: abbey4/{arms_pixel_art.gd,arms_pixel_catalog.gd,arms_composer.gd,heraldry.gd,heraldry_studio.gd,art/heraldry/,tools/bake_pixel_arms.gd,tools/heraldry_pixel_test.gd,tools/arms_composition_test.gd,tools/studio_bridge.gd}, corresponding Godot UID metadata, heraldry-studio/README.md, documentation/{heraldry-pixel-preview.png,heraldry-knight-preview.png,heraldry-group-fit.png,update-log.md}.

## 2026-12-22T12:45:17.898+01:00

Added the second pack of natural broadleaf tree sprites: oak, linden, horse chestnut, beech and hornbeam. These transparent PNGs use the same native pixel pitch as pack 01, with 92–96-pixel silhouettes, straighter trunks and no fungi. Artwork is not yet wired into runtime scenes.

Affected paths: abbey4/art/trees/pack_02/ and documentation/update-log.md.

## 2026-12-22T12:37:32.363+01:00

Added the first pack of five native-scale transparent tree sprites: ancient oak, fir, dead ash, swamp willow and birch. Visible silhouettes are 96–98 native pixels high, approximately 2.6 times the knight's 37-pixel idle sprite; artwork is not yet wired into runtime scenes.

Affected paths: abbey4/art/trees/pack_01/ and documentation/update-log.md.

## 2026-12-21T23:11:48+01:00

Restored the right-hand southwest carry offset and narrowed the east profile in `abbey4/wardrobe.gd`. Removed Compose and References from `abbey4/heraldry_studio.gd`, retaining saved artwork. Moved the cycle picker into Admin Commands and renamed Save and quit in `abbey4/tuning.gd` and `abbey4/expedition/expedition.gd`. Updated `abbey4/tools/{shield_views,arms_composition_test,studio_bridge,expedition}.gd` and `documentation/{game-flow,playable-demo}.md`.

## 2026-12-21T13:44:15+01:00

Corrected the mirrored southwest shield position and rim depth in `abbey4/wardrobe.gd`. Added right-arm metal and wooden shield checks to `abbey4/tools/shield_views.gd`.

## 2026-12-21T13:42:53+01:00

Restored the circular range marker in `abbey4/overlay.gd` and `documentation/combat.md`. Brought the southwest shield rim across the torso and added a contrasting steel edge in `abbey4/{iron_rig,wardrobe}.gd`.

## 2026-12-21T13:39:11+01:00

Reposed rear shield carries, the northwest shoulder, north guard, southwest rim and unarmed hands in `abbey4/{iron_rig,wardrobe}.gd`. Replaced the round HUD portrait and range marker with crest shields in `abbey4/{overlay,heraldry}.gd`. Separated the head and arms previews, added dice and moved the save action in `abbey4/{character_creator,heraldry_studio}.gd`. Added stationary menu texture, dithering and pigment bleed in `abbey4/{game_flow,screen_display,abbey}.gd` and `abbey4/tube_pass.gdshaderinc`. Updated `abbey4/tools/{shield_views,studio_bridge}.gd` and `documentation/{character-creation,combat}.md`.

## 2026-12-21T13:19:44+01:00

Adjusted the carrying arm and grip in `abbey4/iron_rig.gd` and `abbey4/wardrobe.gd`. Projected the crest and rim together down to the shield point, exposed the leading edge in tilted views and drew the rear straps, hand and forearm. Added `abbey4/tools/shield_views.gd` to check the projection and render both hands across eight headings.

## 2026-12-21T13:14:13+01:00

Shortened profile rises, attached thrusts to the equipped weapon and unified enemy and rubble contact with the rendered mask. Extended the base stun allowance by 0.02 seconds before speed scaling for alternating hits. Updated `abbey4/{abbey,painting,iron_rig,wardrobe,masonry,expedition/floor}.gd`, `abbey4/lantern.gdshader` and the attack, controls and stun tests.

Replaced the in-game web host with the native Pattern, Charge and Colors editor. Added the shared VHS / CRT strength slider and projected double-resolution crest details on shields and both sides of the surcoat. Updated `abbey4/{heraldry,heraldry_studio,character_creator,tuning,screen_display,game_flow,equipment,travel_view,item_icons,sprite_studio}.gd`, the tube, zoom, crest and style shaders, `abbey4/arms_catalog.res`, `abbey4/tools/{bake_arms,heraldry,studio_bridge,weapon_layers}.gd`, `heraldry-studio/{tools/game-catalog.cjs,README.md,builder.js,index.html}` and the combat, character creation and asset pipeline documentation.

## 2026-12-21T12:41:30+01:00

Fixed gaps in south-facing shield poses and attack depth in `abbey4/iron_rig.gd` and `abbey4/wardrobe.gd`. Added weapon-tip trails and stable flickering torch emission with `abbey4/painting.gd` and `abbey4/lantern.gdshader`. Simplified arms selection and emphasized saving in `abbey4/character_creator.gd` and `abbey4/heraldry.gd`. Updated `abbey4/tools/{weapon_layers,attack_hold,heraldry}.gd` and `documentation/{combat,character-creation}.md`.

## 2026-12-20T21:20:47+01:00

Embedded the full local Heraldry Studio in Windows character creation with the shared font and tube shader, editable saved arms, live previews and separate crest and appearance rolls. Applied the field dye and projected artwork to the surcoat, shield, portraits and inventory. Both shield profiles now face outward. Clipped hair at headgear bands, made cowering preview-only and varied guard movement by shield.

Affected paths include abbey4/{character_creator,heraldry,heraldry_studio,wardrobe,sprite_studio,travel_view,equipment,equipment_data,item_icons,abbey,painting,overlay}.gd, abbey4/expedition/expedition.gd, abbey4/tools/{heraldry,studio_bridge,studio_combat,studio_save,wardrobe}.gd, heraldry-studio/{game,index.html,builder.js,README.md} and documentation/{character-creation,asset-pipeline,equipment,combat,update-log}.md.

## 2026-12-20T15:57:33+01:00

Connected the bare torso and hips across walking poses, retained visible hair under caps and nasal helms, trimmed diagonal beards and placed sleeve seams under surcoats. Restored the aiming cursor and kept the range circle visible at walls.

Affected paths include abbey4/wardrobe.gd, abbey4/overlay.gd, abbey4/tools/wardrobe.gd, abbey4/tools/expedition_render.gd and documentation/update-log.md.

## 2026-12-20T15:41:53+01:00

Added run-local Save & Equip, mirrored combat, high guards, torch strikes, wearable shading, pose-based lighting, admin tools and regression coverage. Locked long weapons for revision.

Affected paths include abbey4/wardrobe.gd, abbey4/sprite_studio.gd, abbey4/abbey.gd, abbey4/painting.gd, abbey4/equipment_data.gd, abbey4/expedition/{expedition,floor,run_store}.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/tuning.gd, abbey4/tools/{wardrobe,studio_combat,studio_save,expedition_render}.gd and documentation/{asset-pipeline,equipment,game-flow,update-log}.md.

## 2026-12-20T11:37:57+01:00

Added eight-direction rendering, a shared knight rig, modular equipment sheets and Sprite Studio. Extended inventory, armorer stock and old save loading.

Affected paths include abbey4/iron_rig.gd, abbey4/wardrobe.gd, abbey4/sprite_studio.gd, abbey4/painting.gd, abbey4/abbey.gd, abbey4/overlay.gd, abbey4/equipment*.gd, abbey4/expedition/run_store.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/tools/{iron,bake_penitent,wardrobe}.gd, documentation/asset-pipeline.md and documentation/update-log.md.

## 2026-12-20T11:15:07+01:00

Added a Style tab for Dungeon Demo with ten reference-inspired treatments and Default. Each treatment combines surface shading, a themed HUD and combat cues. Added frozen-frame comparisons, launcher tests and a labeled preview sheet.

Affected paths include abbey4/abbey.gd, abbey4/tuning.gd, abbey4/overlay.gd, abbey4/guard_mask.gdshader, abbey4/styles/, abbey4/tools/styles.gd, abbey4/tools/game_flow.gd, documentation/game-flow.md, documentation/dungeon-styles.png and documentation/update-log.md.

## 2026-12-20T10:42:58+01:00

Removed the experimental walk and F6 toggle. Restored the original walk and placed the southeast shield rim in front of the far pauldron.

Affected paths include abbey4/art/iron*, abbey4/tools/iron.gd, abbey4/painting.gd, abbey4/expedition/floor.gd, abbey4/tools/expedition_render.gd, documentation/asset-pipeline.md and documentation/update-log.md.

## 2026-12-20T10:33:00+01:00

Added a distance fade to overhead passage stone, corrected boulder shadowing at contact and added an experimental eight-direction walk to Game Demo. F6 restores the original walk for comparison.

Affected paths include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/tools/iron.gd, abbey4/art/iron_walk*, abbey4/tools/expedition_render.gd, documentation/asset-pipeline.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-20T00:45:49+01:00

Removed the distance-dependent cut plane above passages. Walls and lintels now share a fixed-height prism projection, including the dark top surface and foreground occlusion. Added close-approach height checks.

Affected paths include abbey4/wall_projection.gdshaderinc, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T23:50:08+01:00

Replaced curved doorway arches with flat lintels and continuous brickwork above the rectangular openings. Added depth checks across both jambs.

Affected paths include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/wall_projection.gdshaderinc, abbey4/lantern.gdshader, abbey4/guard_mask.gdshader, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T23:44:05+01:00

Added projected stone arches at generated doorways, ten pixels of extra clearance on northward approaches, matching exit routing and half-opacity guard overlap on masonry.

Affected files include abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/guard_mask.gdshader, abbey4/overlay.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T22:13:45+01:00

Removed the retired `abbey3d` and Godot 3 projects, obsolete handovers, generated previews, logs and Python caches. Preserved editable models in `asset_sources` and redirected the Penitent bake to its retained source. Archived the 2,934 saint images in `saints/saint_images.zip` and verified their contents before removing the extracted files.

Affected paths include `.gitignore`, `README.md`, `abbey3d`, the old root project files, `asset_sources`, `abbey4/tools/bake_penitent.gd`, `saints`, `insp` and the asset and contributor guides.

## 2026-12-19T22:10:47+01:00

Fixed false self-shadowing on long exposed wall faces. Moved near-wall candles and braziers to ground-sorted sprites and preserved fixture save IDs. Added four-direction shadow and placement checks.

Affected files include abbey4/lantern_visibility.gdshaderinc, abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-19T22:02:48+01:00

Projected mounted torch and candle bodies onto the masonry and attached their flames to the projected wicks. Added a normalized ring of lantern samples, softened threshold shadows, extended player clearance and restored horizontal foreground walls over the knight. Added movement, lighting and occlusion regression checks.

Affected files include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/wall_projection.gdshaderinc, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T21:43:01+01:00

Registered expedition weathering, brick relief and mounted lights to the projected wall. Filtered compressed courses on the native grid, adjusted the camera angle and moved contact shadows below the masonry. Added motion and lighting checks.

Affected files include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/wall_projection.gdshaderinc, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T16:51:32+01:00

Replaced expedition wall fades with player-centered perspective using the existing masonry. Anchored shadow rays during flicker and checked wall depth, gates and visible fixtures.

Affected files in abbey4 include abbey.gd, expedition/floor.gd, painting.gd, masonry.gd, overlay.gd, ink.gdshader, wall_projection.gdshaderinc, lantern.gdshader, zoom.gdshader, tools/expedition.gd and tools/expedition_render.gd. Updated documentation/lighting.md, documentation/dungeon.md and documentation/update-log.md.

## 2026-12-19T16:22:36+01:00

Changed expedition wall cutaways to blend smoothly between full opacity and 25% opacity. The renderer lights the revealed scene independently and keeps the wall footprint solid. Added renderer checks for the blend and both fade directions.

Affected paths include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/zoom.gdshader, abbey4/tools/expedition_render.gd, abbey4/tools/lighting.gd, documentation/lighting.md, documentation/dungeon.md and documentation/update-log.md.

## 2026-12-19T15:48:19+01:00

Removed headless demo checks from the normal Play.cmd startup path. Resource import now proceeds directly to the game. Kept launch and game-flow checks in verification and CI.

Affected paths: abbey4/Play.ps1, README.md, documentation/game-flow.md and documentation/update-log.md.

## 2026-12-19T15:18:45+01:00

Separated expedition cutaways from physical shadow blocking. Removed buried wall projections and false side highlights, added optional height-limited light openings, and moved combat indicators onto the shared world pixel grid. The compact weak guard uses one mask for contact and drawing. Checked generated layouts, GPU visibility, fades, guard alignment and zoom.

Affected paths include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/overlay.gd, abbey4/guard_mask.gdshader, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/aesthetics.md, documentation/combat.md, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T15:05:32+01:00

Fixed Windows launch discovery and added resource-import and demo startup checks. Added a root Play shortcut and a Windows clean-checkout workflow. Archived the legacy Godot 3 configuration to prevent accidental conversion, excluded research folders from Godot imports, and removed generated caches from Git tracking. Added Abbey4 resource IDs and documented the launch process.

Affected paths: .gitignore, .github/workflows/abbey4-check.yml, Play.cmd, abbey4/Play.cmd, abbey4/Play.ps1, abbey4/tools/launch_check.gd, abbey4/**/*.uid, .import/, abbey3d/.godot/, abbey4/.godot/, project.godot3, saints/.gdignore, insp/.gdignore, README.md, documentation/game-flow.md and documentation/update-log.md.

## 2026-12-19T08:16:56+01:00

Stopped highlights at internal wall joints. Short wall runs now fade together, and wall torches and flames draw with their host wall. Added renderer checks for shared edges, foreground torches and doorway cutaways.

Affected paths: abbey4/expedition/floor.gd, abbey4/lantern.gdshader, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:10:38+01:00

Fixed a narrow black strip at the end of a wall by checking lantern reach across its projected height. Added a renderer regression for three lateral positions with the wall base outside the dim lantern's reach.

Affected paths: abbey4/expedition/floor.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:04:36+01:00

Restored dark, solid horizontal and vertical wall bases during cutaways. Kept the thin collision highlights and added renderer checks across both wall footprints.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:00:52+01:00

Made directly lit wall sections clear completely, with synchronized fades for joined projections, gates, torches, flames and carried-light shadows. Added short transitions for the sword and both guard indicators. The sword ring hides during attacks, guards and obstructed strikes. Expanded Godot checks for wall coverage, shadow release, mounted fixtures and reticle transitions.

Affected paths: abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/combat.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T21:06:26+01:00

Localized the wall fade to nearby visible masonry, synchronized adjoining vertical projections and mounted torches, and added a sword-equipped aiming ring at regular slash reach. Added rendering checks for local fades, joins and weapon removal.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/combat.md, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:55:58+01:00

Cleared projected horizontal walls from the north and added a half-second southbound fade. Trimmed vertical doorway caps and extended joined rims up adjoining faces. Replaced masonry relief behind gates, centered candle pools on their flames and kept burning fixtures luminous at a distance. Added timing and rendering regression checks.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/masonry.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:32:27+01:00

Corrected wall contact shadows and lantern falloff. Wall translucency follows the moving light and visibility. Added collision-aligned horizontal and vertical highlights that stop at openings. Added renderer checks for wall contact and doorway lighting.

Affected paths: abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/masonry.gd, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:19:11+01:00

Refined expedition wall and candle rendering. Aligned lantern falloff across wall feet, added a light-responsive rim along vertical walls and joined corners, and hid fixtures behind occluding masonry. Raised wall torches and scaled walls and gates. Improved equipment dragging, persistent grid placement and immediate CRT-filtered tooltips. Verified the expedition, lighting, game-flow and renderer checks in Godot 4.8.

Affected paths: abbey4/abbey.gd, abbey4/art/, abbey4/.godot/imported/, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/, abbey4/guard_mask.gdshader, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/equipment.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T18:28:58+01:00

Smoothed expedition shadow edges and wall light transitions. Added fixture and chest sprites, readable proximity prompts, a narrower guard mask, and Admin tools for exit routing, ambient light and enemy silhouettes. Unlocked equipment editing on Alert floors and removed enemy wind-up color flashes.

Affected paths: abbey4/abbey.gd, abbey4/art/, abbey4/equipment.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition*.gd, abbey4/tuning.gd, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T18:03:20+01:00

Kept CRT coordinates fixed through pause, corrected close-range wall lighting, and made the expedition torch equipable in either hand. A held torch restores the original light, ignites fixtures and enables one small guard block with a sword. Nearby descent gates take priority over other interactions, including on Alert floors.

Affected paths: abbey4/abbey.gd, abbey4/equipment*.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/screen_display.gd, abbey4/*tube*.gdshader*, abbey4/tools/expedition*.gd, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T17:23:40+01:00

Separated the curated Dungeon Demo from the saved Game Demo at startup. Added same-run Navigation teleports and a shared CRT compositor for the launcher, menus and HUD. Included the playtest fixes for character creation, travel, shop and Alert inventory, local wall fades, generated gates, and persistent light fixtures.

Affected paths: README.md, abbey4/abbey.gd, abbey4/character_creator.gd, abbey4/equipment.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/ink.gdshader, abbey4/interface_font.tres, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/screen_display.gd, abbey4/screen_tube.gdshader, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, abbey4/tools/game_flow.gd, abbey4/travel_view.gd, abbey4/tube.gdshader, abbey4/tube_pass.gdshaderinc, abbey4/tuning.gd, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T15:14:42+01:00

Added Playable Demo, a separate four-floor procedural expedition with town supplies, camp, anchors, resumable slots and a Codex. Reused the Abbey4 renderer and combat systems with validated floor footprints. Added headless generation and expedition tests, restart coverage and renderer checks alongside the original arena regressions.

Affected paths: README.md, abbey4/expedition/, abbey4/abbey.gd, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/README.md, documentation/dungeon.md, documentation/enemies.md, documentation/equipment.md, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md, documentation/update-log.md and documentation/world-map.md.

## 2026-12-18T11:38:14+01:00

Stabilized menu height, revised the character identity controls, and expanded the scrolling world map. Reworked equipment grids, item icons and hover details. Kept attack hit detection active while slash and stab trails fade, with regression checks for late contacts.

Affected paths: abbey4/abbey.gd, abbey4/painting.gd, abbey4/tuning.gd, abbey4/character_creator.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/travel_view.gd, abbey4/tools/game_flow.gd, abbey4/tools/slashes.gd, documentation/combat.md, documentation/equipment.md, documentation/world-map.md, documentation/update-log.md.

## 2026-12-18T11:12:17+01:00

Added the Abbey4 startup and pause flow, categorized settings, demo navigation and limitless dungeon waves. Added session equipment, kill gold, a Godot character creator, world and town prototypes, and an armorer that delivers purchases to the backpack. Added a game flow regression check and updated the controls test to wait for configured attack recovery.

Affected paths include README.md, abbey4/project.godot, abbey4/game_flow.gd, abbey4/game_flow.tscn, abbey4/tuning.gd, abbey4/abbey.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/equipment*.gd, abbey4/character_creator.gd, abbey4/data/character_creator.json, abbey4/travel_view.gd, abbey4/tools/controls.gd, abbey4/tools/game_flow.gd, generate_character_creator_data.py and the related guides under documentation/.

## 2026-12-18T10:33:10+01:00

Expanded all ten inspiration studies with rendering observations, interface details, linked frame studies and source notes. Replaced the short aesthetic summaries with a reference index. Added implementation and review checklists to the system guides.

Affected paths: documentation/README.md, documentation/aesthetics.md, documentation/references/, documentation/asset-pipeline.md, documentation/character-creation.md, documentation/combat.md, documentation/dungeon.md, documentation/enemies.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-18T10:23:41+01:00

Expanded the Vermis direction with tonal reduction, palette, lighting, signal damage, surface decay, composition and interface guidance.

Affected paths: documentation/aesthetics.md, documentation/update-log.md.

## 2026-12-18T10:00:00+01:00

Initial system documentation and repository guide.

Affected paths: README.md, documentation/, insp/game-references/, insp/planning-visuals/.

- 2026-12-24 17:17:08 +01:00 — Bat Swarm original 13-creature flapping/flight bake: bbey4/tools/bake_bat_swarm.gd, bbey4/art/bat_swarm_turn*, bbey4/bat_swarm.gd and focused bbey4/tools/bat_swarm_test.gd. Native stepped pigments and independent depth, 24-frame cyclic swarm (eight heading aliases, fixed viewing orientation), strike/recoil/fall, registered material/hit mask and matching sparse geometry occupancy. Chase targets' center without body separation, gentle repeated armor-aware damage and ordinary guard reaction. Parent integration registers the creature, spawn pool and shared shadow atlas.

- 2026-12-25 03:26 +01:00 — Female hennin and embroidered cap native directional headwear, independent natural crown dye, fixed linen and gilt, exclusive selection and detached Test outfit. Affected: `abbey4/female_headwear_art.gd`, `abbey4/female_studio_rig.gd`, `abbey4/sprite_studio.gd`, `abbey4/studio_layer_dropdown.gd`, `abbey4/tools/female_headwear_test.gd`, `abbey4/tools/test_inventory.json`, `documentation/clothing.md`.

- 2026-12-25 03:29 +01:00 — Compact female headwear follow-up: hennin crown reduced three native rows and slimmer base/linen trail, embroidered cap reduced two rows and two native columns, wimple ends near shoulders. Actual Studio/Test comparisons and all-heading audit. Affected: `abbey4/female_headwear_art.gd`, `abbey4/tools/female_headwear_test.gd`.

- 2026-12-25 03:47 +01:00 — Added Male Very long Studio hair and Elder None/Short/Medium/Long beard options, native directional drape, clothing occlusion, detached Test; Creator unchanged. Affected: `abbey4/studio_hair_beard_art.gd`, `abbey4/wardrobe.gd`, `abbey4/elderly_studio_rig.gd`, `abbey4/sprite_studio.gd`, `abbey4/tools/studio_hair_beard_test.gd`, `abbey4/tools/test_inventory.json`, `documentation/clothing.md`.

- 2026-12-25 04:24 +01:00 — Added passive European hare, red-deer doe and stag: 432 model-derived native Idle/Run cells, 54 registered shadow tiles preserving prior atlases, manual debug-spawner flee behavior and playable Studio/Test. Affected: `asset_sources/passive_wildlife/`, `abbey4/art/{hare,doe,stag}_turn*`, `abbey4/art/enemy_shadow_voxels.res`, `abbey4/{enemy_kind,enemy_studio_rig,enemy_spawn_cell,sprite_test_area,painting,abbey}.gd`, `abbey4/tools/passive_wildlife_test.gd`, `abbey4/tools/bake_passive_wildlife_masks.gd`, `documentation/enemies.md`.

- 2026-12-25 14:16:50 +01:00 — European hare anatomical refinement plus native Idle Dig/Alert and deer Idle Paw; eight-direction registered pigment, material, palette, hitmask and physical voxel sources; prior deer Idle/Run/Charge base pixels and shadows exact. Affected: `asset_sources/passive_wildlife/`, `abbey4/art/{hare,doe,stag}_turn*`, `abbey4/tools/passive_wildlife_test.gd`, `documentation/enemies.md`. Shared scheduler/atlas packing handled independently at integration.

- 2026-12-25 — Held censer native ten-frame swing in both hands and eight directions, contextual attack/guard dispatch, single physical contacts, fatigue and exact lit/fuelled world-ground release signal. Actual Sprite Studio and Test. Affected: abbey4/{censer_swing,censer_swing_art,clerical_hand_art,wardrobe,abbey,painting,sprite_studio,sprite_test_area}.gd, abbey4/tools/censer_swing_test.gd, documentation/{combat,equipment}.md.

- 2026-12-25 19:35:54 +01:00 — Slower passive censer swing and 14-frame lateral attack with native bowl/world contact registration, both-flank hits and shield-crossing pigment/material depth in both hands and eight headings; unchanged single lit midpoint release. Affected: `abbey4/{censer_swing,censer_swing_art,clerical_hand_art,wardrobe}.gd`, `abbey4/tools/censer_swing_test.gd`, `documentation/{combat,equipment}.md`.

- 2026-12-25 20:17:11 +01:00 — Attach Angel halo to the exact native head raster pivot and rigid bow warp; tuck the unarmed far arm into the torso depth on southeastern/southwestern walking for every male-derived body. Affected: `abbey4/{angel_art,wardrobe}.gd`, `abbey4/tools/halo_walk_test.gd`, `documentation/clothing.md`.

- 2026-12-25 21:03:14 +01:00 — Lazy exact default-palette Studio atlas CPU readbacks/crops and redundant native part-page growth copy removal. Affected: `abbey4/{enemy_studio_rig,wardrobe}.gd`, `abbey4/tools/sprite_asset_cache_{test,profile}.gd`, test inventory and `documentation/{asset-pipeline,performance-gauntlet}.md`.

- 2026-12-25T21:04:22+01:00 — Bound Item Spawner hit lookup, Equipment gutter snapping/selection shade and camp follower eligibility to actual visible cells and changed styles; exact clipped geometry oracle, 512/4096-copy diagnostics and Compatibility audit. Affected: `abbey4/{menu_theme,equipment,tuning,camp_follower_inventory}.gd`, `abbey4/tools/ui_grid_gauntlet_test.gd`, `documentation/equipment.md`.

- 2026-12-25T21:05:20+01:00 — Reuse immutable ordered town catalogue stock and bounded exact hire portrait textures, invalidate same-ID changed previews and show equipped cloaks in knight details; independent legacy ordering and native crop pixel oracle plus Compatibility audit. Affected: `abbey4/expedition/{town_shop_catalog,hire_preview}.gd`, `abbey4/tools/ui_shop_hire_gauntlet_test.gd`, `documentation/world-map.md`.

- 2026-12-25 22:03 +01:00 — Prevent visual-only follower and hidden bandit body rigs poisoning shared player attack frames with omitted art; reuse the exact canonical head masks in actual follower contacts. Focused 364 checks passed; same eight-follower hit and timing traces. Affected: `abbey4/expedition/{follower_visual_rig,follower_contact_rig}.gd`, `abbey4/tools/follower_contact_cache_test.gd`, `documentation/combat.md`.

- 2026-12-25 21:08 +01:00 — Documented the combat/follower performance follow-up, measured pre-generated tatter variant size/cost and cold/warm native raster experiments (proposed variants intentionally not retained), and exact in-game Compatibility comparisons for the accepted shared head-frame cache correction. Affected: `documentation/performance-gauntlet.md` only; no additional runtime or asset changes.

- 2026-12-25 23:10 +01:00 — Added seven editable, metric medieval village architecture collections (daub cot, log cottage, rubble longhouse, hall farmhouse, threshing barn, elevated granary and sheepcote), locally generated procedural materials, metric scale standees, reproducible Blender builder and exact extent manifest. Fourteen real Blender orthographic source views reviewed. Affected: `asset_sources/settlements/village/` only; no gameplay or pixel sprite changes.

- 2026-12-25 23:09 +01:00 — Built human-scale late-medieval settlement street and village props: 18 editable Blender collection assets, weathered procedural materials, water drawing mechanisms, market furnishings, fencing, boundary walls, timber and civic details. Verified native metric pivots and independent collections; source-only, no sprite bake or runtime change. Affected: `asset_sources/settlements/props/`.

- 2026-12-25 — Completed editable metric town, village, civic, garden, settlement props and street/material libraries (66 asset collections plus 1.75 m scale witness; 27 seamless texture maps). Native Blender town/field study scenes link all six libraries, with original builders, historic research and measured bounds; 1,938 source validation checks passed. Reviewed front/back and assembled scenes; corrected overlapping merchant gable and rural lane seams. Affected: `asset_sources/settlements/`, `documentation/asset-pipeline.md`. Source only, no game sprite bakes or runtime edits.

- 2026-12-25 23:12:14 +0100 — Expanded metric urban architecture with nine historically researched Paris/London-inspired timber-framed, flint, merchant and workshop building collections, editable Blender sources and regenerated measured manifests. Affected: `asset_sources/settlements/urban_houses/`; source builds only, no game runtime changes.

- 2026-12-25 23:14:14 +0100 — Added ten medieval stone architecture models including round/square towers, modular curtain walls, true traversable postern, merchant and storage buildings, Romanesque church and belfry; 667 source checks and 20 visual views. Affected: `asset_sources/settlements/stone_architecture/`.

- 2026-12-25 23:14:14 +0100 — Added editable metric Gothic cathedral with aisled nave, transepts, choir, west towers, portals, rose windows, tracery and flying buttresses; 422 reopened-source checks. Affected: `asset_sources/settlements/cathedral/`.

- 2026-12-25 23:14:18 +0100 — Added reproducible fixed-pitch orthographic bake of previous 57 geometry assets (456 eight-direction native sprites), exact pigment/material alpha and origin metadata, compressed packs and extraction validation. Affected: `asset_sources/settlements/bake/`, source only.

- 2026-12-25 23:17:02 +0100 — Native eight-direction sprite atlases for nine new commercial houses and ten stone buildings/walls/towers, with exact source SHA-256 and shared material registration. Affected: `asset_sources/settlements/bake/`; source only.

- 2026-12-25 23:18:05 +0100 — Assembled a realistic linked metric medieval town with market square, gated stone wall, trade lanes, church close, 47 building instances, 79 props, fortifications and burgage yards. Validated 21,025 plan and 1,837 mesh/reopened scene assertions, including every gate traversal and shop approach. Affected: `asset_sources/settlements/town_layout/`.

- 2026-12-25 23:19:37 +0100 — Corrected cathedral precinct and burgage low-boundary placement to continuous physically joined fence/stone runs while retaining deliberate passage openings. Final layout 234 instances; 24,373 plan and 2,029 Blender checks pass. Affected: `asset_sources/settlements/town_layout/`.

- 2026-12-25 23:19:38 +0100 — Completed cathedral native eight-heading sprite atlas and all-source audit; 77 asset collections and 616 native poses with registered pigment/material coverage. Affected: `asset_sources/settlements/bake/`.

- 2026-12-25 23:21:28 +0100 — Verified complete 234-instance pixel town composition with unchanged native Wardrobe and contact masks, nonrepeating physically sized cobbles/setts, mesh-projected union shadows and source-triangle depth. 2,919,510/2,919,515 visible structure texels obtained exact sampled depth (five edge fallbacks); crop sampling repeat tests passed, final 77 collections/616 poses and source hashes validated. Affected: `asset_sources/settlements/pixel_town_preview/`, `asset_sources/settlements/README.md`, `documentation/asset-pipeline.md`. This is an art proof, no game runtime changes.

- 2026-12-25 23:57 +0100 — Add the northern castle frontage to the metric town, replacing the north postern and adjoining wall modules with a closed arched castle gate, keep and tower curtain. Native 1014×437 pigment, registered material and mesh-projected ground-shadow mask match the common human-scale pitch. 22 castle, 24,326 plan and 2,843 reopened Blender checks passed; no playable settlement routing changes yet. Affected: `asset_sources/settlements/{castle,town_layout}/`, `abbey4/art/settlements/castle/`.

- 2026-12-25 23:59 +0100 — Open the castle's 9.5 m-wide processional frontage by removing two non-shop houses, obsolete yard objects and the short fence; preserve the remaining shop IDs and join cobbles and sett forecourt to the actual closed gate. 23,545 road/plan and 2,779 linked-model checks passed. Affected: `asset_sources/settlements/town_layout/`.
### 2026-12-26 00:01 CET — Native playable settlement map art and layout compilation

- `asset_sources/settlements/runtime_maps/{build.py,validate.py,README.md}`: reproducible physical-scale source-to-runtime compiler; canonical revised castle town plan, separately laid-out rural settlement, exact directional PNG crops, ground rectangles and anchors, explicit split gate collision, 13 Town / 3 Village landmark assignments, connected street spawns and Village D clearing. Actual projected mesh shadows use one max union, and native terrain chunks preserve exact world-coordinate sampling.
- `abbey4/art/settlements/{town,village,sprites}`: 203 town and 103 village placed native models, source-pixel-perfect cropped images and 39 ground chunks. Independent compiler audit: 3,591 checks, zero failures, all 16 landmarks reachable at conservative 32 world-unit clearance. Actual runtime integration and game regression checks are separate.
- 2026-12-26T00:01:33+01:00 — Integrated authored native settlement layouts into playable Town and Village maps: lazy native tiles/props, sorted transparent alpha occlusion, physical foot and mounted capsule collisions, real service facades, native camera bounds, reachable resident spawns and safe legacy local/parked-mount migration. Headless final scrolling 42/42, horse 38/38, names 22/22, shops 85/85, population 88/88, leper Village D 19/19, contact 32/32, disease 26/26, party 25/25, entry/navigation 22/22 and action hints passed. Local CPU compositions inspected; real rendered GPU verification delegated to CI because local X display unavailable. Affected: `abbey4/settlement_layout.gd`, `travel_view.gd`, `village_view.gd`, `settlement_population.gd`, `expedition/expedition.gd`, focused `tools/` tests and `documentation/world-map.md`.

- 2026-12-26 00:05 +0100 — Completed integrated native-map Gauntlet: independent 442-check actual game route audit, 42-check scroll/migration audit, and 13 additional focused headless suites all passed. Corrected the horse idle test's local variable conflict and calendar test's retired placeholder position; speed and clock assertions retained on real clear street witnesses. Added early Compatibility screenshot artifact capture. Source-only composition proofs were visually inspected; real graphical frame checks run in CI because the local cloud has no usable display socket. Affected: `abbey4/tools/{settlement_native_preview_test,seasonal_calendar_test,horse_idle_actions_test}.gd`, test inventory, Compatibility CI, world-map and asset-pipeline documentation.

- 2026-12-26 00:13 +0100 — Refine all recent settlement pigment assets to the stronger Vermis finish requested after the first native overview: 99 used directional building/prop crops, 39 native ground chunks and the castle facade. Clustered ordered native dithering, reduced value/chroma ramps and restrained irregular weathering; no independent image scaling. Exact alpha, anchors, shadow geometry, layouts and collision untouched. Castle palette 119→32 colors, aggregate crop palettes 7,540→2,537; 3,896 layout/style assertions and six absolute-grid seam checks passed; 27 castle checks and two identical independent bakes. Affected: `asset_sources/settlements/{runtime_maps,castle}/`, `abbey4/art/settlements/`.

- 2026-12-26 00:14 +0100 — Standalone primary Interact (default Ctrl) release returns directly to the World Map from anywhere in Town or Village, even near shops or while mounted. Modifier chords and suspended/modal states do not exit, explicit surface-entry remaps take precedence, World Map Ctrl retains entry behavior, and Village preserves its exact originating world coordinate. Focused 19 quick-exit, 22 direct entry and 38 mounted checks pass. Affected: `abbey4/travel_view.gd`, `abbey4/tools/settlement_quick_exit_test.gd`, test inventory and game-flow/world-map guides.

- 2026-12-26 00:20 +0100 — Add original metric Gothic Cloister institutional complex (hospital/orphanage), using the reference's low crenellated stone range, twin chapel windows, recessed gabled portals, roofed open courtyard walks and well. Native 440×274 one-angle frontage at common pitch with 37-color shared Vermis dithering, registered material and actual projected solar mask; 242 source, geometry and native checks passed. Affected: `asset_sources/settlements/cloister/`, `abbey4/art/settlements/cloister/`.

- 2026-12-26 00:22 +0100 — Integrate separate Cloister beside the cathedral, replacing the little infirmary and neighboring non-shop annex without adjoining the cathedral. Existing hospital destination/save ID opens Cloister with Hospital and Orphanage Back-only placeholders. Break clean road edges with correlated whole missing/loose cobblestone cells, exposed dirt, moss and encroaching grass on native verges; no collision, central road course or other settlement sprite changes. 23,748 source plan, 2,774 reopened assembly, 3,890 runtime art/layout checks, verge/strip seam tests, and 43 actual entry/save/menu/fade checks passed. Independently verified opacity 1→0.67→0.24 and recovery for Cloister, cathedral, typical Town and Village houses. Affected: `asset_sources/settlements/{town_layout,runtime_maps,pixel_town_preview}`, `abbey4/art/settlements/town/`, `abbey4/{travel_view,expedition/town_shop_catalog}.gd`, validation and guides.

- 2026-12-26 00:28 +0100 — Add original native shallow street drain and stone foot-crossing modules: 2 m gutter, .60 m width, .18 m depth, two overlapping weathered limestone slabs spanning a true open waterway. Editable metric Blender models, eight directional native pigment/material frames each, same Vermis finish and native grid. 706 explicit source/atlas/geometry checks passed including continuous end joins and clear channel beneath bridge. Affected: `asset_sources/settlements/drainage/`, `abbey4/art/settlements/drainage/`.

- 2026-12-26 00:31 +0100 — Refine the town's actual street layout: four deliberately diagonal houses facing real street bends, protected cobble apron and connected road at all 44 building frontages, six public wells, eight shallow connected gutter runs and 22 native stone crossings. Rotated footprints use conservative half-metre collision strips, not large AABB corners. Drainage source modules compose into continuous native ground with unified solar shadow; all 13 Town landmark records and Village data unchanged. 27,955 plan, 3,587 reopened linked Blender, 7,161 runtime native/route/coverage checks passed, including all 44 approaches at 32 world-unit clearance. Affected: `asset_sources/settlements/{town_layout,runtime_maps}/`, `abbey4/art/settlements/{town,sprites}/`, world-map and asset documentation.

- 2026-12-26 00:35 +0100 — Preserve the concurrent soundscape/ambient updates while correcting a strict settlement verification blocker: skip native audible-stream starts for the explicitly silent Dummy driver, release all voices and imported stream references on teardown, and guard detail dispatch to actual controllable stages. No sound asset or real-driver mix/cue changes. Slot/Navigation and native settlement audits no longer leak native playback resources under Dummy; audible-device shutdown was not verified. Affected: `abbey4/soundscape.gd`.

- 2026-12-27T01:20:47+01:00 — Refine Boss-1 reveal off-axis shaft framing and keep native scaled shadow through the existing Fall clip; retain boss-specific route clearance. Added real focus-loss, input freeze, AI attack and legacy claimed-reward checks. Expanded 69/69 headless and 69/69 actual Compatibility (before final Fall shadow assertion), with reveal, idle, flare, bite, Fall and open-exit captures inspected. Affected: `abbey4/abbey.gd`, `expedition/floor.gd`, `tools/boss_one_test.gd`.

- 2026-12-27 — Indoor gate-directed panic, persistent escape without corpses, cornered counterattack and once-only human mercy dialogue; 20% faster bandits; optional rare independent dungeon wildlife roster, dark avoidance until player illumination, physically occluded native green eye glints. Added an actual runtime/save/graphics audit.

- 2026-12-27T10:16:51Z — Add versioned upper-floor cooking hearths and bandit groups, seven fixture variants with native directional pigment/material/shadow registration, proportional multi-wick output, fire-basket/brass illumination, tiered roof apertures and destructible burning vessels spilling existing persistent flame zones. Existing floors, Boss-1 and main exit-room camp preserved. Added seeded route/mask matrix and actual alarm/ignition/destruction/re-entry graphical regression. Affected: `abbey4/expedition/{floor,layout,expedition,dungeon_light_furniture}.gd`, prop art/lighting/contact shaders, bandits, throwables and native fixture sources.

- 2026-12-27T10:17:27Z — Gauntlet correction: independently validate each campsite relocation against occupied progression routes rather than discarding every camp when one actor obstructs a narrow route; expand the existing actual GLES physical-shape oracle to cover native candle furniture and fire basket.



- 2026-12-27T23:55:13+01:00 — Angel clothing: permanent ankle-length native white robe under the male wardrobe; optional ordinary/fine dyed tunic layers over it, leaving the white skirt visible. Shared pose/material composition includes sitting, kneeling and mounted states, without changing ordinary male, female or other bodytypes or persisted inventory. Native art 2,115/2,115, actual Studio/Test Compatibility 83/83, equipment occlusion 226/226, halo 113/113, Protect 64/64 and hair/beard 44/44; final screenshots reviewed. Affected: `abbey4/{angel_robe_art,wardrobe,sprite_studio}.gd`, Angel tests, test inventory and clothing/equipment guides.

- 2026-12-27T23:55:13+01:00 — Add Boss-2 developer sanctuary at authored index ten. Stable immobile stone Idol, eight white-robed unarmed cultists facing it in the native full Prostration pose, six persistent lamps including four triple braziers, standard health bar, genuine native sword contact, persistent wound/defeat, locked terminal gate and independent ascent/descend. Boss-1 retains stable plan and reward; defeat opens Boss-2; historical completion records remain. Final Idol AI/art/rewards are intentionally deferred. Visual audit corrected lighting and oversized provisional body shadow; 53/53 headless, 55/55 actual Compatibility, Boss-1 79/79 headless and 80/80 Compatibility, ten adjacent headless floor/cache/progression/stair/loot/calendar suites passed. Affected: `abbey4/expedition/{boss_two_layout,layout_rules,layout,floor,boss_one_bar,corpse_loot}.gd`, actor contact/material/shadow and bandit pose paths, developer art source and paired PNGs, Navigation and regression inventory/dungeon/game flow guides.

- 2026-12-28T12:34:00+01:00 — Replace instantaneous corporeal death bursts with actual finite native death presentation. Humans clutch their chest, descend to the knees, spasm and collapse fully; all modular body types, layered outfits and disabled Leper variants support the native pose, and the player fatal checkpoint precedes the delayed Game Over modal. Dedicated grounded animal/raven/dragon Fall art fills missing clips; Basilisk, bear, boar and toad now physically buckle and settle; all existing non-Fall art remains registered. Horse adds Studio/Test-only collapse (five coats and both gear layers; no mount-HP change). Skeletons retain dry bone scatter, swarms their distinct behavior, and the developer Idol settles as stone rubble. Living hit/collision and stable reward/save ledgers end at the fatal tick; the final physical pose remains as bounded noninteractive ground art in the active scene. The three demon classes instead dissolve from their actual live pose into native dark vapour over 1.25s, with no stain tint, contact/movement bleed, pool, body, solid caster or Stinky site; old unidentified saved marks remain. Twelve simultaneous native smoke frame generation: approximately 4.5–4.7 ms warm versus 42–93 ms original procedural stamping. Native corpse/body/demon/horse tests, actual Compatibility rendering, player Revive, both bosses, enemy shadow binding, follower/dog, loot, Stinky, passive wildlife, raven, Basilisk, dragon wings and Studio regressions passed locally; full CI to run after publishing. Affected: `abbey4/{abbey,painting,bandit_enemy,skeleton_enemy,death_presentation,demon_dispersal,idol_collapse,enemy_kind,iron_rig,wardrobe,sprite_studio,sprite_test_area,horse_art,horse_gear_art,horse_studio_rig}.gd`, humanoid body/garment and HUD paths, expedition/follower/death paths, native death atlases and masks, source bakes/shadow pages, test inventory and relevant guides.

- 2026-12-28T12:44:17+01:00 — Final animation-grid gauntlet correction: Drake's original rigid roll could finish looking upright from the West. Replace its 12 existing Fall frames in all eight headings with a heavy limb buckle, lowered neck and genuine grounded flank collapse; add 12 matched geometry-derived physical Fall caster slots, preserving all 528 live raster cells across pigment, material and palette and all 1,470 previously packed caster slots byte-for-byte. The root renderer binds the dedicated Fall caster; ordinary Drake and dragon motion/art are untouched. Actual cardinal Studio poses independently inspected; native death audit 106/106 and dragon wings 249/249. Affected: `abbey4/art/drake_turn*`, `art/enemy_shadow_voxels.res`, `abbey4/abbey.gd`, `tools/{animal_death_art_test,enemy_shadow_binding_test}.gd`, `asset_sources/workshop/`, `asset_sources/enemy_shadows/`.
- 2026-12-28T12:45:00+01:00 — Drake regression now explicitly expects the deliberately held final grounded frame rather than ten distinct moving poses; test confirms final two cells match and are distinct from Idle across all eight headings. Integrated 106 native-death, 33 shadow binding, 392 roster runtime, Drake atlas and 249 dragon-wing checks passed; 37-entity GIF grid regenerated from production native art in SE and West views.

- 2026-12-28T13:16:14+01:00 — Death choreography art revision after visual feedback. Rebuilt species-specific jointed collapse banks, native masks and casters; staged 16-cell humanoid mortality with directional mouth blood in gameplay and Studio; three independent dark demon dispersals; asynchronous grounded bats. Preserved live sprites, combat and save semantics. Updated focused tests and art-source documentation. Affected: abbey4 death presentation, painting, Wardrobe/Studio, native art, asset_sources and docs.
- 2026-12-28T13:24:00+01:00 — Final grounded silhouette review: corrected the hare/white hare/Tranes joint-root anchor and articulated doe/stag neck and rack into believable settled flank poses. Repacked only their death casters. Fixed a genuine pendant edge spike in the collapsed torso compositor; broadened native death gear checks across all sixteen humanoid cells; updated older test contracts for passive Raven/hare/doe/lepers, Elder/Fall, the new dynamic Dark demon smoke and the bloodless demon multi-hit save ledger. All living-pose/art assertions remain in place. Affected: `abbey4/wardrobe.gd`, `abbey4/tools/`, `abbey4/art/`, `asset_sources/passive_wildlife/`.

- 2026-12-28T13:38:00+01:00 — Persist terminal native body poses where physical enemies and companions die, including claimed/no-loot bodies, save/resume mid-fall, exact wardrobe, facing, stain pattern and overlap order. Reconstruct from the dead-actor ledger without loading offscreen art or allocating live actor/caster slots; companion corpse records stay with their floor. Boss-1 retains scaled Basilisk, Boss-2 rubble; demons and swarms remain bodyless. Actual floor transfer, disk reload and paired rendered buffers verified by `persistent_corpse_test.gd`. Affected `abbey4/{abbey,painting}.gd`, `expedition/{floor,follower_party}.gd`, `tools/`, documentation.
