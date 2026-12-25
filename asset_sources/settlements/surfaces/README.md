# Medieval settlement surfaces

Editable Blender source kit, not production sprites. Each of the 23 **Surface_** collections is independently appendable and marked as an asset. Road meshes have individual geometry for each stone, raised curb blocks and a shared 4 x 4 m footprint; the rural modules contain real uneven terrain, embedded stones, grass blades and rut pools. The source walls have separate masonry faces and structural mortar cores; the roof panel has layered overlapping reed sheaves.

## Use

- Blender unit = metre, vertical Z, front faces -Y, local footprint origin (0,0,0). Road walking surface is approximately Z=0; the base extends below grade. Road corner joins the CurbAndVerge module from south and east via its centred 2.7 m carriageway.
- Append the named collection from `Settlement Surfaces.blend`, or use the Asset Browser. All source collections have zero instance offset. Do not append the separately lit gallery scenes as game objects.
- The gallery scene names identify roads, walls and the packed material library; the road gallery has a separate top camera. Neutral 1.75 m standing figures are presentation-only scale markers.
- `manifest.json` includes the collection names, origin, exact bounds, dimensions and mesh count. The wall panels show a single typical building segment, not a complete house.
- Each of 9 material swatches has original seamless 384px base color (sRGB), roughness and height maps (non-color), packed in the blend and available as PNGs. Source wall/road UVs repeat at intervals of 1–1.5 m depending on the surface; the swatch UVs are 1 m per tile. The color maps carry pigment rather than directional baked highlights; lighting and relief remain editable.
- The collection-library geometry uses weathered clay, slate greys, muted olive and aged ochre with small variation. Some patches are intentionally uneven; there is no baked CRT styling or pixel-art filtering at this stage.

## Regeneration and checks

From the repository root or this directory, execute `python path/to/make_textures.py` (requires NumPy and Pillow), then:

```sh
blender -b -t 2 -P path/to/build_surfaces.py -- /tmp/settlement-surface-preview
blender -b "path/to/Settlement Surfaces.blend" -P path/to/validate_surfaces.py
```

Omit the preview argument for a save-only build. The generator recreates the source file and its manifest deterministically; the optional gallery PNGs are for inspection and are not runtime assets.

## Historical reference basis

- [Northamptonshire Historic Environment Record: MOLA Northampton Market Square excavation](https://her.northamptonshire.gov.uk/Source/SNN116794): evidence of cobbled surfaces, ironstone walls and a stone-capped drain from excavations at the square. Inspired the worn local stone and shallow gutter design; this is not a measured reconstruction of that particular site.
- [Dolores Marie Jorgensen, *Private Need, Public Order: Urban Sanitation in Late Medieval England and Scandinavia*](https://libraetd.lib.virginia.edu/public_view/mg74qm37v): historical context of street maintenance and urban sanitation. The setts and drainage arrangement are modular artistic interpretations, not a claim that every medieval street was paved.
- [English Heritage: Wharram Percy deserted medieval village](https://www.english-heritage.org.uk/visit/places/wharram-percy-deserted-medieval-village/history/description): planned settlement greens, house plots and stone foundations inspire the less formal rural ground.
- [Weald & Downland Living Museum: Medieval building from Hangleton](https://www.wealddown.co.uk/buildings/medieval-building-hangleton/): rural building and farmyard context. Exposed mortar, uneven earth, timber and thatch are intentionally contrasted with town paving.

No reference images are copied or included; all maps and meshes are generated originals.
