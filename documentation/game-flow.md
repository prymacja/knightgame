# Game flow and settings

Abbey4 starts at [game_flow.tscn](../abbey4/game_flow.tscn). Its launcher offers **Play**, **Codex**, and **Settings**; Play alone has a subdued gilded resting fill, while the existing pointed rim and ordinary hover remain. The backdrop reuses the native-grid monastery stone pigment, while the two millefleurs tapestries sway at their loose lower hems under a shared warm, gently flickering light from below.

On Windows, double-click [Play.cmd](../Play.cmd). The launcher finds Godot 4.8 or newer beside the project, in common Windows locations, or on PATH. It imports project resources before opening the game. If Godot is installed elsewhere, set the `GODOT_BIN` environment variable to the full executable path. An import failure reports log paths. Opening [project.godot](../abbey4/project.godot) in the Godot editor and pressing F5 also starts the launcher.

Run `powershell -NoProfile -ExecutionPolicy Bypass -File abbey4/Play.ps1 -Verify` from the repository root to run the full game-flow checks without opening a window. The Windows GitHub Actions workflow runs the same checks from a fresh checkout with Godot 4.8.

- **Play** opens the [expedition run slots](playable-demo.md). The retired standalone arena remains accessible only as an internal developer/test fixture and is no longer offered as a separate launcher mode. It connects the character creator, world map, town and five village services, a field-camp scene, nine procedural floors across three depth tiers, and the bespoke tenth floor Boss-1.
- **Codex** opens the existing chronicle of expedition outcomes directly from the Main Menu, without starting an expedition or writing to a save. Back and Escape return to the launcher.
- **Settings** opens the visual and combat tuning tabs without loading either demo. Studio trail tattering previews the condition-driven trail art; live attacks use equipped condition instead. **Save** writes tuning values to the root `combat-tuning.json`.

The native pixel-art pointer is shared across the launcher, pause, settings, character and sprite studios, inventory, both spawners, navigation and travel. `GamePointer` owns one root foreground canvas and matching non-interactive reticles in embedded popup windows; the normal OS pointer stays hidden. The cursor is a fixed 9-native-cell design with a two-logical-screen-pixel pitch (18x18 logical pixels), independent of dungeon camera zoom in gameplay, launcher, paused menus and embedded popups. Active style remains reflected and menus do not intercept or remap its click point. World-space combat indicators retain the native world grid and scale with the camera. Gameplay and menus receive unaccumulated mouse events; each event immediately repositions the existing canvas transform, without redraw dependencies or a stale device sample overriding the event. Visuals includes a saved 0.50x–2.00x Mouse sensitivity slider (1.00x default). At non-default gain, the game-local pointer preprocessor scales relative movement before both UI and gameplay input dispatch and replays one corrected event, warping only within the focused game window to keep the native pointer and click coordinate aligned. Absolute synchronization/focus events do not scale; fractional slow motion accumulates normally. Embedded popups share the same gain. No OS-wide sensitivity is changed. Run `tools/game_pointer_test.gd` to audit actual screen transitions and input; the graphical `-- --preview` mode verifies all 164 color pixels of the default 18x18 reticle on actual framebuffers, including a closer dungeon zoom. `tools/mouse_sensitivity_test.gd` exercises actual launcher/pause buttons, combat aim and click, fractional movement, warp feedback, focus and embedded popup boundaries, Visuals slider click/drag, saved gain and rendered reticle alignment at both 0.50x and 2.00x.

## Styles

Choose **Settings → Visuals**, scroll to Styles, and select a swatch in the main game or from the launcher. All dungeon floors and wilderness combat use the selected post-processing shader; no floor layout, collision, light buffer, or save data changes. **Save** keeps the choice across launches. **Default** restores the original artwork and HUD. **Reset defaults** resets all tuning, including the style.

[Compare all ten looks in the same encounter](dungeon-styles.png). The names on this sheet are test captions.

The ten treatments follow the [reference studies](references/). Each reads the existing lit image, pigment and material tags at the same zoom. Patterns follow the dungeon grid. The knight and enemies retain their poses and use style-specific shading. Each look has its own HUD layout. Aiming and shield cues use a separate transparent layer with the original native coordinates, timing and guard mask. The [catalog](../abbey4/styles/catalog.gd) pairs each shader with its menu swatches and HUD colors.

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
| Armorer, Provisioner, Tavern | Inside the chosen service. |
| Floors 1–9 (Upper 1–3, Middle 4–6, Deep 7–9) | At the last saved position on a visited floor or the arrival gate on a new floor. |
| Boss-1 (Floor 10) | Authored former arena including the Regent's ossuary; resumes the saved location or uses its entrance gate. |

The run keeps its identity, gold, supplies, inventory, and saved floor changes across teleports. On a regular expedition the map, stairs and unlocked anchors still work independently of Navigation.

## Pause and rendering

Admin Commands God mode is shared by Dungeon Demo and Game Demo: health and stamina do not deplete, including the exhaustion cap, while enabled. Disabling it restores ordinary costs and damage; item durability is independent. Limitless mode remains accessible only from the internal developer arena fixture. Arena restart preserves the current Limitless setting. Game Demo pause includes Save and quit, which saves the current expedition and returns to its slot list.

Both demos and the launcher use the same screen CRT pass for scene, HUD and menus. Gameplay and menus use the same flat sampling coordinates. Pausing keeps the HUD and scene in place and the button bounds aligned with mouse input. Signal effects still apply to the entire frame.

Run `godot --path abbey4 --headless --fixed-fps 60 --script res://tools/game_flow.gd` from the repository root to verify the launcher, independent arena, and in-run teleports.

In Game Demo on an active dungeon floor, **Settings → Admin Commands → Spawn Destructibles** places five random breakable props in distinct rooms with safe clearance and routes. They persist with the current run. The button is disabled outside a dungeon floor.

World Map, Town Map and Village maps display a centred calendar header in the shared font and tube effect. The campaign starts on Day 1, Monday 21 February (a fixed fictional 1403 epoch; the year is not shown). The same persisted run minutes drive day, weekday and date across travel and rest. The centered calendar also displays the whole hour in 12-hour AM/PM form in World, Town, Village and either camp scene. The field camp scene invalidates its cached lighting and text when actions advance the clock. Press C only on the active World Map to fade into the close-up field camp; exit returns to the precise frozen world location, and Camp Sleep advances the persisted run clock to the upcoming 06:00 or later full recovery; Tavern sleep retains the earlier 08:00 following-day rule. Both restore physiology only at full black and checkpoint the result.


## Controls
Open Pause -> Settings -> Controls to inspect the full gameplay action list. Each action has a primary and alternate physical key or mouse button; click either slot and press the intended input. Escape cancels the capture, Backspace/Delete clears an optional slot, and conflicting simultaneous actions are rejected inline. Reset Controls restores only default bindings; Save persists them with the existing tuning settings. Native menu click/drag/context interaction remains left/right mouse, and Escape still backs out of menus. The intentional shared attack/individual-loot-click and context-specific world/dungeon controls are allowed; global menu actions cannot capture ordinary left/right clicks. Held attack and guard treat both alternatives as one logical input: only the first press and final release count toward double-tap attacks and bashes.
The default F and Q keys collect the nearest reachable loot-only target (including an unlocked chest) even if an adjacent fixture or stair takes generic interaction priority. They never light, ascend, descend or enter camp, and add no popup or hint text. Default pickup text remains Ctrl to loot / Ctrl to Loot All; a custom primary interaction binding updates that hint, without listing the F/Q alternatives.
Run `tools/controls_test.gd` to audit actual capture, conflicts, key/mouse and alternate-held dispatch, isolated settings save, default/remapped pickups and physical movement. Add `-- --preview` graphically for actual finished Controls screenshots.


Sprite Studio is now an isolated preview, never a gameplay equipment editor. The Test button opens a plain grey Town-derived test area and creates an independent native rig from the preview look (no live inventory, expedition or reward links). Male test actions use current remapped movement/attack/guard/jump bindings, Blade timing, directional sprites and C (camp binding) to toggle prayer; female is limited to Walk and Pray. Escape/Return to Studio restores the same preview, and Return to game closes both panels and resumes the exact original stage. `tools/studio_save.gd` checks unchanged appearance, gear, supplies, profile, HP, stamina, position, clock, stage identity and persisted slot bytes, including direct Town return.


### Direct surface transitions and Navigation

A nearby enterable landmark immediately navigates on Space, Enter or its pointer click, without an intermediate confirmation modal. The existing remappable interaction tap (Left Ctrl by default) and quick pickup (F/Q by default) also enter nearby surface landmarks. Standalone modifier taps activate on release; chords cancel, and an explicit surface binding wins over a conflicting shared alias. In dungeons and encounters, F/Q retain loot-only semantics. Closed location notices are unchanged. A pending navigation is latched so rapid input does not duplicate a transition.

Admin Navigation can also leave an uncleared wilderness encounter. Checkpoint the encounter and live inventory first; floor/town/shop transitions remove the old active encounter record, and World Map returns to the encounter's actual position, zoom and facing. Creator and map editor remain temporary overlays/editors rather than abandoning that encounter. Ordinary combat exit still requires a calm encounter.

The Armorer uses the same modal over Town as the Provisioner, preserving the player's approach position and residents. Price buttons are plain gold amounts, repair remains available, and item descriptions and purchase-status flourishes are omitted. An old standalone Armorer save is migrated to the town modal. Purchases checkpoint using the shared inventory, and Equipment remains accessible from both shops. The Provisioner sells rations, torches and oil; direct potion purchases and its former lantern-refill service are removed (lantern oil still uses the Equipment drag interaction).
