# Performance and debugging gauntlet — 24 December 2026

Baseline: `e61a03a`. Changes were evaluated in separate isolated worktrees, with paired measurements where practical, original-output oracles, regression checks and integrated rechecks. Timings are local Windows Godot 4.8 Intel Compatibility/CPU workload measurements, not guaranteed game FPS. No gameplay, art, save format or major architectural redesign was approved by this pass.

## Accepted, measured improvements

| Hot path | Before | After | Evidence |
|---|---:|---:|---|
| 12-target live sword contact and damage, median | 16.11 ms | 10.67 ms | 513 exact old/new native contact checks; 1,050 contacts, unchanged body/head/tip/wear results. |
| Dense player trace query median (paired) | 10.84 ms | 0.78 ms | Integrated 513/513 exact results; scan restricted to occupied native bytes. |
| Floor 1 pre-cached warm stage entry median | 396.35 ms | 59.25 ms | Removed two unused radius grids; original solver and save format retained. |
| Floor 5 pre-cached warm stage entry median | 206.26 ms | 100.40 ms | Only living actor radii and followers reserved; preserve debug/admin paths on demand. |
| 512-copy inventory, warm currency refresh average | 93.66 ms | 12.08 ms | Reused all 530 cells; technical tooltip/quantity/pointer hit parity. |
| Item Spawner open CPU | 203.64 ms | 7.45 ms | Cached exact registered-catalogue membership. |
| Item Spawner availability refresh | 162.45 ms | 5.16 ms | Item caps and Gold exception unchanged. |
| Armorer stock-only update average | 35.52 ms | 0.85 ms | In-place row/scroll preservation; actual purchase checkpoints normally. |
| Surface cached sprite payload (64 poses) | 764,112 B | 191,028 B | Native pixels, exact nearest-neighbor display, fixed ground anchor. |
| 1,200 solar cache lookups (integrated paired) | 652.10 ms | 3.42 ms | Same structural immutable key data, no projection change. |
| Native camping ground generation (three times of day) | 440.09 ms | 194.29 ms | Exact image bytes. |
| Wilderness plains / forest native ground | 349.05 / 841.82 ms | 124.12 / 438.73 ms | Exact image bytes, same seed/topology. |
| 1,000 village resident ticks | 494.18 ms | 346.35 ms | Exact actor state. |
| 16,000 wetness queries at 24 water/8 fire zones | 1,027.66 ms | 427.82 ms | Exact boolean query vector. |

Deep or boss floor entry did not demonstrate a reliable speedup (all three actor radii are often needed); no claim there. Persisted disk checkpoint still accounts for roughly 14–21 ms of a 25–36 ms prop-hit workload on a heavily marked run. Follower exact contact LRU and bounded shared native parts cache were already implemented in the baseline, and intentionally retained. The remaining synchronized cold-mask and first-seen sprite preparation costs warrant investigation rather than aim quantization or visual simplification.

## Lighting gate

The accepted shader change does not replace the lighting engine. It avoids non-perspective-only dark-pixel checks in perspective mode, stops existence searches at the first qualifying source, and rejects only a rock whose finite ray segment cannot enter its maximum penumbra. Existing ordered occlusion, reflection, light color, material and shadow equations remain intact.

The quieter pair measured roof daylight median/p95 21.161/40.485 → 14.266/17.615 ms; dungeon night 17.121/25.637 → 12.156/15.301 ms; eight close fire zones 27.842/57.496 → 19.450/24.651 ms. A more heavily contended repeat was noisier, including a slower blood sample; no uniform speedup is claimed. Exactness, not timing alone, was the acceptance gate.

Before/after deterministic raw lighting, pigment, and material: 18/18 exact images at 1280×720, 16,588,800 decoded RGBA pixels and 66,355,200 channels, zero differing values. The integrated checkout against the archived original baseline independently repeated 18/18 exact, including the fixed blood-reflection footprint, daylight roof, night, nearby and distant fire and repeated night. The separate broad capture suite passed 898 assertions. Dynamic full-screen previews can differ in the 18×18 pointer, randomized blood scatter or an upstream animated material tag; baseline-vs-baseline controls reproduced the pointer and randomized spill. These noisy previews were not counted as pixel-identical; the frozen raw buffers were compared without tolerances. The integrated outdoor combat night actual-render audit additionally passed 13/13 (moon, day, carried lamp and local blockers).

## Correctness repairs

Published named rendered aim/settle inputs for bandit contact instead of indexing the changing private Wardrobe cache key. Previously this produced a bool-to-Vector2 runtime type error. Repaired outdated regression fixtures for actual mounted-lamp expiry, consecutive inventory drag after gutter snap, skeleton render indentation and seated unarmed followers. These fixture changes do not alter gameplay. Baseline CI had one Windows and three graphics errors; exact local repros now pass (bandit 69/69 GL, skeleton renderer 280/280 GL, loot sweep/drop 48/48 GL, mounted lantern zero failures). After those repairs the remote graphics workflow passed; the subsequent stale seated-follower Windows assertion was reproduced on baseline and repaired, with 50/50 integrated follower checks. Full final remote CI remains distinct from the completed focused local runs.

## Final integrated verification

Focused headless: player trace 513/513, native pose 18/18, floor performance 49/49, UI 25/25, follower party 50/50 and combat latency 40/40. Actual Intel Compatibility: UI 25/25, surface party 25/25, outdoor night 13/13, combat latency 40/40 and clean frozen lighting audit 18/18 exact against the original baseline. The combat latency fixture previously expected Equipment to replace all the cell objects upon reopen; it now verifies correct authoritative changed armor wear and tooltip together with retained object identity, and passes both renderer modes. No assertion simply assumes that fewer allocations mean correct state. The earlier baseline-proven lamp, bandit, loot and skeleton errors are also corrected. Final Godot import passed. Test discovery is 168 scripts, 161 headless-capable / seven graphical-only and 41 graphical registrations. The full remote CI result is separate and not yet established for the final commit.

## Larger restructuring candidates — approval required, not implemented

1. **Conservative tiled light / caster candidate lists**: only omit sources and blockers mathematically unable to contribute. Retain all visibility, reflectance, palette, area sampling and penumbra formulas. Candidate buffers need scene rebuild/update and exact before/after raw RGBA comparison. Busy nearby-fire scenes are still the most expensive GPU case. The limited exact early-out fix is separate; tiled architecture is not implemented.
2. **Crash-safe persistence sidecar / journal**: isolate immutable historical packed marks from essential current gameplay/loot/inventory in the synchronous atomic commit. Retain replay and old-save compatibility; atomic order, interrupted saves, death and slot tests required. Estimated savings are workload-dependent, not a measured implementation. Do not trade away crash-safe durability.
3. **Bounded background asset/pose preparation and staged entry**: prewarm immutable world/wilderness/camp geometry, textures and first-seen directional sprite pose data during a previous menu or windup. Candidate jobs must be cancellable, versioned, bounded, and must not construct GPU resources off-thread. Current cold world entry was around 0.8 seconds and heavy Town first-seen poses can exceed a 16.7 ms frame budget. Existing floor plan prefetch remains in place. No asynchronous reconstruction or expanded persistent geometry cache was added.
4. **Virtualized backpack and lazy Studio atlas loading**: instantiate only visible rows for extreme 4,096-copy inventories, preserve exact physical-item identities and keyboard/drag/scroll behavior. Large initial Studio atlas extraction can be staged similarly. Warm refreshes are already substantially faster; this is lower priority unless initial menu opening remains a practical complaint.

Details and reproducibility: [floor performance](floor-performance.md), [world CPU audit](world-cpu-audit.md), [combat](combat.md), [asset pipeline](asset-pipeline.md), [equipment](equipment.md) and [lighting](lighting.md).


## Follow-up — dense halberd hits (25 December)

A seeded loaded floor (15 wall strips, 20 prop colliders) was stressed with a deliberately compact 12-target lethal halberd swing, two warm-ups and ten measured headless repetitions. The original head-rank scan and the optimized implementation were also compared independently over 256 heading/hand/weapon/pose/wear configurations, yielding 1,603 exact real overlaps including rank and chosen contact texel. The effect collision path was compared at 4,096 dungeon points and 4,096 actual forest encounter points (2,666 total collision-resolved outcomes), including walls, voids, props and actual oriented scenery capsule bounds; all resolved positions exactly matched.

| Loaded dungeon, 12 lethal contacts | Baseline p50 / p95 | Optimized p50 / p95 |
| --- | ---: | ---: |
| Headless exact trace | 3.225 / 3.683 ms | 1.333 / 1.422 ms |
| Headless worst debris tick per kill burst | 10.827 / 14.774 ms | 0.249 / 0.268 ms |
| Headless 45 debris ticks | 65.072 / 66.778 ms | 8.224 / 8.400 ms |
| Compatibility CPU trace (five samples after two warm-ups) | 4.599 / 9.318 ms | 3.256 / 3.505 ms |
| Compatibility worst debris tick | 1.714 / 7.371 ms | 0.679 / 2.893 ms |
| Compatibility 45 debris ticks | 53.545 / 78.322 ms | 9.296 / 13.622 ms |
| Compatibility fenced impact render | 87.638 / 93.369 ms | 85.204 / 95.729 ms |

The separate 10-sample warmed arena comparison of nonlethal 12-target swings measured halberd exact trace 2.684→1.261 ms and battle axe 1.422→0.966 ms; straight spear thrust and sword paths were unchanged (0.211/0.249 ms and 1.398/1.533 ms, normal run-to-run variance). Compatibility here is software LLVMPipe; the GPU-fenced full render is not claimed faster. The major measured win is the CPU debris burst without dropping, simplifying or reducing particles, their material, collision, stains or persistence. In a separate frozen, lit, seeded-render fixture following a real 12-target nonlethal halberd strike and deterministic falling fragments, the before/after 1280×720 pigment, material, lit, and final game image were all byte-identical (3,686,400 decoded RGBA pixels). An initially unlit capture was rejected as inadequate and the final one mounted a working lantern. The optimized default test passes 309 headless checks; the graphical performance/visual run passes 30, and earlier graphical exact-rank plus load-floor audit passes 280. Existing combat latency, weapon expansion, spear/mace, recoil, corpse loot, prop loot and wilderness checks pass. No shader, save format, hit damage, particle counts or trail artwork changed.

## December 25 follow-up — native incense clip proof

The optional full-open tile proof uses the actual stage bounds, wall and void footprints, and a single enclosing playable floor region. Any uncertainty falls back to all 144 exact native-centre tests, so complete thin-wall and seam clipping are preserved. In the seeded loaded stages, 14,274 tile clip results match exactly, as do the old/new mesh arrays, fuel snapshot and actual smoke lit/pigment/material RGBA from four scenes. Cold mesh rebuild includes real geometry clip-cache misses, not an already warmed lookup.

| Actual smoke mesh (software Compatibility host) | Occupied cells | Old/new median ms | Old/new max ms |
|---|---:|---:|---:|
| Floor 1 | 136 | 28.904 / 3.777 | 32.973 / 3.854 |
| Floor 5 | 132 | 27.039 / 5.352 | 31.873 / 7.003 |
| Boss-1 | 137 | 30.032 / 4.593 | 30.354 / 5.069 |
| Forest | 97 | 14.639 / 2.583 | 14.982 / 3.075 |

These are paired CPU mesh-build timings from the cloud software Compatibility environment, not claimed desktop frame rates. Actual `incense_clip_performance_test.gd` passed 8 headless checks and 12 graphical checks, including visible smoke vs clear and byte-identical actual before/after. Existing incense field 19/19, runtime 24/24 and wall/pause 15/15 headless pass. No shader, simulation, persistence, opacity, lighting or art change.

## December 25 follow-up — zero-energy specular lobes

The active lantern shader skips the expensive normalizations, Fresnel terms and exponentiation in `shine` only when the corresponding beam, flame, fixture strength or extra-lamp power is exactly zero. Nonzero sources preserve the original incidence vectors and multiplication/addition order. No source-list approximation, occluder, reflection, self-light, material, wet ripple, dither or compositing change; the larger specialization/tiled-light redesign remains separate and unapproved.

A six-scene fresh-process frozen raw comparison repeated 18/18 exact images. An independent seven-scene, same-process old/new/new/old material swap preserves all actual stage uniforms and compares all three native buffers on every swap. It deliberately covers mixed roof/day and night with actor shadows, blood, actual Water Flask and Fire Flash, darkness, wall-fixture-only light, forest sun and night carried lamp, and flat arena. All 39 distinct before/after 1280×720 RGBA buffer pairs are exact: 35,942,400 pixels / 143,769,600 channels, zero differences without tolerances. The old/new alternation captures a pair on each side of the ordering, with 24 fenced frame/readback samples each.

| Actual frozen scene (software Compatibility host) | Old/new median ms | Old/new p95 ms |
|---|---:|---:|
| Roof, actors, blood, water, fire | 84.390 / 62.732 | 122.717 / 83.526 |
| Night, actors, blood, water, fire | 51.751 / 52.537 | 71.548 / 60.725 |
| Dark dungeon | 35.651 / 33.067 | 41.824 / 54.266 |
| Only wall fixture | 37.725 / 35.740 | 51.389 / 42.366 |
| Forest daylight | 37.804 / 32.799 | 72.760 / 50.894 |
| Forest night and lamp | 64.764 / 52.172 | 106.088 / 75.487 |
| Flat arena | 34.027 / 35.081 | 45.999 / 40.771 |

The main observed improvements are in the complex roof and outdoor night scenes; the night mixture and flat arena medians are effectively unchanged or modestly slower, and the dark scene tail is noisy. Do not equate cloud software full-frame timing to the user's hardware FPS. Fresh-process nearby fire median/p95 65.021/108.975→59.419/92.092 ms. Exact paired images were the acceptance gate. The manual `tools/lighting_zero_lobes_audit.gd` requires an explicitly supplied original shader (e.g. `git show adcb2e8:abbey4/lantern.gdshader > /tmp/lantern-before.gdshader`, then `godot --path abbey4 --rendering-method gl_compatibility --script res://tools/lighting_zero_lobes_audit.gd -- --baseline=/tmp/lantern-before.gdshader`). It is separate from the automatic suite; existing headless roof and shadow binding checks pass 675/675 and 33/33.


## Follow-up — sprite presentation CPU copies and native part page growth

Paired against `adcb2e8` in isolated sequential Godot 4.8 processes (Linux, software Compatibility LLVMPipe; timings are CPU workload measurements, not guaranteed game FPS). A browser-style sequence selected seven enemies, three repetitions, with 160 default-palette animated AtlasTexture poses per selection. The new implementation no longer reads and decompresses whole pigment/material/palette images or crops the native/padded CPU canvas unless the displayed operation actually requests pixels. The original source texture, frame region, margins and integer ground pivot are identical. Explicit image/material access and edited palettes remain exact, including the independent toad tongue and existing live CPU canvas reference.

| Metric | Baseline | Candidate |
| --- | ---: | ---: |
| Headless entity selection median | 37.765 ms | 17.143 ms |
| Compatibility entity selection median | 46.918 ms | 17.817 ms |
| Compatibility selection max in these 21 samples | 330.504 ms | 73.680 ms |
| Compatibility 160 animated original-palette poses median | 1.237 ms | 0.727 ms |
| Compatibility sampled maximum engine static allocations | 285.17 MiB | 177.15 MiB |
| Headless 350 cold native part-frame packing median | 104.309 ms | 75.782 ms |
| Compatibility 350 cold native part-frame packing median | 97.868 ms | 63.789 ms |

The page-growth improvement removes the redundant copy/scan/blit after an in-place preserving Image.crop; color/material pages and exact frame placements remain byte-for-byte unchanged. Whole Wardrobe cold rendering remained noisy (64 armored frames roughly 187–212 ms, warm roughly 17–19 ms). Do not claim a whole-character FPS improvement from the narrow page-growth benchmark. An experimental shared inventory icon CPU readback did not produce sufficiently reliable whole-workload gains (headless 23.1→27.1 ms; Compatibility 25.2→23.7 ms for 300 dynamic crops) and was discarded. A conservative shield-depth rectangle precheck was also rejected: repeated 112-frame warmed follower attack batches showed only 49.75–50.45 → 44.91–49.24 ms while ordinary 64-frame walk batches varied from 16.0–16.86 → 16.38–20.49 ms. This did not justify touching the delicate depth compositor.

Reproduce using `tools/sprite_asset_cache_profile.gd` against baseline and candidate projects in equivalent fresh processes (pass the same external script path to each). The correctness audit is `tools/sprite_asset_cache_test.gd`; existing shared cache, native pose, shield and Studio atlas regressions also exercise the affected paths. No shader, game art, combat logic, saves, variation or cache capacity changed.

Larger proposals requiring approval remain the bounded, cancellable staged prewarm of exact native first-use part pages and a tightly bounded follower-only final-pose cache. Cold 64-frame armored preparation (~200 ms) is materially different from warm (~18 ms). Untrimmed complete 144×162 paired RGBA images would add ~11.4 MiB per 64-frame outfit (~91 MiB eight outfits), so a final-pose cache must store only occupied native rectangles and exact anchors, material/crest/occlusion metadata, with complete outfit/pose/aim identity and eviction. These are architecture proposals only; neither was silently adopted.
