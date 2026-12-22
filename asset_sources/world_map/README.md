# World map offline reference pipeline

The active Godot art/data inputs are at `abbey4/art/world_map/`. This folder contains production/reference utilities, the original credited geography source, original knight idle frame used only for review, the original village layout baseline and an original minor-river mask for repeatable pruning. It does not replace Godot navigation or require Python at gameplay runtime.

From repository root, install Python 3 plus these dependencies if needed:

    python -m pip install -r asset_sources/world_map/requirements.txt

To reproduce the committed editable map and its visual reference without overwriting map data:

    python asset_sources/world_map/render_region.py --out asset_sources/world_map/region.png

Optional `--map` specifies a different editable map JSON. The region output remains transparent outside the territory. Do not use the flattened rendered image as a gameplay map.

To rebuild from source explicitly (overwrites the initial masks/layout; preserve manual edits first):

    python asset_sources/world_map/derive_terrain.py
    python asset_sources/world_map/build_layout.py
    python asset_sources/world_map/prune_waterways.py
    python asset_sources/world_map/upgrade_pois.py
    python asset_sources/world_map/refine_town.py
    python asset_sources/world_map/render_region.py

`derive_terrain.py` extracts shape, four interpreted terrain bands, and original hydrography from the original source image; `build_layout.py` produces the baseline roads and village positions. `prune_waterways.py` keeps the major channels and a selection of minor tributary systems, excluding small branches through the central town. `upgrade_pois.py` rebuilds the walls, castle, houses, monastery, rare village townhouses and bridge records from that baseline and pruned water masks. `refine_town.py` adds the enlarged keep, cathedral, closely packed 37-townhouse blocks, cobbled ground and nearest independently drawn bridge headings; it is idempotent on the reviewed map. The committed masks and `map.json` are the final reviewed inputs; regenerate only when desired. See abbey4/art/world_map/MAP_LICENSE.md and the source attribution.
