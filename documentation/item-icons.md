# Native inventory illustrations

All 46 art cells (45 item illustrations and a currency-only purse) are independently authored **32×32 RGBA texels**. The atlas is 256×192 texels (eight columns). It shares the menu's nearest filtering (the inventory and spawner icons now fill their available squares) and uses hard transparency, material-tinted near-black engraving, hard dramatic chiaroscuro planes, selective clustered dithering at shade terminators, and deliberately asymmetric chipped detail, and separately authored furrows, creases, and highlight lines for every illustrated item. These images represent items in the inventory rather than the knight's current pose, so they remain recognizable with any character dyes or heraldry. They do not alter the actual in-world sprites or their physical world-unit scale.

[Complete redrawn contact sheet at exact 4× magnification](item-icons-contact.png) · [Weapon and shield before/after comparison](item-icons-weapon-comparison.png)

- Weapon silhouettes are drawn against the actual Wardrobe: thin double-edged sword with short crossguard, spear with tapered leaf head and long fine wooden shaft, and compact flanged mace head on a long haft. The archived greatsword has a distinct long grip; it and the copper ring are excluded from the 43 active item slots in the spawner. The buckler is a smaller convex iron disc with a raised boss. The brass lantern is the handheld cage, not the optional mounted pole. Helm shapes and armor seams preserve the existing equipment identities. Shield and clothing icons are generic; no heraldic device or dynamic recoloring is baked in.
- Rations show a roasted joint, a split loaf and a cheese wedge. Water, blood and lamp oil use the same corked glass bottle silhouette with individually shaded contents. Potion also uses the exact same generic corked bottle silhouette, filled with purple liquid. The gold display-only icon is a leather purse with an open, coin-filled mouth and foreground coin stacks; currency remains a quantity, not an inventory item. The existing persistent `fuel` key still refers to lamp oil; `oil` is an art alias. `rations` aliases `food`.
- The three mushroom varieties show harvested groups instead of a single specimen. Yarrow, chamomile and sage have hand-defined dry stems and distinct flower/leaf silhouettes. Incense is resin/sticks in a brass dish. The grimoire is a thin leather-bound codex with exposed page edges, rounded spine and raised binding bands. Its incised cover ornament is not legible writing. The elongated vellum scroll has a crimson wax seal at its center. Bandages are three pale linen rolls with a loose trailing strip. Empty bowl and ointment share the same ceramic anatomy.
- Each gem uses its own hard-edged polished cut, with sharply contrasting planes and pinprick highlights in place of stippled stone texture. Amber includes a dark natural inclusion. Raw and cooked meat share exactly the same silhouette and exposed bone, with raw red muscle/pale fat or browned roasted scoring.

Run from the repository root:

```sh
python asset_sources/item_icons/bake.py documentation/item-icons-contact.png
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/item_icons_test.gd
```

The source uses Pillow only. New item IDs append to the stable source atlas ordering and `item_icons.gd::IDS`. `art/item_icons/manifest.json` records exact cell bounds, binary-alpha coverage, dark-ink and bright-facet texel counts, and SHA-256 digests of the authored RGBA pixels. Import is lossless with mipmaps and transparent-border RGB rewriting disabled. The audit checks imported texels against the manifest, contrast and transparent native-pixel margins on every cell, and compact mace proportions, and runs through real Equipment cells, in addition to checking all catalogued IDs and legacy aliases.
