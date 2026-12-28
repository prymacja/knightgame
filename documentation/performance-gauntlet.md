# Performance and debugging gauntlet — 24 December 2026

Baseline: `e61a03a`. Changes were evaluated in separate isolated worktrees, with paired measurements where practical, original-output oracles, regression checks and integrated rechecks. Timings are local Windows Godot 4.8 Intel Compatibility/CPU workload measurements, not guaranteed game FPS. No gameplay, art, save format or major architectural redesign was approved by this pass.

## 27 December follow-up — Intel UHD lighting experiment (reverted)

A temporary 640×360 Intel UHD lighting pass was tested on this PC and then reverted after review: the coarser light blocks damaged the intended image. The active renderer is restored to the original full-resolution 1280×720 lighting path. The historical comparison below does not describe the current build.

| Actual Intel UHD Compatibility workload | Full-resolution median / p95 | Reduced-light median / p95 |
|---|---:|---:|
| Dungeon night | 53.106 / 76.783 ms | 39.508 / 40.558 ms |
| Eight close fire zones | 86.902 / 119.220 ms | 65.940 / 76.371 ms |

These are fenced render/readback samples, not measured game FPS. A second full-resolution run varied substantially (dungeon 64.726 / 85.677 ms; close fire 73.862 / 103.848 ms), so the local measurements were noisy. The user rejected the visible quality loss and requested rollback. The original lighting shader, full-resolution render path, and audit tool were restored; no reduced-resolution fallback is active.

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

## December 27 follow-up — exact expanded contact and diagonal debris

The old head-rank reference predates the intentionally expanded weapon masks. The regression now checks the unchanged original insertion-order contact ledger with only the new extension disabled, then enables the actual extension without advancing the pose or interval. An independent native-pixel disk expansion and rank map checks each newly admitted enemy, exact point and chronological sample; all original hits retain priority. The 256 paired configurations check 1,608 original overlap ledgers and 172 additional margin contacts. The debris proof now preserves the exact world coordinate for a non-colliding diagonal-wall test: rotating into the local box and back only occurs when the local circle solver actually displaces the point. Unnecessary rotations introduced floating-point drift even in clear cells, violating the exact cached empty-cell result. Across the 4,096 dungeon and 4,096 wilderness samples, all 8,192 positions match exactly (5,420 free and 2,772 colliding). No change to wall geometry, physical contact shape, art, shader or intended combat behavior.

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


### Integrated frozen-buffer oracle correction

The later fixed-FPS integration test exposed a capture-fixture flaw, not a visual regression. The stage was frozen but the HUD node still independently advanced `sword_alpha` in `_process`. Its 7×7 native strike marker is composited into `lit` after the scene shader; the exact ring consists of 36 pixels. The initial new-vs-new control in dark-touch and forest-sun had differences only in that ring (bounding boxes x673–679, y355–361 / y356–362), and all five subsequent old/new permutations were exactly identical. The integrated smoke capture exhibited the identical 36-pixel cue in a different location. Pigment and material did not change. Both frozen scene audits now disable the independently animated HUD process and hide its three post-light cue nodes in both branches *before* capturing, without pixel masks, crops or numerical tolerance. All scene buffers remain compared in full. Every permutation is retained rather than overwriting evidence, and exact old-old and new-new controls are required. No runtime or shader changes are involved.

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

## Follow-up — exact combat trails and follower contact (25 December, baseline `adcb2e8`)

The full trail-variant bake was investigated, not adopted. `attack_geometry.res` already stores 480 sword frames, 2,400 head frames and 320 charged-pressure-frame candidate banks in approximately 12 MiB compressed; the first rig loaded that once in 56.6 ms. The real body/attack pose and all 101 existing integer durability/tattering settings remain independently dynamic. Warm frame banks already cache exact art, classification and native chronological head samples. Continuous jab bearings and fractional mace impact caps cannot be represented by a finite ordinary pose bank without sacrificing accuracy.

A raster-only native audit sampled eight modes (six weapons, mace/axe charge), eight headings, six wear states (0/5/25/55/80/100), and four active/recovering pose frames (4/7/9/12), bypassing the rendered-frame LRU. These 1,536 combinations produced 201,553,920 raw image bytes, 16,717,816 tightly bounded image bytes, or 979,535 bytes independently compressed with Zstd. Extrapolation to 3,200 canonical frame variants × 101 wear levels (323,200 variants) is roughly **42 GB raw / 3.5 GB tight-rectangle raw / 206 MB individually compressed** before contact-rank metadata, resource headers, continuous thrusts or fractional impact samples. This is a rough storage estimate, not the size of a built resource; inter-frame compression or another representation could reduce disk space but would require decompression, cache residency and loading changes. The existing sparse geometry bake/custom native LRU remains a much smaller alternative. Opposite-hand reflection retains exact existing geometry, not duplicated baked images.

On the shared cloud host, uncached native raster-only p50/p95 were sword 1.085/2.242 ms, ordinary mace .152/.243, halberd .574/.945, charged mace 1.245/2.761, charged axe 1.297/2.960. First-round isolated actual fractional mace cap p50/p95 was 3.877/4.715 ms. Whole-rig first-pass sword, charged mace and halberd exceeded native raster costs considerably (one run reported maxima 21.69, 14.40 and 13.89 ms); warmed whole-rig frames were generally under 1 ms. The largest remaining follower/pose candidates are first-seen visible wardrobe composition and future committed exact contacts, not pre-generating every durability state. Existing committed prewarm and exact bounded contact/parts caches should remain. Treat all times as CPU samples on a shared cloud host, not Windows frame-rate guarantees.

Two smaller experimental tatter implementations (compact grain rejection cutoffs, then only memoized exact claw width and active age curve) were compared with an independent implementation of the original predicates: 413,696 percent/age/edge decisions and 1,536 byte-exact raster pairs, including fractional mace caps. Neither was adopted. Though warmed mixed-raster timings sometimes improved by 10–20%, cold and paired measurements were inconsistent, including a worse first-round fractional impact p95 (4.715→7.859 ms in one run). The archived original runtime tatter implementation is retained; no frame, wear level, texture, damage, collision or hit timing was simplified.

One separate, proven defect was accepted. Body-only follower/bandit target rigs omit weapon ribbon painting, but called the shared canonical head-frame preparation, recording empty head masks as if they were real. The next true player high-reach attack could silently lose the visible lingering trail and associated collision. The body-only rigs now bypass that cache path, and real follower contacts use the existing shared exact canonical head cache safely. The focused real expedition eight-follower native contact audit passed 364/364, including 126 new cache-isolation and private-reflection assertions. One baseline warm contact run measured 3.433 ms median uncached versus 0.219 ms cached; after the accepted correction, 2.826/0.194 ms. First paired cold committed prewarm p95 2.910→2.223 ms; later repeat 2.803 ms, so do not claim a uniform overall frame-rate improvement. The max party actual floor stress test measured synchronized physics p95 4.04 ms and actual damage with eight living followers. A dense player native contact profile compared 943 exact hits, with 513/513 checks; no player-trace refactor was required.

Actual Compatibility-rendered campaign Floor 5 in a frozen dyed-outfit, lit, native-pitch fixture: all three solo sword/halberd/charged-mace full player masks, trail images, gameplay pigment, material, lit, and final 1,280 × 720 game captures (18 images) originally matched byte-for-byte; the corrected follower-first shared-cache case restored 891 visible head-contact texels where the original gave zero. Its raw pigment and material were identical and the final difference was confined to the restored trail. The initial paired run was discarded because random starter fabric colors differed; the final repeat explicitly froze the fabric dye. The graphical fixture used a real expedition, live native actor rig, follower presentation and shader, not a reconstruction. Local focused headless also passed combat latency 40, multi-hit 309, mace recoil 660, weapon expansion 2,180, spear/mace live 186, player trace 513, follower party 50, maximum-party performance 6, and sword tattering's 249,480 monotonic samples / 3,456 pose variants. Remote CI and Windows hardware latency remain separate.

## Integrated 25 December evening Gauntlet

All practical subsystems were profiled or reviewed: live combat and follower contacts, exact native tattering, rendering and shadows, smoke, startup, persistent expedition and slot writes, dungeon and settlement navigation, overland assets, native character/Studio cache, inventory and selection grids, shop stock, hiring portraits and camp interactions. Results are measured on the cloud Godot 4.8 Compatibility/software host; they are not a prediction of Windows FPS.

| Accepted improvement | Paired diagnostic before → after |
|---|---:|
| Boss-1 warm entry, instrumented median | 485.5 → 264.5 ms |
| Exact finite actor/visibility rays, 4,216-floor-5 samples | 12.48 → 9.11 ms |
| Town 4,716 long segment queries | 61.55 → 18.19 ms |
| Native world wall rotation batch | 1.70 → 0.65 ms; 41 → 15 allocations |
| Cold Floor 1 incense mesh | 29.20 → 3.71 ms |
| Studio entity switch, sampled median | 46.92 → 17.82 ms |
| 512-copy camp selection shading | 1.328 → 0.059 ms |
| 4,096-copy inventory gutter release | 3.604 → 0.179 ms |
| Static shop stock construction | 3.166 → 0.004 ms |
| Repeated civilian hiring hover | 0.676 → 0.007 ms |

The original persistent-floor binary transaction remains fast (eight-floor warm cached write 1.56 ms); no storage/schema redesign. Cold title 2.988 s versus warm 1.471 s and cold first dungeon 13.400 s versus warm 1.600 s, measured with isolated Compatibility shader cache. The cold dungeon remains materially distinct from title launch. The exact slash bank and native rank masks remain in their current architecture after the pre-generation and alternative arithmetic experiments failed to justify size/latency tradeoffs. The accepted follower cache isolation fixes real missing trail texels. No new art or simplified physics.

Integrated headless verification: 40 shield-contact, 111,525 exact boss capsule comparisons, 48 navigation ray, 22 settlement segment, 296 world rotations, 8 incense clip, 364 follower contact, 9 UI grid, 280 sprite assets, 18 shop/hire focused checks, all passed. Integrated graphical: 44 shield contact, 281 sprite assets, 11 UI grid, 18 shop/hire, 12 smoke clip and 7 shader scenes, all passed. The two audit fixture discrepancies in an initial integrated fixed-FPS run were the same animated 36-pixel HUD aim ring even on unchanged new-vs-new frames. Freezing the separate reticle and retaining all unmasked scene buffers fixed the fixture. The repeated stable shader audit has 84 complete comparison buffers, 77,414,400 pixels with zero channel differences; smoke mesh and old-old/new-new image controls are exact.

Larger proposals remain **not approved or implemented**: tiled mathematical lighting/caster candidate lists; background/versioned immutable route occupancy preparation (post-fix Boss warm entry is still about 265 ms); staged exact native part-page prewarm or cropped bounded composited follower cache, if first-use pose stalls warrant it. Full slash-tattering bank, persistence journal and inventory virtualization are not recommended on current data. No changes without the owner's approval.

## December 27 wilderness entry follow-up

See [wilderness encounter entry performance](wilderness-encounters.md#december-27-encounter-entry-follow-up) for the approved outdoor shader specialization and exact native terrain optimizations. The measured first cold Compatibility entry fell 25.332→12.820 seconds (49.4%), with the costly driver render frame 22.922→10.479s. Reused disk cache, stationary preparation and subsequent arena entry are measured independently. Eight actual outdoor fixtures passed all five old/new permutations (96 nontrivial full native material, pigment and lit buffers exactly equal), and the unchanged original shader is still selected for dungeon and flat arena. No physical Windows GPU timing is claimed.

## December 27 transition responsiveness follow-up

The first real Play pointer route measured the unused Camp/hiring preview compile cost and removed that dependency until first actual use, retaining resources thereafter. Interleaved headless click-to-slot median 1.517→1.134s. First actual dungeon resource/CPU peak dropped 1.696–1.767s→.302–.393s by reusing the existing safe script/texture prep per frame; total CPU time increased from 1.85–1.87s to 2.00–2.29s, so this is a measured peak-responsiveness rather than total-load improvement. The full-resolution one-call layered lighting specialization, explicitly approved and tested exact, reduced the single cold actual GL first-dungeon transition 26.632→15.601s; a separate full actual route measured 17.177→14.696s. Warm GL results vary and no universal speedup is claimed. Paired actual shade medians roof 66.245→62.911ms, passage 64.830→64.990ms and forest fade 98.872→98.185ms on llvmpipe; 120 nontrivial full-resolution buffer comparisons exact. See [game flow](game-flow.md) and [lighting](lighting.md) for reproducibility and limitations.

## December 27 approved indoor-only compiler specialization

A separate cached indoor shader derived from the exact same full lantern source specializes only real projected/local-cover/no-outdoor invariants. Roof, wet material, actors, lights, diagonal walls and fading layers are untouched, and dark-touch diagnostic remains dynamic. Actual isolated cold draw 8.516→4.824s; actual pointer first dungeon 13.707→11.365s cold, 5.340→4.286s reused-cache. Paired runtime medians roof 123.3/124.2ms, fade 184.2/186.0, dry 56.6/53.7 and Boss 102.1/86.6 (software Compatibility). The original flat source and distinct outdoor shader remain unchanged. Exact full buffers and real visible material/light witnesses, no resolution drop or hidden map compile. See [lighting](lighting.md#december-27-indoor-only-shader-compile-specialization).

## December 27 entrance-first follow-up

New procedural layouts reserve the complete entry chamber while preserving
the intended roster. Historical saves and authored Boss-1 are unaffected.
Logical geometry/actors are ready immediately: only expensive room resources
are prepared outward from the player's current chamber, with exact
on-demand fallbacks. Shared shadow metadata no longer forces an otherwise
unused remote creature pigment/material upload. The local collision-grid
broad phase enumerates each expanded wall/rock/prop only over its own
area and calls the existing resolver for overlaps or boundary contacts.
The exact full oracle matched the streamed floor's 42,354 sampled cells,
and the existing three-radius every-cell route regression passed. In one
paired headless run the cold bandit radius setup fell 72.78→20.24ms,
small demon 93.89→27.85ms. The larger Drake mixed grid/atlas setup fell
724.84→598.98ms; actual atlas decoding is now eligible for low-priority
preparation rather than requiring it unconditionally at the entrance.
The 99-seed-floor matrix (11 seeds across all nine procedural floors)
retained every base roster and protected the whole entrance, including
additive fauna and bandit gathering.

Actual full-pointer cold Compatibility first floor measured 11.760→11.149s
on the same software-renderer computer, after the previously approved
specialization. The measured second-floor entry fell 486.8→321.5ms;
the immediate test ascent varied 380.5→857.0ms in that single pair.
Do not claim universal transition or physical Windows latency improvements:
first-frame shader compilation still dominates, and route timings include
frame fences/readback. A separate exact shader optimization of identical
full-screen area-visibility calls reduced isolated cold compilation
4.577→3.763s, but repeatedly worsened lit gameplay frames by roughly
5–7%; rejected. Another body-part ray factoring had inconsistent gains
and was also rejected. No lighting resolution or shader effect was dropped.

## December 27 Touch Sense cold shader follow-up

Factored only the one-cell exposure sensor's duplicated source ray call sites, not the full-resolution scene lighting. Real paired isolated compile/readback mean 936→470 ms, two reverse-order actual cold first-floor pointer pairs mean 11.440→11.047 s and largest frame mean 8.783→8.293 s; reused cache unchanged within noise. Exact dark navigation including all 52 contacts and 25 independent prior-shader native cell comparisons, real mixed/occluded frame-time profiles, full feature/physics and threshold retained. See [lighting](lighting.md#december-27-one-cell-touch-sense-compile-refinement). The separate full-screen area-visibility sharing and human-part loop candidates were rejected due repeatable runtime regression or inconclusive compilation gains.


### Integrated room and one-cell probe result

With both independent changes integrated, one complete cold pointer route
measured 9.454s versus the original paired 11.760s; a reused-cache pair was
6.488→4.249s. Largest first-floor frame fell 8.670→7.160s cold and
2.579→1.973s reused-cache. These are software-renderer frame fences, not
promises for Intel Windows. The synthetic immediate descent/ascent route
still returned more slowly in those samples (0.367→1.306s warm) as the new
protected entry scatters more modular actors into the region visible at the
exit. It is not representative of a player crossing the floor normally.
The room stream now additionally prepares the actual modular bandit/skeleton
visible pose, separately from any grid build. Two cold remote bandit pose
warms peaked at 11.384ms headless and 16.505ms actual Compatibility;
the deeper skeleton pose warm peaked at 6.159ms Compatibility. Imported
sheet and physical-grid preparation alone were not sufficient for these
modular actors. No new retained final-pose cache, player input lock, or
change to visual animation identity was added. The latest actual GL audit
passed 20/20 including live remote enemy pixels and all six unmasked native
entrance/remote comparisons; 15/15 focused headless runtime checks and the
99-floor matrix passed. Integrated prior-probe test 36/36 actual GL with
25 exact reference comparisons, indoor specialization 32/32 and projected
occlusion 9/9. A final actual reuse-cache route that allowed both newly entered room queues
to finish (as normal travel does) measured first floor 3.383s, next floor
.393s, ascent .255s and resume .476s. The first-floor modular pose peak was
13.753ms. This is diagnostic evidence that preparation avoids the
observed immediate-jump ascent penalty, not a paired FPS guarantee.
The 7.16s cold frame still contains driver compilation;
further reduction needs hardware-specific investigation rather than moving
that freeze into normal play.


## December 27 per-frame interaction and recipe bookkeeping

The live expedition used to allocate interaction rows for every chest,
broken storage object, corpse, and inactive light before rejecting distant
candidates. It now rejects outside the **same 62-unit** interaction radius
before allocating rows or looking up locks/props; unchanged gate precedence,
strict comparison, candidate order, line of sight, loot-only behavior and
drop ledger. Already true survey/anchor/exit discovery flags no longer
perform the same geometric tests on every frame. Stamina-cap updates stay
live. Real Floor 1/5/9/10 and wilderness, nearby/far/threshold samples and
changed chest, loose and corpse ledgers compared the full original arrays
and persisted survey/stamina values exactly.

Five alternating CPU-only paired samples (actual game stages, not FPS
measurements), lookup 1,752 Floor 1 calls 50.641→44.148ms, 1,536 Floor 5
41.310→32.309ms, 1,152 Floor 9 17.954→14.177ms, 1,368 Boss 34.018→21.368ms,
840 Wilderness 5.085→4.068ms. Settled 2,000 status ticks Floor 1
11.561→3.293ms, Floor 5 12.255→3.518ms, Floor 9 10.331→3.223ms,
Boss 11.724→3.812ms. These are small absolute per-call savings; no whole
frame speedup is claimed.

The plan cache now derives the *same* eleven historical/current flag masks
and seed overrides in one pass over visited floor records, instead of
eleven independent scans on every prefetch frame/transition. The original
cache key and stale-worker rejection remain unchanged. 600 randomized
saved-version recipes exactly match the old loops, including partial
visits/missing flags and independent override keys; actual cached raw
generation and unrelated floor identity are checked. Paired 2,000 recipe
calls (7 alternating repeats), no visited floor 15.841→1.234ms, five visited
26.820→9.540ms, all ten visited 40.673→20.327ms. Small absolute savings,
with simpler live cache synchronization. No data migration or new cache
invalidation assumption.

Diagnostics: `tools/interaction_lookup_test.gd -- --profile` and
`tools/floor_cache_recipe_test.gd -- --profile`; default regression runs
compare exact values without speed thresholds.

### Wall-mounted fixture draw submission

Replace the per-frame wall × fixture scan with one fresh grouping of only
the visible-side wall torches, ordered by host wall index and then original
fixture index. No persistent cache, source cull, owner/receiver, flame or
spark changes; live plan edits and duplicates remain exact. The same actual
seeded floor, 90 positions per floor around wall face boundaries, returned
identical ordered fixture IDs/dictionaries even with reversed and duplicate
fixtures. Paired medians (combined 90 selections): Floor 1 1,378→112 μs,
Floor 5 885→76 μs, Boss floor 1,423→201 μs; reversed/edited Boss fixture
list 1,619→246 μs. This is a small per-frame CPU saving (under 0.02ms),
not a dungeon-entry or total-frame-speed claim. Independently rendered
actual Compatibility captures of two Boss wall mounts, each lit and unlit,
matched all twelve full native pigment/material/lit buffers byte-for-byte;
13/13 capture checks in each process. The focused ordered-membership audit
passed 4/4 headless. Windows hardware has not been measured.

### Survey-grid proof reuse

The ordinary map survey still runs at the same .15s interval and visits
exactly the same 32-unit cells in the same order. Only unmapped cells within
the original 126-unit distance invoke the existing solver. Cache the exact
geometry-only centre clearance on the current Floor; cache the separate
exact player-to-centre visibility result only for the current unrounded
player position. Both caches clear on obstacle registration, including
actual crate/prop destruction and rubble removal, and cannot reach a new
floor or the persistent state. No cell becomes surveyed on speculation.

Six actual seeded moving/stationary paired traces (60–120 survey ticks each)
compare the entire map ledger **and insertion order every tick** against an
independent original survey implementation. Representative second-run
medians: moving Floor 1 66.624→10.007ms, Floor 5 24.958→6.288ms, Boss 8.397→4.622ms;
stationary Floor 1 2.060→1.548ms, Floor 5 120.907→3.729ms, Boss 8.277→1.720ms.
The difficult stationary Floor 5 saves ~0.98ms per actual 150ms survey tick,
not 0.98ms every rendered frame. The final independent rerun confirms gains
(123.831→4.225ms for stationary Floor 5). Focused test 27/27, actual prop
and rubble removal, invalidation, checkpoint/re-entry, irregular geometry
693/693 and floor persistence 52/52. Map data/sequence, UI, geometry,
visibility and saves unchanged; no rendering engine edits.


## December 28 exact finite wall rays

The shared sight/path solver no longer allocates a concatenated wall/void
array or tests the same zero-radius slab twice. Nonzero margins retain both
axis pads and rounded-corner distance, including the original local diagonal
transform, broad-phase epsilon, near-zero axis sign handling and strict
finite-ray comparisons. No geometry cache or invalidation assumption. The
existing independent geometry oracle and a separate exact prior-production
oracle agree in all eight real arenas/floors and both axis-degenerate and
near-tangent probes. The eight point-ray batches (4,887–5,431 queries each)
measured 13–27% lower median CPU time: Floor 1 11.561→10.044ms, Floor 5
7.536→6.238ms, Boss 9.099→7.846ms, forest 9.089→7.404ms. These are isolated
ray batches, not whole-frame or Windows GPU timings. Actual Compatibility
wall-mount before/after 13/13 each with all 12 native pigment/material/lit
PNGs byte-identical; projected actor occlusion 9/9 and persistent corpses
63/63. No shader, lighting, shadow, path geometry or save changes.


## December 28 terminal-body texture lifetime

Stress case: 74 corpses (72 shared atlas crops, one custom bandit and one
custom skeleton). The old shared 64-entry FIFO evicted custom textures on
every complete traversal, causing repeated custom pose composition and, in
software Compatibility, visible white rectangles where submitted texture
references had expired. The crop descriptor now belongs to the terminal
record, sharing the existing atlas, and only generated outfit/rubble art
occupies the bounded cache. Visible generated enemy and companion body
textures remain alive throughout submission; visible worksets may exceed 64
and shrink to the normal bound when no longer visible. No corpse culling,
save format, shading, pose or draw-order changes. Headless median exact
lookup batch 2.719ms→.024ms and actual Compatibility earlier comparison
5.361ms→.102ms. Identical SHA-256 of all 74 native terminal cells and
rectangles/anchors/scale in both modes. Actual 66 unique visible outfit
textures retain identity and return to 64 when out of view. Actual warm/cold
pigment, material and lit full buffers byte-identical on the corrected path.
The intentionally reproduced prior white rectangles are removed; comparisons
outside the affected crowded body region were unchanged. 8/8 headless and
12/12 real graphical focused checks; actual persistence 63/63. Normal
combat counts are much smaller, so do not claim a 74-corpse stress-case
speedup for typical combat or overall FPS.

A separate exact room-rank memoization candidate was rejected despite
2–3× diagnostic gains: it saved only ~2 microseconds per room-preparation
query and added topology-cache complexity.


## December 28 combat-stage lifetime

A reproduced RefCounted cycle linked committed enemy and companion targets
and the companion's per-strike hit keys. Five actual floor transitions
retained 4/8/12/16/20 old actor and Wardrobe-rig witnesses, even after
the stage Node had been freed. This could steadily increase RAM and cache
eviction work. Release transient companion target/hit links on stage
exit (after the existing snapshot) and before a party configuration reset.
The same actual transitions now retain 0/20 references and save/slot exit
releases them too. Full saved ally ID/mark and immediate restored commitment
remain exact. Focused 23/23 headless and Compatibility; prior actual
follower party 52/52 and persistent corpses 63/63. No hot-loop, AI, input,
visual, save schema or loot change.


## December 28 solar mask eviction and prewarm

The outdoor cache could evict an already submitted visible cast when a
later pose missed and the prior entry happened to be the oldest. Actual
frozen daylit forest cache pressure reproduced a changed pigment/material/
lit frame and a third avoidable projection on the next identical frame;
static tree and scenery hits also fell victim to next-slot prewarming.
Make cache hits recent (same fixed 220/88/96 capacities), and retain
texture references for the actual raw solar-union command list, independent
of cache eviction. Cold misses still compute exactly the same masks and
physical lighting. The actual pressured actor batch now performs only its
two necessary bakes and zero repeat bakes; hot tree/scenery identities
remain resident. Complete warm/pressured/force-cleared/rebuilt native buffers
are byte-identical; the next draw releases old mask resources. Before: 2
headless and 5 graphical failures; after: 2/2 headless and 10/10 graphical.
Actual wilderness all 116 and serpent solar all 21 graphical checks pass.
Inspected final real forest rendering. No global FPS claim or shader changes.


## December 28 retire unused actor art

Reproduced retained contact/visible bandit and skeleton rigs after a
physical kill offscreen, both on a spared/escaped character, complete
intermediate Idol-collapse frames after stone death, and unnecessary new
full visual rigs for already-dead followers loading other floors. Release
contact-only rigs at physical death, then terminal display/intermediate art
when unseen (also when the draw camera changes after the physics tick).
Visible terminal bodies reuse their current rig and retain only the actual
final texture; deterministic reconstruction preserves native pixels. Raw
actor pigment/material and horse equipment draw references are held by the
current paired draw command list until replacement so retirement cannot
free a submitted texture prematurely. A persisted dead follower is still a
record, but only a subsequently living record receives a new visual rig.
Focused regression baseline 8 failures; corrected 12/12 headless and
15/15 real Compatibility. Actual native bandit/skeleton/Idol terminal
art byte-identical, and actual frame retained after a rig is retired before
redraw, then releases textures on next draw. Actual corpse 63, crowded
corpse 12, gore 396, follower 52, dungeon flight 29, Aetherial 12 and
horse equipment 44 all pass. No frame-rate claim, new art, save schema,
loot, light or AI change.


## December 28 follow-up — checkpoint work and settlement candidates

The production checkpoint trace confirmed avoidable work even though the
full preceding regression run was green: World autosave repacked one
entire last-depth mark array (now zero); Calm encounter exit committed
three times (now two, with the old departure disk failure gate and the
destination retry on error); an adversarial real burning-vessel sword
strike with a nearby reachable fixture committed twice (now one, after all
damage, wear, ignition and collision work). A new empty slot or the slot
picker also no longer retains the previous mark cache. The existing
12-second save cadence, packed format, full atomic replacement and
native visual output remain intact; details and the actual heavy-ledger
measurements are in [floor performance](floor-performance.md).
Focused audit: 26/26 headless, 27/27 actual Compatibility with full
native pigment/material/lit equality under an extra redundant
checkpoint. Existing store, exit/pause, independent flask ignition and
dungeon fixture runtime audits passed 24, 35, 17 and 27 checks,
respectively.

A same-capacity LRU replacement for the existing settlement actor-pose
FIFO was evaluated on an actual seeded 35-resident Town over 3,600
frames per trial. Two paired FIFO/LRU samples built 2,806→2,695 and
2,797→2,799 poses; p95 frame CPU 10.386→8.532 and 7.848→7.041 ms; total
13.305→12.007 and 10.054→9.671 s. Because the existing wall-clock
pose-build budget allows simulation trajectories to diverge and the
repeat did not reduce builds, those timings do not establish an exact
reliable improvement: the candidate was rejected and reverted. The
stationary shop-label layout measured median 11.7 µs, p95 20.1 µs; no
meaningful optimization was justified there. No settlement presentation
or cache policy changed in this pass.
