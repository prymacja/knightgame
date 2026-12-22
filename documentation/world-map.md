# World map, town and shop

The [Playable Demo](playable-demo.md) reuses the fixed map shapes with a Monastery gate, Provisioner and Tavern. Its supplies and gold belong to the run. The developer maps still route to the original arena and prototype Armorer.

[travel_view.gd](../abbey4/travel_view.gd) presents the three travel views and emits destination requests. [game_flow.gd](../abbey4/game_flow.gd) owns navigation between views and passes the same in-session equipment model to the dungeon and shop.

| View | Interactions |
| --- | --- |
| World Map | Walk across the brown map. The dungeon entrance opens an **Embark?** confirmation and leads to Demo Dungeon. The town marker opens **Enter town?** and leads to Town Map. |
| Town Map | Walk across the gray map. The Armorer opens the shop, the apothecary and tavern display closed notices, and the gate returns to World Map. |
| Shop | The Armorer sells one Reinforced Helm, Reinforced Cuirass and Copper Ring per inventory. Purchases spend dungeon-earned gold and add the item to the backpack. **Back to Town** returns to the town. |

Use WASD or the arrow keys to walk. Press Enter or Space near a landmark, or click its marker. Confirm with the focused button or use the mouse. Escape dismisses an open prompt and otherwise opens the pause menu. Travel uses the knight's existing directional idle and walk frames. The map has no combat input.

The current maps are bounded surfaces with seeded, static texture marks. The viewport uses a 1280 × 720 reference space. The world extends across 2880 units and scrolls horizontally as the knight travels east from town toward the dungeon entrance. Each landmark has a map position, label, prompt and destination. An empty destination shows a closed notice. Reopening a map resets the knight to its starting position.

The shop reads stock and prices from [equipment_data.gd](../abbey4/equipment_data.gd). The shared model checks funds and ownership, deducts gold and updates the backpack together. The shop refreshes when the model emits changed. See [equipment](equipment.md) for slots and combat effects.

## Manual check

1. Select **World Map** at startup. Walk to each landmark, test the keyboard prompt, then click a marker and cancel it.
2. Confirm **Embark?** and defeat enemies for gold. Use pause settings navigation to open **Town Map**.
3. Check both closed buildings. Enter the Armorer and buy an affordable item. Return to town, open equipment with E and confirm that the purchased item is in the backpack.
4. Enter the Armorer again and check the new balance and the purchased item's **Owned** state. Confirm that the town gate returns to World Map.


## Editable regional map art prototype (not yet integrated)

The Łódzkie-inspired V3 World Map assembly is staged in [abbey4/art/world_map](../abbey4/art/world_map/README.md), with native material exemplars, pruned hydrography and indexed terrain masks, editable route/bridge/prop/POI data, miniature castle, town wall and tower sprites, two-story timber houses, ruined monastery and fragments, and stone/wood bridge modules. The 1200×1176-native-pixel region has its own separate extent (2400×2352 world units) and is not yet the active fixed travel map described above. See [the Godot implementation handoff](world-map-assembly.md) and [overview image](world-map-overview.png). The offline [reference generation tools](../asset_sources/world_map/README.md) reproduce it from the editable data; use them to compare the live Godot rendering, not as a flattened background. Source geography attribution and CC BY-SA 3.0 terms are recorded with the map.


### Town and bridge refinement (V4)

The central town now uses a 33×36 native-pixel keep, an intact 21×28 Gothic cathedral, 37 tightly packed timber-framed houses, and full world-space cobblestone paving inside the walls. Bridge records choose from eight separately drawn headings for each of the stone and wooden bridge families. Use the `sprite` field at native scale and zero rotation; the geometric `angle` is route metadata, not visual orientation. The handoff and overview are updated. The offline validation checks all 147 wet road centerline pixels against the heading-specific bridge footprints, all 38 crossing records, and non-overlapping town ground lots.
