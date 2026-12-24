# Wilderness grain sacks and laden wagons

Native 2-world-unit pixel artwork derived from the editable medieval ladder wagon in the sibling wilderness_wagons source directory:

- **wagon_hay** — a loose pitched hay mound (not a modern compressed bale) confined by the original ladder sides. Underlying irregular volume, varied straw-colored surface and individual broken straw strips anchored on the mesh.
- **wagon_grain** — a wagon carrying nine full burlap sacks, laid in the bed and stacked/leaning naturally, with gathered mouths and dark rope ties.
- **grain_sacks** — a loose ground stack of three differently placed full tied sacks and a fourth upright open sack, with a folded rim exposing grain, a short spilled stream and a low irregular pile of wheat. The wheat spill itself is nonblocking.

Rebuild all three Blender sources, pigment and registered material maps, collision/shadow metadata, and numeric pose audits from the root with:

```
blender -b -t 1 --python asset_sources/wilderness_cargo/bake.py
```

All atlases contain eight headings rotating canonically clockwise from east. Loaded wagons retain the exact 112×110 cell and (56,60) ground pivot of the original wagon and its physical footprint. The independent sack stack is 56×56 with (28,34) ground pivot; its collision capsules cover the full bags but not the flat wheat spill. Pigment uses native ordered stipple, muted color and directional relief, and the same camera as the original wagon raster.

The material map has identical alpha coverage and per-visible-surface R/G relief direction and blue height (world units /128). Canonical shadow points sample real triangles, including gaps in the wheel spokes and the open bed, rather than a filled rectangular silhouette. Sun shadows are calculated by the existing runtime when this art is registered.

The final contact sheet is displayed at exactly 2× native pitch against muted ground. Each of the 24 poses has one 8-connected silhouette, fully transparent outer margins, registered material alpha, and physically grounded nonnegative shadow samples. The per-asset audit JSON reports exact connected pixel counts, margins, and source height coverage. Runtime placement, actual Godot rendering and accessibility through the game are verified by the integrator.
