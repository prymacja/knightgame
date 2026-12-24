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

## Correctness repairs

Published named rendered aim/settle inputs for bandit contact instead of indexing the changing private Wardrobe cache key. Previously this produced a bool-to-Vector2 runtime type error. Repaired outdated regression fixtures for actual mounted-lamp expiry, consecutive inventory drag after gutter snap, skeleton render indentation and seated unarmed followers. These fixture changes do not alter gameplay. Baseline CI had one Windows and three graphics errors; exact local repros now pass (bandit 69/69 GL, skeleton renderer 280/280 GL, loot sweep/drop 48/48 GL, mounted lantern zero failures).

## Larger restructuring candidates — approval required, not implemented

1. **Conservative tiled light / caster candidate lists**: only omit sources and blockers mathematically unable to contribute. Retain all visibility, reflectance, palette, area sampling and penumbra formulas. Candidate buffers need scene rebuild/update and exact before/after raw RGBA comparison. Busy nearby-fire scenes are still the most expensive GPU case. The limited exact early-out fix is separate; tiled architecture is not implemented.
2. **Crash-safe persistence sidecar / journal**: isolate immutable historical packed marks from essential current gameplay/loot/inventory in the synchronous atomic commit. Retain replay and old-save compatibility; atomic order, interrupted saves, death and slot tests required. Estimated savings are workload-dependent, not a measured implementation. Do not trade away crash-safe durability.
3. **Bounded background asset/pose preparation and staged entry**: prewarm immutable world/wilderness/camp geometry, textures and first-seen directional sprite pose data during a previous menu or windup. Candidate jobs must be cancellable, versioned, bounded, and must not construct GPU resources off-thread. Current cold world entry was around 0.8 seconds and heavy Town first-seen poses can exceed a 16.7 ms frame budget. Existing floor plan prefetch remains in place. No asynchronous reconstruction or expanded persistent geometry cache was added.
4. **Virtualized backpack and lazy Studio atlas loading**: instantiate only visible rows for extreme 4,096-copy inventories, preserve exact physical-item identities and keyboard/drag/scroll behavior. Large initial Studio atlas extraction can be staged similarly. Warm refreshes are already substantially faster; this is lower priority unless initial menu opening remains a practical complaint.

Details and reproducibility: [floor performance](floor-performance.md), [world CPU audit](world-cpu-audit.md), [combat](combat.md), [asset pipeline](asset-pipeline.md), [equipment](equipment.md) and [lighting](lighting.md).
