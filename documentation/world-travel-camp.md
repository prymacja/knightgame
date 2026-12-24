# World travel: villages, calendar and field camp

## Surface calendar

The existing run clock (`run.minutes`) drives the permanent top-center date on both World Map and local Town/Village maps. It starts at Day 1, Monday, 21 February, and advances at midnight, independent of the computer's timezone. A fixed proleptic Gregorian epoch of 1403-02-21 provides month lengths, weekdays and leap years; the placeholder HUD does not print the year. Camp Sleep and Tavern sleep share the persisted run clock. Camp uses recovery-dependent wake time (normally the upcoming 06:00); Tavern retains 08:00 the following calendar day. The campaign start remains 06:00. The HUD, world tint and any dungeon roof daylight are refreshed during the blackout before the saved location is revealed.

Only the overland World Map receives a calendar-driven blue night wash. The full daylight palette is unchanged, and the same run clock smoothly fades from night to daylight between 06:00 and 07:45 and back to the deep-blue night palette between 16:00 and 18:00. Terrain, scenery, party sprites and their contact shadows are dimmed together; village names, hints, calendar, menus and the root pointer are drawn afterwards with their ordinary colors. The editor, local settlements, camp and combat retain their independent rendering. No transition state is saved: resuming a run derives the wash from its current minutes.

## Villages

`world_view.gd` obtains the five records whose `kind` is `village` from `art/world_map/map.json` in their source order. The existing town and monastery remain separate markers. Provisional village labels are A–E; their existing native centres and world-unit centres (native pitch 2) are:

| Label | Map ID | Native centre | World centre |
| --- | --- | --- | --- |
| Village A | northwest | 432, 306 | 864, 612 |
| Village B | northeast | 811, 362 | 1622, 724 |
| Village C | west | 257, 670 | 514, 1340 |
| Village D | east | 955, 521 | 1910, 1042 |
| Village E | south | 577, 859 | 1154, 1718 |

Approach a village and press Space/Enter or click its crossroads. The standard confirmation opens the shared `village_view.gd` local placeholder. Its stone-and-timber houses, native-pixel dirt track, provisioner marker, Tavern marker and exit path are intentionally temporary. The Tavern opens the shared recruitment/rest interface. The provisioner opens the same real inventory-backed supplies menu as the town. The exit confirms before returning to the exact world coordinate from which the player entered, rather than snapping to the centre or the castle. Save state uses `run.location="village"`, `run.village_id`, `run.village_world_return` as a Vector2 and the ordinary `run.map_position` for the local map's current position. Old saves need no migration or schema/version changes.

## Field camp

Press **C** on an active World Map (not town/village maps, paused menus, confirmation dialogues, or the map editor). The game first checkpoints the exact world coordinate and keeps the existing World scene suspended beneath a transient camp overlay. A dark fade reveals the close-up scene. The native avatar stands at first, then lowers smoothly through nine SitDown poses, settling into a relaxed seated position before the menu opens. **Leave** reverses the seated motion before fading back to the same scene and position. Escape backs out only the topmost camp overlay first, even if Pause is remapped. The inventory key closes the camp-local EQ selector, Heal returns to Follower actions, and Escape from the plain camp menu exits only when no fade is active. The world clock, gear burning, movement and passive recovery remain paused while the menu is open. **Sleep** first fades the whole scene and HUD to black, holds briefly, and only then applies the camp recovery plan (full HP/stamina and computed wake time) and checkpoints. The fade-in reveals the same world location at the computed wake time with no success popup. If saving fails, the clock and physiology are rolled back, the same seated camp fades back in, and a local error is displayed. A checkpoint made while camping still saves the original world location; reopening resumes travel there, not a second map or duplicated inventory.

The close-up `surface_camp.gd` uses a 240×135 native clearing sampled directly from `WildernessArt.ground` in combat plains mode at its two-unit native pitch, blended exactly 50/50 per native cell with the original pre-1a82e13 procedural camp grass from 7e1376b. Each grass source is lit once before mixing, with interpolated legacy day/night endpoints at twilight. The complete 72×48 production dungeon campsite decal (charred fireplace, loose stone ring, diagonal bedrolls and small debris) is copied from an immutable source at its native hearth pivot and tinted on the native grid; the grass clearing, campsite and knight then enlarge together. It composites the current actual Wardrobe (including heraldry and worn layers; hand-held equipment is temporarily visually stowed while a mounted lantern remains attached), the shared native-pitch tattered bonfire and rising seeded sparks. The complete scene expands together with nearest filtering; only crest detail uses the existing permitted half-texels. The knight sits northeast of the hearth facing southwest, with no `Field Camp` title. The original audited 176×99 seating bounds are translated intact into the wider 240×135 field clearing; all eight visitors, the player and tripod retain their native relative positions and silhouettes, leaving a separate grassy margin for the real bottom menu. The same interface font and existing screen tube pass are retained. The static doubled ground and seated knight composition are cached; only the small flame and world-space sparks need repainting at 21 FPS. The [native composited frame preview](field-camp-preview.png) omits menu and final GPU CRT treatment.

## Regression

```
godot --headless --path abbey4 --script res://tools/surface_travel_test.gd
```

The audit uses actual input events and a disposable save directory. It covers the five sites, local and world coordinate persistence, running provisioner transactions, day/weekday/month/leap-year rollover, camp fade and action guards, actual lowering and rising poses, seated field avatar, exact byte-for-byte combat grass pigment and immutable cache, every native grass cell equal to the exact historical/combat 50/50 midpoint before props, daylight-to-night grass lighting, one native texel per 2×2 fine-pixel block, exact exit, dawn sleep checkpoint, and reopening while camp is active. The existing `world_v4.gd` and `game_flow.gd` audits preserve river walkability, existing markers, old strip save migration, editor and floor transitions. Full GPU visual verification remains separate.


## Dungeon camp

Tap Left Ctrl near an unlit dungeon bonfire to ignite it with an equipped usable light, even while the floor is Alert. Ignition does not unlock the camp anchor or pause combat. Once the floor is Calm, press **C** while close to the lit campfire; Ctrl never opens the camp. A 1.15-second gradual close-up of the actual live dungeon leads into the same shared camp menu, without changing the saved location or permanent camera setting. During this same zoom tween the knight turns toward the hearth and lowers through the procedural eight-direction SitDown sequence, then stays in the relaxed Sit pose. The reverse tween stands the knight back up, restores the original aim heading, equipment visuals, and camera position before gameplay resumes. The player remains anchored at the same ground coordinate throughout. These are presentation-only poses: worn armor and heraldry remain, hand-held weapons, shield, torch and lantern are visually stowed, held sparks and their corresponding emitter are suppressed, and any separately mounted lantern stays attached and lit. Inventory, condition, fuel, combat state and saved direction are not altered. The same field-camp actions are available, plus unlocked dungeon camp anchors. On exit, the camera reverses to its exact earlier distance and the player remains in the same scene. Rest fades the live dungeon and HUD to full black before regenerating health/stamina and checkpointing to the recovery-dependent wake time. Hunger is tracked without a penalty; sleep clears exhaustion. The fade-in runs alongside the normal reverse camera/standing transition, without a successful-rest popup. A failed checkpoint fades back to the same seated menu with the exact previous clock, HP, stamina and stamina cap restored.

The [native fireplace artwork](dungeon-camp-preview.png) comprises paired 72×48 unlit and glowing charred ground beds, irregular unoutlined stone facets, diagonally oriented woven bedrolls (NW–SE and NE–SW) and small debris. The ground sprite is drawn ahead of actor feet and shadows, not sorted as a tall prop. The material pass also registers the entire ground decal at zero height. Only the raised animated fire participates in vertical scene ordering: 192 native 36×30 cells (188 unique) using the selected [Ragged Flare](bonfire-candidates.md) atlas: asymmetrical rolling turbulent combustion, compact bright cores, torn outer flame edges and a shared set of independently staggered world-space spark streams. Four 48-frame sequences at a fixed 21 FPS share the same coherent seam, retaining the original 2.286-second bank duration. The seeded bank sequence never repeats an adjacent bank. Monotonic base phase and smoothly varied spatial turbulence replace the former accelerating/reversing phase ramp. The dungeon advances a dedicated visual clock through ordinary gameplay and the paused camp close-up without resetting or switching clocks; the flame region, sparks and physical fixture all use it. The bonfire occupies one of eight fixture lamp slots with a 360-unit radius, 1.65× power and a core 30 world units above the floor; compared to a brazier (200-unit radius, normal power), it illuminates much farther without changing other emitters.

    godot --headless --path abbey4 --script res://tools/dungeon_camp_test.gd

The second fire refinement takes visual cues from [actual burning wood and overlapping flame tongues](https://unsplash.com/photos/burning-wood-during-night-time-ltHFSvnSvl8), not copied photographic pixels.

The 43 headless checks exercise the actual flame frames and lamp registration, as well as C input, actual zoom and menu, environmental gating, no time drift, actual intermediate lowering and reverse rising, settled seated pose, held flame/lighting suppression, mounted-lantern retention, unchanged inventory and aiming direction, meal/rest and exact exit. The 46-check graphical run also samples the rendered blackout, verifies the actual native pigment through the formerly jittering bank seam (95 consecutive GPU transitions changed 111–173 visible texels when capturing two full banks), and measures the seated actor's fixture response: temporarily disabling only the actual bonfire fixture reduces the luminance of the same material-registered seated hero pixels, verifying that the lowered pose is properly illuminated. The graphical run supports an optional output directory after -- for actual rendered camp screenshots and a 96-frame sequence of the actual lit dungeon viewport around a bank handoff. The surface compositor regression also measures its cached steady-state cost against the 21 FPS frame budget.


## Surface followers

A run carries the same recruited living followers between Town, Village,
World Map and field camp. `surface_party.gd` holds only presentation state:
the run-owned ID, look, body and HP records remain the source of truth.
The leader's actual traversed path is recorded as a bounded polyline; each
follower is positioned at a fixed 48-world-unit arc-length interval, so
the chain follows turns rather than diagonally chasing the next character.
The trail stops when the leader stands still, rebuilds cleanly at a new
map arrival, and respects the existing world boundary. A new recruit starts
behind the current leader, while existing member IDs retain their cached
poses and positions when the roster updates. Dead records are never drawn.

The original male Wardrobe, female and elderly native rigs supply their own
appearance, directional idle/walk silhouettes and shared ground pivots.
Pose crops retain the same 2-unit native pixel pitch, including fine
heraldry where present; only one missing pose is built per party update.
Settlement followers sort individually with player, population and scenery;
World Map followers merge independently by the ground depth of each prop.
The decorative population generator and its RNG remain unchanged.

Field camp composites up to eight standing followers facing the fire at
separate foot anchors, while the player uses the existing seated transition.
Followers have the same native camp lighting/contact shadows and hand-held
gear is visually stowed; the static party is cached with the camp ground.
The flame correctly overlays rear figures and is itself behind foreground
figures. Camp entry, exit and resting do not change the surface party state.

    godot --headless --path abbey4 --script res://tools/surface_party_test.gd

This focused regression checks arc spacing, right-angle corners, roster
updates, death filtering, empty-roster first hire, bounded pose caches, live
Town/Village/World rendering, Tavern reachability, world border validity,
native camp silhouette fit, cache retention and actual camp menu transition.
The graphical variant captures four actual rendered scenes.


Tavern **Sleep** uses the same smooth fade-to-black, black-screen physiology restoration, next-day 08:00 and fade-in. Its two-gold fee is charged only at full black; the time, fee and physiology are checkpointed together. A failed checkpoint rolls back all three, fades back to the same Tavern menu, and shows a local retry error. No success notice is displayed. The old dungeon Camp dialog uses this same transaction if reached.

`tools/rest_clock_test.gd` exercises times before, at and after sunrise, real Tavern fade and duplicate-click handling, save failure/rollback, exact save/reload and full daylight on the actual World Map. Existing field and dungeon camp tests verify the computed wake time and preserve their prior transition and checkpoint checks.

## Camp actions and recovery

The shared player menu packs uniform Leave, Sleep, Pray, Sharpen, Eat, Cook and Craft buttons in rows of three. Unavailable inventory actions are hidden and the remaining buttons repack in order; an incomplete row is left-aligned. Usually two rows suffice; when all seven independent actions are genuinely available, the seventh occupies a third partial row so no valid action is lost. No redundant Follower actions toggle remains. The temporary recovery model is four hours plus 0.26 hours per missing HP point, 0.08 hours per missing stamina point, and 0.18 hours per awake hour beyond fourteen. It has a four-hour minimum. During daytime (06:00–18:00), Sleep is allowed only if predicted recovery ends within two hours of the upcoming 06:00 or later; otherwise the explicit “You're not tired yet” notice is shown locally. During the night the target is the upcoming 06:00 or the later full-recovery time. At 03:00 a healthy sleeper therefore wakes at 07:00. Injury can push waking into a later day. Tavern sleep is unchanged. Recovery is applied only at full black, with precise clock, physiology, inventory, follower HP and burn-state rollback on checkpoint failure.

Pray shows the actual kneeling player, advances one hour at full black and returns to the seated camp with no faith effect yet. Sharpen restores exactly one sword, spear, halberd or battle-axe per hour, including independent physical spare copies. When multiple eligible items exist, the real Equipment menu opens read-only with the relevant Choose item to Sharpen/Eat/Cook title, shades the window at 50% except eligible item slots, and draws a gold outline around those slots. Hovering a populated square in any camp item selector displays only the exact item name. Eat consumes a selected ration or cooked meat without advancing time; `last_meal` supplies the bounded daily hunger stat, with no penalties. Cook transforms one raw meat into cooked meat in one hour. If no raw meat is carried the player Cook button disappears, while eligible overnight Cook assignments remain independently available in the left follower skills list. Craft uses a minimal recipe list and ingredient hover. Oil + Bandage creates a Fire Flash throwable (native 32x32 unlit rag-wick icon; equip in Accessories to throw during combat); a gemstone creates the corresponding polished cord pendant as a real item; an herb creates Herbal Ointment. Each successful recipe takes one hour per item. Full inventory and clock mutations occur atomically at full black, except immediate food use.

Follower skills occupy a separate left-hand list beside the usual bottom camp action menu, visible automatically whenever eligible followers are present. The list remains visible beside the usual player menu, without a button to hide or restore it; selected assignments stay highlighted in gold, while unselected skills are dim. Selecting Cook or Mending opens the separate Choose item to Cook or Choose item to Mend right-hand item chooser with ten uniform columns, at least eighty slots, five complete rows visible at the standard 1280x720 field-camp resolution (fewer where the third player action row or dungeon anchors require a taller action menu), and additional rows accessible by scrolling. The grid remains horizontally centered in the outer box with a matching gutter opposite its scrollbar. The panel snaps to full native-size rows and recomputes when the logical viewport changes, rather than clipping the last visible row. It combines backpack, worn layers and accessories into a single read-only grid, retaining exact item identity, quantities and wear, including independently worn physical spare copies. Ineligible items are dim and eligible ones retain the gold selection outline. No inventory slot contents or equipment layers are actually moved. Heal instead opens the Choose person to Heal right-hand party list; closing either right pane returns to the persistent left skills list. The original player action selectors retain their Equipment layout. Side panels disappear during prayer, recovery and exit. Female followers can be assigned a ration or uncooked meat per cook for preparation and consumption overnight; the meal is shared among living party members and the proportion is preserved for future morale/recovery wiring. A selected damaged durability-bearing item per Mending follower is restored while asleep. Each Healing follower may target one living party member, including themself; assigned healing uses basic care, one bandage or one ointment if available. The provisional recovery rates are 1.15x, 1.35x and 1.6x respectively, applied only at rest; follower HP restoration has a basic rate and no independent healing simulation yet. Music enables the requested Sing and play toggle and Priests allow Confess; these and hearty-meal bonuses remain explicit future-effect stubs. The meal preparation message is shown only when scheduled. Invalid or canceled selections never spend supplies. Queued work commits only on successful Sleep, and all supplies, repair, healing and clock changes roll back together on save failure.

`tools/camp_actions_test.gd` audits real field camp input, daytime refusal and long recovery, time fades, eligible item shading, food/cooking/crafting, skill-gated assignment, exact follower limits and failed checkpoint rollback. The actual graphical path captures the finished menus and selection overlay. Existing dungeon, surface and burn tests retain their real camp scene and rollback audits with the new recovery wake rules.


## Stationary surface-party sampler (24 December 2026)

Reference `1dafaf0`, paired Windows Godot 4.8 headless CPU test. A surface party of eight follows a bounded trail which initially contains 241 points on foot or 263 while mounted. When the leader and raw polyline remain unchanged, each member was independently re-reading its identical arc-length position every update. Only those raw sample positions are now retained in a tiny array (at most eight Vector2 values). The cache is invalidated on trail mutation/reset, and recalculated when companion count or horse lead gap changes. Each frame still executes the identical world validity, mounted capsule steering/catch-up, direction, phase, pose lookup and native draw behavior. Moving frames still use the original exact sampler directly; no point simplification, spacing, animation or update-rate change.

| Real eight-companion warm update workload | Original median | Cached median | Reduction |
| --- | ---: | ---: | ---: |
| 2,000 stationary on-foot frames, initial 241-point trail | 507.80 ms | 128.24 ms | 74.7% |
| 2,000 stationary mounted frames, initial 263-point trail | 535.15 ms | 176.86 ms | 67.0% |

These medians use five alternated pairs of full actor updates per mode in one process, following 220 real-pose warm frames. Each workload saves roughly 0.18–0.19 ms of CPU time per frame in this deliberately dense, full-party stopped case. Short trails and smaller parties save less. These are local CPU workloads, not FPS predictions.

The moving-trail original sampler is unchanged. For 1,200 moving updates with warmed synthetic pose caches, the measured ranges overlapped substantially: on foot 483–613 ms versus 479–558 ms; mounted 291–387 ms versus 309–358 ms. No speedup on moving frames is claimed. A proposed shared batch walk was also measured against the exact original subtraction over 2,500 random trails; it was rejected because smaller parties regressed and the absolute dense full-party improvement was only around 0.02–0.03 ms/update. Neither the batch algorithm nor a history simplification was implemented.

The original full script (temporarily copied from `1dafaf0`) and new script passed all 20 exact A/B assertions: positions, history, facing, native pose bytes, stop and reversal, gap changes, re-roster, teleport/reset and border cases. The permanent `tools/surface_party_target_cache_test.gd` runs the real actor code alongside an uncached reference that calls the unchanged original sampler each frame, retaining actual native pose preparation. It passed 14/14, including dynamically changed world validity while stopped. Actual entry-point headless Surface Party 25/25 (Town, Village, World, camp) and Horse 70/70 also passed. No GPU screenshot or whole-frame renderer timing was performed for this position- and native-pixel-identical CPU-only change.
