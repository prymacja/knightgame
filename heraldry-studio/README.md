# Coat of Arms Studio

The game’s Heraldry Studio uses a fixed Heater shield. Choose a pattern, a main charge and tinctures. The charge is fitted automatically. Pattern and charge can be mirrored independently, and Pixel art previews the design and gallery in pixels.

## In the game

Open Game Demo → Character Creator → Heraldry Studio. Search the Pattern and Charge galleries to find a design. The Colors tab includes a third tincture for three-part divisions. The game saves the project and its rendered shield with the character.

The game uses `abbey4/arms_catalog.res` for source metadata and `abbey4/art/heraldry/` for the native 128×128 pixel-art plates. To rebuild both from the repository root, run

```powershell
node --max-old-space-size=4096 heraldry-studio/tools/game-catalog.cjs
godot --headless --path abbey4 --script res://tools/bake_arms.gd
godot --headless --path abbey4 --script res://tools/bake_pixel_arms.gd
```

The first command writes the intermediate catalog to the system temporary directory. The second bakes the source artwork and metadata; the third recreates every charge and pattern as a native, lossless 128px plate. The original source PNGs and historical attribution remain intact. See [the native plate pipeline](../abbey4/art/heraldry/README.md). Run `python heraldry-studio/tools/measure_art.py` first if PNG artwork has changed. Its dependencies are in `tools/requirements-raster.txt`.

## Local browser studio

On Windows, double-click **Start Studio.cmd**, or run `python serve.py` from this folder. The studio opens at `http://127.0.0.1:8766/`. Use `python serve.py --port 8767` if that port is busy.

The browser studio also includes composition tools, reference studies, project import and export, artwork credits, and image export. The game uses the simpler three-tab workflow.

## Reviewing duplicate charges

Open [Charge illustration review](reviews/charge-duplicates.html) to compare the drawings in each flagged group. Check any versions you want to keep. A group can be left completely unchecked. Changes are saved in browser storage when available. Download or import the choices as JSON. Existing projects retain the original artwork IDs when a duplicate is hidden.

The optional `tools/apply_duplicate_choices.py` previews changes from that JSON. Pass `--apply` to update the aliases, then rebuild the native catalog.

## Sources and tests

- [Boreyko research and attribution](BOREYKO.md)
- [Charge scope audit](CHARGE-SCOPE-AUDIT.md)
- [Artwork credits](ARTWORK.md) and [sourced charge records](assets/charges-site.json)
- [Medieval research notes](MEDIEVAL-HERALDRY.md) and [International Heraldry report](INTERNATIONAL-HERALDRY-REPORT.md)
- [Reference coverage audit](INTERNATIONAL-COVERAGE-AUDIT.md) and [reference studies](assets/international-studies.json)

Artwork is stored as transparent PNGs. Source and license details are available in the studio’s Credits dialog. AI-generated and AI-assisted illustrations carry labels. Noncommercial artwork is marked **NC** and needs separate permission for commercial use. Keep attribution and share-alike notices with applicable artwork.

Run the browser tests with `node --max-old-space-size=4096 --test tests/studio.test.cjs` from this folder. Run `res://tools/heraldry_pixel_test.gd` and `res://tools/arms_composition_test.gd` in Godot’s headless mode for the complete native catalog and rendering tests. `res://tools/studio_bridge.gd` exercises the in-game editor, saving and reloading with rendering enabled.
