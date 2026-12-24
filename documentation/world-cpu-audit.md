# Noncombat world CPU audit

Base: `e61a03a`. Audited authored overview, overland route/terrain sampling, outdoor grading and native camp/arena generation, mounted movement, resident movement/push contact, travel followers, and throwable footprint queries. This pass deliberately does not change level-generation rules, appearance, shader tuning, save formats, spawn counts, NPC behavior or camera behavior.

## Accepted local changes

- Overland terrain speed samples the same 32 neighbouring native cells and uses the same radial weights; the eight trigonometric offsets are fixed at each of the four sampled radii. Read the navigation pixel once instead of twice.
- The camp's campaign time is fixed during a native image build, so calculate the existing sunset/night grade and sunlight once for each grass pass rather than once per pixel. The public single-pixel function preserves its result. No art, hue, brightness, native pitch or time interpolation change.
- Wilderness native ground reuses exact row and terrain loop invariants: source tile dimensions, row samples and the repeated Y components of the vein function. The original seed hash, forest noise, grass/dirt blending and pixel output remain unchanged.
- The settlement's wandering residents reject only definitely distant pairs using a conservative axis bound (with padding). Nearby pair checks still use the original projected elliptical distance, pair iteration order, exact contact and RNG.
- Throwables reject points only outside the conservative bounds of a possible native footprint before the existing alpha-mask lookup. Every near query tests the exact same pixel. This includes persistent puddles and burning zones. No changes to duration, collision, shape, burning, or inventory persistence.

## Controlled comparison

The first ordinary before/after probe saw significant machine load drift (even the untouched world constructor got faster), so those raw timing differences were not used as speedup estimates. A second headless process alternated exact original scripts (copied from `e61a03a` into temporary local benchmark files) and the modified scripts, with matched inputs and seeds. Each pair compared its full result; original and new paths agreed in every pair. Median CPU wall times from the alternating measurements:

| Workload | Before | After | Reduction |
| --- | ---: | ---: | ---: |
| 2,000 world movement steps plus a second road-speed query per step | 459.09 ms | 258.89 ms | 43.6% |
| Native surface camp ground, three clock phases (night, dawn, dusk) | 440.09 ms | 194.29 ms | 55.9% |
| Wilderness plains, 460×340 native pixels | 349.05 ms | 124.12 ms | 64.4% |
| Wilderness road, 460×340 native pixels | 408.10 ms | 228.42 ms | 44.0% |
| Wilderness forest, 460×340 native pixels | 841.82 ms | 438.73 ms | 47.9% |
| 20 village residents, 1,000 pure AI ticks excluding sprite raster | 494.18 ms | 346.35 ms | 29.9% |
| 16,000 wetness queries, full 24-water/8-fire patch budget | 1,027.66 ms | 427.82 ms | 58.4% |

These measurements are local CPU workloads, not a hardware-independent FPS claim. The camping comparison includes the native plains bake in addition to the grading change. The 2,000-step world probe deliberately samples speed twice per step; ordinary travel samples it once. Absolute entry times depend on asset cache, renderer and background processing.

The paired terrain and camp tests compared every native Image.get_data() byte. Travel compared complete numeric speed and position traces; settlement compared full resident positions/headings/phase/wait/target after each complete run; puddles compared the entire boolean query vector. The original full overview navigation, solid and bridge masks and all authored prop pixels also produced the same SHA-256 before/after. Re-run the standalone CPU sampler to print current numeric timings and full digests:

    godot --headless --path abbey4 --script res://tools/world_cpu_probe.gd

This is a profiling tool, not a timing-sensitive CI acceptance test. Ordinary gameplay regressions are the acceptance gates.

## Remaining proposals (not implemented)

1. Fixed authored overview geometry is reconstructed each entry. Observed cold constructor cost ranged from ~247–811 ms; repeated constructors ~50–113 ms. The overview's 645 props, 38 bridge records and 41 rotated masonry sprites are fixed. A later approved immutable authored-geometry cache could retain these derived assets between world entries, cloning mutable overlays and editor geometry. Estimated additional retained native geometry is a few MB plus texture residency; the first load would still have to build it. Do not retain mutable editor state across independent runs. This restructuring is not part of this pass.
2. First-time world/arena loading can be hidden behind a preceding menu or transition with a separately approved background decode/bake stage, but Godot resource/image work must be kept separate from render-thread texture publication. Cancellation, map editor and deterministic replay need explicit verification. Existing native ground caches are intentionally unchanged.
3. No new horse momentum or travel-follower algorithm was justified by this pass: horse integration is bounded scalar/vector math per tick, with no terrain rebuild; travel followers already have bounded history and pose preparation. Settlement first-entry wardrobe builds remain a separate sprite-cache/performance question. No prewarming or lower-rate AI sampling was introduced, so none of the motion or collision semantics can change.


## Actual entry-point regression results

- Surface Travel: zero failures. Native grass blend 0 errors, exact alpha/ground/frame errors 0/0/0; cached steady field camp compositing averaged 0.721 ms.
- Wilderness Encounter: 100 checks, zero failures, including all three real terrain encounters, shadows, day/night, contact, loot and checkpoints.
- Settlement Population: 28 checks, zero failures. Actual Town p95 remained 18.87 ms and worst 29.69 ms, dominated by native pose preparation (knight median 20.82 ms), not NPC movement. Village p95 11.35 ms and worst 26.43 ms. Any larger sprite-cache or pose-prewarm approach belongs in the sprite optimization pass; no AI update rate changes.
- Horse: 70 checks, zero failures, including actual mounted travel, collision, remount, combat, and save migration.
- Throwables: 34 checks, zero failures, including exact half/quarter wall clipping, physical impact, burning, and floor re-entry.

The measured effects are invariant native data/CPU-only changes; no graphical tuning or screenshot alteration was made. Full-pixel comparisons were performed on generated native images. Renderer profiling is separate.
