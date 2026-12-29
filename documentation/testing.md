# Verification and test inventory

The checked-in Godot regression contract is every file named
`abbey4/tools/*_test.gd`. Adding such a test automatically adds it to CI;
do not add a preview-only or one-off diagnostic under that naming convention.

## List coverage, no Godot launch

From the repository root on Windows:

```powershell
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File abbey4/Play.ps1 -ListTests
```

This enumerates each discovered test in deterministic filename order as
`HEADLESS`, `HEADLESS + GRAPHICAL`, or `GRAPHICAL ONLY`. The current inventory
has 351 discovered test scripts, 342 headless-capable and nine graphical-only.
Additional scripts already explicitly called by the launcher
(e.g. `launch_check.gd`, `game_flow.gd`, and the two-process corpse resume
case) retain their dependencies, arguments and success evidence.

A mounted settlement resident is audited using the full actual scenery/parked/ambient capsule clearance, not the conservative pedestrian-grown rectangle. The real Town edge and building-interior witnesses prevent both false-positive pedestrian margins and missed physical collision. `settlement_population_test.gd` continues to audit every wandering actor, pose-cache and build budget.

## Execute the regression suite

`Play.ps1 -Verify` imports the project with Godot 4.8+, runs the original
ordered headless tests (including their special arguments and exact success
strings), then automatically executes every discovered not-yet-run headless
test. Nonzero exit status, engine errors, explicit FAIL, missing expected
evidence, and timeouts all fail the verification. No wildcard exclusions.
The default per-test timeout is 180 seconds; bounded exceptions and why
are listed in `abbey4/tools/test_inventory.json`.

The Windows job invokes the real ordinary `Play.ps1 -StartupProbe` launcher with no imported products, then an unchanged warm checkout, then a deliberately removed native menu texture product. It requires a genuine cold import, nonempty lookup/product files and the actual menu-ready trace. The warm check must skip all editor imports and preserve the product timestamp; the partial loss must import and recover the real menu. This short headless mode does not replace `-Verify` or the graphical loading audit. The normal launcher records its phases in the Git-ignored `.godot/launcher-startup-last.log`; `cache_ready` describes required-file readiness, not the older SHA attestation.

A separate Linux/Xvfb production Compatibility job reads the same
manifest and runs each registered graphical test, including the nine
graphical-only tests: enemy shadow rendering, voxel casters, arena lighting,
hero relief, projected wall tags, bandit directional live-render coverage, skeleton directional rendering full-resolution transition shader parity and projected indoor specialization parity. The dual-mode foreground shield,
HUD, wilderness (solar-union/feather and torch-independence), and World Map day/night and themed paving tests also run graphically.

`tools/play_slot_shell_test.gd` clicks the actual title Play and proves that the visible slot panel arrives before the gameplay graph. It covers empty, supported binary, incompatible legacy and Codex-suppressed stale saves; pointer, keyboard focus navigation, a configured native controller acceptance mapping, focus loss and Escape, duplicate requests, stale identity before/during preparation, Back before/after idle preparation, the real Creator and resume/Save and quit. On Compatibility it compares the shell and ordinary slot framebuffers exactly with dynamic CRT jitter disabled and the same focus/pointer. `tools/play_slot_profile.gd` is a manual cold/warm timing probe (not a thresholded regression), with `-- --idle` separating actual speculative preparation from selection. `tools/startup_loading_test.gd` continues through a real title click, the Creator, Skip at the new prologue, Town, Equipment, Sprite Studio and first floor. `tools/intro_cutscene_test.gd` follows the actual Play/Creator buttons, all dialogue pages, Skip, input isolation, frozen calendar, closed castle gate clearance, first checkpoint and same-slot resume; both the actual rendered prologue and live Town arrival are captured using `-- --preview`.


`tools/checkpoint_work_test.gd` counts the real atomic run writes and mark
packs at the World autosave, actual Ctrl/Exit click, physical weapon strike
with a deliberately reachable neighboring fixture, subsequent independent
flask and slot resume. It retains the failed-save interlock, exact return
camera and save state, verifies historical cache release at slot picker,
same-run floor removal and run changes, and tests all non-dungeon modes
with replacement-array invalidation. Compatibility also compares every
native pigment/material/lit byte with and without a redundant checkpoint
(the visible independent aim-marker clock is frozen).

`tools/monastery_approach_test.gd` drives the actual World entrance into the authored outdoor Floor 0, checks all twelve wandering lepers, physical entry clearance, failed saves, local resume, the true descent, ascent and exact World return.

`tools/rocket_test.gd` audits the actual equipment registry, native icon and eight headings for both hands during Idle/Walk, real Attack clicks, single physical-item consumption, retained input, exact in-flight disk checkpoint/resume, first enemy contact and obstruction in a real seeded dungeon. Compatibility adds held and in-flight native gameplay captures.

`tools/survey_ground_cache_test.gd` pairs the original native ground-survey loop with the live expedition over moving and stationary seeded floors, comparing the exact mapped-cell ledger and insertion order after every tick. Actual destructible props and rubble invalidate transient proofs; checkpoint/re-entry verifies mapped state without serializing them. Timing is diagnostic only.

`tools/wall_mount_batch_test.gd` pairs the original wall-major enumeration with the live fixture-major draw selection around real wall faces, including reversed/duplicated fixtures and invalid host IDs. Optional graphical `MOUNT_CAPTURE_DIR` (existing output directory) produces native pigment/material/lit buffers from two actual lit/unlit Boss-room wall torches for exact comparison with a prior checkout. Timing is diagnostic only.

`tools/room_streaming_test.gd` verifies a 99-floor matrix with complete reserved first chambers, cache-version isolation, real World Map dungeon entry, actual key-controlled movement and fully persisted actor state before optional resource preparation completes, exact collision grids and actual illuminated native pigment/material/lit equality before/after deeper-room preparation. Graphical CI uses `--runtime-only` because headless already audits the matrix.

`tools/interaction_lookup_test.gd` compares the original interaction traversal against actual seeded floors and wilderness, both interaction modes, real target boundaries, equal-distance rows and mutated loot/state ledgers. `tools/floor_cache_recipe_test.gd` compares 600 mixed historical/current recipes against the original per-flag scans, including actual cached layout identity and independent seed overrides. Both can run diagnostic alternating CPU profiles using `-- --profile`.

The ambient idle and detached Entity Studio audits explicitly cover the bird's shorter two-to-six-second Peck cadence, all 96 Peck frame/heading combinations against the original full 34-pose caster, and the continuous four-frame landing even with attack/guard held. The original 7–19-second mammal/canine idle timing and all other locomotion witnesses remain in force.

The focused `tools/bascinet_test.gd` covers registered equipment, physical copies and condition, all eight native armor/pigment poses across all four plate-style finishes, exact unchanged native alpha/material/plume, crest tint and cache invalidation, cloak compatibility, real spawner/EQ inputs and checkpointed independent finishes, Studio/Test and actual dungeon captures. The general dye test validates physical copy exchanges, saved colors, and loose loot for both helmets; the merchant catalogue audits both actual Armorer purchases and excludes intentionally dungeon-only keys.

`tools/dog_chieftain_art_test.gd`, `tools/dog_chieftain_ai_test.gd` and `tools/dog_chieftain_render_test.gd` verify the 528 independently posed native cells, eight headings, exact contact/matched physical shading, committed attack motion and guard recovery, Studio controls, and actual arena composition. The physical voxel audit also checks the scaled model against independent CPU ray tests.

`tools/boss_chieftain_floor_test.gd` checks the exact copied geometry, independent fixture/loot IDs, asynchronous version isolation, the real descent from Boss-1, northern encounter and health display, committed state across slot resume, physical gate unlock and the one-time physical reward. `-- --plan-only` audits the data-only recipe while art is staged. The existing `boss_two_test.gd` explicitly saves the historical recipe before Navigation and still verifies its full Idol/cultists, lighting, gate and persistence.

`tools/stone_stairways_test.gd` validates the paired native arch and tread silhouettes, the real Game Demo entry and exit on all three depth themes and Boss-1, their normal-aware physical collision/interaction approaches, exact native alpha-masked side patches, actual projected black openings and the live terminal grille refresh on persisted boss defeat. Its deterministic matrix audits both entry and exit on all four faces in all three themes, corner and junction exclusion, padded routes, exit-room fire and cache version isolation. Append `-- --stress --matrix-only` to expand the pure CPU matrix, or `-- --runtime-only --preview` on an actual Compatibility renderer for centered and lateral views with a carried torch.

`tools/projected_actor_occlusion_test.gd` picks physical wall-face/clear-sprite witnesses in a real seeded dungeon. Its independent finite-prism oracle uses oriented local bounds for diagonal walls and excludes ambiguous cap tangencies. A brazier camera must be outside the intentional arch jamb cutaway influence; otherwise the later lintel composition can already erase the putatively clipped sprite texels in both modes. Actual Compatibility checks both material owner-bank bits, every unresized surviving/hidden owner texel against the independent ray, exact masonry restoration, aligned flame clipping, zero introduced owner pixels and zero unrelated pigment/material changes. The existing per-pixel Leaping Demon witness remains unchanged.

217 graphical tests are registered, including temporary player Revive and permanent death confirmation, Angel Studio, white robe plus colored tunic, steady white illumination and native wing action lifecycle, weighted settlement wardrobes and hiring, named native canine companion recruitment and combat, mounted residents and grazing/roaming settlement animals, grounded momentum and dust, scrollable local maps, resident nameplate identity and merchant gold tint, complete town shop catalogue with saved stock transactions, simplified run choice and Navigation captions, identical standard focus-loss pause, native edge dropdown scrollbar, decorative hat equipment/Studio compatibility, asynchronous picker and expanded wilderness ground, physical Item Spawner dye variants, mounted obstacle/performance and smooth mount formation transitions, horse equipment and native gear art, mounted charge, combined cloak/horse equipment, cloak art and inventory, Censer fuel, campaign clock and candle-light coverage and Boss-1 matched-distance wall projection and Boss-2 native Idol contact, ritual poses, gate and save, new botanical inventory, loadout, combustion, camp, Calm wilderness camp/date, horse, bandit, doghead, modular skeleton, stamina fatigue, throwable flasks, oscillating aim and new throwable effects, single-use Rocket, permanent clipped-fire fixture ignition, footprint-overlap tactile darkness navigation, Alert camp ignition, UI performance, model-derived bestiary animation/contact, dragons, wolf packs, Poison Flask, venom bites and bubbles, themed wilderness pools and Tranes bestiary, native wilderness scenery and wild hives, gem pendants, rat/wolf coats, canid warning/stalk/leap motions and live approach/landing/guard tests, wildlife retreat/rage, seasonal calendar, native leper sprites and disease HUD, starting equipment, native menu viewport fit, stable enemy Studio and snake registration, lazy startup/loading, toad tongue, bee swarms, disease acquisition, dedicated Village D leper approach and native status medallions, king cobra, rearing bear, swarm and visual enemy spawning, integrated expedition, sweep/drop and spawner-copy checks. Hints, exact success
evidence, arguments and exceptional software-rendering budget are in the
manifest. All registered graphical scripts run even if an earlier test
fails; the job fails if any do. Failure logs and available render images
are retained as artifacts. The graphical runner names missing success evidence
separately from nonzero exit status or engine/assertion errors; exact-count
entries must be updated whenever deliberate assertions are added. The production Compatibility workflow uses three independent non-fail-fast
matrix jobs to avoid the former 40-minute whole-inventory cancellation. Each
validates the complete manifest then executes a disjoint round-robin partition;
the settlement preview export runs only once. Local invocation without shard
arguments continues to execute every graphical entry. Use
`run_graphical_tests.py --godot <binary> --logs <directory> --list` (optionally with
`--shards 3 --shard-index 0|1|2`) to independently inspect coverage without
launching Godot. Every partition must pass. The standalone cold Mesa shader-link
audit remains independent.

The historical Wardrobe A/B review retains its original frozen and south-only
fixtures. The supplemental rim fixture was obtained from the exact approved
shield commits, not the current renderer, and checks each preceding hash and
unchanged crest detail before using the exact post-rim native hashes.

## Exact arena-lighting regression

`tools/lighting_render_test.gd` measures the actual Compatibility arena (fixed 60 fps). The light trials freeze the arena and the independently animated HUD clock, leaving the organ HUD visible rather than masking any pixels. All off-screen light counts (1, 3 and 8) must preserve the complete unresized pre-CRT framebuffer, native lit image, pigment and material buffers byte-for-byte. The positive in-range light control must change native lighting without touching pigment/material, increase visible light without darkening the scene, and restore every compared byte on removal. The remaining probes still verify the CRT black level, walls, actor occlusion, slash and cutaway rendering. This is a more stringent test than the previous downsampled framebuffer comparison; no lighting effect or gameplay presentation is changed by the fixture.

## Exact oriented navigation and randomizer regression

`tools/navigation_path_audit_test.gd` keeps the original unoptimized cardinal
wall/rock/prop/wilderness route oracle. Generated diagonal masonry is instead
checked by an independent world-space four-corner polygon clip plus closest
segment-to-edge distance for swept circles. The 35,066 paired rays include
three actual diagonal floor themes, direct crossings, AABB-only corner
clearances, and near-face/end/rounded-corner margins on either side of the
physical boundary. All compared sight and full route booleans must match
across five repetitions. The December 28 extension also compares every ray with
the exact previous production solver and tests zero-length, cardinal and
near-tangent point rays. Alternating repeated median timings remain diagnostic,
not FPS promises.

`tools/randomizer_test.gd` still checks all randomized colors against the
exact finite basic Studio swatches. The optional unworn cape and cloak are
deliberately not randomized; require their exact existing defaults rather
than an arbitrary palette color or extra seeded draws. The remainder of the
test retains the actual Admin randomizer, changed crest and identity,
checkpoint/reload, invalid-project rollback and standalone arena witnesses.

## Extensive native combat raster audits

The shield/mace and strike-depth tests historically enumerated the complete
Cartesian product of every armor, weapon, shield, hand, heading, clip and
frame, which was unsuitable for the ordinary watchdog. Routine CI now
uses deterministic cross-combination cases and complete representative
clip trajectories; all live contact/timing/occlusion checks remain.
Run either old exhaustive matrix explicitly, allowing a larger local
wall-clock budget:

```powershell
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/shield_mace_test.gd -- --exhaustive
Godot_v4.8-stable_win64.exe --headless --path abbey4 --script res://tools/attack_depth_test.gd -- --exhaustive
```

This is a manual deeper audit, not presented as the ordinary CI run. The
newer south-shield test independently retains its own native full-frame
and real graphical foreground-shield checks.

For local programmatic tests use isolated APPDATA/LOCALAPPDATA or
XDG_DATA_HOME/XDG_CONFIG_HOME/XDG_CACHE_HOME so that development
saves and user settings are not touched. Tests that exercise mutable
runtime configuration must restore any repo-local tuning changes.

Organ HUD verification: `tools/hud_vitals_test.gd` preserves the old bar asset audit and independently verifies all 303 depletion states, anatomy poses/tints, real run identity and exact restored left-crest/right-calendar anchors, render pixels at all four endpoint witnesses and beneath ornate alternate-style frames, clamped save stubs, preview controls, hover and centered loot/throwables. The seasonal calendar audit checks the pre-organ dungeon and wilderness calendar/globe offsets; the dungeon camp audit checks the temporary compact organ row and live follower-sidebar separation, then the restored vertical combat stack. `tools/organ_heartbeat_test.gd` validates the one-clock cue path and may additionally be run with PulseAudio to measure the decoded imported pulse at the master bus (one set of two impulses).

`tools/corpse_art_cache_test.gd` stresses the real terminal presentational
registry with 74 mixed bodies and 66 visible unique modular outfits. It
checks exact native pixels and crop anchors, reuse of generated textures,
working-set retention and return to the 64-entry nonvisible cap. Actual
Compatibility also compares full raw pigment, material and lit buffers with
cleared/rebuilt caches. Its diagnostic timing is not a full FPS measure.

`tools/combat_lifetime_test.gd` follows five real campaign floor changes
and a save/slot resume with reciprocal enemy and companion combat targets
and an active hit ledger. Weak references to the retired actors and their
native rigs must expire, while the actual saved ally ID and mark rebind to
the new roster. The test runs both headless and Compatibility.

`tools/solar_cache_lifetime_test.gd` applies exact historical-cache pressure
to actual outdoor actor, tree and scenery casts; after a later miss, hot
entries must stay resident and the currently submitted frame must retain
its textures even if all owning caches are cleared. Actual unchanged and
rebuilt full native pigment/material/lit buffers must be byte-identical.
The next frame must release obsolete masks, not accumulate extra references.

`tools/retired_actor_art_test.gd` checks weak-reference release of real
custom enemy rigs on death and escape, exact off-camera terminal native
reconstruction for bandit/skeleton/Idol, no unused visual rig for a dead
companion on another floor, lazy recovery if a record is reactivated, plus
actual submitted actor texture ownership and byte-identical paired buffers
until the next draw releases those resources.

The terminal/solar/retired-art full framebuffer comparisons freeze the
independent HUD marker process at a visible fixed aim state, since the
aim reticle is composited into `lit` after the lighting shader. The prior
fixed-FPS graphical run changed exactly 36 aiming-marker pixels while raw
pigment and material were identical. The comparisons still include every
native pixel with no exclusion region or tolerance; repeat with the exact
CI fixed-60-FPS flags.
