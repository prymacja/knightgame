# World travel: villages, calendar and field camp

## Surface calendar

The existing run clock (`run.minutes`) drives the permanent top-center date on both World Map and local Town/Village maps. It starts at Day 1, Monday, 21 February, and advances at midnight, independent of the computer's timezone. A fixed proleptic Gregorian epoch of 1403-02-21 provides month lengths, weekdays and leap years; the placeholder HUD does not print the year. Sleep uses the pre-existing next-dawn calculation (06:00) and updates the HUD after the checkpoint.

## Villages

`world_view.gd` obtains the five records whose `kind` is `village` from `art/world_map/map.json` in their source order. The existing town and monastery remain separate markers. Provisional village labels are A–E; their existing native centres and world-unit centres (native pitch 2) are:

| Label | Map ID | Native centre | World centre |
| --- | --- | --- | --- |
| Village A | northwest | 432, 306 | 864, 612 |
| Village B | northeast | 811, 362 | 1622, 724 |
| Village C | west | 257, 670 | 514, 1340 |
| Village D | east | 955, 521 | 1910, 1042 |
| Village E | south | 577, 859 | 1154, 1718 |

Approach a village and press Space/Enter or click its crossroads. The standard confirmation opens the shared `village_view.gd` local placeholder. Its stone-and-timber houses, native-pixel dirt track, provisioner marker and exit path are intentionally temporary. The provisioner opens the same real inventory-backed supplies menu as the town. The exit confirms before returning to the exact world coordinate from which the player entered, rather than snapping to the centre or the castle. Save state uses `run.location="village"`, `run.village_id`, `run.village_world_return` as a Vector2 and the ordinary `run.map_position` for the local map's current position. Old saves need no migration or schema/version changes.

## Field camp

Press **C** on an active World Map (not town/village maps, paused menus, confirmation dialogues, or the map editor). The game first checkpoints the exact world coordinate and keeps the existing World scene suspended beneath a transient camp overlay. A dark fade reveals the close-up scene. The native avatar stands at first, then lowers smoothly through nine SitDown poses, settling into a relaxed seated position before the menu opens. **Exit Camp** reverses the seated motion before fading back to the same scene and position. Escape also exits camp when the fade has finished. The world clock, gear burning, movement and passive recovery remain paused while the menu is open. **Rest Until Sunrise** first fades the whole scene and HUD to black, holds briefly, and only then applies the existing sleep physiology (sets HP/stamina to full, updates last rest, advances to next 06:00) and checkpoints. The fade-in reveals the same world location at dawn with no success popup. If saving fails, the clock and physiology are rolled back, the same seated camp fades back in, and a local error is displayed. A checkpoint made while camping still saves the original world location; reopening resumes travel there, not a second map or duplicated inventory.

The close-up `surface_camp.gd` creates a muted, stippled 160×90 native grass clearing, irregular warm firelight and the complete 72×48 production dungeon campsite decal (charred fireplace, loose stone ring, diagonal bedrolls and small debris). The decal is copied from an immutable source at its native hearth pivot and tinted on the native grid; the grass clearing, campsite and knight then enlarge together. It composites the current actual Wardrobe (including heraldry and worn layers; hand-held equipment is temporarily visually stowed while a mounted lantern remains attached), the shared native-pitch tattered bonfire and rising seeded sparks. The complete scene expands together with nearest filtering; only crest detail uses the existing permitted half-texels. The same interface font and existing screen tube pass are retained. The [native composited frame preview](field-camp-preview.png) omits menu and final GPU CRT treatment.

## Regression

```
godot --headless --path abbey4 --script res://tools/surface_travel_test.gd
```

The audit uses actual input events and a disposable save directory. It covers the five sites, local and world coordinate persistence, running provisioner transactions, day/weekday/month/leap-year rollover, camp fade and action guards, actual lowering and rising poses, seated field avatar, exact exit, dawn sleep checkpoint, and reopening while camp is active. The existing `world_v4.gd` and `game_flow.gd` audits preserve river walkability, existing markers, old strip save migration, editor and floor transitions. Full GPU visual verification remains separate.


## Dungeon camp

On a Calm dungeon floor, tap Left Ctrl to ignite the bonfire with an equipped usable light, then press **C** while close to the lit campfire. A 1.15-second gradual close-up of the actual live dungeon leads into the same shared camp menu, without changing the saved location or permanent camera setting. During this same zoom tween the knight turns toward the hearth and lowers through the procedural eight-direction SitDown sequence, then stays in the relaxed Sit pose. The reverse tween stands the knight back up, restores the original aim heading, equipment visuals, and camera position before gameplay resumes. The player remains anchored at the same ground coordinate throughout. These are presentation-only poses: worn armor and heraldry remain, hand-held weapons, shield, torch and lantern are visually stowed, held sparks and their corresponding emitter are suppressed, and any separately mounted lantern stays attached and lit. Inventory, condition, fuel, combat state and saved direction are not altered. Dungeon-only meal, sharpen, refill, potion and unlocked camp anchor actions remain available. On exit, the camera reverses to its exact earlier distance and the player remains in the same scene. Rest fades the live dungeon and HUD to full black before regenerating health/stamina and checkpointing to the next sunrise, respecting the existing stamina cap and hunger mechanics. The fade-in runs alongside the normal reverse camera/standing transition, without a successful-rest popup. A failed checkpoint fades back to the same seated menu with the exact previous clock, HP, stamina and stamina cap restored.

The [native fireplace artwork](dungeon-camp-preview.png) comprises paired 72×48 unlit and glowing charred ground beds, irregular unoutlined stone facets, diagonally oriented woven bedrolls (NW–SE and NE–SW) and small debris. The ground sprite is drawn ahead of actor feet and shadows, not sorted as a tall prop. The material pass also registers the entire ground decal at zero height. Only the raised animated fire participates in vertical scene ordering: 128 native 36×30 cells (125 unique) that restore the seven curling flames but with additional intermediate motion and more torn edges: cool detached flakes, eroded contour patches and cooler pockets, plus seven independently staggered world-space spark streams. Four 32-frame sequences share the same coherent seam, and deterministic seeded bank selection never repeats the immediately preceding bank; fluctuating cadence further disguises repeats. The bonfire occupies one of eight fixture lamp slots with a 360-unit radius, 1.65× power and a core 30 world units above the floor; compared to a brazier (200-unit radius, normal power), it illuminates much farther without changing other emitters.

    godot --headless --path abbey4 --script res://tools/dungeon_camp_test.gd

The second fire refinement takes visual cues from [actual burning wood and overlapping flame tongues](https://unsplash.com/photos/burning-wood-during-night-time-ltHFSvnSvl8), not copied photographic pixels.

The 39 headless checks exercise the actual flame frames and lamp registration, as well as C input, actual zoom and menu, environmental gating, no time drift, actual intermediate lowering and reverse rising, settled seated pose, held flame/lighting suppression, mounted-lantern retention, unchanged inventory and aiming direction, meal/rest and exact exit. The 41-check graphical run also samples the rendered blackout and measures the seated actor's fixture response: temporarily disabling only the actual bonfire fixture reduces the luminance of the same material-registered seated hero pixels, verifying that the lowered pose is properly illuminated. The graphical run supports an optional output directory after -- for actual rendered camp screenshots.
