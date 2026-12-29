# Game flow and settings

Abbey4 starts at [game_flow.tscn](../abbey4/game_flow.tscn). Its launcher offers **Play**, **Codex**, and **Settings**; Play alone has a subdued gilded resting fill, while the existing pointed rim and ordinary hover remain. The backdrop reuses the native-grid monastery stone pigment, while the two millefleurs tapestries sway at their loose lower hems under a shared warm, gently flickering light from below.

On Windows, double-click [Play.cmd](../Play.cmd). The launcher finds Godot 4.8 or newer beside the project, in common Windows locations, or on PATH. An ordinary warm launch checks for the native UID/class lookup caches and the nonempty products named by the small `.import` declarations, then opens the game directly. It does not hash art/audio, launch a verification Godot process or open an editor merely to attest an existing cache. A clean checkout or missing import product runs the headless editor import first; only that subprocess uses writable temporary APPDATA/LOCALAPPDATA, restored before gameplay so real saves/settings are not redirected. A failed initialization on a seemingly ready cache permits one repair import, never restarting a game that already showed its menu. This is structural readiness, not full byte-level or source-change attestation; open the editor/reimport after modifying preexisting source assets whose target path is unchanged. `Play.ps1 -Verify` always performs the original full import and test discovery. Set `GODOT_BIN` to a full executable path (or `Play.cmd -GodotPath "C:\path\to\Godot.exe"`) to avoid extra executable discovery. A known imported checkout may also be opened directly with Godot's `--path` option or the editor's F5. Do not use the direct shortcut on unimported source or for verification.

Run `powershell -NoProfile -ExecutionPolicy Bypass -File abbey4/Play.ps1 -Verify` from the repository root to run the full game-flow checks without opening a window. The Windows GitHub Actions workflow runs the same checks from a fresh checkout with Godot 4.8.

- **Play** opens the [expedition run choices](playable-demo.md). Empty choices display New expedition; occupied choices show Resume, character identity and seed, without slot-number captions. The underlying save slot and its order remain unchanged. The retired standalone arena remains accessible only as an internal developer/test fixture and is no longer offered as a separate launcher mode. It connects the character creator, world map, town and five village services, a field-camp scene, nine procedural floors across three depth tiers, and the two bespoke boss floors, Boss-1 and Boss-2.
- **Codex** opens the existing chronicle of expedition outcomes directly from the Main Menu, without starting an expedition or writing to a save. Back and Escape return to the launcher.
- **Settings** opens the visual and combat tuning tabs without loading either demo. Studio trail tattering previews the condition-driven trail art; live attacks use equipped condition instead. **Save** writes tuning values to the root `combat-tuning.json`.

The native pixel-art pointer is shared across the launcher, pause, settings, character and sprite studios, inventory, both spawners, navigation and travel. `GamePointer` owns one root foreground canvas and matching non-interactive reticles in embedded popup windows; the normal OS pointer stays hidden. The cursor is a fixed 9-native-cell design with a two-logical-screen-pixel pitch (18x18 logical pixels), independent of dungeon camera zoom in gameplay, launcher, paused menus and embedded popups. Active style remains reflected and menus do not intercept or remap its click point. World-space combat indicators retain the native world grid and scale with the camera. Gameplay and menus receive unaccumulated mouse events; each event immediately repositions the existing canvas transform, without redraw dependencies or a stale device sample overriding the event. Visuals includes a saved 0.50x–2.00x Mouse sensitivity slider (1.00x default). At non-default gain, the game-local pointer preprocessor scales relative movement before both UI and gameplay input dispatch and replays one corrected event, warping only within the focused game window to keep the native pointer and click coordinate aligned. Absolute synchronization/focus events do not scale; fractional slow motion accumulates normally. Embedded popups share the same gain. No OS-wide sensitivity is changed. Run `tools/game_pointer_test.gd` to audit actual screen transitions and input; the graphical `-- --preview` mode verifies all 164 color pixels of the default 18x18 reticle on actual framebuffers, including a closer dungeon zoom. `tools/mouse_sensitivity_test.gd` exercises actual launcher/pause buttons, combat aim and click, fractional movement, warp feedback, focus and embedded popup boundaries, Visuals slider click/drag, saved gain and rendered reticle alignment at both 0.50x and 2.00x.

## First expedition prologue

A genuinely accepted new Character Creator opens `expedition/intro_cutscene.gd`, a provisional native castle establishing shot and three mission dialogue pages. **Continue** advances the dialogue; the last page offers **Depart**. **Skip** (or Escape) is available on every page and immediately reaches the identical Town arrival. Gameplay, the calendar, equipment and navigation do not run behind the prologue. The existing northern castle facade is reused at its native two-logical-pixel pitch with a short, stepped settling pan and the standard CRT/menu style; no new art is loaded by the title or lightweight slot shell.

The first checkpoint already records the intended forecourt position, using the active castle object's center and the closed gate's southern collision face plus 28 world units (authored layout: `(1344, 1250)`). Ordinary settlement clearance remains authoritative, including edited layouts and missing-art fallback. On departure the live Town restores its HUD and saves the real safe position. Closing the game during the prologue resumes this same new expedition directly at the intended Town arrival, without replaying the mock scene. Existing saves, in-run Creator edits, ordinary Town entry, and Navigation teleports retain their prior positions and behavior.

## Styles

Choose **Settings → Visuals**, scroll to Styles, and select a swatch in the main game or from the launcher. All dungeon floors and wilderness combat use the selected post-processing shader; no floor layout, collision, light buffer, or save data changes. **Save** keeps the choice across launches. **Default** restores original scene artwork and grading; the shared organ HUD remains consistent. **Reset defaults** resets all tuning, including the style.

[Compare all ten looks in the same encounter](dungeon-styles.png). The names on this sheet are test captions.

The ten treatments follow the [reference studies](references/). Each reads the existing lit image, pigment and material tags at the same zoom. Patterns follow the dungeon grid. The knight and enemies retain their poses and use style-specific shading. Each look retains its own border and title treatment; the organ reticles replace the hidden old vitals in every style. Aiming and shield cues use a separate transparent layer with the original native coordinates, timing and guard mask. The [catalog](../abbey4/styles/catalog.gd) pairs each shader with its menu swatches and HUD colors.

Run `godot --path abbey4 --fixed-fps 60 --script res://tools/styles.gd` with a renderer to compare one frozen encounter. The script checks the unmodified lighting buffer and the return to Default, then writes a labeled comparison to `%TEMP%/knight-styles.png`.

## Navigation and admin tools

**Enemy Spawner** under Navigation opens a grid of the seven native enemy turntables (Leaping Demon, Sorcerer Demon, Amphisbaena, Drake, Small Demon, Skeleton Warrior and Bandit). Clicking a rotating idle sprite creates one chosen enemy as close as physically safe to the player's position, prioritizing the current heading and checking walls, props, other actors, and the twelve-enemy material-slot cap. The player cannot be overlapped. Available in both Dungeon Demo and active Game Demo dungeon floors; the latter records and immediately checkpoints each successful spawn. No spawning is permitted on the expedition surface. Navigation and both spawners omit the global Settings action footer. Both spawners open only from their Navigation buttons as dedicated catalog pages (no redundant tabs); Escape or Back to Navigation returns to Navigation. All ordinary Settings tabs fit without horizontal overflow arrows. All seven thumbnails use a consistent two-screen-pixel scale per native atlas pixel and fixed ground pivots, changing headings without rescaling each silhouette. Run `tools/enemy_spawner_test.gd` to audit UI clicks, native orientation, collision, cap and persistent spawns.

**Light-placer** enables L to place a torch-strength light at the knight’s feet. The latest eight persist until the floor is unloaded. **Guy randomizer** enables R to apply a new randomized appearance, equipment set and editable heraldic crest. Skin, hair/beard presence and gear choices are rolled from their existing options; hair, beard, tunic, gambeson and plate dyes are selected exclusively from the basic Sprite Studio swatches (not the full color picker). The active expedition checkpoints both the cosmetic loadout and the full new heraldic project and PNG; the name, cognomen, patron and expedition progress are not rerolled. In Dungeon Demo the change lasts for the session and R still restarts after victory or defeat. Run `tools/randomizer_test.gd` headlessly to verify fixed palettes, the actual R handler in both demos, and crest save/reload.

## Play navigation

Press Escape and choose **Navigation**, or open the Navigation tab under in-run Settings. The teleports are for playtesting and bypass the normal travel and anchor requirements. They are available once a run is active.

| Destination | Arrival |
| --- | --- |
| Character Creator | Edit the current knight. Confirm or go back to return to the same location. |
| World Map | East of the castle within the walled town. |
| Map editor | Pan, place decorative props and undo placements. Escape returns to the paused location. |
| Item Spawner | Click native item sprites to grant unique items or stacks to the current saved run. |
| Enemy Spawner | Click rotating enemy thumbnails to spawn near the knight on a dungeon floor. |
| Town | Just inside the town gate. |
| Village D | Arrival at the village test location. |
| Floors 1–9 (Upper 1–3, Middle 4–6, Deep 7–9) | At the last saved position on a visited floor or the arrival gate on a new floor. |
| Boss-1 (Floor 10) | Authored former arena including the ossuary and Basilisk; resumes the saved location or uses its entrance gate. |
| Boss-2 (Floor 11) | Copied Boss-1 architecture and native lighting, with the Dog-Headed Chieftain as the northern arena boss. Previously visited Idol layouts retain their own location and roster; resumes the saved location or uses its entrance gate. |

The run keeps its identity, gold, supplies, inventory, and saved floor changes across teleports. On a regular expedition the map, stairs and unlocked anchors still work independently of Navigation.

## Pause and rendering

Escape and application focus loss both open the same standard in-run Paused panel with Continue, Settings, Navigation and Save and quit. Losing focus during active town, overland or dungeon combat pauses the expedition rather than opening the retired arena pause layout. It does not dismiss an existing merchant, Equipment, Settings, Creator, camp or transition, and regaining focus never automatically resumes. Temporary testing Game Over offers Revive (full health/stamina in place, same floor or encounter) and Return to Expeditions (permanent death). Pending death remains recoverable after closing the game; failed saves leave the choice intact.

Admin Commands God mode is shared by Dungeon Demo and Game Demo: health and stamina do not deplete, including the exhaustion cap, while enabled. Disabling it restores ordinary costs and damage; item durability is independent. Limitless mode remains accessible only from the internal developer arena fixture. Arena restart preserves the current Limitless setting. Game Demo pause includes Save and quit, which saves the current expedition and returns to its slot list. A committed censer swing can be paused without losing its pose or pending recovery: gameplay-only mouse suppression is inactive while paused so ordinary Settings, Navigation and Continue clicks still reach the GUI.

Both demos and the launcher use the same screen CRT pass for scene, HUD and menus. Gameplay and menus use the same flat sampling coordinates. Pausing keeps the HUD and scene in place and the button bounds aligned with mouse input. Signal effects still apply to the entire frame.

Run `godot --path abbey4 --headless --fixed-fps 60 --script res://tools/game_flow.gd` from the repository root to verify the launcher, independent arena, and in-run teleports.

In Game Demo on an active dungeon floor, **Settings → Admin Commands → Spawn Destructibles** places five random breakable props in distinct rooms with safe clearance and routes. They persist with the current run. The button is disabled outside a dungeon floor.

World Map, Town Map, Village and wilderness combat display the shared right-hand date/hour and celestial globe in the same font and tube effect. Dungeon floors display the same two-line date and hour at the original top-right anchor, with the current floor (or Boss-1/Boss-2) directly below and no celestial globe. Wilderness encounters use the original right-edge date and globe, independent of the crest/name and native organ stack at the upper-left. World and settlement maps retain their established anchors. In wilderness combat the calendar replaces the regional location label, and both combat views use the same corner layout across alternate HUD styles, including the common organ vitals and non-overlapping debug indications. Date, floor and globe pass pointer input through. The campaign starts on Day 1, Monday 21 February (a fixed fictional 1403 epoch; the year is not shown). The same persisted run minutes drive day, weekday and date across travel and rest; only actual World Map displacement accelerates time. Camp scenes keep their centered calendar with the same whole hour in 12-hour AM/PM form; dungeon camp hides the ordinary corner date while retaining the floor name and restores the ordinary dungeon date immediately when leaving or waking. The field camp invalidates cached lighting and text when actions advance the clock. Press the remappable Camp key (C by default) on the active World Map or in a **Calm** wilderness encounter to fade into the same close-up field camp. Live threats (including a bee swarm), a paused stage and a failed checkpoint refuse entry. A separate bottom-right Camp hint preserves the existing loot and encounter-exit interactions. Leave reveals the same frozen encounter or world stage, preserving position, mount, followers, loot and the original overland return record. Camp Sleep advances the persisted run clock to the upcoming 06:00 or later full recovery; Tavern sleep retains the earlier 08:00 following-day rule. Both restore physiology only at full black and checkpoint the result. Wilderness camp uses the existing field actions and follower skills, not dungeon anchors.


## Startup resource loading

### First-visible Play slot shell (December 27)

The real title Play button opens a lightweight read-only slot panel immediately, using the same native panel, row lettering, focus and RunStore summary functions as the live expedition. No Expedition, Wardrobe, actual dungeon scene or gameplay cue bank is created merely to display the slots. The normal in-run Save & quit list continues to use the same live expedition. The three committed filenames, legacy ConfigFile compatibility, binary save format, generator checks and Codex suppression are unchanged. A new slot does not write anything until the real Creator confirms. Resume independently reloads the same committed slot; the shell verifies the identity displayed at click time and again at handoff, so an asynchronously removed or replaced slot cannot overwrite or silently launch another save. Escape refreshes/cancels a pending choice; Main Menu, focus loss and repeated input cannot create a duplicate run or leave unfocused gameplay active. Unfocused browsing pauses preparation.

Only after the first actual slot frame and about 0.20 seconds without input does the shell begin preparing the same required script dependencies. Pointer or keyboard activity restarts that grace period; an explicitly selected slot proceeds, while Main Menu releases the shell and stops starting new work. Independent roots load on the main thread with a soft 16 ms group budget; a single GDScript compile is atomic and cannot be preempted. The previous threaded-script attempt leaked engine reference-counted objects, so no threaded GDScript load or dummy rendering occurs. A selected slot uses the real Expedition script and the original Creator/resume methods only once preparation is ready. This is a responsiveness tradeoff, not a claim that the graph disappeared or every subsequent frame is below 100 ms.

Descriptive interleaved measurements on one shared Godot 4.8 Linux cloud, first visible readback (milliseconds):

| Actual route | Before | Slot shell |
|---|---:|---:|
| Headless cold Play (two final samples) | 1585 / 1375 | 17 / 17 |
| Headless immediate cold Creator | 287 / 288 | 1990 / 2187 |
| Headless warm Play | 5.4 / 6.0 | 4.7 / 3.5 |
| Headless warm Creator | 158 / 116 | 108 / 103 |
| Actual Mesa Compatibility cold Play (one paired sample) | 1385 | 90 |
| Actual Mesa Compatibility immediate cold Creator | 521 | 2969 |
| Actual Mesa Compatibility warm Play | 92 | 57 |
| Actual Mesa Compatibility warm Creator | 156 | 197 |

The final headless immediate prep step peaked at 275–395 ms (actual frame gaps 283–396 ms); Compatibility immediate prep step was 325 ms (409 ms largest selection-to-visible frame gap). An independent idle browse took 1.89 s headless (373 ms maximum compile group, 374 ms frame gap) and 4.62 s on a concurrent software Compatibility run (294 ms maximum compile group, 375 ms frame gap), with first click already visibly showing slots. After that preparation, Creator was 361 ms headless and 605 ms Compatibility (frame peak 500 ms includes constructing and drawing the real Creator, not a script compile). Warm cached preparation groups measured under 1.3 ms. Immediate total Play→Creator can be slower because of the additional visible frame opportunities; the largest former 1.38–1.58 s Play freeze is replaced by a prompt list and smaller atomic stages. Physical Windows hardware performance is not measured by this cloud. `tools/play_slot_profile.gd` captures cold and warm routes, and `-- --idle` separates the preparation and Creator selection durations. `tools/play_slot_shell_test.gd` verifies actual UI, save isolation and exact shared shell/live menu pixels with dynamic CRT jitter disabled. The project currently binds native UI acceptance to keyboard by default; the regression additionally exercises a configured controller acceptance through the unchanged standard Button focus system.

### Current transition refinement (December 27)

Before the first-visible slot shell above, Play immediately created the real expedition slot route; however, the unopened Camp and follower hiring preview no longer compile their heavy view dependencies merely to display the slots. Each loads on its first actual use and is retained for the expedition, with no change to the camp or hiring UI, state or behavior. Three interleaved direct actual pointer Play traces, headless: median click-to-slots **1517 → 1134 ms** (25.3% shorter) [old 1637/1391/1517; new 1134/1212/1076]. The forced native imported cue-bank preparation cost was only 18–23ms here, so no change to audio semantics was warranted. The real PulseAudio device was unavailable on this sandbox, and the audit used Dummy plus the explicit same bank preparation method.

The first ordinary dungeon request retains its existing preparation panel and immutable concurrent layout worker. It now reuses the bounded imported texture requests and per-frame main-thread script stages already used by the wilderness prep instead of one monolithic synchronous complete scene parse; only the real floor scene is loaded when its common dependency is ready. This does not start dungeon rendering in the title or pause moving gameplay. Two actual headless full transition traces measured the largest first-floor preparation frame **1696–1767 → 302–393 ms** (77–82% reduction). Total cold CPU transition increased slightly, **1.85–1.87 → 2.00–2.29 s**, a deliberate responsiveness tradeoff; the loading panel can draw between stages. Already cached warm floor paths remain direct. Closing a run still reaps the same texture and terrain jobs before leaving and the save checkpoint path is unchanged.

The approved full-resolution lantern shader source now shares one physical shading call site between opaque foreground and fading foreground/under-layer. No output dimensions or graphics setting change. See [lighting](lighting.md) and [performance gauntlet](performance-gauntlet.md) for before/after results. The actual cold software Compatibility startup route's first dungeon transition improved **26.632 → 15.601 s** in one isolated old/new run; a second end-to-end entry route measured **17.177 → 14.696 s**. Driver first compilation still incurs significant time; warm timings varied with shared CPU load and no physical Windows GPU timing is claimed. No compile work was moved into the title menu to conceal it. The manual `tools/transition_route_profile.gd` traces actual pointer Play, Creator, Town, first dungeon, descent, ascent, saved-floor resume and return-to-Town, reporting handler, peak frame and visible readback elapsed times.


The rendered Main Menu no longer constructs unused item/enemy thumbnail grids, loads the complete combat scene dependency graph, or compiles dummy dungeon shader variants. Play prepares the actual expedition after the first lightweight slot frame, and the Creator, settlements and detached Studio are opened only as requested; spawner textures are created on the first actual catalog visit and reused. First dungeon entry displays the ordinary preparation panel before loading the scene on the main thread while the existing floor-layout worker prepares its plan. The identical 1024×1536 weather field is rendered once on the preparation screen and retained across floors; the real floor materials compile on their first use rather than warming hidden dummy variants at the title. No shader, pigment, animation or material sampling changed. Warm floors keep their ordinary cached synchronous path. A trial threaded scene-graph load caused engine-owned reference-counted leaks at exit; it is deliberately not shipped.

Measured on one concurrent cloud Godot 4.8/Mesa llvmpipe Compatibility environment (milliseconds are descriptive, not CI thresholds):

| Immediate native route | Before | Final |
|---|---:|---:|
| Cold renderer, first actual Main Menu | 13.162 s | 2.386 s |
| Cold renderer, Play/slots visible from process start | 13.457 s | 3.057 s |
| Cold renderer, Creator → Town → Studio complete from process start | 14.115 s | 3.747 s |
| Cold renderer, first actual floor reached from process start | 24.039 s | 17.051 s |
| Warm renderer, first actual Main Menu | 3.046 s | 1.277 s |
| Warm imported project: editor scan / successful native cache probe (separate measurements) | 6.220 s | 1.270 s |

The first cold-floor transition itself is longer (13.304 s rather than 9.924 s on this renderer) because necessary first-use scene/resource and driver compilation are no longer forced at startup. The entire immediate route is nevertheless about 29% faster and the menu appears about 82% sooner cold. Windows hardware timing could not be measured while the desktop was disconnected.

### Second startup refinement

The full-content attestation measurements in the historical startup refinements below predate the current ordinary structural-readiness path described above. The attestation helper remains independently tested; it is no longer invoked on routine Play.cmd launches.

The runtime no longer decodes the historical 2560×4960 heraldic source image just to access its metadata. The existing offline bake emits a separate, lossless typed catalog snapshot (2.4 MB on disk instead of decoding the 8.86 MiB source containing 50.8 MB of raw RGBA pixels). The exact metadata and original native 128px plates are loaded on actual heraldry use. The main menu and Character Creator never load the source atlas. Every authored pattern, charge, geometry field and historical credit is unchanged.

Play also reads minimal slot summaries instead of expanding thousands of decorative floor records for every unselected save. The same binary decode, packed-array structural validation, version compatibility and Codex suppression are retained; legacy text saves still work. Resume re-reads the selected slot with the existing full validation and unpacking path, so there is no new file format or stale sidecar. A saved slot's title/profile and seed come from the actual committed file. One Codex read serves the three slot summaries.

Ordinary launcher cache hits verify the exact same complete input/output SHA-256 fingerprint, including all import declaration/provenance bytes, without reading both source and output a second time for MD5. The new v2 stamp establishes both MD5 provenance and SHA-256 from the same captured bytes, and never accepts a previous v1 marker. A source/product can change during stamping but cannot be paired with the strong digest of differently validated bytes. Full pre-import inventory, source and output validation, corruption and missing-file checks, and unconditional -Verify import remain in force. Windows wrapper execution was unavailable; the actual native editor import and v2 cache commands were exercised.

Godot's official [4.8 ResourceLoader](https://docs.godotengine.org/en/4.8/classes/class_resourceloader.html) and [background-loading guide](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html) distinguish queuing from retrieval that can block; the earlier threaded whole-scene trial failed the shutdown lifetime audit. The [import documentation](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/import_process.html) describes generated import products; they remain mandatory, not substituted with unchecked source PNGs. The [shader pipeline guide](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html) notes that 2D first-draw compilation and Compatibility's lack of the shader baker limit cold-start pipeline optimization. We did not change renderers, tune shaders, hide a stall behind UI, or weaken the verification path.

Measurements against public baseline dd69135 on one cloud Godot 4.8 Compatibility/llvmpipe machine, descriptive rather than timing thresholds:

| Route / operation | Before | After |
| --- | ---: | ---: |
| Warm first menu, median of three interleaved runs | 1.572 s | 1.248 s |
| Warm Play slots, from process start | 2.077 s | 1.661 s |
| Warm first Town, from process start | 2.546 s | 2.189 s |
| Warm first dungeon via Creator/Town/Studio, from process start | 4.346 s | 3.967 s |
| Cold first menu, separate fresh shader caches | 2.425 s | 1.686 s |
| Cold first dungeon via all stages | 16.004 s | 14.624 s |
| Three heavy slot summaries (8 floors × 4,300 marks per slot), median of five | 42.937 ms | 1.595 ms |
| Repeated full-byte native cache hit, median of three | 1.175 s | 1.087 s |

The actual cold first-floor transition still required 11.258 s on the CPU software renderer (baseline 12.013 s, a single noisy observation; no shader improvement claimed). The largest remaining bottleneck is Compatibility driver first-use compilation, not a hidden resource preload. The main and Play screens are responsive without doing this work; Windows/hardware performance remains unmeasured.

### Third startup refinement: the ordinary Windows launcher

The cache check and pre-import source snapshot now share one native Godot process on a miss. That process runs in a temporary minimal project rather than starting the game's pointer/HUD autoload graph. In particular, a missing texture cache used to raise parse errors while the headless verifier booted, discarding the otherwise valid pre-import source snapshot and requiring another full import on the next launch. An unchanged clean checkout now attests on its first import. The independent probe reads the actual project's absolute directory (including spaces), maps digest records to the identical v2 logical `res://` paths, and removes its temporary project after use. The full SHA-256, MD5 product/source provenance, engine binary/version signature, source inventory, required caches and pre-/post-import race guard are unchanged. `-Verify` still always imports.

Current main 831cede cloud measurements (Linux native Godot 4.8, not Windows/PowerShell timing):

| Operation | Previous launch flow | Isolated probe flow |
| --- | ---: | ---: |
| Warm successful cache check, median of three interleaved runs | 1.273 s | 0.898 s |
| Invalid stamp check plus exact source snapshot | 1.263 + 0.901 s | 0.892 s |
| First clean-cache source snapshot | Error from game autoload; snapshot discarded | 0.434 s |
| Next launch after successful unchanged fresh import | 4.755 s editor import plus ~2.56 s snapshot/attestation | 0.990 s successful cache hit |

One full clean editor import remains mandatory (17.307 s before, 13.566 s in the later test; variation not attributed to the change). Actual current-main rendered startup measured 2.325 s cold and 1.534 s warm to the first menu; Play slots at 3.029/2.311 s; first dungeon at 18.710/5.126 s from process start. Both complete routes passed 12 logical checks. This distinguishes editor/cache preparation from gameplay and renderer compilation. The repeated 30-second delay was not reproduced in the cloud. Windows executable discovery, antivirus scanning and hardware timings are still unmeasured; the configured `GODOT_BIN` shortcut avoids unnecessary executable discovery and the ordinary launcher retains all validation.

Run `tools/startup_loading_test.gd` for the actual launcher click, deferred assets, Creator, town, Studio, floor and weather lifetime; `-- --preview` captures the real graphical views. Run `tools/launcher_import_cache_test.gd` for isolated source/cache mutations, complete and incomplete attestation, engine changes and pre-import race checks. No test touches a player's real saved run.

### Fourth startup refinement: title and Windows launch diagnostics

The title no longer constructs the unopened Equipment panel or its Wardrobe/attack geometry, the Item Spawner icon catalogue, or the generated-floor script graph. The save version and floor count come from shared lightweight layout rules; generator semantics and worker preload paths are unchanged. Equipment is created on first real use and retained, with the same layer, pause/resume, sound and pointer behavior. The title still has its original menu cues and fire ambience. The actual Play/demo transition prepares all original gameplay audio banks before combat; the Dummy driver does not load unused audible samples. No lighting shader, art, save format or gameplay rule changed.

The launcher remembers its last automatically discovered engine path locally, behind explicit paths and configuration, and checks its version normally; missing or invalid installations still trigger the original search. Four bounded independent native readers now hash project inputs/products and attest source/product provenance. Canonical sorted SHA-256 records are byte-identical to the original serial v2 stamp; each validated MD5 and strong digest derives from identical captured bytes, with conflict rejection if parallel workers see overlapping records differently. The exact full-content check and mandatory full import on a cache miss remain. The cache-only watchdog is now 60 seconds rather than 15, to avoid prematurely killing slow disk/real-time-scanning reads and causing an avoidable full import on every subsequent launch. This is defensive, not a claim that the user's PC hit the old timeout.

Paired native Linux Godot headless measurements (medians, same imported project and immediate clicks; no hardware/GPU speed claim):

| Operation | Original | Revised |
|---|---:|---:|
| First title frame / process start (5 pairs) | 989 ms | 569 ms |
| Play slots / process start (5 pairs) | 1,405 ms | 1,376 ms |
| Creator / process start | 1,508 ms | 1,485 ms |
| Town / process start | 1,848 ms | 1,878 ms |
| First dungeon / process start | 3,179 ms | 3,174 ms |
| Exact warm cache probe (7 pairs) | 983 ms | 796 ms |
| Post-import full provenance attestation (5 pairs) | 1,351 ms | 983 ms |

A truly clean source copy with a spaced path still requires a genuine editor import (13.037 s on this cloud host). It successfully attested on the first attempt, reached the actual main scene and then reused the exact cache on the next launch. Strong cache tests cover same-size changes, missing outputs, version mismatches, races, and large parallel input/declaration batches (27 checks). The direct real-entry title, immediate selection, Creator, first-use Equipment, audio banks, Studio and floor audit has 20 checks. The user's Windows PC was offline; exact local Windows timing and cold driver performance remain unverified.

Ordinary `Play.cmd` now records the latest startup phases in `abbey4/.godot/launcher-startup-last.log` (local and ignored by Git): engine discovery, cache check/hit or miss, editor import, stamp result, process launch, and actual ready menu frame with engine elapsed time. It does not record saved game data, change the game UI, or influence the imported resource digest. In the Windows CI job, `Play.ps1 -StartupProbe` uses the ordinary launcher path with a short headless run of the real main scene, asserts the first clean import stamps successfully and the unchanged second launch hits the cache, before the existing full `-Verify`. Actual graphical Compatibility remains independent. A pre-imported exported playtest package could avoid source import entirely on updated checkouts; that is a separate distribution proposal rather than silently skipping source verification.


## Controls
Open Pause -> Settings -> Controls to inspect the full gameplay action list. Each action has a primary and alternate physical key or mouse button; click either slot and press the intended input. Escape cancels the capture, Backspace/Delete clears an optional slot, and conflicting simultaneous actions are rejected inline. Reset Controls restores only default bindings; Save persists them with the existing tuning settings. Native menu click/drag/context interaction remains left/right mouse, and Escape still backs out of menus. The intentional shared attack/individual-loot-click and context-specific world/dungeon controls are allowed; global menu actions cannot capture ordinary left/right clicks. Held attack and guard treat both alternatives as one logical input: only the first press and final release count toward double-tap attacks and bashes.
The default F and Q keys collect the nearest reachable loot-only target (including an unlocked chest) even if an adjacent fixture or stair takes generic interaction priority. They never light, ascend, descend or enter camp, and add no popup or hint text. Default pickup text remains Ctrl to loot / Ctrl to Loot All; a custom primary interaction binding updates that hint, without listing the F/Q alternatives.
Run `tools/controls_test.gd` to audit actual capture, conflicts, key/mouse and alternate-held dispatch, isolated settings save, default/remapped pickups and physical movement. Add `-- --preview` graphically for actual finished Controls screenshots.


Sprite Studio is now an isolated preview, never a gameplay equipment editor. The entity and motion selectors use bounded widths with full labels available in the drop-down, so growing the roster cannot enlarge the fixed logical panel beyond the native viewport. A scrolling native dropdown keeps its plain half-opacity X in the independent side gutter; the visible, working scrollbar is farther right, inside the gilded outline. It shares the engine scrollbar’s Range, retaining native scrolling and row selection without moving internal controls. Short menus retain their original compact gutter and hide the unused scrollbar. The Test button opens a plain grey Town-derived test area and creates an independent native rig from the preview look (no live inventory, expedition or reward links). Male test actions use current remapped movement/attack/guard/jump bindings, Blade timing, directional sprites and C (camp binding) to toggle prayer; female is limited to Walk and Pray. Escape/Return to Studio restores the same preview, and Return to game closes both panels and resumes the exact original stage. After closing Studio from any exit path, Tuning retains a detached session snapshot rather than the live controls or textures. Reopening restores the last selected entity (including exact enemy coat), all independent figure/clothing/dye and palette edits, motion, heading, playback state and scrubbed frame. Only the first opening seeds the preview from the live knight’s body and hand gear. Accessories are never projected into Studio or Test: wearable gem/cross pendants and the backpack-mounted lantern stay on the original gameplay character, and old detached snapshots discard their accessory fields. The accessory-free preview does not disable handheld torch/lantern choices, and integral garment decoration such as the cassock cross is unchanged. The snapshot is never written to an expedition slot and is not retained across game-process restarts. A single Leper entry exposes the nine original resident variants through its Type selector, with anatomical missing-side selection for the six single-limb variants (fifteen exact appearance-side combinations). Its native Idle/Walk poses and slow hobbling/crawling versus ordinary walking speeds are reproduced in the detached grey Test area without gameplay disease or combat callbacks. `tools/studio_setup_test.gd` verifies the actual native pigment/material cells and Studio/Test framebuffers, plus the real Tuning close/reopen and independent setup copies. `tools/studio_accessories_test.gd` checks the real accessory-free preview and Test copy, carried lamp and integral garment, and exact original inventory/save and rendered equipment before/after return. `tools/studio_save.gd` checks unchanged appearance, gear, supplies, profile, HP, stamina, position, clock, stage identity and persisted slot bytes, including direct Town return.


### Direct surface transitions and Navigation

A nearby enterable landmark immediately navigates on Space, Enter or its pointer click, without an intermediate confirmation modal. The quick pickup aliases (F/Q by default) also enter nearby surface landmarks. The shared remappable primary Interact tap (Left Ctrl by default) enters a nearby overland location, but leaves Town or Village immediately from any point, including while mounted or dismounted. It never opens a nearby service in peaceful settlements. Standalone modifier taps activate on release; chords cancel, a suspended or modal stage cannot navigate, and an explicit surface binding wins over a conflicting shared alias. In dungeons and encounters, F/Q retain loot-only semantics. Closed location notices are unchanged. A pending navigation is latched so rapid input does not duplicate a transition.

Admin Navigation can also leave an uncleared wilderness encounter. Checkpoint the encounter and live inventory first; floor/town/shop transitions remove the old active encounter record, and World Map returns to the encounter's actual position, zoom and facing. Creator and map editor remain temporary overlays/editors rather than abandoning that encounter. Ordinary combat exit still requires a calm encounter.

All nine town merchants use the same pointed modal over the existing Town stage, preserving the player's approach position, residents and mount state. Price buttons show plain gold amounts, and repair remains available with the corresponding trade. Stock labels omit descriptions and purchase-status flourishes; longer lists scroll. Purchases update existing rows, checkpoint the shared physical inventory and run-owned provision counters, and roll back both on save failure. Equipment opens over any merchant and closes back to its stock, with fresh affordability/ownership/counts. An old standalone Armorer save is migrated to the in-town modal. Navigation includes Town and the generic travel destinations; individual shops and institutions are entered from their actual settlement markers. Direct Space, Enter or pointer entry has no extra confirmation. The Cathedral remains a titled Back-button stub. The separate Cloister keeps the existing `hospital` route ID for saved compatibility and exposes Hospital and Orphanage buttons, each opening a titled Back-only placeholder without gameplay services. Escape/Back from either placeholder returns to Cloister; its Back restores the same Town stage. Tavern is unchanged; villages retain their original Provisioner (rations, torches and oil) and Tavern. Town Potion stock belongs only to Apothecary; there is still no direct lantern-refill service.

| Town shop | Stock |
| --- | --- |
| Armorer | Protective equipment, helmets and shields |
| Weaponsmith | Swords, spear, mace, axe, halberd and Rocket |
| Tailor | Tunics, robes, vestments, cowls, hats, cloaks, capes and surcoats |
| Saddler | Barding and both caparison styles |
| Jeweler | Rings, crosses, amulets, cord pendants and loose gems/stones |
| Apothecary | Herbs, medicinal ingredients, bandages, ointment, potion and poison flask |
| Chandler | Lantern, torch, oil, incense, honeycomb, tinder, censer, Fire Flash, Gunpowder, Bomb and Holy Hand Grenade |
| Provisioner | Rations, meat, edible mushrooms and water flask |
| General Goods | Ceramic bowl, books and scrolls, crozier and beekeeper's hat |

The category registry covers every currently registered item once, excludes gold and retired/locked/state-alias entries, preserves every existing gear/provision price, and prices previously unpriced material stacks by their ordinary utility and gem rarity. All repeatable stacks respect the existing maximum; unique gear retains its original ownership, dye, condition and equip semantics. See `tools/town_shop_catalog_test.gd` for direct entry, saved purchases, repair, stack cap, checkpoint rollback, distant Navigation and stubs.

### Blend original woodland, settlement, fire and vault ambience

Game Flow owns the audio players. The campaign solar clock blends birds and nocturnal wind. Market voices follow daylight, campfires respond to proximity, and underground rooms blend drips with a low water wash. The launcher and arena transition was captured through the Godot master bus.

### Give bestiary encounters proximity and varied creature calls

A pool of 16 voices plays dry mono calls, wing beats and bone rattles. Nearby attacks, occasional movement and deaths select by enemy family. Each cue avoids immediate repeats and has its own cooldown. Verified through the arena spawner and captured audio. The giant snake, two-legged snake, winged snake and king cobra share three original 48 kHz mono turbulent-air hisses with distinct exhalation envelopes and no tonal growl. The quieter idle cue, attack transition, death, distance, occlusion, shuffle bag, pitch variation and cooldowns keep their existing dispatch; depth and pitch are species-specific. The reproducible generator is `asset_sources/snakes/bake_hisses.py`. `tools/snake_hiss_test.gd` audits real spawned serpent calls; a real audio driver additionally measures decoded master-bus PCM.

### Score menu controls, equipment, camp, trade and expedition interactions

Buttons and dice, opening and dragging equipment, trade, recruitment, loot, stairs, map, death, sleep and camp actions use small foley cues. Inventory uses a buckle and paper rustle. The launcher, expedition selector and arena inventory ran in Godot.

### Layer irregular cave and woodland details, magic and player condition cues

Random intervals separate soft drips, rustles and birds from rare cavern groans. Censers, flask contents, fixtures, sorcery, loadouts, arena rounds, low health, exhaustion and status onsets have dedicated cues. Captured overlapping creature and status sounds on the arena master bus.

### Complete wildlife voices and add mount cues

Boars, hares, toads, swarming bees, the basilisk and horses use individual field recordings. The basilisk layers a lowered hawk cry with wings. Checked day and night mix targets through town, world, village and dungeon entry on an isolated run.

### Synchronize exertion, illness and equipment sounds with player and party actions

Weapon release varies breath and garment sounds, with a deeper set for heavy weapons. Jump, guard, parry, throw, bash, mounted charge, bandits, followers and disease have cues. Travel advances fabric and saddle sounds by resolved distance. Verified three sword releases followed by mace, spear and torch through the arena combat code.

### Follow world terrain and settlement interiors in the ambient mix

The world layer reads forest weights and nearby water from the map fields. Open ground, woodland, tavern and chapel have separate ambience. A genuine active-game pause (including focus loss, Settings, Equipment and the encounter exit confirmation) uses each ambient player's native stream pause flag, freezes ambient-detail timers, and resumes playback instead of fading or restarting the beds. The currently active title, camp and merchant ambience remains available, and menu click/equipment cues are not paused. Verified the tavern, cathedral, town, village, world and dungeon targets on a temporary campaign. Numbered mono WAVs under abbey4/audio use the cue name plus one digit. The slash, heavy, cut, blunt, wood, steel, glass, splinter, stone, grass and hoof banks each contain multiple playable takes.

### Give specialist merchants and character creation distinct sounds

Shop activity follows the active trade and pauses behind settings and equipment. A purchase of at least ten gold produces a heavier coin sound. Uncorking a potion and signing a character or crest also have distinct cues. Checked all nine merchant types on an isolated Godot campaign and listened to the master capture.

### Position creature calls in stereo and add dungeon acoustics

Creature calls pan according to their position at emission. Obstructed calls lose 11 dB using the stage clearance query. In-world sounds share one room effect that fades outdoors. UI and ambience remain dry. Captured left, right and blocked calls through Godot in the arena and checked audio bus teardown. The encounter exit and ambient pause audit (tools/encounter_exit_pause_test.gd) exercises actual Ctrl input, both confirmation choices, failed checkpoints, focus loss and native stream pause/resume independently of UI playback.

### Sync weapon swings and boot and hoof sounds to movement

Added six sword swings, three heavy swings and distinct stone, grass and hoof recordings. Each sound cycles through all takes before reshuffling. Step timing follows animated stride and requires actual movement. World paving and bridges use hard footfalls. Bandits and followers trigger their attacks at active frames. Checked seven sword releases, a mace and walking on the arena audio bus.

### Match impact sounds to weapons, shield materials and breakage

Sharp and blunt strikes, steel and wood blocks, prop hits, shattered glass and splintering timber have 17 new takes. Enemy shields select the material before wear. Censer and mounted contacts also trigger their physical impact. Checked both player shield types, follower sword and mace hits and a shattering flask in an arena master capture.


### December 27 live-map prewarm constraint follow-up

The World Map already prepares immutable next-floor layouts and asynchronous imported combat textures while travelling. The exact idle arena ground recipe is also prepared on its existing single cancellable worker. However, the expensive GDScript compilation stages must be reserved for a real selected V encounter or the existing explicit dungeon preparation panel. They no longer execute merely because the live world map is stationary for one frame or because the player opened an unrelated menu. This preserves preparation of safely parallelizable work, without secretly transferring a long main-thread compile to ordinary travel.

On a paired 15-second real keyboard-moving World Map workload at the same warm software-renderer cache, baseline versus new frame statistics were median 30.66→27.98ms, p95 60.02→46.31ms, p99 165.48→80.17ms, worst 376.42→189.80ms; traversed distance stayed ~1071 world units. The number of moving frames improved 333→395. First warm dungeon click-to-visible time increased 1.667→2.788s because the unsafe main-thread CPU compile is no longer hidden in travel. This is a deliberate measured live-responsiveness tradeoff, not a claim that the first-floor total has improved. Physical GPU/Windows timing remains unverified. Run `tools/world_preparation_profile.gd` for that actual moving-map route and `tools/world_preparation_test.gd` for the real held-key travel, idle recipe, V Back and subsequent floor entry correctness checks.

Godot's official [4.8 pipeline compilation guidance](https://docs.godotengine.org/en/4.8/tutorials/performance/pipeline_compilations.html) explains why Compatibility cannot use modern background pipeline precompilation or shader baking, and why the first 2D draw can stall. The physical driver compiles the program on first use; loading the source beforehand does not compile it. The isolated `tools/lighting_compile_probe.gd` uses an actual rendered 8×8 lantern material, no dungeon layout, actors, or scene-entry logic. Its source loaded in 3.8ms and canvas attach in .2ms; actual first draw/readback took **7.310s on a fresh Mesa cache versus .214s on a reused cache**. The ordinary Windows launcher does not wipe the shader cache. No hidden first draw was moved to the title or world map.

Rejected experiments: threading individual GDScript dependency stages (not a whole scene) still produced 39 leaked engine-owned RefCounted instances at shutdown. A low-priority external Godot shader compile completed after 14.62s alongside a separate actual moving map, but reduced moving-map smoothness (median/p95 22.38/43.71→28.08/53.60ms on that pair) and gave no material same-running-process first-floor speedup (10.03→9.68s). Neither prototype is shipped. Physical Windows GPU and external renderer-cache behavior remain unverified; no cross-process cache warmup or scheduling priority changes are introduced.

### Approved indoor shader compilation refinement

Indoor-only compile specialization removes the impossible flat/outdoor branches from real projected dungeon compilation, retains all physical roof/wall/material/light paths at full resolution and leaves the original source, flat arena and outdoor variant independent. See [lighting](lighting.md#december-27-indoor-only-shader-compile-specialization). Fresh actual GL first dungeon 13.707→11.365s, reused-cache 5.340→4.286s; the isolated first draw 8.516→4.824s confirms a driver compile reduction rather than artificial warmup in the live map. These software Compatibility timings are descriptive; physical Windows GPU timing is unverified.

### December 27 entrance-first preparation

The interactive fresh-floor route installs the complete physical topology
and all of the real logical actors but postpones optional remote-room
sprite/material imports and grid prewarming until after the first actual
draw. The entrance chamber is reserved in new procedural recipes; existing
visited floors and Boss-1 retain their saved state and initial placement.
A one-resource-at-a-time asynchronous import queue and chamber adjacency
priority prepare material/pigment/metadata/physical masks together; visible
or combat-demanded resources retain the authoritative synchronous fallback.
No missing logical enemies, save gaps, temporary collision holes or
placeholder visuals are introduced. On stationary Travel or a quiet,
non-combat floor with the local stream completed, the existing independent
worker may prepare adjacent immutable geometry. The first draw does not
compete with a new speculative next-floor job. The dungeon preparation
coroutine skips the three wilderness-only script roots; a later V choice
still prepares each skipped root in a separate step, not a single blocking
scene load.

Cold engine/driver shader compilation is independent of room layout
generation. Exact native lighting is retained; no lower-resolution scene
or hidden live-map compile is used. See [performance gauntlet](performance-gauntlet.md)
for measured limits and the rejected compile experiments.
