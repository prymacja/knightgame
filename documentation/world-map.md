# World map, town and shop

In **Game Demo**, start or resume an expedition. Leave town at the Town Map gate or choose **Escape → Navigation → World Map**. Travel with WASD or the arrows. The wheel changes the entire view between 1×, 2× and 3×. F3 toggles help. The view follows the knight on both axes.

| Location | Action |
| --- | --- |
| Central castle (568, 533 native) | Cross any of the five wall gates and approach the keep. Confirm **Town Gate** to open Town Map. Leaving town places the knight east of the keep. |
| Ruined monastery (940, 853 native) | Follow the road southeast. Confirm **Monastery Gate** to enter floor one. Ascending from floor one returns to the crossroads at (940, 830). |
| Town Map | Visit the Armorer, Provisioner or Tavern. The town gate leads back to the region. |
| Armorer | Buy equipment with run gold. Back to Town returns to the same expedition. |

Press Space or Enter near a destination, or click the building while in range. Escape cancels the confirmation. The wall gates themselves are physical openings. The two travel prompts belong to the castle and ruin. Saving on the region preserves the knight's position. A save from the previous strip map resumes at the nearer of its two destinations, based on the old east-west coordinate.

## Map editor

Choose **Escape → Navigation → Map editor** during a run. The current stage pauses. Pan with WASD or arrows, zoom with the wheel, select a prop and click dry, unoccupied ground. The translucent preview follows the mouse. **Undo last placement** works across sessions. **Done** or Escape returns to the same stage.

Placements are decorative, including any extra buildings. They do not create gates, change collision or alter the supplied map. All runs on this installation share the local additions in `user://world-map-props.json`. Each entry records the kind and native ground or center position. Original props, bridge crossings and gameplay destinations remain in [map.json](../abbey4/art/world_map/map.json).

## Implementation and checks

[World view](../abbey4/world_view.gd) extends [travel](../abbey4/travel_view.gd) for the existing knight, controls and confirmations. [Region](../abbey4/world_region.gd) builds independent wall, lot and bridge footprints. The [ground shader](../abbey4/world_ground.gdshader) combines world-anchored materials with compiled numerical fields. See [assembly and rebuild instructions](world-map-assembly.md) and the [geography license](../abbey4/art/world_map/MAP_LICENSE.md).

Run Godot 4.8 from the repository root with `--path abbey4 --fixed-fps 60 --script res://tools/world_v4.gd` after import. A graphical run also checks native pixel pitch and open water. Append `-- <existing-output-directory>` to save views and collision masks. [Game flow](game-flow.md), [equipment](equipment.md) and [expedition](playable-demo.md) describe the surrounding systems.


### Local settlement inhabitants

The Town and every Village interior now reroll twenty wandering Pale-skinned residents whenever entered, with three additional armed, heraldic knights in Town only. Common men always wear naturally dyed tunics and evenly sample a bare head, leather cap, raised cowl or lowered cowl. Common women wear naturally dyed dresses, independently sample an apron half the time, and use bare head / lowered cowl / raised white cowl with matching natural-dye veil at 50/25/25%. Every settlement contains one bareheaded cassocked priest, one monk with matching habit/cowl (raised or lowered), one nun with habit/apron/white raised cowl/matching veil, and two elderly residents whose hair is sampled from male and female hairstyle families equally. Knight weapons, armor and temporary crests reroll while tunics are guaranteed.

`settlement_population.gd` owns local RNG, idle/walk paths, conservative obstacle avoidance, native rig pose caches, and the frame build budget. Local people have projected elliptical collision footprints centered at their actual feet, with slightly smaller footprints for elders and larger ones for knights. Walking into a resident physically pushes them along the contact normal, and adjacent people can be pushed as a bounded chain. Shoves respect the local scenery and boundaries, animate a short walking step, and then resume ordinary wandering. The knight can slide around a blocked resident or retreat; a failed multi-person shove never partially moves anyone. The population cannot alter supplies, inventory, saves, world layouts or rewards. Initial residents are dispersed across open areas; feet stay outside building and marker footprints, and drawing orders scenery/actors by ground position. Native crops preserve each rig's real anchor and two-world-unit pixel pitch (knight heraldry retains native half-texel detail). An interleaved two-build/one expensive raster budget avoids simultaneous cold cache rebuilds; the retained idle/walk frames and role-level diagnostic samples are bounded. The overland World Map, shops and isolated Sprite Studio Test do not spawn inhabitants. `tools/settlement_population_test.gd` checks 2,400 weighted samples per role, actual entry counts, appearance constraints, native crops, obstacle avoidance, frame budgets, rerolls and exact run/inventory isolation, and captures real rendered Town/Village frames when run with a display. `tools/settlement_contact_test.gd` exercises real walking input in both local settlement views, chain pushing, projected-foot contact, blocked/scenery sliding, escape from an overlap, bounded movement over long frames, and a dense crowd stress test. It also confirms that the overland World Map remains unaffected.
### Shared outdoor day/night grade

World, Town and Village maps use the same persisted campaign clock and photographic grade from outdoor_light.gd. Dawn starts at 04:30, muted morning light blends into neutral clear daytime by 08:00, the sunset warms from 16:00 to 17:00, and dim deep blue night returns by 19:00. Both hue and opacity smoothly interpolate between anchors. The terrain, scenery, actors and contact shadows grade together, while the date/hour, labels, pointer and action hints remain unchanged. The map editor and standalone tests without a campaign clock retain their authored pigments. Actual world_daynight_test.gd checks 17 headless cases and 23 graphical cases, including all three map types and exact night save reload.

Field camp uses the same calendar hue and brightness grade, with the established equal blend of the legacy brush-pattern grass and exact combat terrain pigment. Local hearth heat progressively reveals warmer terrain, campsite props, actors and cauldron; luminous flame frames remain unchanged. The frozen camp clock, not the animation timer, determines the sky; when an action advances the calendar, the ground and seated-actor cache rebuild once while the flame cadence continues. The actual field camp regression checks whole-hour text, cache replacement and color at noon, sunset and midnight, with native ground blend and cached animation separately tested by surface_travel_test.gd. Final world_daynight_test.gd: 20 headless and 26 graphical checks, zero failures.
