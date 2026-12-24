# Harvested botanical inventory art

The second herb research workbook (`alchemy/herb_powers_roguelike_V2.xlsx`, All researched / Keep in Game?) now has a separate native inventory illustration atlas. These icons depict the harvested part of the plant: dry or bound stalks, leaf/flower sprigs, an uprooted medicinal root, a picked group of bracket fungi. They are not upright garden plants. Each is drawn in a 32 x 32 RGBA cell with asymmetric forms, olive/bark and muted flower pigments, a fixed upper-left light and crisp native texels rather than resized photographs. All silhouettes are connected, with transparent cropping margins and no stray pixels. See the [complete finished atlas contact sheet](herb-icons-contact.png) (nearest-neighbour 4x magnification; archived names use dimmer labels).

## Retained items and archived art

- **12 new live stackable material icons**: Mugwort, Betony, St John's wort, Mandrake root, Dwarf elder, Vervain, Valerian, Hound's-tongue, Henbane, Centaury, Tinder fungus and Tree fungus. These are inert inventory/spawner entries, not implemented potions, healing effects, shop stock, world resources or loot tables.
- Existing Yarrow, Sage, Chamomile, Toadstool (fly agaric), Chanterelles and Brown mushrooms remain unchanged, including their original art, registry and save IDs. The ground-fungi category has existing illustrations; a generic harvested tree-fungi illustration completes the corresponding tree category.
- **24 archived illustrations**, accessible by atlas ID but not registered as items: Periwinkle, Nettle, Plantain, Helenium, Peony, Celandine, Marigold/Heliotrope, Wild teasel, Mistletoe, Calamint/Pennyroyal, Balm/Smallage, Lily, Rose, Comfrey, Radish, Ricinus, Wolfsbane, Hellebore, Rue, Cyclamen, Rowan, Ash, Hazel and Yew. These include the literal harvested botanical rows outside the retained set. The composite herb bundles/salves and legendary silver apple/rind are not separate plant species and do not become items.

Identification and harvested-part silhouettes were informed by the NC State Extension botanical profiles ([mugwort](https://plants.ces.ncsu.edu/plants/artemisia-vulgaris/), [betony](https://plants.ces.ncsu.edu/plants/betonica-officinalis/), [henbane](https://plants.ces.ncsu.edu/plants/hyoscyamus-niger/), [valerian](https://plants.ces.ncsu.edu/plants/valeriana-officinalis/)), RHS plant profiles ([St John's wort](https://www.rhs.org.uk/plants/9021/hypericum-perforatum/details), [dwarf elder](https://www.rhs.org.uk/plants/22401/sambucus-ebulus/details), [vervain](https://www.rhs.org.uk/plants/18816/verbena-officinalis/details), [centaury](https://www.rhs.org.uk/plants/3375/centaurium-erythraea/details)), [Kew botanical illustrations](https://www.kew.org/read-and-watch/botanical-art-collections), [Wakefield Museums' medieval hound's tongue](https://museumsandcastles.wakefield.gov.uk/visit/pontefract-castle/medieval-herb-garden-blogs/hounds-tongue/) and the [Woodland Trust bracket fungi guide](https://www.woodlandtrust.org.uk/blog/bracket-fungi-identification). The illustrations are newly authored native pixels; no source-image pixels were copied. The references are visual, not descriptions of medicinal effects.

## Reproducible bake and audit

From the repository root:

```sh
python asset_sources/item_icons/bake_herbs.py documentation/herb-icons-contact.png
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/herb_icons_test.gd
godot --path abbey4 --rendering-method gl_compatibility --resolution 1440x900 --script res://tools/herb_icons_test.gd -- --preview
```

The bake uses Pillow and the established inventory texture painter. `art/item_icons/herbs_manifest.json` records stable IDs, live/art-only status, exact native source rectangles, connected alpha-component sizes and RGBA digests. Native pixel/manifest fidelity, old accepted icons, registration, save/restore and actual stackable inventory cells are tested; the graphical audit captures the real Equipment menu and renders an actual ItemCell on a contrasting pale texture to verify a continuous one-native-texel black outline around pure-white amount numerals, aligned at the bottom right. The same shared amount drawer is used by item drag previews and floor loot. The optional `--preview` writes the two finished framebuffer captures to TEMP.
