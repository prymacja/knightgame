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
