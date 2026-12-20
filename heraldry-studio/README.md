# Coat of Arms Studio

A local, guided heraldry builder for the game. The shield is fixed to the Heater shape. Both the simple editor and the composition editor place and scale charges automatically.

## Start

On Windows, double-click **Start Studio.cmd**. Python 3 is required. The browser opens at `http://127.0.0.1:8766/` and the console stays open while the studio runs.

Alternatively, run `python serve.py` from this folder. Use `python serve.py --port 8767` if the default port is busy. The server binds to the local machine only. No packages or internet connection are needed to run it.

## Use

- Select a pattern and main charge in the left-hand library. Selecting another item replaces that slot.
- Open **Composition** for divided fields, multiple charges, ordinaries, cotises, counterchanging and inner shields. Use the region selector to edit individual quarters or inner shields. Arrangements and fitting areas are controlled numerically, without dragging.
- Open **Reference designs** to search the local International Heraldry catalog. Open a design in the editor to modify it. Review and missing-art flags identify incomplete or uncertain reconstructions, and each record links to its source.
- Use **Flip pattern** and **Flip charge** to mirror the two choices independently. Colors provides individual tinctures and coordinated palettes. A contrast notice flags common tincture-class conflicts for review.
- Save named designs in the browser or export a project JSON for portable storage. Import JSON from the Export menu.
- Export PNG, JPG, SVG or PDF. Choose 64, 128, 256 or 512 pixels for game assets, or a larger size for illustrations. PNG and SVG preserve transparency when the background is transparent.
- Toggle **Pixel art** to preview the whole design and library thumbnails as pixels. Select a 64, 96, 128 or 256 pixel working resolution. Raster exports use that resolution before resizing to the chosen output size. SVG exports retain vector fields and embed the PNG charges.
- The library marks AI-generated artwork with **AI** and AI-assisted adaptations with **AI edit**. Credits include the provenance. Charges are fitted to the Heater shield using their visible bounds and a modest optical adjustment. SPQR lettering sits in the upper middle of the shield.
- Export **Artwork credits** when sharing designs that use attributed illustrations.

## Research and assets

- [Medieval database](assets/medieval.json) and [research notes](MEDIEVAL-HERALDRY.md) explain the scope, evidence and uncertainties.
- [Additional charge research](ADDITIONAL-CHARGE-RESEARCH.md) and [36 new charge records](assets/charges-extra.json) document the new illustrations and their sources.
- [International Heraldry report](INTERNATIONAL-HERALDRY-REPORT.md) describes the reference site and proposes uses in the game.
- [Gallery coverage audit](INTERNATIONAL-COVERAGE-AUDIT.md) and [gallery records](assets/international-presets.json) document the reference examples and outstanding gaps.
- [Home-page coverage audit](INTERNATIONAL-HOME-AUDIT.md) and [home-page records](assets/international-home-presets.json) cover the illustrated examples on the home page.
- [Additional coverage artwork](assets/charges-coverage.json) includes source and license information for the expanded library.
- [Reference studies](assets/international-studies.json) and the [placement and coverage audit](REFERENCE-PLACEMENT-AUDIT.md) describe the latest reconstructions and their review limits.
- [AI artwork records](assets/charges-ai.json) and [additional sourced artwork](assets/charges-reference.json) record provenance for the expanded library.
- [Artwork credits](ARTWORK.md) and [catalog metadata](assets/catalog.json) record the source and licensing of bundled illustrations.

The archive records historical motifs and conventions. Its linked artwork is modern illustration or tracing, and may differ from the documented example. The comparison with modern concepts is illustrative, and the archive is selective.

The expanded library includes illustrations derived from Wikimedia Commons and Traceable Heraldic Art. Select a charge and use its **Credits** button to inspect the source and license. Items marked **NC** require permission for commercial use.

Run the optional regression tests with `node --test tests/studio.test.cjs` from this folder.

Artwork is stored as transparent, 1536-pixel indexed PNGs. For new source illustrations, install `tools/requirements-raster.txt` and use `tools/rasterize_art.py`. Run `python tools/measure_art.py` after changing PNGs to refresh the optical placement data.

## Game workflow

Export a transparent PNG at the required size and import it into Godot as a texture. Keep the matching JSON and credits with the house's source assets. For pixel art, inspect the result at the actual display size and choose the appropriate texture filtering in Godot. This studio is a separate authoring tool and does not change the game runtime.

The JSON stores the design's slots or composition layers, colors, flips, background, reference source and pixel-art settings. Version 2 projects load deterministically in the studio. Older projects retain their pattern, charge and colors, while removed ornament, supporter and motto settings are ignored. The same source can be exported at several sizes.
