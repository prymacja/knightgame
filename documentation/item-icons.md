# Native inventory illustrations

All 45 item images are independently authored **32×32 RGBA texels**. The atlas is 256×192 texels (eight columns). It shares the menu's integer magnification and nearest filtering and uses hard transparency, bounded material ramps, chunky stepped planes, selective ordered dithering, and deliberately asymmetric chipped detail. These images represent items in the inventory rather than the knight's current pose, so they remain recognizable with any character dyes or heraldry. They do not alter the actual in-world sprites or their physical world-unit scale.

[Contact sheet at exact 4× magnification](item-icons-contact.png)

- Weapons, shields and armor are designed individually, including the currently locked greatsword and the reinforced equipment. Shield and clothing icons are generic; no heraldic device or dynamic recoloring is baked in.
- Rations show a roasted joint, a split loaf and a cheese wedge. Water, blood and lamp oil use the same corked glass bottle silhouette with individually shaded contents. Potion uses a separate squat flask. The existing persistent `fuel` key still refers to lamp oil; `oil` is an art alias. `rations` aliases `food`.
- The three mushroom varieties show harvested groups instead of a single specimen. Yarrow, chamomile and sage have hand-defined dry stems and distinct flower/leaf silhouettes. Incense is resin/sticks in a brass dish. The grimoire does not contain legible writing. Empty bowl and ointment share the same ceramic anatomy.
- Each gem uses a distinct cut/shape, not merely a hue-swapped common icon. Amber includes a dark natural inclusion. Raw and cooked meat use different silhouettes, fat and muscle/roast shading.

Run from the repository root:

```sh
python asset_sources/item_icons/bake.py documentation/item-icons-contact.png
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/item_icons_test.gd
```

The source uses Pillow only. New item IDs append to the stable source atlas ordering and `item_icons.gd::IDS`. `art/item_icons/manifest.json` records exact cell bounds, binary-alpha coverage and SHA-256 digests of the authored RGBA pixels. Import is lossless with mipmaps and transparent-border RGB rewriting disabled. The audit checks the exact imported texels against the manifest and runs through real Equipment cells, in addition to checking all catalogued IDs and legacy aliases.
