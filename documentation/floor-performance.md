# Expedition floor performance audit

## Model and persistence guarantees

The existing deterministic, versioned layout cache remains unchanged. It predicts immutable floor plans on a low-priority worker and returns a deep copy for runtime mutation. The persistent run owns the stable IDs, enemies and their state, broken/opened props, partially damaged props, rubble, unclaimed/claimed loot, fixtures, maps, ground marks, throwables and inventory. Entering a stage still snapshots the departing stage and checkpoints the new one. The native compact save is still written synchronously to a temporary file and atomically renamed. Text ConfigFile slots continue to migrate on successful save. No extra per-floor files, delayed commits, save format changes or reductions in persistent blood/loot have been introduced.

The expedition now constructs each navigation radius only when a living spawned actor actually requires it. Followers still reserve radius 13, even on an otherwise cleared floor. An unaccompanied cleared floor has no enemy grid; an admin-spawned legacy or recovered enemy prewarms its own grid at configuration, including when no grid exists yet. The standalone arena retains its original eager common-radius setup. Destruction updates only live grids over the same affected cells and the collision solver is unchanged.

The optional red exit route is not calculated during entry unless its overlay is enabled. Accessing the route directly calculates and caches the exact same full path on demand; prop/rubble changes invalidate it. If the setting is already enabled it is still calculated at entry.

## Measurements

Godot 4.8 headless on the development Windows PC, seed 42. Every accepted plan was cached before measuring three production stage entries so layout generation is excluded. Shared CPU load means these are observational samples, not a promise of hardware-specific frame rates.

| Actual floor | Baseline median (ms) | Optimized median, session A / B (ms) | Initial grid radii before / after |
|---|---:|---:|---|
| 1 (3 bandits) | 625.79 | 129.34 / 113.03 | 13, 18, 11 / 11 |
| 5 (7 enemies) | 345.28 | 148.27 / 129.99 | 13, 18, 10, 11 / 10, 11 |
| 9 (11 enemies) | 176.04 | 254.42 / 209.40 | 13, 18, 10 / 13, 18, 10 |
| 10 (boss, 6 enemies) | 810.36 | 1344.66 / 984.08 | 13, 18, 10 / 13, 18, 10 |

The repeated lower-load baseline followed by the final optimized run measured medians 396.35 to 59.25 ms (floor 1), 206.26 to 100.40 ms (floor 5), 111.18 to 140.74 ms (floor 9), and 669.09 to 780.82 ms (floor 10). Under this run, direct skipped-grid costs were 58.14 + 291.14 ms and 40.70 + 145.10 ms respectively, and the deferred boss route took 18.09 ms. The deep and boss floor samples do **not** show a measured improvement under the varying shared machine load; they still legally require all their previous actor radii. To isolate exactly the removed work, building the skipped grids separately on the same live floors took 113.84 + 589.52 ms on floor 1 and 54.87 + 207.06 ms on floor 5 in session B. The boss debug route's deferred first access took 38.73 ms. Pre-cached warm transition in the existing exhaustive floor loading audit was 181 ms after the change versus 838 ms in the initial concurrent baseline. Layout-generation probes were roughly 60–290 ms for non-cached ordinary floors; normal prefetch hides this work.

At eight heavily marked floors (4,300 marks per floor), the existing packed binary save measured 1,140,800 bytes versus 3,240,243 bytes for legacy text. Warm packed checkpoint measurements before/after were 19.98 / 12.19 ms under differing shared load; no save I/O speedup is claimed. Actual seven-family prop strikes under that large saved run remained roughly 25–39 ms CPU, and separate snapshot/store probes showed the full atomic checkpoint is still significant. All seven prop types, legacy/current save roundtrips, interrupted-file fallback and destruction/revisit state passed. Previous iterative range-stamped solver, native contact-mask, debris and packed-marks optimizations remain in place.

## Reproduce

Run `godot --headless --path abbey4 --script res://tools/floor_persistence_performance_test.gd` for the focused real-floor regression. Add `-- --profile` for three warm-stage samples and standalone omitted-radius timings. The optional `-- --baseline` is intended only for comparing the historical eager implementation; it omits assertions about the new lazy policy. The focused test covers four representative generated floors, exact sampled collision-solver equivalence, first-access debug path and enabled overlay, cleared-floor navigation, legacy/recovered admin spawn, follower routing and actual disk migration. The run store's existing test separately checks exact native typed values and interrupted atomic replacement. Legacy text comparisons use the parsed source values (float text precision is inherently distinct from native Variant).

Final focused regression: 49/49; existing exhaustive floor loading and seven-family prop runtime: zero failures; boss 27/27; irregular/legacy generation 693/693; store 13/13; follower party 50/50. The unchanged historical follower fixture failed three assertions expecting the former standing camp pose on both baseline and optimized code. Only those stale expectations were updated to the established seated unarmed camp display.

Related checks: `floor_loading_test.gd` (full-grid oracle and async/cached layout), `dungeon_props_test.gd -- --latency` (actual attacks, seven prop families, local grid update and late-run save), `run_store_latency_test.gd` (binary/text/legacy/interrupted-save), `irregular_layout_test.gd` (90 plans and existing-floor versioning), `boss_one_test.gd` and `follower_party_test.gd`.

## Larger options for approval only

1. A versioned per-floor packed journal or immutable historical marks sidecar could avoid rewriting all eight historical floors on each prop checkpoint. The measured warm store cost is about 14–21 ms in representative prop probes, so any improvement must be measured against that ceiling and preserve an atomic essential-state commit. It must handle interruption, old-save migration, death/Codex precedence, slot isolation and replay. No asynchronous/deferred persistence or new save format is enabled in this pass.
2. Stage preparation remains significant even when pure generation is cached, especially at the boss. Precomputed immutable occupancy masks per required actor radius (worker-side pure data, no Nodes or GPU resources) could shift static collision work off the transition; rehydration must still apply saved rubble/prop damage/admin spawn diffs exactly, respect every version mask, and retain the full solver oracle. Incremental stage/video initialization is another option, with the tradeoff of more complicated stage/failure/cancellation sequencing. No such architectural reconstruction is enabled in this pass.

## 25 December follow-up: exact converged ossuary collision sweeps

On base `adcb2e8`, the authored Boss-1 requires four live navigation radii; instrumented individual grid construction costs about 55–66 ms, dominating its pre-cached stage entry. `north.gd::resolve` now stops only after a complete capsule sweep returns to precisely the same point. Every subsequent sweep would have identical inputs, so its result is unchanged; unresolved overlapping capsules still receive the original maximum of three passes. There is no new collision approximation, route grid cache, geometry, projection, or persistence format.

The copied previous three-pass solver compared 111,525 exact positions (five live actor radii; dense grid, exact centers and capsule-boundary probes). All match. Dense per-radius median 131.5 → 71.2 ms. Instrumented actual Boss-1 grid builds about 55–66 → 37–53 ms, pre-cached Boss entry median 485.5 → 264.5 ms, separate earlier unchanged run 407.4 ms. Cloud shared CPU variance is substantial, and this is not a GPU/fps estimate. Actual floor-persistence regression 49/49. Run `godot --headless --path abbey4 --script res://tools/north_collision_performance_test.gd` to reproduce the copied-original exact point checks.

The unchanged eight-floor packed synchronous save was 1.56 ms warm in this test, full first write 14.72 ms, three populated slot summaries 1.79 ms instead of expanding all three runs (44.1 ms). The prior save and slot optimizations remain effective; no journal, delayed writes, or dirty tracking introduced. Worker-side pure geometry route occupancy preparation remains an approval-only candidate if Boss entry remains perceptible after the measured small fix.

Actual Compatibility startup on this checkout, isolated cold then warm Mesa software-renderer cache: first title 2.988 / 1.471 s from process start; first dungeon request stage 13.400 / 1.600 s. Both complete 12/12 real launcher→Play→Creator→Town→Studio→Dungeon checks. Headless first title 1.044 s and dungeon request stage 1.009 s. The cold-render penalty is still largely a first-use dungeon issue rather than title startup. Windows-specific Play.cmd execution and hardware/antivirus timings are not available in this cloud environment. No renderer or launcher changes in this follow-up.
