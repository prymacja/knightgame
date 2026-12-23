# Update log

Record each change here before committing and pushing. Use an ISO 8601 timestamp with its time zone. List affected paths and summarize the change. Add newest entries first.

## 2026-12-23T01:38:27+01:00

Refined nine native inventory atlas sprites based on historical medieval bindings and game-scroll visual references. The grimoire is now a taller closed codex with rounded and banded spine, visible pale page fore-edge, tooled leather boards and metal clasps. The rolled sealed scroll narrows at its central seal and flares into irregular curled ends. Bandages have ivory woven textile shadows/folds/marks. Gem cuts preserve hard facet geometry with mottled native shading and sparse highlights/inclusions. Currency is now a small group of shiny gold coin stacks, not a purse; the display-only gold ID remains unchanged. Verified only the nine targeted atlas cells changed, the other 37 cells are byte-identical. Source/manifest retain all stable native 32×32 cells; comparison and historical references in item-icons.md.

Added distinct plain heater shields and plain single-color surcoats alongside existing heraldic item IDs; legacy shield, wooden_shield and surcoat remain heraldic, with saved conditions/ownership unchanged. Plain variants are separately grantable, purchasable, equipable and dungeon-drop candidates. Their metal/wood guard masks, recovery and wear match corresponding originals, while their actual wardrobe pixels stay unmarked and plain surcoats use the selected cloth dye. New humanoid death rewards can include plain equipment; previously persisted corpse loot never rerolls. Per-floor additive plain_gear_pool_v1 preserves each previously visited floor's existing deterministic chest bonus pool. Existing crest pigment pipeline now creates a native 22×25 inventory shield plate and 14×13 cloth emblem and masks them onto the original 32×32 inventory item silhouettes. Maintains bevels, native shade/weathering and per-pale/fess splits, proper cache invalidation when editable crest or cloth changes, generic fallback for missing/invalid arms and separate icon IDs for plain gear. Both hands, all headings, Sprite Studio loadout choices, EQ cells, Spawner's 46 active icons and loot previews share the updated equipment model. Static source atlas ordering unchanged. Native crest comparison included.

Simplified exposed-drop loot previews to only individual item slots with icon and quantity, closer beside/below the marker; removed outer wrapper and connector. Hovering over an actual occupied cell displays its real item name (including Gold) in a small screen-clamped hover label. Uses actual game root pointer, no input-consuming Control, no hover from gaps or beyond window. Existing Ctrl to loot, through-wall marker and player silhouette masking remain intact.

Reworked both native 72×48 camp ground states with two oppositely diagonal bedrolls at 45 degrees, natural material-colored shadow/facet edges and no solid black contours. After review, reduced the flame to eight independently authored 36×30 native frames with a hearth anchor at row26, seven overlapping, irregular depth-spanning flame ribbons, restrained pale cores, tattered amber/red edges and transparent gaps, with seven staggered world-space spark streams emitting more than four times a torch's sparks over the test interval. The ground art's material tag has zero projected height; player feet remain in front. Independent of smaller flame appearance, the bonfire casts a stronger light than the brazier (360 world unit radius vs 200; 1.65× power for a single indexed fixture at height30), and reserves one of eight fixture slots without changing other emitters. Actual native flame sprites maintain bright pigment and dynamic animation during the shared camp zoom. Native reference/animation previews remain art captures, not gameplay GPU screenshots.

Merged final regressions passed: 602 inventory icon checks, 619 heraldic gear checks, 320 existing divided-surcoat pose pairs, 80 heraldry projection poses, 26 camp checks, 47 corpse/loot/actual-root-hover + 6 fresh-process resume checks, wooden guard, combat polish, actual icon/drag spawner, major expansion integration, area lighting (864 poses/9 door sweeps), world travel, Game Flow, floor loading, dungeon progression, destructibles, chest loot, randomizer, launch and full expedition/resume. Actual cold Mesa/GLES passed 29 shape cases and 14 loot marker material mask cases, complete lighting linked in .54s. Added heraldic inventory audit to Windows verifier. No save reset, no unrelated combat or layout modifications.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/camp_flame.png, abbey4/art/dungeon_props/camp_flame.png.import, abbey4/art/dungeon_props/camp_lit.png, abbey4/art/dungeon_props/camp_unlit.png, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/equipment_data.gd, abbey4/expedition/corpse_loot.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/heraldry.gd, abbey4/ink.gdshader, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/sprite_studio.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/heraldic_inventory_test.gd, abbey4/tools/heraldic_inventory_test.gd.uid, abbey4/tools/item_icons_test.gd, abbey4/tuning.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/dungeon-camp-preview.png, documentation/equipment.md, documentation/heraldic-inventory-native.png, documentation/heraldic-inventory.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons-refinement.png, documentation/item-icons.md, documentation/lighting.md, documentation/playable-demo.md, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-23T01:11:52+01:00

Windows CI reported a false failure after all 1,023 combat polish assertions passed: the optional native preview tried to write a Linux-only /tmp path. Standard verification now performs the same raster and live gameplay assertions without file export. Explicit `-- --preview` exports to Godot's writable `user://combat-polish-native.png` and checks the result. No gameplay, asset, or save changes; cold lighting/loot mask CI already passed.

Affected paths: abbey4/tools/combat_polish_test.gd, documentation/update-log.md.

## 2026-12-23T01:01:26+01:00

Polished inventory interaction and the active catalogue. Item art fills the available square (nearest-filtered UI fit at roughly 58–74 pixels depending on slot; original art remains true native 32×32). Canvas-aware hit testing makes real drag/drop work at stretched window sizes and scroll positions, including accessory gutters and replacement shields; dropping a replacement shield on the opposite weapon arm may route to the currently equipped shield. Explicit torch+shield improvised weapon pairing is legal in either hand. Mounting a lantern stows the active handheld torch while preserving its exact condition/reserves, allowing sword+wood shield+lantern. Item Spawner is now a simple visual grid of 43 active icons; click grants one item/unit and checkpoints, with duplicate unique items refused. Removed extra search/quantity controls and flavor/generic material text from tooltips, retaining technical info. Copper ring and locked greatsword no longer appear in new grants/shop/loot options; existing saved instances and source art are retained.

Reworked the requested inventory art (crisp hard-faceted gems and specular highlights, three white bandage rolls and loose strip, leather-bound book with spine and visible pages, longer bright scroll with central wax seal, one exact silhouette for raw and cooked meat with distinct pigment, consistent generic glass bottle anatomy for oil/potion/water/blood). Added native 32×32 display-only gold purse with visible, stacked and scattered coins. Atlas keeps stable prior IDs and adds gold at the end (46 total art cells). Plain wooden shield face now has native wood planks, grain, central boss and rivets whenever the crest is absent or invalid; future enemy rigs may set plain_wooden_shield=true. Existing crest styling, shield backs, visible rims and directional depth remain intact.

Left Ctrl is the interaction key (old F and right Ctrl do not activate, standalone tap on release; chords cancel). Closed chests and exposed drops use small bottom-right Ctrl to loot text; standing on a reachable exposed drop reveals an anchored icon and quantity tooltip, including the gold purse. Closed chests do not expose contents. Removed successful loot/light notices and generic smashed-container F hint. Native pulsing pickup markers remain visible through walls regardless of illumination or line of sight; separate post-light mask uses the actual knight/material silhouette to suppress overlapping pixels, not walls, and the aim cursor remains unaffected. Existing interaction reachability and saved drop claim transactions remain intact.

Dungeon bonfire now uses handmade 72×48 native flat ground art for unlit/lit charred firebeds, uneven ring of stones, bedrolls and debris; ground pigment/material draws before knight feet and shadows. Only animated tongues and world-space embers participate in standing depth ordering. Tap Left Ctrl to light the fire; press C near a lit camp on a Calm floor for a 1.15s live-scene zoom into the same shared field camp UI, with retained meal, sharpen, refill, potion, anchor/rest actions. No teleport, no artificial scene when underground, no permanent camera change; exit reverses zoom and resumes exact position. Rest preserves the current hunger/stamina cap and checkpoints to dawn.

Themed dungeon masonry now uses each floor's exact matching native tile pigment/material rather than just tinting the old texture; the side strip repeats a full 256 world units including height registration. No default wall vines/sprouts/moss, ordinary dirt remains. Standing coffin removed from new normal and random Admin pools; existing visited floor IDs and placements remain unchanged (additive coffin_pool_v2 flag/cache mask), assets/shape rows preserved. Compared 56 original/new compatibility plans across seven seeds and all depths, exact legacy equality.

Existing no-shield weak guard (weapon+held light) now absorbs 75% of raw damage; the remaining quarter follows normal armor factor, armor wear, injury and HP handling. Actual shield blocking unchanged; bare/sword-only aim remains aim. Charged double-click mace duration extended .79s→1.12s (74 ticks with hold versus 54); ordinary swing unchanged. Charged overhead has a much broader durability-weathered visual force wake but actual active head contact remains exact. A successful first target contact emits gold sparks and a shield-like light flash before the existing recoil/retirement. No duplicate damage or broadened invisible mask.

Merged actual UI and combat, loot, camp, progression, launcher, floor cache, saves and legacy audits passed: 590 native art checks, 1023 combat polish checks, 126 live spear/mace checks, 3616 mount poses, 33 progression, 38 corpse + 6 fresh-process resume, 19 dungeon camp, original props/stacks, chest/starter/durability/surface travel, inventory spawner, wooden guard, Game Flow, major expansion and full expedition/resume. Actual cold Mesa/GLES validated 29 prop shapes and 14 native loot material mask tags, including hero occlusion while walls remain visible. Complete lighting linked in .64s. Windows verifier now invokes combat/camp checks in addition to prior suites. Native preview files are authored art/pose sheets, not claims of GPU gameplay capture.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/camp_lit.png, abbey4/art/dungeon_props/camp_lit.png.import, abbey4/art/dungeon_props/camp_unlit.png, abbey4/art/dungeon_props/camp_unlit.png.import, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/blade.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/layout.gd, abbey4/item_icons.gd, abbey4/lantern.gdshader, abbey4/loot_marker_mask.gdshader, abbey4/loot_marker_mask.gdshader.uid, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/surface_camp.gd, abbey4/tools/chest_loot_test.gd, abbey4/tools/combat_polish_test.gd, abbey4/tools/combat_polish_test.gd.uid, abbey4/tools/corpse_loot_test.gd, abbey4/tools/dungeon_camp_test.gd, abbey4/tools/dungeon_camp_test.gd.uid, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tuning.gd, abbey4/wall_projection.gdshaderinc, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_campfire.py, asset_sources/dungeon_props/validate_shadow_shapes.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/combat-polish-native.png, documentation/combat.md, documentation/corpse-loot.md, documentation/depth-wall-preview.png, documentation/dungeon-camp-preview.png, documentation/dungeon-progression.md, documentation/dungeon-props.md, documentation/equipment.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/playable-demo.md, documentation/update-log.md, documentation/world-travel-camp.md.

## 2026-12-22T23:22:18+01:00

Replaced the first-floor object showcase with a simplified three-environment dungeon progression for all newly visited floors. Floors 1–2 have native weathered monastery slabs and wooden objects; floor 3 has ashen catacomb paving, urns and sarcophagi; floor 4 has slate scree, sparse breakable mineral outgrowths and cocoons, and occasional F-searchable explorer remains. Three repeatable 128×128 pigment/material pairs and 24 true-direction 64×64 deep-prop cells retain the two-unit native pixel pitch. The three additional analytic shadow rows use the existing compact table interpreter; opened-chest shape row 23 is unchanged. No new enemies or AI, population, room, gate, camp or core combat changes. Old visited floors retain their exact prior geometry and prop IDs; unvisited floors (including those in old runs) automatically acquire the new theme. Per-floor progression flag and asynchronous plan-cache mask preserve the choice; no destructive migration or save reset.

Non-demonic enemy deaths now create a stable persistent corpse/loot ledger at the actual death position, with ground-reprojected native prone frames from the existing three enemy art families and deterministic condition-bearing gear/loot. Demons disperse without drops. Dungeon Demo retains its arena kill rewards; Game Demo loot is collected once via F and bodies stay visible after searching. Gold/red native pulsating rings and stems are composited post-light, respecting opaque wall sightlines, for unclaimed corpse/prop drops and unsearched explorers. Existing items never have condition overwritten by duplicates; duplicate worn equipment converts to condition-weighted coin value. Legacy dead records migrate to visible remains without retroactive rewards. Persisted state includes admin-spawned enemies, additional live actor movement/recovery fields, direct stage-transition snapshots guarded by active floor/run identity, and in-flight blood/fragment settlement using cached CPU images and the bounded 4800-mark budget. No actual enemy inventory or recipe-gated harvesting yet.

Redrew all 45 inventory art cells with darker hand-authored material-specific contours, hard dramatic shading, individual engraved details, stepped highlights and a one-texel transparent margin, at unchanged native 32×32. Corrected weapon proportions (mace with a long slender haft and compact head, spear with slender shaft and distinct leaf, sword and greatsword silhouette/handle) without modifying actual combat geometry. Replaced the wearable lantern's curved hook with a rigid straight iron post, back socket, brass bands and hooded cage seated directly on top just clear of the head. All eight headings/active clips preserve native registration and three emissive wick pixels; falling poses move the rigid post with the body. The torso-centred area light, depletion/refill, inventory identity and legal combinations are unchanged.

Merged regression results: themed depth 25/25, corpse 26/26 and fresh-process resume 6/6, native art 575/575, lantern 25 checks/3616 poses and 240 outfit combinations, combined combat/equipment 20 checks, floor loading, game flow, original destructibles and stacked props, chest loot, starter/recovery, durability, surface travel, and inventory spawner passed. Cold GLES compatibility validation passed 29 shape cases and linked the complete shader in 0.75 seconds. Added depth, corpse and fresh-process resume, art and lantern audits to Windows verifier. Native preview images are generated asset sheets rather than gameplay GPU captures; Intel/graphical verification remains separate. Updated ideas.md implementation tracking while preserving original appendix.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/dungeon_props/depth_floor_0.png, abbey4/art/dungeon_props/depth_floor_0.png.import, abbey4/art/dungeon_props/depth_floor_0_material.png, abbey4/art/dungeon_props/depth_floor_0_material.png.import, abbey4/art/dungeon_props/depth_floor_1.png, abbey4/art/dungeon_props/depth_floor_1.png.import, abbey4/art/dungeon_props/depth_floor_1_material.png, abbey4/art/dungeon_props/depth_floor_1_material.png.import, abbey4/art/dungeon_props/depth_floor_2.png, abbey4/art/dungeon_props/depth_floor_2.png.import, abbey4/art/dungeon_props/depth_floor_2_material.png, abbey4/art/dungeon_props/depth_floor_2_material.png.import, abbey4/art/dungeon_props/depth_props.png, abbey4/art/dungeon_props/depth_props.png.import, abbey4/art/dungeon_props/depth_props_material.png, abbey4/art/dungeon_props/depth_props_material.png.import, abbey4/art/enemy_corpses.png, abbey4/art/enemy_corpses.png.import, abbey4/art/item_icons/items.png, abbey4/art/item_icons/manifest.json, abbey4/dungeon_prop_art.gd, abbey4/equipment_data.gd, abbey4/expedition/corpse_loot.gd, abbey4/expedition/corpse_loot.gd.uid, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/floor_plan_cache.gd, abbey4/expedition/layout.gd, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/prop_shadow_data.gd, abbey4/tools/corpse_loot_test.gd, abbey4/tools/corpse_loot_test.gd.uid, abbey4/tools/dungeon_progression_test.gd, abbey4/tools/dungeon_progression_test.gd.uid, abbey4/tools/dungeon_prop_expansion_test.gd, abbey4/tools/dungeon_props_test.gd, abbey4/tools/floor_loading_test.gd, abbey4/tools/item_icons_test.gd, abbey4/tools/mounted_lantern_test.gd, abbey4/wardrobe.gd, asset_sources/dungeon_props/bake_corpses.py, asset_sources/dungeon_props/bake_progression.py, asset_sources/dungeon_props/depth_shape_rows.json, asset_sources/dungeon_props/validate_shadow_shapes.py, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/corpse-loot.md, documentation/dungeon-depth-props.png, documentation/dungeon-progression.md, documentation/dungeon-props.md, documentation/enemy-corpse-preview.png, documentation/equipment.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons-weapon-comparison.png, documentation/item-icons.md, documentation/lighting.md, documentation/mounted-lantern-preview.png, documentation/playable-demo.md, documentation/update-log.md.

## 2026-12-22T22:12:25+01:00

Implemented the complete one-handed spear, mace, wooden guard, wearable lantern, inventory catalogue and overland camp/village/calendar expansion. Spear is now equipable, sold by the armorer and available from the spawner/gear loot. Its shaft is one native pixel wide, with a five-pixel-wide stepped iron leaf/head; eight real directions retain the prior shield, arm and crest ordering. LMB defaults to the longer straight Jab with the registered thrust mask; double-click selects a head-only native sweep, with a wider tattered ribbon than mace and actual swept-head contacts (including skipped poses). Default timing/damage/base push: spear thrust .60s/2.2/400, spear sweep .56s/.7/330; sword stab remains .37s/1.5/304. Mace is .455s/1.4/240, double-click charged top-down .79s/4.2/420 (triple normal damage); the first valid chronological head impact ends the attack, rewinds the pose to its actual contact and recoils .18/.24s, clears further contact/trail and prevents subsequent enemy or prop hits from that swing. Sword/torch attack timing and sword full-blade body/tip gameplay remain intact; gear wear still occurs once per successful swing and edged sharpness drives tattering/damage. Actual 60Hz input frames including default 6-frame hold: sword slash/stab 36/29, spear thrust/sweep 42/40, mace ordinary/charged 34/54, torch slash/stab 36/29. Mace and spear art use native registered pose paths, not scaled bitmaps.

Wooden shield receives an authored 39x17 native collision/reticle mask, between buckler/weak 21x10 and metal 57x24. The 65-point pool costs the ordinary 34/8 guard/parry points (permanent wood condition still wears 1.55x); repair delay 2s, recharge 22/s normal or 40/s locked, broken recovery 3s versus 5s iron. Existing iron/buckler stats are preserved. Physical displacement uses the actual same mask, safely rejecting wall/prop tunnelling; swapping shield capacity clamps energy rather than refilling. Gear validation centrally rejects dual weapons, lights or shields, shield+light pairs and mount plus held light; valid weapon+shield/light (either hand) or single/empty states are transactional. Studio options, admin randomization, old hand/loadout/duplicate migration and spawner use the same validated inventory. Distinct legacy items and torches are stowed as gear/spares, including invalid synthetic hand slots. Lantern is now equipable in accessories: eight-direction back-mounted curved rod and hanging cage, cached native layers and independent luminous wick, including animation/guard/attack/fall. Mounted light leaves both arms available, drains/refills the same oil once and uses the existing stable player-centered area light. Mounted light alone does not grant physical weak guard; held light still does. Legacy `fuel` key displays only as Oil.

World Map now labels and enters all five existing villages A–E, using an intentionally provisional shared village sub-map with the actual provisioner and saved exact world return coordinate. A permanent top-centre calendar on world/town/village maps uses persisted run midnight progression and fixed Day 1 Monday 21 February 1403 epoch (year hidden). C on the active overland map checkpoints and fades into the current knight beside an animated bonfire in a native grassy clearing. Exit fades back to the exact world coordinate, Rest Until Sunrise applies the real 06:00 rest/HP/stamina and checkpoint (rollback on save failure); camp overlay is transient and old saves remain compatible. Added 21 named placeholder stackable materials (three mushrooms/herbs, incense, book/scroll, bandage, water/blood bottles, ointment/ceramic bowl, five gems, raw/cooked meat), persisted count/backpack cells, and 45 hand-authored, exact 32x32 transparent atlas illustrations for all equipment/provisions/materials; no runtime art scaling to produce native cells. Oil/water/blood share a glass silhouette; rations show meat, bread and cheese. Navigation Item Spawner searches every real registry ID and grants unique gear or quantities of actual stacks via the saved run with rollback; expanded Equipment scrolls for all items. The new materials are registered/stacked placeholders without invented consumption effects. Art source, manifests, visual proof sheets and documentation are included.

Integrated clean-import, fixed-fps and actual game-flow tests: spear/mace 14,464 native poses and 184,742 checks, 118 live-only input/first-hit/floor checks, 41,472 attack-depth poses with 287,187 audited overlapping pixels, 73,224 southward shield/head poses and 2,304 mace ribbon poses (371,772 retired contacts), 608 combined native mounted spear/mace/wooden-shield poses and 20 live/save/icon integration assertions, 40 wooden-guard checks (672 independent geometry cases), 24 mounted-lantern assertions (3,616 poses plus 240 outfits), 30 actual spawner/equipment/legacy checks, 438 exact icon audits, 53 surface travel/camp/calendar checks, 21 existing world checks. Sword sweep/tattering, weapon layer, controls/stun/leap, torch and area lighting, durability/starter recovery, game flow, floor loading, expedition and fresh-process resume, destructible/stack and chest loot, randomizer regressions passed. Corrected old tests for torch-only attacks under the new hand policy without weakening sword contacts. Added Windows verifier live weapon, combined equipment, surface travel and registry/spawner checks; all four passed with fixed-fps locally. Cold Mesa/GLES actual 23 shape cases passed and complete lighting linked in 0.77s. Native preview images are actual rasterized frames/contact sheets; full Godot GPU and Intel hardware render verification remain separate.

Affected paths: abbey4/Play.ps1, abbey4/abbey.gd, abbey4/art/item_icons/items.png, abbey4/art/item_icons/items.png.import, abbey4/art/item_icons/manifest.json, abbey4/blade.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/expedition.gd, abbey4/expedition/floor.gd, abbey4/expedition/run_calendar.gd, abbey4/expedition/run_calendar.gd.uid, abbey4/expedition/run_store.gd, abbey4/item_icons.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/sprite_studio.gd, abbey4/surface_camp.gd, abbey4/surface_camp.gd.uid, abbey4/tools/attack_depth_test.gd, abbey4/tools/expedition.gd, abbey4/tools/inventory_spawner_test.gd, abbey4/tools/inventory_spawner_test.gd.uid, abbey4/tools/item_icons_test.gd, abbey4/tools/item_icons_test.gd.uid, abbey4/tools/leap.gd, abbey4/tools/major_expansion_integration.gd, abbey4/tools/major_expansion_integration.gd.uid, abbey4/tools/mounted_lantern_test.gd, abbey4/tools/mounted_lantern_test.gd.uid, abbey4/tools/shield_mace_test.gd, abbey4/tools/spear_mace_test.gd, abbey4/tools/spear_mace_test.gd.uid, abbey4/tools/studio_combat.gd, abbey4/tools/surface_travel_test.gd, abbey4/tools/surface_travel_test.gd.uid, abbey4/tools/torch_attack_test.gd, abbey4/tools/wooden_guard_test.gd, abbey4/tools/wooden_guard_test.gd.uid, abbey4/tools/world_v4.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/village_view.gd, abbey4/village_view.gd.uid, abbey4/wardrobe.gd, abbey4/world_view.gd, asset_sources/item_icons/bake.py, documentation/asset-pipeline.md, documentation/combat.md, documentation/dungeon-props.md, documentation/equipment.md, documentation/field-camp-preview.png, documentation/game-flow.md, documentation/ideas.md, documentation/item-icons-contact.png, documentation/item-icons.md, documentation/lighting.md, documentation/mounted-lantern-preview.png, documentation/playable-demo.md, documentation/spear-mace-native.png, documentation/update-log.md, documentation/wooden-guard-native-preview.png, documentation/world-map-assembly.md, documentation/world-travel-camp.md.

## 2026-12-22T21:53:22+01:00

Corrected a launcher CI false failure exposed by asynchronous floor pre-generation: the Windows `-Verify` game-flow check previously forced Godot to quit after 600 simulated frames, even if its real layout worker was still running. Reproduced the exact premature exit locally (exit 0 with the final navigation assertion missing). Let the test quit itself under the existing 180-second process watchdog, use a 10-second real-clock completion deadline in the navigation audit, and run the separate floor-loading regression in the launcher verifier. With the identical fixed-fps flags but no premature frame cap, all 32 game-flow and 15 floor-loading checks passed cleanly. The new GitHub Linux compatibility lighting job passed on the previous commit. No gameplay or save changes in this follow-up.

Affected paths: abbey4/Play.ps1, abbey4/tools/game_flow.gd, documentation/update-log.md.

## 2026-12-22T21:43:00+01:00

Reduced Game Demo entry and floor-transition stalls while preserving deterministic layouts. A low-priority worker pre-generates pure next-floor layout data while the player is on the surface/current floor; cache copies are deep and never absorb mutable saved prop/enemy/fixture state. Cold interactive descents/resumes show a preparation modal without blocking on generation, while warmed transitions reuse the cached layout. Replaced per-cell all-obstacle route-grid tests with exact range stamping and nearest-first approach checking, and restricted the full enemy collision solver to cells within obstacle bounds. All 48 old/new seed/depth plans were exactly equal; full route-grid and enemy collision-grid oracle checks passed. For seed 42 on cloud CPU, measured floor-one synchronous entry improved from 2.08s to 0.31s with warm layouts; later floor transitions measured 0.18–0.29s versus 0.71–0.89s before. GPU optimization: reuse the invariant weather texture throughout a session, crop generated pigment and relief to 720×464 native texels each (from 864×1300), prewarm the lighting and ink shader programs in tiny offscreen pages during the launcher, and pre-bake all three enemy contact masks at the exact original alpha threshold to avoid repeated GPU readbacks. Bitmaps are byte-identical to recomputed masks. Added a cache-disabled 20-second Linux Mesa/EGL compatibility CI smoke test; the known-bad inline shader timed out under that budget, and the complete revised shader linked in 0.84s with 23/23 actual shape cases including an open chest and validated table capacity. Full Intel/Godot GPU frames and timings remain unverified.

Character Creator no longer offers or randomly rolls Shaved; legacy shaved saves remain hairless. Long portrait-only hair was redrawn with a defined crown part, layered wavy locks, tapered ends and a muted native pixel palette in all six hair colours; in-game Wardrobe art is unchanged. World rivers are fordable everywhere within the playable territory, with lakes, walls/buildings and boundaries still blocking; bridges and dry-only decoration placement are unchanged. New Game Demo runs receive one free full torch and surcoat in the backpack without replacing active gear or re-granting gifts on old saves. Passive recovery is 1 HP per ten active damage-free seconds (maximum 100), never accumulating while dead, paused, loading, in shops or modal prompts. Random deterministic bonus supplies and gear are rolled independently per prop (75% for chests, 14% for other breakables; equipment strongly favoured in chests); duplicate unique gear converts to half-price gold. Opening an intact chest leaves a solid, destructible empty chest with a raised lid in its original orientation, with eight new native pigment and normal-height sprites plus a hollow body and lifted-lid shadow volume. Smashed-before-search chests stay rubble, and no object rewards loot twice. Existing save format is unchanged. Merged tests passed floor loading (15), character creation (10), world travel (21), starter/recovery (20), chest loot (26), original props (41), prop expansion (72), durability (39), game flow (32), expedition creation and fresh-process resume, and 864 player-area-light pose checks. Added source-art previews and regeneration commands.

Affected paths: .github/workflows/dungeon-shader-check.yml; abbey4/{abbey.gd,character_creator.gd,dungeon_prop_art.gd,game_flow.gd,health_recovery.gd,health_recovery.gd.uid,lantern.gdshader,painting.gd,prop_shadow_data.gd,prop_shadow_shapes.gdshaderinc,world_region.gd}; abbey4/expedition/{expedition.gd,floor.gd,floor_plan_cache.gd,floor_plan_cache.gd.uid,layout.gd,run_store.gd}; abbey4/art/{amphisbaena_hit_mask.res,cantor_turn_hit_mask.res,penitent_turn_hit_mask.res,dungeon_props/chest_open.png,dungeon_props/chest_open.png.import,dungeon_props/chest_open_material.png,dungeon_props/chest_open_material.png.import}; abbey4/tools/{bake_enemy_masks.gd,bake_enemy_masks.gd.uid,chest_loot_test.gd,chest_loot_test.gd.uid,creator_hair_test.gd,creator_hair_test.gd.uid,dungeon_props_test.gd,durability_test.gd,expedition.gd,floor_loading_test.gd,floor_loading_test.gd.uid,game_flow.gd,starter_recovery_test.gd,starter_recovery_test.gd.uid,world_v4.gd}; asset_sources/dungeon_props/{bake_open_chest.py,validate_shadow_shapes.py}; documentation/{character-creation.md,creator-long-hair.png,dungeon-props.md,dungeon-props-open-chest.png,equipment.md,lighting.md,playable-demo.md,update-log.md,world-map-assembly.md}.

## 2026-12-22T19:34:30+01:00

Addressed the Game Demo resume freeze reported on Intel UHD/OpenGL Compatibility following the expanded prop shadow update. The desktop crash log contained no save/script error. Replaced the enormous branch-expanded analytic shape tree with a small dynamic primitive interpreter and a shared immutable RGBA float texture containing the same local box, taper, frustum, beam, coffin, cask, rotated component and wheel geometry for all 23 kinds. AABBs remain broad-phase only. The new complete lighting GLSL compiles and links on Mesa GLES in under one second; the old complete shader stalls during linking. All 19 original exact ray cases pass on the new GPU implementation, and Game Demo expedition creation, checkpoint and fresh-process resume pass without modifying save schema or replacing user data. Intel hardware confirmation remains pending.

Affected paths: abbey4/{prop_shadow_shapes.gdshaderinc,prop_shadow_data.gd,prop_shadow_data.gd.uid,expedition/floor.gd}, asset_sources/dungeon_props/validate_shadow_shapes.py, documentation/{dungeon-props.md,update-log.md}.

## 2026-12-22T19:21:35+01:00

Removed wall-snapped solid prop placement; all generated and admin-spawned solid props now keep at least 16 world units from wall footprints. Wall torches stay mounted, and rare legacy brazier positions needing clearance move minimally with the matching interaction/emitter and stable fixture ID. Replaced the previous rectangular shadow-casting slabs with true local-space oriented box, height-tapered, circular frustum, chamfered coffin and open-leg beam/capsule volumes matched to the actual mesh bake. World rays inverse-project the .70 ground depth and rotate into each prop's own facing; the AABB remains only a broad-phase reject and physical collision footprint. This fixes rectangular shadow corners under diagonal crates, narrow-foot barrel/urns and furniture/braziers with open legs. Added 15 new object families and 120 additional genuine native views: 2-, 3-, 4- (three flush base crates with offset/15° rotated top), 5-crate piles; sideways cask on V-notched wood legs; 3- and 6-cask pyramids; sideways perforated table, broken chair, fallen wardrobe, loom, broken bench, overturned stool, damaged bookstand and spindle/spinning wheel. Paired 768×672 stack and 768×768 furniture atlases have eight true headings, identical binary alpha, exact native pitch and matched normal/height maps. All 184 cells across three pairs validated. Stacks take a separate successful hit per component, preserve partial hits in saves, break the whole group on the last hit, emit component-scaled loot and debris, and expend weapon condition only once per successful swing. Ground level piles are freestanding; first floor contains all 23 families (28 objects), other floors retain 24. Added Admin Commands → Spawn Destructibles for exactly five route-safe random items across five randomized distinct rooms, enabled only on an active expedition floor; spawn records and IDs persist, with reclaimed live shadow slots. Expanded owner allocation to 48 via a one-bit material height bank, preserving one-world-unit height and exact shape indices. Final placement audit: 160 layouts, 4,000 baseline props and 800 spawned props, zero failures, all first-floor families, 16-unit wall gap and padded routes. Live 41-check original prop audit and 72-check expansion audit passed, including repeated spawn button clicks, second-bank tags, six multi-hit stacks, save/restore and exact spawn pose persistence. Independently compiled and ran the actual GLSL shape helper on Mesa software GLES (19/19 ray cases), including cylinder/urn foot, rotated/stack shapes and open furniture/tripod gaps. This is not a full Godot GPU-frame capture. Expedition creation and resume, game flow, durability, area light, torch and weapon-layer regressions passed headlessly. Updated asset and CPU shadow-comparison previews.

Affected paths: abbey4/{dungeon_prop_art.gd,painting.gd,ink.gdshader,lantern.gdshader,lantern_visibility.gdshaderinc,prop_shadow_shapes.gdshaderinc,prop_shadow_shapes.gdshaderinc.uid,tuning.gd}, abbey4/expedition/{floor.gd,layout.gd}, abbey4/art/dungeon_props/{stacks.png,stacks.png.import,stacks_material.png,stacks_material.png.import,furniture.png,furniture.png.import,furniture_material.png,furniture_material.png.import}, abbey4/tools/{dungeon_prop_placement.gd,dungeon_props_test.gd,dungeon_prop_expansion_test.gd,dungeon_prop_expansion_test.gd.uid}, asset_sources/dungeon_props/{bake_stacks.py,bake_furniture.py,validate_shadow_shapes.py}, documentation/{dungeon-props.md,dungeon-props-shadow-comparison.png,dungeon-props-stacks.png,dungeon-props-furniture.png,dungeon.md,lighting.md,playable-demo.md,game-flow.md,update-log.md}.

## 2026-12-22T18:57:33+01:00

Added eight physical dungeon prop families (crate, barrel, ironbound chest, broken furniture, ceramic urn, horizontal and upright stone sarcophagus, indestructible brazier) with 64 true fixed-view directional variants on the native two-world-unit pixel grid. The reproducible bake produces paired 512×512 RGBA pigment and physical-normal/height atlases; each 64×64 cell uses anchor (32,48), binary alpha, and independent engraved/dithered material detail. The ink pass packs two four-bit normal axes, per-texel height and a discrete prop owner; the lantern uses those to calculate face incidence and height-limited occlusion from the existing eight synchronized player-light rays and fixture emitters. A lit brazier skips its own support blocker. Rendering sorts intact objects by ground position; physical AABBs drive both movement and route/line-of-sight checks independently of tall sprite silhouettes. The separate deterministic placement stream preserves legacy geometry, chest IDs and fixture seeds while adding 24 props per floor, clustered and sometimes cardinal wall-aligned at a real flush gap, with every family on floor one and depth-appropriate wood/ceramic/stone selections thereafter. All 400 layouts (100 seeds × four floors), 9,600 props and 2,220 wall-snapped placements passed both ordinary and actual padded player-grid/approach checks, enemy-occupied exit routes and original legacy-record comparison. Seven breakable families take actual sprite-pixel sword/mace/torch contact, remove hitbox and shadow immediately, scatter textured native chunks using existing bouncing physics without blood, and expose collectible one-time loot; old chests remain directly openable. Broken, opened and remaining loot persist across reload; previously opened caches and lit braziers keep their state. Removal updates only affected enemy-grid cells, verified identical to full grid rebuild. The 41-check live headless audit passed exact alpha/normals, all 24 registered props and accessible approaches, hitboxes, seven real sword destruction cases, sampled debris, indestructible brazier/fixture support, loot pickup and persistence. Durability, weapon-layer, player-area-light, torch, game flow, full expedition and resume regressions passed. Added actual native atlas/lighting and floor placement documentation; CPU previews supplied, full GPU screenshot unavailable.

Affected paths: abbey4/{dungeon_prop_art.gd,dungeon_prop_art.gd.uid,painting.gd,ink.gdshader,lantern.gdshader,lantern_visibility.gdshaderinc}, abbey4/expedition/{layout.gd,floor.gd,expedition.gd}, abbey4/art/dungeon_props/{props.png,props.png.import,props_material.png,props_material.png.import}, abbey4/tools/{dungeon_prop_placement.gd,dungeon_prop_placement.gd.uid,dungeon_props_test.gd,dungeon_props_test.gd.uid}, asset_sources/dungeon_props/bake.py, documentation/{dungeon-props.md,dungeon-props-lighting.png,dungeon-props-floor-one.png,dungeon-props-close.png,dungeon.md,lighting.md,playable-demo.md,update-log.md}.

## 2026-12-22T18:35:11+01:00

Implemented saved equipment condition, consumable stacks and condition-driven weapon-trail weathering. Existing gear IDs remain unique; worn condition follows equipment moves and older inventories default to full. Torch burns for 180 active seconds, automatically replaces itself from purchased spares in the same hand and disappears when the last is spent; a lantern burns 360 seconds per fill, retains the dark shell at zero, no wick/emission, and accepts one Oil via Equipment, Provisioner, or Calm camp. Rations/Oil/Potions use integer stacks; potion heals 35 HP. Added independent gambeson padding and mail layers under plate: all intact armor protection applies, only outermost intact protective armor wears from the unblocked raw hit, plate→mail→padding→head. Worn out armor stops protecting, worn shields stop blocking; the renewable guard barrier remains separate. Sword/spear (and locked greatsword) sharpness spends 2% only on a successful swing, once across all targets, damage scales 50–100%, and Calm camp sharpening restores all carried edged weapons. Spear and greatsword remain animation-locked as before. Mace has structural durability rather than sharpness (1% per successful swing, full damage until unusable at zero). Armorer repairs worn armor, shields and mace for gold. Inverse equipped condition now determines 0–100% extra tattering; the former Visuals slider is a Studio preview only, with actual trail preview compositing. Full swept geometry, timing, knockback constants and torch/thrust artwork remain intact. Added per-item condition bar/tooltip, layered equipment slots, inventory refill and potion actions, spare torch quantity, oil and potion icons, and save migration. The new durability test passed 39 checks including real combat, paused equipment actions, automatic replacement via physics, layered damage, spent and restored lantern light, inverse tattering, multi-target one-wear behavior, camp sharpening, repair, and real save/reload. The 2,688-pose sword/contact audit, 3,456-pose tattering audit with inverse-condition live test and 249,480 monotonic samples, controls, game flow, expedition creation/resume and death recording, held torch, torch attack, player area light, and sustained/committed combat tests passed headlessly. No full GPU gameplay render was available.

Affected paths: abbey4/{equipment_data.gd,equipment.gd,abbey.gd,painting.gd,wardrobe.gd,travel_view.gd,item_icons.gd,tuning.gd,sprite_studio.gd,game_flow.gd}, abbey4/expedition/{expedition.gd,run_store.gd}, abbey4/tools/{durability_test.gd,durability_test.gd.uid,sword_trail_test.gd,sword_tattering_test.gd,stun.gd,expedition.gd,shield_mace_test.gd}, documentation/{equipment.md,combat.md,playable-demo.md,game-flow.md,update-log.md}.

## 2026-12-22T18:21:40+01:00

Corrected southward front shield depth: after the front striking arm, the head composes before the near shield and supporting arm, so the bowl, relief and half-texel heraldry cover the chin/helmet where they overlap. Far shields, other orientations and the existing strike-over-shield rule are preserved. The exhaustive native test covered 73,224 southward poses across six head types, all shields/weapons/hands/clips, with 8,352 intersecting poses and 28,992 correctly occluded head pixels. An independent comparison with the prior source found 75 corrected southern poses and 3,813 byte-identical body/material/crest poses. Extended the existing Extra slash tattering setting to the mace's original narrow head ribbon, with its exact head path and tail weathered by the same deterministic age-dependent grain. Capture unweathered traversed samples before filtering old ink so fresh movement (including skipped frames) preserves the previous hit geometry; the filtered mask handles only visible lingering contact. The shared physics consumer consumes fresh mace motion once, including the original inner knockback test, without converting mace damage into sword damage. Sword, torch, thrust and timing are preserved. The independent previous-source comparison matched 576 full mace motion masks exactly; the new 2,304-pose mace audit passed, with 189,520 retired old pixels, and live skipped-frame damage/expired-tail no-hit/one-hit checks passed. The existing 31,104-pose depth/timing, sword trail and slider, weapon layers, NW shield, torch flame and sparks, game flow and sustained combat regressions all passed headlessly. Updated actual native preview sheets; full GPU gameplay render not available.

Affected paths: abbey4/{wardrobe.gd,painting.gd,tuning.gd,tools/shield_mace_test.gd,tools/shield_mace_test.gd.uid}, documentation/{combat.md,south-shield-depth.png,mace-tatter-headings.png,sword-full-blade-headings.png,update-log.md}.

## 2026-12-22T17:54:53+01:00

Added the Extra slash tattering slider under Settings → Visuals, with a 0–100% readout in five-percentage-point increments. Zero exactly preserves the previous weathered claw. At +25%, +50%, +75%, and +100% the formerly solid leading band shrinks progressively; the moving leading steel remains solid at every value. Save/Reset defaults use the existing combat-tuning.json flow, legacy preferences default to zero, and each pose/cache key includes the quantized setting so even a held strike refreshes. The shared player rig receives the current option through the normal rendering path; Sprite Studio inherits it. Full physical sword motion, damage, push and timing are unchanged; lingering contact remains paired with the visual ink, with stronger weathering removing only older contacts. The new headless audit passed 249,480 monotonic samples and 3,456 pose variants, verified unchanged fresh swept steel and live menu readout, Save/reload, Reset and same-pose cache refresh; default native previews are byte-identical to the previous commit. The 2,688-pose sword/contact audit, game flow and 12 sustained combat chains/three committed attacks also passed. Added the actual native variant comparison.

Affected paths: abbey4/{tuning.gd,wardrobe.gd,painting.gd,tools/sword_tattering_test.gd,tools/sword_tattering_test.gd.uid}, documentation/{combat.md,sword-tatter-variants.png,update-log.md}.

## 2026-12-22T17:44:04+01:00

Strengthened the sword claw's V1-inspired tattered ink: larger staggered holes, overlapping diagonal cuts and deep edge notches break up the middle and older tail, while the newest 24% remains solid ivory. Native pixel pitch, taper, full fresh-steel motion, contact classification and damage/knockback are unchanged; retired ink continues to retire lingering contact. The deterministic retention audit now retains approximately 26%, 29%, 47%, 76%, 100%, 100% from oldest to newest (previously 54%, 57%, 75%, 93%, 100%, 100%). All 2,688 poses, 192 complete claw cases, 24,192 actual blade points, 816,280 body and 459,068 tip contacts, 153,860 retired pixels and live contact/knockback/wall tests passed; the sustained combat regression passed. Updated the actual native sprite previews.

Affected paths: abbey4/{wardrobe.gd,tools/sword_trail_test.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T17:29:11+01:00

Refined the V1-style claw with increasingly torn, patchy ink toward the older pointed tail. The youngest quarter just behind the moving blade is solid and uniformly ivory, with fixed bright body and tip tones. The receding arc has stable native-pixel clustered holes, short irregular grain cuts and darker aged pigment; these grow progressively without frame-random flicker. Each missing pigment pixel is also removed from the lingering contact classification. The current blade and the separate newly swept full-steel motion mask remain intact, preserving both damage regions, force, skipped-frame coverage and the existing taper and recovery. The sword audit passed 2,688 poses, 192 complete claw shapes, 24,192 actual full-bright blade points, 917,460 body and 548,280 tip contact pixels, and 124,496 retired pixels. Erosion sampling across 13,824 native coordinate/radial combinations retained approximately 54%, 57%, 75%, 93%, 100%, 100% from oldest to newest; the oldest contact cannot reappear merely through aging. Tests also confirmed skipped pose contact, no invisible late contact, wall occlusion, body/tip damage and force, and an actual late target on the still-visible arc. Weapon layer, controls, sustained/committed enemy combat, torch, NW shield, centered light, game-flow and 31,104-pose depth/timing regressions passed headlessly; native action/contact-sheet previews updated. No full GPU gameplay render was available.

Affected paths: abbey4/{wardrobe.gd,tools/sword_trail_test.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T17:13:23+01:00

Reprofiled the sword trail to match V1's clearly pointed claw instead of a filled sector: each retained blade sample grows from a single outer tip texel at the start of the arc to a flat full-length edge at its end, with the final 28% at full width. Kept the ivory outer lip and stepped shaded body, native pixel pitch, exact blade endpoints and recovery fade. The lingering hurtbox is clipped to exactly the same tapered afterimage; disappeared portions cannot hit late entrants. A separate transient full-steel motion mask covers newly traversed animation intervals (including skipped frames) exactly once before being consumed by the physics tick, so the cosmetic taper cannot create gaps in actual sword-body damage. Both body and tip retain their established damage, knockback and one-hit-per-swing precedence; mace, torch, thrust, shield depth and timing remain unchanged. The native sword audit passed 2,688 poses, 192 complete claw cases, 24,192 actual blade points, 987,168 body and 654,996 tip contact pixels, and 96,812 retired trailing pixels. Production contact probes verified full-steel skipped-frame damage once, no invisible late damage on the removed tail, wall occlusion and existing body/tip damage and force. The revised headless late-contact probe hit a target on the still-visible arc. Weapon layer, controls, sustained/committed combat, torch, NW shield, centered light and game-flow regressions passed, and the 31,104-pose depth/timing audit passed. Actual native previews updated; full GPU gameplay still unavailable on the cloud computer.

Affected paths: abbey4/{wardrobe.gd,painting.gd,abbey.gd,tools/sword_trail_test.gd,tools/slashes.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T16:56:26+01:00

Restored the whole sword's slashing contact, which had previously been reduced to a narrow strip at the tip, with two distinct native-resolution hurtboxes: crossguard-to-76% body (1 damage and 55% of standard slash push) and remaining steel tip (0.5 damage and 125% of slash push). A pending body contact supersedes a tip contact within the same physics tick; the existing swing ID prevents double hits and committed enemy motions, elite modifiers, clear-path checks, hit stun and rock overlaps still apply. The actual sword grip, crossguard, one-pixel steel taper and tip drive an exact native pixel-cell sweep from animation frames 3–9, with shared pose-path sampling and mirrored geometry. Clean V1-style ivory crescents now depict the complete body and bright tip areas, with ordered fine dithering and an aged wash that retracts its oldest 42% during recovery; any still-damaging contact remains visible. Cached canonical samples and a bounded frame cache avoid rerasterizing previously traversed steel. Mace retains its old narrow tip-slash trail; torch, independent flame, separate thrust triangle and timing remain unchanged. The exhaustive Godot headless sword audit passed 2,688 poses, 24,192 exact steel points, 1,577,760 body and 692,740 tip contact pixels, with visual support matching both classes. Real contact probes verified 1/0.5 damage, 90.75/206.25 world units/s push, outside and wall-occluded misses, one hit per swing and body precedence. The 31,104-pose depth/timing audit, 12 sustained hit chains and three committed enemy attacks, controls, weapon, torch, NW shield, centered light and game flow regressions passed. The graphical sword slash regression expectations now accept both valid damage classes; full GPU gameplay could not be run on the cloud computer. Inspect the native full-sweep and motion sheets alongside the combat guide.

Affected paths: abbey4/{abbey.gd,painting.gd,wardrobe.gd,tools/sword_trail_test.gd,tools/slashes.gd,tools/stun.gd}, documentation/{combat.md,sword-full-blade-headings.png,sword-full-blade-motion.png,update-log.md}.

## 2026-12-22T16:42:58+01:00

Restored identical configured timing for swords, maces and torches. Right-hand attacks with a left-hand shield now retain the older behind-shield layering in west and southwest views only; all other moving strike poses keep the local foreground priority. Retrieved the original `abbey4/art/iron_trails.png` and adapted its pale ivory edge, shaded inner wash and native engraving to the current modular sword contact mask. The visual pigment plane has exactly the same contact support as the unchanged CPU mask, including formerly faint contact flecks; the sword's recovery arc stays legible at a small alpha floor until contact ends. No change to mace or torch trails, damage, geometry, flame emission, or guard poses. Headless checks passed 31,104 poses, 9,393 shield-overlap cases, 219,113 resolved pixels and equal 36/29-tick slashes/thrusts with six held ticks. Sword trails passed 2,688 pose cases with 584,184 matching contact pixels, including 35,864 formerly dim pixels. Recovery visibility and existing controls, weapon, torch, NW shield, centered light and game-flow checks passed. Native previews inspected; full GPU gameplay rendering unavailable on the cloud computer.

Heraldry: removed the editable field rim from the simple and advanced native renderer and browser editor. The Outline/Charge ink setting colors only charge linework. Field and divided tinctures reach the existing shield silhouette, with actual shield material and intentional heraldic bordures retained. A compact, lossless edge correction derived from pattern vectors updates the 232 native pattern plates without changing the historical charge plates; fresh bakes produce the corrected geometry. Known old editable projects refresh in the studio on reopening; applying saves the corrected crest, while unrelated legacy PNGs remain valid. Tests passed 464 pattern/flip pairs, 263 unchanged charge cells, 2,439 ink pixels inside shield clearance, advanced bordure and legacy reopen, 495 historical compositions and pixel plates, 320 divided-surcoat poses, 80 projection poses and 19 browser tests.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,painting.gd,arms_composer.gd,arms_pixel_art.gd,arms_pixel_catalog.gd,heraldry_studio.gd,art/heraldry/pattern_edges.res,art/heraldry/README.md,tools/attack_depth_test.gd,tools/sword_trail_test.gd,tools/sword_trail_test.gd.uid,tools/bake_arms.gd,tools/bake_pattern_edges.gd,tools/bake_pattern_edges.gd.uid,tools/heraldry_outline_test.gd,tools/heraldry_outline_test.gd.uid}, heraldry-studio/{builder.js,studio.js,tools/game-catalog.cjs,tools/game-patterns.js,tests/studio.test.cjs}, documentation/{combat.md,character-creation.md,update-log.md}.

## 2026-12-22T16:17:20+01:00

Corrected attack-side shield occlusion in the native rig. During moving poses of any ground or aerial sword, mace or torch attack, the arm, fist and weapon now composite over the visible shield and supporting arm, without forcing a far shoulder over the chest or a blade over the head. The override is local to overlapping visible shield pixels; the matching material and half-native crest detail are cleared/replaced together. Idle, Walk, Guard, Jump and Fall retain the existing draw order. A torch used for striking now advances its body attack clock at 75% of the configured rate; swords and maces (including with a carried torch) retain the original rate. The input queue and hit-stun use the effective attack rate, while the independent flame animation, area lighting, contact mask, hit damage and fixed-tick pose hold are unchanged. The new headless depth audit passed 31,104 poses, 12,519 overlaps and 327,264 resolved pixels, across three weapons, three shield types, both hands, eight headings, all attack frames and additional clothing cases. At 60 Hz with six held ticks, sword/mace slashes and thrusts took 36/29 ticks; torch slashes and thrusts took 46/36. Existing torch, weapon layer, northwest shield, wardrobe, player lighting, controls and game flow regressions passed. Actual native before/after sprite previews inspected; full GPU gameplay rendering unavailable on the cloud computer.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,tools/attack_depth_test.gd,tools/attack_depth_test.gd.uid}, documentation/{combat.md,update-log.md}.

## 2026-12-22T14:39:38+00:00

Revisited the original area-light implementation in the Knightgame Main chat and commit f86930f20c448c7153458112553abf587046a24a. Restored its eight equal-weight visibility rays on a six-world-unit disk centered exactly on the player's continuous ground position, with the emitter 39 units high at the body center. The held-light binding now depends on equipment, never its sprite or wick; falloff, physical ray origin and material highlights no longer rotate or swing with the hand. All samples retain the shared power flicker and original normalized attenuation, without spatial translation. A second held emitter shares the body center while independent placed lights and world fixtures keep their locations. Native attack-specific torchheads trail short authored tongues through eight motion directions and six animation ticks (including mirrored/aerial variants), and replace only the visible white slash while retaining the combat contact mask. Every visible torch and lantern flame uses independent pigment-based emission, including wall-mounted torch flames, so physical light power/occlusion can no longer dim the flame. Metal, hands and ordinary armor remain unlit by this subtype. Existing world-space sparks and wall/collision occlusion are retained. The headless player-centered area regression passed 864 equipment/heading/pose cases and nine doorway sweep levels; torch attack regression passed 896 cases with 43,308 registered luminous pixels. Held flame/spark, weapon layers, wardrobe, northwest shield, passage-cap, expedition and game-flow checks also passed. Graphical held and wall flame emission-at-zero-brightness tests added; scripts parse, but a live GPU renderer was unavailable.

Affected paths: abbey4/{abbey.gd,painting.gd,lantern.gdshader,lantern_visibility.gdshaderinc,torch_flame.gd,wardrobe.gd,tools/player_area_light_test.gd,tools/player_area_light_test.gd.uid,tools/torch_attack_test.gd,tools/torch_attack_test.gd.uid,tools/held_torch_test.gd,tools/studio_combat.gd,tools/expedition_render.gd}, documentation/{lighting.md,combat.md,asset-pipeline.md,torch-attack-frames.png,update-log.md}.

## 2026-12-22T15:31:14+01:00

Reviewed the ideas against the guides, recent changelog entries and commit history. Updated implemented scopes, formatted their notes in muted grey and appended the full original Obsidian draft with trailing whitespace normalized.

Affected paths: documentation/ideas.md and documentation/update-log.md.

## 2026-12-22T14:24:47+00:00

Reauthored the shared 11×16 torch flame as six bright native-pixel cells at 14 FPS, maintaining the stable physical wick and light strength while the tips lean, fork and collapse. Both wall and carried flames emit occasional one-texel embers, with randomized birth/lifetime, slow upward drift, four-step cooling and independent expiry. Carried sparks retain both their own world position and birth ground plane when the player walks, turns or attacks; mounted particles follow the projected sconce and keep the host-wall clipping. Color and material remain registered, with no fractional or oversized texels, damage, or new dynamic lights. At thresholds, selectively cut away only adjacent wall-top caps with a world-aligned ordered native mask in both ink and material passes. This prevents the eightfold projection of a nearby unlit top plane from covering the passage; genuine wall faces, light-ray blockers, collisions and distant caps remain unchanged. The focused torch and passage tests pass, including static/moving spark comparisons, bright core and six unique frames, mirrored poses and 15 generated openings from three seeds; existing weapon layering (zero drift), wardrobe (688 poses), northwest shield (160 poses), game flow and expedition integration checks also pass. Graphical renderer unavailable for live pixel verification.

Affected paths: abbey4/{art/wall_torch_flame.png,art/torch_sparks.png,art/torch_sparks.png.import,torch_flame.gd,wardrobe.gd,painting.gd,travel_view.gd,expedition/floor.gd,ink.gdshader,tools/held_torch_test.gd,tools/expedition_render.gd,tools/passage_cap_test.gd,tools/passage_cap_test.gd.uid}, documentation/{asset-pipeline.md,combat.md,lighting.md,held-torch-frames.png,update-log.md}.

## 2026-12-22T15:12:39+01:00

Separated implemented Abbey4 features from outstanding ideas in the design backlog. Split partial features into their existing behavior and remaining work.

Affected paths: documentation/ideas.md and documentation/update-log.md.

## 2026-12-22T14:08:03.358Z

Refined the northwest heater view in the live wardrobe: both hands move the complete shield and connected grip five native pixels screen-left; the far anatomical right elbow is tucked behind opaque chest pixels in normal and Guard views. Isolated the adjusted NW cache variants so mirrored northeast poses cannot reuse them. Unified mounted and handheld torches around the existing three 11×16 wall-flame cells and 12 FPS clock, preserving native pixel pitch, occlusion, grip/wick placement, the stable attack emitter, and companion material data. Extended the admin R randomizer to roll an editable, rendered heraldic crest as well as existing gear/face choices; hair, beard, tunic, gambeson and plate dyes now sample the exact finite Sprite Studio swatches. Expedition roll checkpoints save the crest in the profile and inventory together, with rollback on failure; arena rolls remain session-local and ordinary Save & Equip preserves the current crest. Reviewed all 25 documentation guides; added focused regression scripts and visuals. Twelve Godot headless regression scripts passed, including 160 northwest poses plus mirrored cache isolation, 3-frame exact native torch samples and stable wick tests, 64 palette rolls and live R/save/reload checks in both demos, 688 wardrobe pose/occlusion cases, zero shield gaps/torch drift/detached weapon tips, all 495 heraldry plates, and existing game navigation and Studio save/reload. Rendered native rig contact sheets for review; full GPU lighting tests were not run.

Affected paths: abbey4/{abbey.gd,wardrobe.gd,painting.gd,torch_flame.gd,torch_flame.gd.uid,sprite_studio.gd,travel_view.gd,expedition/expedition.gd,expedition/floor.gd,tools/shield_views.gd,tools/northwest_shield_test.gd,tools/northwest_shield_test.gd.uid,tools/held_torch_test.gd,tools/held_torch_test.gd.uid,tools/randomizer_test.gd,tools/randomizer_test.gd.uid}, documentation/{game-flow.md,asset-pipeline.md,lighting.md,combat.md,equipment.md,northwest-shield-views.png,held-torch-frames.png,admin-randomizer.png,update-log.md}.

## 2026-12-22T15:07:39+01:00

Organized the Lord’s Will ideas into thematic sections and marked implemented Abbey4 features. Kept partial features and open design decisions visible alongside the completed work.

Affected paths: documentation/ideas.md, documentation/README.md and documentation/update-log.md.

## 2026-12-22T13:51:54.483Z

Refined the non-blocking right-hand west-facing heater carry: shifted the shield and connected grip two native pixels toward screen-right, then placed the lined bowl behind the chest so the torso partially obscures it. Blocking west, southwest, other directions and falling poses retain their previous placement/depth. Compared 1,232 unaffected Idle/Walk and all Guard poses before and after; their pigment, relief and crest-detail digests are byte-identical. Verified the resting west bowl is partly visible and partly occluded, both heater materials, manual raise suppression, existing shield views, crest projection, divided surcoats and all wardrobe checks. Updated the four-pose visual reference.

Affected paths: abbey4/{wardrobe.gd,tools/right_shield_test.gd,art/heraldry/README.md}, documentation/{asset-pipeline.md,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:47:22.393Z

Removed the overhead heater-shield equipment variant and its misleading preview. The actual blocking action is the existing Guard clip (also AirGuard), not the manual Sprite Studio arm-raise flag. The manual flag no longer moves either metal or wooden heater overhead; the special raised-west grip override was removed and the west painted face is selected only by actual Guard. All other equipment retains its manual raise behavior. Audited 768 Idle/Guard poses across both hands, both heaters, coat/plate and all eight headings before and after: pigment, material relief and crest detail digests were identical. Right-hand rim/face, 64 manual-raise comparisons, crossbar, general shield views, wardrobe, divided surcoat and studio save/reload regressions passed. Corrected the preview to show only Idle and Guard poses.

Affected paths: abbey4/{wardrobe.gd,tools/right_shield_test.gd,tools/heraldry_projection_test.gd,art/heraldry/README.md}, documentation/{asset-pipeline.md,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:36:33.483Z

Fixed detached red crossbar pixels on miniature shield and cloth crests. The reported Latin cross on a divided argent/sable shield reproduced 12 continuity failures: rounding the parent pixel position and replaying an entire source row pair caused non-monotonic sampling, while resizing the cloth UV radius from row to row broke narrow diagonal-view charges. Independently sample each half-texel center with a fixed shield inset and stable breast/back radius. The native 128px artwork, charge sizes, saved payloads, and pigment reductions remain unchanged. Also made the right-hand southwest/west heater torso-side rim visible, exposing the west shield lining at rest and the painted face when guarding or raised; adjusted the raised west grip to clear the helmet. Tested both shield materials, surcoat and armor silhouettes, 24 targeted right-hand poses, 80 assembled crest poses, all existing shield views, 688 wardrobe pose/occlusion checks, 320 divided-surcoat pairs, all 495 native plates, and studio roll/save/reload. All seven regression scripts passed.

Affected paths: abbey4/{wardrobe.gd,tools/wardrobe.gd,tools/heraldry_projection_test.gd,tools/heraldry_projection_test.gd.uid,tools/right_shield_test.gd,tools/right_shield_test.gd.uid,art/heraldry/README.md}, documentation/{asset-pipeline.md,heraldry-projection-comparison.png,right-hand-shield-views.png,update-log.md}.

## 2026-12-22T13:17:24.013Z

Added full-length divided surcoat pigments for the straight Per pale and Per fess studio patterns. Vertical colors follow the knight's anatomical sides through all eight headings and mirrored equipment; horizontal colors carry from breast to hem. The existing field and charge remain editable, and a transparent charge-only overlay avoids repainting a rectangular field on the rotating torso. Original shield reduction, folds, armor, relief, and save payloads are unchanged; other patterns and advanced compositions retain their prior rendering. Verified 320 divided/solid pose pairs, legacy profile reconstruction, shield pigment equivalence, all 495 native plates, and the character creator save/reload bridge. Compared 288 existing non-divided poses before and after: pixel, relief, and crest-detail digests are byte-identical.

Affected paths: abbey4/{heraldry.gd,wardrobe.gd,tools/divided_surcoat_test.gd,tools/divided_surcoat_test.gd.uid,art/heraldry/README.md}, documentation/{heraldry-divided-surcoat.png,update-log.md}.

## 2026-12-22T13:08:53.921Z

Rebuilt the complete native Heraldry Studio catalog as 495 individual 128×128 pixel-art cells (232 patterns and 263 charges, including hidden legacy designs), with historic-reference-preserving contours, discrete engraved pigment ramps, directional relief and restrained Vermis-style wear. Added exact heater-shaped fitting with five-pixel clearance in both orientations, lossless paged atlases and an optional standalone PNG export. Wired the Godot editor and advanced composer into the new library while retaining editable tinctures, aliases and source credits; new saves include a separate clean pigment image for readable miniature shield/surcoat rendering, and legacy saved PNGs remain compatible. Validated every native plate, all 495 advanced reference compositions, and the character creator roll/edit/save/reload/cancel flow, including on the latest World Map V4 integration. Corrected repeated-charge arrangements, notably the three lions of England and the three boar heads: compose the complete group before fitting, then scale it uniformly into the tapered heater with five-native-pixel clearance; checked all three figures stay distinct and visible and reran all 495 reference renders.

Affected paths: abbey4/{arms_pixel_art.gd,arms_pixel_catalog.gd,arms_composer.gd,heraldry.gd,heraldry_studio.gd,art/heraldry/,tools/bake_pixel_arms.gd,tools/heraldry_pixel_test.gd,tools/arms_composition_test.gd,tools/studio_bridge.gd}, corresponding Godot UID metadata, heraldry-studio/README.md, documentation/{heraldry-pixel-preview.png,heraldry-knight-preview.png,heraldry-group-fit.png,update-log.md}.

## 2026-12-22T14:06:14.753+01:00

Integrated the V4 region into Game Demo. Added native-scale materials, biome and route fields, open water beyond the territory, directional bridge decks, grounded collision, camera zoom, castle and monastery travel, old save migration and a Navigation map editor with persistent decorative placements. Ran the reference renderer, asset validator, Godot graphical and headless region checks and game flow and expedition regressions.

Affected paths: abbey4/{art/world_map,world_ground.gdshader,world_region.gd,world_view.gd,travel_view.gd,tuning.gd,expedition/expedition.gd,tools/world_v4.gd}, Godot import and UID metadata, asset_sources/world_map/bake_fields.py, documentation/{game-flow.md,world-map.md,world-map-assembly.md,update-log.md}.

## 2026-12-22T13:48:34.456+01:00

Refined the central World Map town: re-exported its original castle artwork at 33×36 native pixels, added a 21×28 Gothic cathedral, doubled the compact two-story house count to 37, and paved the interior with a native cobblestone material derived from the road palette. Added 16 independently drawn directional bridge sprites (eight headings per family), and changed all 38 crossing records to select the closest heading and native module positions without rotating bridge art. Retained the pruned waterways and prior monastery/settlements. Verified all 147 detected wet road centerline pixels are covered, town lot footprints don't overlap, and wall/gate geometry remains continuous. Updated the visual reference and Godot handoff; no gameplay integration yet.

Affected paths: abbey4/art/world_map/{props,materials,repeat_tiles,map.json,manifest.json,README.md}, asset_sources/world_map/{refine_town.py,render_region.py,validate_world_map.py,README.md}, documentation/{world-map.md,world-map-assembly.md,world-map-overview.png,update-log.md}.

## 2026-12-22T13:36:44.506+01:00

Added the editable Łódzkie-inspired World Map art/data pack and offline reproducible assembly tools. Pruned minor waterways, added native miniature castle, town walls, towers, gatehouses, two-story timber house, ruined monastery, three ruins props, stone and plank bridge sprites. Replaced the central village with a fortified town (18 houses, five gates), replaced the southeast village with monastery ruins, upgraded one house per remaining village, and populated all 38 road-water crossings with bridge modules. The indexed terrain, territory and water masks, route/POI/bridge records, reusable native materials, props, preview, source attribution and Godot integration handoff are included. Validated the reviewed map against its offline renderer, all wet road centerline pixels against bridge footprints and town enclosure continuity. No Godot integration or gameplay change yet.

Affected paths: abbey4/art/world_map/, asset_sources/world_map/, documentation/world-map.md, documentation/world-map-assembly.md, documentation/world-map-overview.png and documentation/update-log.md.

## 2026-12-22T12:45:17.898+01:00

Added the second pack of natural broadleaf tree sprites: oak, linden, horse chestnut, beech and hornbeam. These transparent PNGs use the same native pixel pitch as pack 01, with 92–96-pixel silhouettes, straighter trunks and no fungi. Artwork is not yet wired into runtime scenes.

Affected paths: abbey4/art/trees/pack_02/ and documentation/update-log.md.

## 2026-12-22T12:37:32.363+01:00

Added the first pack of five native-scale transparent tree sprites: ancient oak, fir, dead ash, swamp willow and birch. Visible silhouettes are 96–98 native pixels high, approximately 2.6 times the knight's 37-pixel idle sprite; artwork is not yet wired into runtime scenes.

Affected paths: abbey4/art/trees/pack_01/ and documentation/update-log.md.

## 2026-12-21T13:44:15+01:00

Corrected the mirrored southwest shield position and rim depth in `abbey4/wardrobe.gd`. Added right-arm metal and wooden shield checks to `abbey4/tools/shield_views.gd`.

## 2026-12-21T13:42:53+01:00

Restored the circular range marker in `abbey4/overlay.gd` and `documentation/combat.md`. Brought the southwest shield rim across the torso and added a contrasting steel edge in `abbey4/{iron_rig,wardrobe}.gd`.

## 2026-12-21T23:11:48+01:00

Restored the right-hand southwest carry offset and narrowed the east profile in `abbey4/wardrobe.gd`. Removed Compose and References from `abbey4/heraldry_studio.gd`, retaining saved artwork. Moved the cycle picker into Admin Commands and renamed Save and quit in `abbey4/tuning.gd` and `abbey4/expedition/expedition.gd`. Updated `abbey4/tools/{shield_views,arms_composition_test,studio_bridge,expedition}.gd` and `documentation/{game-flow,playable-demo}.md`.

## 2026-12-21T13:39:11+01:00

Reposed rear shield carries, the northwest shoulder, north guard, southwest rim and unarmed hands in `abbey4/{iron_rig,wardrobe}.gd`. Replaced the round HUD portrait and range marker with crest shields in `abbey4/{overlay,heraldry}.gd`. Separated the head and arms previews, added dice and moved the save action in `abbey4/{character_creator,heraldry_studio}.gd`. Added stationary menu texture, dithering and pigment bleed in `abbey4/{game_flow,screen_display,abbey}.gd` and `abbey4/tube_pass.gdshaderinc`. Updated `abbey4/tools/{shield_views,studio_bridge}.gd` and `documentation/{character-creation,combat}.md`.

## 2026-12-21T13:19:44+01:00

Adjusted the carrying arm and grip in `abbey4/iron_rig.gd` and `abbey4/wardrobe.gd`. Projected the crest and rim together down to the shield point, exposed the leading edge in tilted views and drew the rear straps, hand and forearm. Added `abbey4/tools/shield_views.gd` to check the projection and render both hands across eight headings.

## 2026-12-21T13:14:13+01:00

Shortened profile rises, attached thrusts to the equipped weapon and unified enemy and rubble contact with the rendered mask. Extended the base stun allowance by 0.02 seconds before speed scaling for alternating hits. Updated `abbey4/{abbey,painting,iron_rig,wardrobe,masonry,expedition/floor}.gd`, `abbey4/lantern.gdshader` and the attack, controls and stun tests.

Replaced the in-game web host with the native Pattern, Charge and Colors editor. Added the shared VHS / CRT strength slider and projected double-resolution crest details on shields and both sides of the surcoat. Updated `abbey4/{heraldry,heraldry_studio,character_creator,tuning,screen_display,game_flow,equipment,travel_view,item_icons,sprite_studio}.gd`, the tube, zoom, crest and style shaders, `abbey4/arms_catalog.res`, `abbey4/tools/{bake_arms,heraldry,studio_bridge,weapon_layers}.gd`, `heraldry-studio/{tools/game-catalog.cjs,README.md,builder.js,index.html}` and the combat, character creation and asset pipeline documentation.

## 2026-12-21T12:41:30+01:00

Fixed gaps in south-facing shield poses and attack depth in `abbey4/iron_rig.gd` and `abbey4/wardrobe.gd`. Added weapon-tip trails and stable flickering torch emission with `abbey4/painting.gd` and `abbey4/lantern.gdshader`. Simplified arms selection and emphasized saving in `abbey4/character_creator.gd` and `abbey4/heraldry.gd`. Updated `abbey4/tools/{weapon_layers,attack_hold,heraldry}.gd` and `documentation/{combat,character-creation}.md`.

## 2026-12-20T21:20:47+01:00

Embedded the full local Heraldry Studio in Windows character creation with the shared font and tube shader, editable saved arms, live previews and separate crest and appearance rolls. Applied the field dye and projected artwork to the surcoat, shield, portraits and inventory. Both shield profiles now face outward. Clipped hair at headgear bands, made cowering preview-only and varied guard movement by shield.

Affected paths include abbey4/{character_creator,heraldry,heraldry_studio,wardrobe,sprite_studio,travel_view,equipment,equipment_data,item_icons,abbey,painting,overlay}.gd, abbey4/expedition/expedition.gd, abbey4/tools/{heraldry,studio_bridge,studio_combat,studio_save,wardrobe}.gd, heraldry-studio/{game,index.html,builder.js,README.md} and documentation/{character-creation,asset-pipeline,equipment,combat,update-log}.md.

## 2026-12-20T15:57:33+01:00

Connected the bare torso and hips across walking poses, retained visible hair under caps and nasal helms, trimmed diagonal beards and placed sleeve seams under surcoats. Restored the aiming cursor and kept the range circle visible at walls.

Affected paths include abbey4/wardrobe.gd, abbey4/overlay.gd, abbey4/tools/wardrobe.gd, abbey4/tools/expedition_render.gd and documentation/update-log.md.

## 2026-12-20T15:41:53+01:00

Added run-local Save & Equip, mirrored combat, high guards, torch strikes, wearable shading, pose-based lighting, admin tools and regression coverage. Locked long weapons for revision.

Affected paths include abbey4/wardrobe.gd, abbey4/sprite_studio.gd, abbey4/abbey.gd, abbey4/painting.gd, abbey4/equipment_data.gd, abbey4/expedition/{expedition,floor,run_store}.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/tuning.gd, abbey4/tools/{wardrobe,studio_combat,studio_save,expedition_render}.gd and documentation/{asset-pipeline,equipment,game-flow,update-log}.md.

## 2026-12-20T11:37:57+01:00

Added eight-direction rendering, a shared knight rig, modular equipment sheets and Sprite Studio. Extended inventory, armorer stock and old save loading.

Affected paths include abbey4/iron_rig.gd, abbey4/wardrobe.gd, abbey4/sprite_studio.gd, abbey4/painting.gd, abbey4/abbey.gd, abbey4/overlay.gd, abbey4/equipment*.gd, abbey4/expedition/run_store.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/tools/{iron,bake_penitent,wardrobe}.gd, documentation/asset-pipeline.md and documentation/update-log.md.

## 2026-12-20T11:15:07+01:00

Added a Style tab for Dungeon Demo with ten reference-inspired treatments and Default. Each treatment combines surface shading, a themed HUD and combat cues. Added frozen-frame comparisons, launcher tests and a labeled preview sheet.

Affected paths include abbey4/abbey.gd, abbey4/tuning.gd, abbey4/overlay.gd, abbey4/guard_mask.gdshader, abbey4/styles/, abbey4/tools/styles.gd, abbey4/tools/game_flow.gd, documentation/game-flow.md, documentation/dungeon-styles.png and documentation/update-log.md.

## 2026-12-20T10:42:58+01:00

Removed the experimental walk and F6 toggle. Restored the original walk and placed the southeast shield rim in front of the far pauldron.

Affected paths include abbey4/art/iron*, abbey4/tools/iron.gd, abbey4/painting.gd, abbey4/expedition/floor.gd, abbey4/tools/expedition_render.gd, documentation/asset-pipeline.md and documentation/update-log.md.

## 2026-12-20T10:33:00+01:00

Added a distance fade to overhead passage stone, corrected boulder shadowing at contact and added an experimental eight-direction walk to Game Demo. F6 restores the original walk for comparison.

Affected paths include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/tools/iron.gd, abbey4/art/iron_walk*, abbey4/tools/expedition_render.gd, documentation/asset-pipeline.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-20T00:45:49+01:00

Removed the distance-dependent cut plane above passages. Walls and lintels now share a fixed-height prism projection, including the dark top surface and foreground occlusion. Added close-approach height checks.

Affected paths include abbey4/wall_projection.gdshaderinc, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T23:50:08+01:00

Replaced curved doorway arches with flat lintels and continuous brickwork above the rectangular openings. Added depth checks across both jambs.

Affected paths include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/wall_projection.gdshaderinc, abbey4/lantern.gdshader, abbey4/guard_mask.gdshader, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T23:44:05+01:00

Added projected stone arches at generated doorways, ten pixels of extra clearance on northward approaches, matching exit routing and half-opacity guard overlap on masonry.

Affected files include abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/guard_mask.gdshader, abbey4/overlay.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T22:13:45+01:00

Removed the retired `abbey3d` and Godot 3 projects, obsolete handovers, generated previews, logs and Python caches. Preserved editable models in `asset_sources` and redirected the Penitent bake to its retained source. Archived the 2,934 saint images in `saints/saint_images.zip` and verified their contents before removing the extracted files.

Affected paths include `.gitignore`, `README.md`, `abbey3d`, the old root project files, `asset_sources`, `abbey4/tools/bake_penitent.gd`, `saints`, `insp` and the asset and contributor guides.

## 2026-12-19T22:10:47+01:00

Fixed false self-shadowing on long exposed wall faces. Moved near-wall candles and braziers to ground-sorted sprites and preserved fixture save IDs. Added four-direction shadow and placement checks.

Affected files include abbey4/lantern_visibility.gdshaderinc, abbey4/expedition/floor.gd, abbey4/expedition/layout.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-19T22:02:48+01:00

Projected mounted torch and candle bodies onto the masonry and attached their flames to the projected wicks. Added a normalized ring of lantern samples, softened threshold shadows, extended player clearance and restored horizontal foreground walls over the knight. Added movement, lighting and occlusion regression checks.

Affected files include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/wall_projection.gdshaderinc, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T21:43:01+01:00

Registered expedition weathering, brick relief and mounted lights to the projected wall. Filtered compressed courses on the native grid, adjusted the camera angle and moved contact shadows below the masonry. Added motion and lighting checks.

Affected files include abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/wall_projection.gdshaderinc, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T16:51:32+01:00

Replaced expedition wall fades with player-centered perspective using the existing masonry. Anchored shadow rays during flicker and checked wall depth, gates and visible fixtures.

Affected files in abbey4 include abbey.gd, expedition/floor.gd, painting.gd, masonry.gd, overlay.gd, ink.gdshader, wall_projection.gdshaderinc, lantern.gdshader, zoom.gdshader, tools/expedition.gd and tools/expedition_render.gd. Updated documentation/lighting.md, documentation/dungeon.md and documentation/update-log.md.

## 2026-12-19T16:22:36+01:00

Changed expedition wall cutaways to blend smoothly between full opacity and 25% opacity. The renderer lights the revealed scene independently and keeps the wall footprint solid. Added renderer checks for the blend and both fade directions.

Affected paths include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/zoom.gdshader, abbey4/tools/expedition_render.gd, abbey4/tools/lighting.gd, documentation/lighting.md, documentation/dungeon.md and documentation/update-log.md.

## 2026-12-19T15:48:19+01:00

Removed headless demo checks from the normal Play.cmd startup path. Resource import now proceeds directly to the game. Kept launch and game-flow checks in verification and CI.

Affected paths: abbey4/Play.ps1, README.md, documentation/game-flow.md and documentation/update-log.md.

## 2026-12-19T15:18:45+01:00

Separated expedition cutaways from physical shadow blocking. Removed buried wall projections and false side highlights, added optional height-limited light openings, and moved combat indicators onto the shared world pixel grid. The compact weak guard uses one mask for contact and drawing. Checked generated layouts, GPU visibility, fades, guard alignment and zoom.

Affected paths include abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/painting.gd, abbey4/overlay.gd, abbey4/guard_mask.gdshader, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/aesthetics.md, documentation/combat.md, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T15:05:32+01:00

Fixed Windows launch discovery and added resource-import and demo startup checks. Added a root Play shortcut and a Windows clean-checkout workflow. Archived the legacy Godot 3 configuration to prevent accidental conversion, excluded research folders from Godot imports, and removed generated caches from Git tracking. Added Abbey4 resource IDs and documented the launch process.

Affected paths: .gitignore, .github/workflows/abbey4-check.yml, Play.cmd, abbey4/Play.cmd, abbey4/Play.ps1, abbey4/tools/launch_check.gd, abbey4/**/*.uid, .import/, abbey3d/.godot/, abbey4/.godot/, project.godot3, saints/.gdignore, insp/.gdignore, README.md, documentation/game-flow.md and documentation/update-log.md.

## 2026-12-19T08:16:56+01:00

Stopped highlights at internal wall joints. Short wall runs now fade together, and wall torches and flames draw with their host wall. Added renderer checks for shared edges, foreground torches and doorway cutaways.

Affected paths: abbey4/expedition/floor.gd, abbey4/lantern.gdshader, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:10:38+01:00

Fixed a narrow black strip at the end of a wall by checking lantern reach across its projected height. Added a renderer regression for three lateral positions with the wall base outside the dim lantern's reach.

Affected paths: abbey4/expedition/floor.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:04:36+01:00

Restored dark, solid horizontal and vertical wall bases during cutaways. Kept the thin collision highlights and added renderer checks across both wall footprints.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-19T08:00:52+01:00

Made directly lit wall sections clear completely, with synchronized fades for joined projections, gates, torches, flames and carried-light shadows. Added short transitions for the sword and both guard indicators. The sword ring hides during attacks, guards and obstructed strikes. Expanded Godot checks for wall coverage, shadow release, mounted fixtures and reticle transitions.

Affected paths: abbey4/abbey.gd, abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/combat.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T21:06:26+01:00

Localized the wall fade to nearby visible masonry, synchronized adjoining vertical projections and mounted torches, and added a sword-equipped aiming ring at regular slash reach. Added rendering checks for local fades, joins and weapon removal.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/combat.md, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:55:58+01:00

Cleared projected horizontal walls from the north and added a half-second southbound fade. Trimmed vertical doorway caps and extended joined rims up adjoining faces. Replaced masonry relief behind gates, centered candle pools on their flames and kept burning fixtures luminous at a distance. Added timing and rendering regression checks.

Affected paths: abbey4/expedition/floor.gd, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/masonry.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:32:27+01:00

Corrected wall contact shadows and lantern falloff. Wall translucency follows the moving light and visibility. Added collision-aligned horizontal and vertical highlights that stop at openings. Added renderer checks for wall contact and doorway lighting.

Affected paths: abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/lantern_visibility.gdshaderinc, abbey4/masonry.gd, abbey4/painting.gd, abbey4/tools/expedition_render.gd, documentation/lighting.md and documentation/update-log.md.

## 2026-12-18T20:19:11+01:00

Refined expedition wall and candle rendering. Aligned lantern falloff across wall feet, added a light-responsive rim along vertical walls and joined corners, and hid fixtures behind occluding masonry. Raised wall torches and scaled walls and gates. Improved equipment dragging, persistent grid placement and immediate CRT-filtered tooltips. Verified the expedition, lighting, game-flow and renderer checks in Godot 4.8.

Affected paths: abbey4/abbey.gd, abbey4/art/, abbey4/.godot/imported/, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/expedition/, abbey4/guard_mask.gdshader, abbey4/ink.gdshader, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/dungeon.md, documentation/equipment.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T18:28:58+01:00

Smoothed expedition shadow edges and wall light transitions. Added fixture and chest sprites, readable proximity prompts, a narrower guard mask, and Admin tools for exit routing, ambient light and enemy silhouettes. Unlocked equipment editing on Alert floors and removed enemy wind-up color flashes.

Affected paths: abbey4/abbey.gd, abbey4/art/, abbey4/equipment.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/tools/expedition*.gd, abbey4/tuning.gd, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T18:03:20+01:00

Kept CRT coordinates fixed through pause, corrected close-range wall lighting, and made the expedition torch equipable in either hand. A held torch restores the original light, ignites fixtures and enables one small guard block with a sword. Nearby descent gates take priority over other interactions, including on Alert floors.

Affected paths: abbey4/abbey.gd, abbey4/equipment*.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/overlay.gd, abbey4/painting.gd, abbey4/screen_display.gd, abbey4/*tube*.gdshader*, abbey4/tools/expedition*.gd, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T17:23:40+01:00

Separated the curated Dungeon Demo from the saved Game Demo at startup. Added same-run Navigation teleports and a shared CRT compositor for the launcher, menus and HUD. Included the playtest fixes for character creation, travel, shop and Alert inventory, local wall fades, generated gates, and persistent light fixtures.

Affected paths: README.md, abbey4/abbey.gd, abbey4/character_creator.gd, abbey4/equipment.gd, abbey4/expedition/, abbey4/game_flow.gd, abbey4/ink.gdshader, abbey4/interface_font.tres, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/screen_display.gd, abbey4/screen_tube.gdshader, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, abbey4/tools/game_flow.gd, abbey4/travel_view.gd, abbey4/tube.gdshader, abbey4/tube_pass.gdshaderinc, abbey4/tuning.gd, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md and documentation/update-log.md.

## 2026-12-18T15:14:42+01:00

Added Playable Demo, a separate four-floor procedural expedition with town supplies, camp, anchors, resumable slots and a Codex. Reused the Abbey4 renderer and combat systems with validated floor footprints. Added headless generation and expedition tests, restart coverage and renderer checks alongside the original arena regressions.

Affected paths: README.md, abbey4/expedition/, abbey4/abbey.gd, abbey4/game_flow.gd, abbey4/lantern.gdshader, abbey4/masonry.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/paving.gd, abbey4/travel_view.gd, abbey4/tuning.gd, abbey4/tools/expedition.gd, abbey4/tools/expedition_render.gd, documentation/README.md, documentation/dungeon.md, documentation/enemies.md, documentation/equipment.md, documentation/game-flow.md, documentation/lighting.md, documentation/playable-demo.md, documentation/update-log.md and documentation/world-map.md.

## 2026-12-18T11:38:14+01:00

Stabilized menu height, revised the character identity controls, and expanded the scrolling world map. Reworked equipment grids, item icons and hover details. Kept attack hit detection active while slash and stab trails fade, with regression checks for late contacts.

Affected paths: abbey4/abbey.gd, abbey4/painting.gd, abbey4/tuning.gd, abbey4/character_creator.gd, abbey4/equipment.gd, abbey4/equipment_data.gd, abbey4/travel_view.gd, abbey4/tools/game_flow.gd, abbey4/tools/slashes.gd, documentation/combat.md, documentation/equipment.md, documentation/world-map.md, documentation/update-log.md.

## 2026-12-18T11:12:17+01:00

Added the Abbey4 startup and pause flow, categorized settings, demo navigation and limitless dungeon waves. Added session equipment, kill gold, a Godot character creator, world and town prototypes, and an armorer that delivers purchases to the backpack. Added a game flow regression check and updated the controls test to wait for configured attack recovery.

Affected paths include README.md, abbey4/project.godot, abbey4/game_flow.gd, abbey4/game_flow.tscn, abbey4/tuning.gd, abbey4/abbey.gd, abbey4/overlay.gd, abbey4/painting.gd, abbey4/equipment*.gd, abbey4/character_creator.gd, abbey4/data/character_creator.json, abbey4/travel_view.gd, abbey4/tools/controls.gd, abbey4/tools/game_flow.gd, generate_character_creator_data.py and the related guides under documentation/.

## 2026-12-18T10:33:10+01:00

Expanded all ten inspiration studies with rendering observations, interface details, linked frame studies and source notes. Replaced the short aesthetic summaries with a reference index. Added implementation and review checklists to the system guides.

Affected paths: documentation/README.md, documentation/aesthetics.md, documentation/references/, documentation/asset-pipeline.md, documentation/character-creation.md, documentation/combat.md, documentation/dungeon.md, documentation/enemies.md, documentation/lighting.md, documentation/update-log.md.

## 2026-12-18T10:23:41+01:00

Expanded the Vermis direction with tonal reduction, palette, lighting, signal damage, surface decay, composition and interface guidance.

Affected paths: documentation/aesthetics.md, documentation/update-log.md.

## 2026-12-18T10:00:00+01:00

Initial system documentation and repository guide.

Affected paths: README.md, documentation/, insp/game-references/, insp/planning-visuals/.
