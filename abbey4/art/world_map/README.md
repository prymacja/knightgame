# World map art/data — Łódzkie fantasy region

This is editable asset data, **not an integrated Godot scene and not a flattened map background**. The map is 1200×1176 native texels (2400×2352 world units at the existing two units per texel). The invisible logical cell is 24×24 native texels; world art and the actual 37px knight share the same pixel pitch. Keep nearest filtering and do not per-sprite enlarge miniature landmarks.

## Runtime inputs

- `data/territory.png` is the region mask; outside is unexplored/transparent. `terrain_ids.png` is canonical, indexed terrain (see manifest palette): 1 dense forest, 2 regular forest, 3 grass, 4 wheat. `terrain_ids_raw.png` is the identical numeric grayscale ID data for easy Godot sampling; regenerate it if editing the indexed map.
- `data/minor_river.png`, `major_river.png`, `lake.png` are independent editable water coverage masks. The small tributaries were pruned while keeping the main channels/lakes. The minor layer includes strong channels; combine rather than double-draw. Use the same merged water field for water, transitions and navigation.
- `materials/`: nine 96×96 quiet RGB material exemplars. Sample continuously in world coordinates with overlapping stochastic patches. `repeat_tiles/` and `terrain_atlas.png` contain edge-matched repeating alternatives, not independently randomized 24px tiles. `transition_masks/corner_blend_24.png` is a generic fallback grayscale dual-grid 16-case weight atlas (NW=1, NE=2, SE=4, SW=8).
- `map.json`: editable native-coordinate path controls, width, material, optional closed-ring flag; settlement records; `town`, `monastery`, `bridges`, and all `props`. Tree/house/ruin/tower/bridge PNGs live in `props/`. See `manifest.json` for exact dimensions, anchor and angle conventions.
- Sprites use either ground (bottom-center) anchors or center anchors for walls, gates and bridges. Rotate center-anchored horizontal bridges/wall pieces by clockwise degrees at nearest filtering. A bridge can have multiple native-size parts along its span, never a scaled-up sprite. Render water before bridges, then sort props and knight by the actual ground/contact point.
- Central town is centered at (568,521) natively, castle ground (568,533), enclosed by the exact `town.wall_polygon` and five gate/route records. The old central village is gone. The southeast ruined monastery is at ground (940,853), with the former crossroads (940,830), loose ruin props and trees, and no village houses. Other villages each contain one two-story half-timber house.
- `bridges`: 38 logical crossings (15 stone, 23 timber), covering 40 detected road crossing events. Cobble routes get masonry bridges; dirt-only crossings get plank bridges; two shared crossings use a single stone structure. One long crossing uses two plank modules; all parts preserve native scale. Game passability should come from these footprints and route/water masks, not the flattened preview.

## Source and review

`asset_sources/world_map/` contains the offline renderer and reproducible reference-map pipeline. The latest preview is `documentation/world-map-overview.png`, solely for visual comparison. See `documentation/world-map-assembly.md` for the detailed Godot handoff. Read `MAP_LICENSE.md` for the CC BY-SA 3.0 source and geography attribution; independent Lord's Will assets retain their own status.
