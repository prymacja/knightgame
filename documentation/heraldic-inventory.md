# Heraldic versus plain equipment

Legacy save keys `shield`, `wooden_shield`, and `surcoat` now display as heraldic equipment. They still use the character's editable heraldry; all existing saves retain their equipment and condition. New IDs `plain_shield`, `plain_wooden_shield`, and `plain_surcoat` have their own ownership, shop stock, loadout and (for shields) durability records. Plain shield mechanics match their metal/wood counterparts; the plain surcoat uses the chosen cloth dye. Unregistered or absent crests fall back to unmarked equipment.

The existing 128px pigment image now votes into native inventory sampling plates (22×25 shield, 14×13 cloth emblem). The inventory renderer masks these pigments to the corresponding existing 32px item atlas silhouette, retains bevels and weathered shading, and uses the established two-field garment split for simple per-pale/per-fess compositions. Static generic shield art and single-dye garment art remain crest-independent. Equipment cells, the item spawner and loot previews share this catalog; each configured instance invalidates the dynamic icon cache when crest or cloth changes.

These are native pixel drawings, not filtered-scaled character sprites. `heraldic-inventory-native.png` is a nearest-neighbor 4× comparison (three crests over three columns, followed by the corresponding three plain items). It is only a comparison, never a runtime atlas.

The dungeon bonus pool is versioned per visited floor. Previously saved visited floors preserve their deterministic rewards; new floors use the expanded pool. New humanoid deaths can carry plain equipment, without rerolling previously persisted corpse loot or condition.

Run the dedicated Godot test: `godot --headless --path abbey4 --script res://tools/heraldic_inventory_test.gd`.
