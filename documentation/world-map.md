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
