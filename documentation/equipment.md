# Equipment

The [Playable Demo](playable-demo.md) uses the same inventory and armor rules with a separate saved loadout for each run. The expedition tracks rations, oil and potions as integer stacks in the backpack. The 21 collectible/material IDs are separate persistent stacks, each represented by one backpack cell. They are registered and spawnable placeholders, not yet usable consumables. The historic internal `fuel` key exclusively means lamp Oil; the UI has no generic fuel item. Torches have one active inventory entry and a count of full spares; they can be purchased repeatedly.

Press **E** to open or close equipment in the Demo Dungeon, World Map, Town Map or shop. Drag items between the backpack, eight body slots and the shared equipped accessory area. The preview uses the live wardrobe. The inventory uses [native 32×32 illustrations](item-icons.md) fitted to nearly the entire interface slot, independent of the current knight pose, dyes or heraldry. Backpack scrolling keeps every registered item accessible, even when the spawner grants the entire catalogue.

| Area | Purpose |
| --- | --- |
| Head | Helmet. Removing it increases incoming damage. |
| Chest | Outer cuirass/plate, or an available torso armor piece. |
| Padding and mail layer | Gambeson and mail can be worn underneath plate. All intact armor layers reduce incoming damage. |
| Tunic and surcoat | Independent underlayer and outer garment. Choose a heraldic surcoat or a plain single-color surcoat. |
| Either hand | Sword, spear, mace, plain or heraldic shield, torch or lantern. A single item or empty hands are valid; two occupied hands must be weapon + shield or weapon + handheld light, in either order. A torch can attack when there is no other weapon. A torch may be the improvised weapon alongside a shield. Dual weapons, shields and light sources remain refused; a hand-carried lantern is not a weapon. |
| Equipped accessories | Shared accessory area, including the wearable lantern. The lantern can move from a hand or backpack to an accessory slot, suspended above the head from a slightly forward-bent back-mounted iron post. It frees both hands. Mounting it automatically stows a carried torch without losing its condition or spares; dropping in the strip gutter selects a free accessory cell. |
| Backpack | Holds unequipped and purchased items. Equipping gear into an occupied body slot swaps compatible items or moves the replaced item into the first free backpack cell. |

The starting loadout contains a sword, a shield, a helmet and a chestplate. Those armor pieces preserve the demo's base damage. Removing the helmet raises damage to 120% of base, removing the chestplate raises it to 130%, and removing both raises it to 150%.

The functioning town shop sells a Reinforced Helm for 5 gold, a Reinforced Cuirass for 7. Reinforced armor lowers incoming damage below the original base when worn. The copper ring and locked greatsword are retired from shops, random loot and new grants; old saved instances and source art are retained. Gold and items belong to the current session. Damaged armor, shields and maces can be repaired at the Armorer; the price is 60% of the item price times missing condition, rounded up to at least one gold.

The body slots show larger square icons than the accessory and backpack grids; all use nearly their full available square with nearest filtering. Dragging picks the icon up from its original cell and centers it under the cursor. An invalid drop returns it to that cell. A replacement shield dropped on the opposite weapon arm may replace the existing shield instead, without displacing the weapon. Both grids keep the chosen squares and save gaps between items. They scroll when needed. Hand validation is transactional, including swaps/Studio grants, and old illegal pairs are stowed without losing distinct items or their condition. Hover over an occupied cell to immediately see the item name, count or slot, protection and condition where applicable, price and resale value. Descriptions and generic material labels are omitted. The tooltip has an opaque background and shares the menu's CRT pass. Resale values are display-only and use half the listed price rounded down.


New Game Demo runs start with a full torch and surcoat in the backpack in addition to the existing loadout. These gifts are granted once; loading an old run does not grant them again. Bonus chest and destructible equipment enters the usual inventory; duplicates of unique items convert to half-price gold.

The Clothing slot also supports the six new non-protective garments, including a cassock, three hoodless habit colors, bishop's vestments and tattered robes. The mitre is an independently equipped head item. A dedicated Hood layer supports raised/folded dyeable shoulder cowls independently of other clothing and supports coifs or helmets, but not leather caps. The original dyeable tunic remains. See [the garment construction and references](clothing.md).

## Equipment condition

Condition is tracked per unique gear ID, persists through slot changes, and is saved with each expedition. Older saves start at full condition. Hovering over an item shows its condition/remaining fuel or sharpness, and a small native bar shows the remaining fraction. Zero-condition armor and shields stay in the inventory but cannot protect or block until repaired.

| Item | Condition and depletion | Restoration |
| --- | --- | --- |
| Torch | 180 seconds of active lit play per torch; spent torches vanish and immediately draw the next full spare into the same hand. A stowed torch does not burn. | Buy additional torches at the Provisioner. |
| Lantern | 360 seconds of active lit play per fill in a hand or on the back-mounted post; at zero it stays equipped but has no lit wick or light. A mounted lantern does not provide weak guard by itself. | Refill with one Oil by dragging its item slot onto the lantern in either hand, a backpack square or the mounted accessory slot. The existing refill action in Equipment, Provisioner, or Calm camp still works. A full lantern consumes nothing. |
| Armor | All intact worn protective pieces reduce HP damage together. The outermost intact torso layer alone loses condition on an unblocked hit (8% for a normal 16-point hit, 14% for an elite 28-point hit); plate → mail → gambeson → head protection. The breaking hit still benefits from its armor. Decorative tunic/surcoat do not wear. | Repair at Armorer; broken pieces give no protection until repaired. |
| Shield | Separate permanent condition from the regenerative guard barrier: normal block 6%, perfect parry 1.8%; wooden shields wear 1.55×, bucklers 1.2×. Wooden guard has a 65-point temporary pool versus metal/buckler 100, with faster recharge and a 3-second broken recovery (iron 5). Zero permanent condition disables guard even if the barrier recovers. | Repair at Armorer. |
| Sword / spear | Sharpness falls 2% once per successful swing, never on a miss or per enemy. Damage scales linearly from 100% at full sharpness to 50% when dull. | Sharpen Edged Weapons at a Calm camp restores all carried edged weapons. The spear is now usable one-handed; the retired greatsword retains any old saved sharpness data. |
| Mace | No sharpness. Structural condition falls 1% per successful swing; damage stays full while usable and it cannot begin a new attack at zero. | Repair at Armorer, not camp sharpening. |
| Rations / oil / potions | Integer stack counts. One ration supports recovery; one oil fills the lantern; one potion restores up to 35 HP. | Buy at Provisioner, use oil and potions in Equipment or at a Calm camp. |

Game weapon-trail weathering is the exact inverse of equipped sword sharpness or mace condition: full condition = 0% extra tattering, 0 condition = 100%. The former visual slider is now **Studio trail tattering** and previews the look in Sprite Studio without overriding the gameplay metric. Base attack timing and the original full fresh-motion mask are unaffected; lingering contact remains paired with visible ink. God mode still prevents health damage but not equipment wear. Durability numbers are initial balance values.

## Sprite Studio

Use **Escape → Navigation → Sprite Studio** in Game Demo. **Save & Equip** grants selected items at no gold cost, moves displaced gear into free backpack cells and saves the active run. Undo unsaved edits by returning to Navigation. Studio skin, hair, beard and dye choices persist independently of subsequent equipment swaps. The admin R randomizer samples the same basic cosmetic swatches as Sprite Studio and rolls a fresh editable crest. A normal Save & Equip still preserves the character's existing heraldry. Studio disables handheld-light choices while the lantern is mounted and prevents illegal dual-hand pairs.

## Code ownership

- [equipment_data.gd](../abbey4/equipment_data.gd) owns item definitions, condition, layered armor, consumable slots, equipped locations, currency, shop stock and transaction validation. It emits `changed` after a successful purchase, equipment move or gold award.
- [equipment.gd](../abbey4/equipment.gd) presents the current inventory, implements drag and drop, and emits `closed` for the caller to handle.
- The game uses `can_attack()`, `can_guard()` and `damage_multiplier()` when resolving combat. The shop uses `shop_items()`, `owns()` and `buy()`. Add new items to the catalog and update the mechanical checks where warranted.

To check the system, unequip the sword and shield and attempt each action, then restore both items. Compare damage with the starting set and with each armor slot empty. Earn gold, buy an item, confirm it appears in the backpack, then replace the equipped piece and confirm the original piece returns to the backpack.

## Item Spawner and item illustrations

In Game Demo, open **Escape → Navigation → Item Spawner**. Click any of the 46 active item icons to grant exactly one item or stack unit to the active saved run. Unique gear cannot be duplicated; torches retain full reserve instances and materials use counted stacks. A failed save rolls back the grant. Archived greatsword and copper-ring assets are excluded from the new spawner. The gold coin pile is a display-only loot icon, not a spawnable item. Plain and heraldic metal shields, wooden shields and surcoats are distinct items, with separate ownership/condition records. Both are sold at the Armorer; plain equipment also appears in future dungeon drops. Existing save IDs remain heraldic. See [crest-aware inventory icons](heraldic-inventory.md).
