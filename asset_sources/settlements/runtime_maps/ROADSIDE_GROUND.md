# Village terrain from the production roadside arena

`roadside_ground(plan, origin, size, point)` returns the map's RGB image at the existing two-world-unit native pixel pitch. It is an offline source compiler, not a new game shader, and has no dependency on arena props, arena boundaries, enemy placement or HUD. The village uses exactly the imported 96×96 `abbey4/art/world_map/repeat_tiles/grass.png` and `dirt_path.png` textures used by `WildernessArt.ground_image`. Dirt retains its original 5% darkening; native restrained grass-blade/vein shading uses the same Godot Vector3i Murmur3 hash and byte rounding. No additional Voronoi stone generation, Vermis palette conversion, artificial ordered dither, terrain resizing, or round grass/dirt stamps is applied.

The encounter's narrow sinusoidal road mask is replaced only by the authored irregular union of `plan['road_polygons']` with surface `earth`, `dirt`, `dirt_path` or `market`. Optional `wear` values in 0–1 default to 1; lightly beaten paths (typically 0.6–0.85) blend into grass with a broader, quiet correlated edge fringe. Overlap takes maximum wear, and normalized local grading softens joined paths without altering road centers. In the exact base (details=False), texture colors in grass and fully worn dirt cores are unchanged; all irregular edge blending occurs at the native pixel grid. The regular map compiler should pass the complete native extent and crop chunk images afterwards. Do not apply a second global pigment/style pass to this terrain.

## Production-oracle verification

From the repository root, with the actual game texture imports available, export the real source images and two exact production painter witnesses:

```sh
godot --headless --path abbey4 --script "$PWD/asset_sources/settlements/runtime_maps/export_roadside_ground.gd" -- /tmp/roadside-oracle
python asset_sources/settlements/runtime_maps/test_roadside_ground.py --arena-dir /tmp/roadside-oracle --preview-dir /tmp/roadside-proof
```

The test independently reproduces all 460,800 native RGB pixels of the production roadside and plains terrain, checks that the original imported source textures match the loaded files byte-for-byte, verifies native hash values, shifted crop/strip phase, and validates the whole 2,112×1,116 stand-in village terrain: exact unchanged outside grass, exact road/market core, bounded irregular edge fray, deterministic minor-path wear, preserved main road, and polygon ordering/strip reassembly. The stand-in irregular plan is a terrain diagnostic only, not the actual village placement or game screenshot.

## Village-only weather and traffic detail

The default `roadside_ground` adds a second deterministic native-pixel material pass via `village_detail.py`. Use `details=False` for the exact combat-derived source terrain and the original oracle tests. This pass is village-only, before the existing shared solar shadow union, and does not change path width, walk bounds, collisions, object placement, game scripts, or combat terrain.

The [Cosmeston reconstructed village](https://www.valeofglamorgan.gov.uk/en/enjoying/Coast-and-Countryside/cosmeston-lakes-country-park/cosmeston-medieval-village/History-and-Reconstruction.aspx) and [West Stow Anglo-Saxon village](https://www.weststow.org/anglo-saxon-village/) show the useful visual contrast of heavily trampled paths, rough grassy margins and less-disrupted courtyard ground. The wet-road treatment is an artistic weathering interpretation rather than a reconstruction of any particular archaeological surface. Reference photographs are not embedded or redistributed.

The road's actual paired path vertices define the curved axle trajectory. Variable tapered incised ridges and short curved cart approaches toward actual market wagons are painted within the road wear field. Sparse pools occupy depressions along the traffic direction, with irregular banks, silt, horizontal reflected-sky glints and darker damp edges. Low coherent wet-soil smudges, hoof scuffs and mud clods preserve the dirt's original grain. Native grass invades the edges in staggered clusters, varying blade lengths, olive highlights, dark roots and occasional broad leaves. Blade placement favors sheltered yards while worn routes stay largely clear. The pass is baked once at the native extent before cropping.

```sh
python asset_sources/settlements/runtime_maps/test_village_detail.py --preview-dir /tmp/village-detail-proof
```

This checks the actual village plan, deterministic repeat generation, native extent and mode, restrained material delta, puddle containment/connected component counts, actual road-tangent gauge and byte-identical tiled reassembly. The preview is terrain-only; runtime presentation must be checked separately with the village's actual sprites and shadows.
