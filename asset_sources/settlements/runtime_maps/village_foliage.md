# Native rural low foliage

Six original low plant clusters grow naturally along village walls and
uncultivated verges. The general siting inspiration is the photograph of the
[Cosmeston village green](https://www.geograph.org.uk/photo/7831582), the
[Cosmeston cottage terrace](https://www.geograph.org.uk/photo/7831565) and
the [West Stow reconstruction panorama](https://commons.wikimedia.org/wiki/File:West_Stow_Anglo-Saxon_village.jpg):
open shared grass and earth around separate vernacular structures rather
than manicured decorative beds. West Stow is earlier than the game's era;
these references inform setting and vegetation scale, not a reconstruction
of a specific medieval garden. No reference photograph is incorporated into
the art.

| Collection | Native dimensions | Height |
|---|---:|---:|
| Village_Nettles | 17 × 19 | 0.70 m |
| Village_Broadleaf_Weeds | 21 × 15 | 0.43 m |
| Village_Dry_Grass | 16 × 13 | 0.43 m |
| Village_Bramble | 17 × 11 | 0.44 m |
| Village_Scraggy_Shrub | 22 × 21 | 0.84 m |
| Village_Fern | 21 × 12 | 0.41 m |

The editable source is `village_foliage.py`. Metric branched stems,
individual folded leaf facets, arching grass blades and fern leaflets are
drawn directly onto the 24-native-pixel-per-metre orthographic grid, at a
30-degree elevation. The leafy palette is intentionally keyed to the
existing combat foliage and dusty greens. Hard native pigment boundaries,
individual overlapping clusters and faceted shading supply detail without
black outlines, resampling, or arbitrary detached pixels. Every actual
planted stem reaches the ground in both the pigment and the shadow raster.
Darkening uses the same fixed solar vector, .52-texel feather and maximum
union as other static settlement objects. Single views aren't mirrored or
invented on rotation, and the low plants do not block movement.

`CombatScenery.owns`, `pose`, `footprint`, `collisions`, and
`shadow` accept these keys with no builder changes. The independent
original combat catalog remains untouched and its exact-production tests
continue to run. The compiled builder generates the production PNG files.

```sh
python asset_sources/settlements/runtime_maps/test_village_foliage.py --preview /tmp/village-foliage.png
python asset_sources/settlements/runtime_maps/test_combat_scenery.py
```

The foliage test checks dimensions, native hard alpha, connected silhouette,
exact off-grid placement, all six single-view keys, nonblocking physical
behavior and root/pigment/shadow registration under two different solar
vectors. Actual settlement rendering is verified by the integrated builder
and gameplay tests separately.
