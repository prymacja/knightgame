# Equipment

The [Playable Demo](playable-demo.md) uses the same inventory and armor rules with a separate saved loadout for each run. The expedition tracks food and fuel counts separately and displays them in the backpack. A purchased torch uses a regular backpack or hand slot.

Press **E** to open or close equipment in the Demo Dungeon, World Map, Town Map or shop. Drag items between the backpack, six body slots and the shared equipped accessory area. The preview uses the live wardrobe. Temporary icons in `item_icons.gd` render isolated gear with the selected dyes and heraldry. Supplies, the ring and locked weapons have dedicated pixel icons.

| Area | Purpose |
| --- | --- |
| Head | Helmet. Removing it increases incoming damage. |
| Chest | Chestplate. Removing it increases incoming damage. |
| Tunic and surcoat | Independent underlayer and outer garment. |
| Either hand | Sword, mace, shield, torch or lantern. A torch can attack when there is no other weapon. Only one shield can be equipped. |
| Equipped accessories | Shared area for rings and future accessories. |
| Backpack | Holds unequipped and purchased items. Equipping gear into an occupied body slot swaps compatible items or moves the replaced item into the first free backpack cell. |

The starting loadout contains a sword, a shield, a helmet and a chestplate. Those armor pieces preserve the demo's base damage. Removing the helmet raises damage to 120% of base, removing the chestplate raises it to 130%, and removing both raises it to 150%.

The functioning town shop sells a Reinforced Helm for 5 gold, a Reinforced Cuirass for 7 and a Copper Ring for 3. Reinforced armor lowers incoming damage below the original base when worn. The ring occupies the accessory area. Gold and items belong to the current session.

The body slots show larger square icons than the accessory and backpack grids. Dragging picks the icon up from its original cell and centers it under the cursor. An invalid drop returns it to that cell. Both grids keep the chosen squares and save gaps between items. Hover over an occupied cell to immediately see the item name, slot, effect, protection where applicable, price and resale value. The tooltip has an opaque background and shares the menu's CRT pass. Resale values are display-only and use half the listed price rounded down.

## Sprite Studio

Use **Escape → Navigation → Sprite Studio** in Game Demo. **Save & Equip** grants selected items at no gold cost, moves displaced gear into free backpack cells and saves the active run. Undo unsaved edits by returning to Navigation. Studio skin, hair, beard and dye choices persist independently of subsequent equipment swaps. The admin R randomizer samples the same basic cosmetic swatches as Sprite Studio and rolls a fresh editable crest. A normal Save & Equip still preserves the character's existing heraldry.

## Code ownership

- [equipment_data.gd](../abbey4/equipment_data.gd) owns item definitions, equipped locations, currency, shop stock and transaction validation. It emits `changed` after a successful purchase, equipment move or gold award.
- [equipment.gd](../abbey4/equipment.gd) presents the current inventory, implements drag and drop, and emits `closed` for the caller to handle.
- The game uses `can_attack()`, `can_guard()` and `damage_multiplier()` when resolving combat. The shop uses `shop_items()`, `owns()` and `buy()`. Add new items to the catalog and update the mechanical checks where warranted.

To check the system, unequip the sword and shield and attempt each action, then restore both items. Compare damage with the starting set and with each armor slot empty. Earn gold, buy an item, confirm it appears in the backpack, then replace the equipped piece and confirm the original piece returns to the backpack.
