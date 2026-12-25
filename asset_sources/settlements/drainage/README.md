# Medieval street drainage modules

Original metric drainage elements using the established northern-European
stone-sett and weathered limestone vocabulary. The physically excavated,
stone-lined ditch is based on the earlier settlement setts/drain surface
study; historical references and sanitation context are documented in
[Settlement Surfaces](../surfaces/README.md). Two rough-cut stone flags rest
on low bank bearings and make a shallow, walkable foot crossing. Their
undersides actually span the channel, leaving the waterway open beneath.

- `Drain_Gutter_2m`: exactly 2.0m repeat along local X, overall 0.60m width,
  inner opening approximately 0.40m, floor approximately 0.16m below pavement
  datum. Exact continuation centers are (-1,0,0) and (1,0,0). The end geometry
  joins directly without a gap; irregular worn coping stones, muddy sediment
  and a subdued green-brown shallow wet run are separately modeled.
- `Drain_Stone_Footbridge`: 1.15m wide along X, spans 0.86m along Y across the
  open gutter. The abraded low deck is approximately 0.10m above surrounding
  pavement and has actual geometric clearance at the bottom of the ditch.
  Place at the same local datum and rotation as the gutter; no collision
  blocking or tall railing is added.
- Both models share one physical ground-plane anchor at z=0. They may extend
  below the pavement. The 24px/m orthographic native bake at 30° elevation
  includes every 45° rotation, not mirrored sprites, with exact trimmed
  anchors and separately registered pigment and material-response atlases.
  Shared clustered Vermis dithering and coarse patina apply to the existing
  coverage only. No upscaled icons or independent pixel pitch are used.
- Runtime ground may paint a continuous ditch with the exact same metric
  inner/outer widths rather than tiling the source sprite across junctions,
  then place the true native crossing frame on the ground layer. This avoids
  artificial end seams and allows turn/junction shapes without creating a
  physics obstacle.

## Reproduce / verify

From the repository root:

```sh
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/drainage/build.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/drainage/bake.py
python asset_sources/settlements/drainage/validate.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/drainage/validate_source.py
```

Open `Drainage Kit.blend` for the editable two-model library and its connected
three-module human-scale source study. Native assets are in
`abbey4/art/settlements/drainage/`, with standard independent native PNG
metadata, source SHA-256, frame rects, anchors and imported lossless texture
settings (no mipmap or alpha-border filling). The source study pavement and
mannequin are not bakeable model assets.

Validation independently applies the standard native 16-frame atlas auditor
and 38 registration/metadata checks. The reopened physical source passes 668
checks, including 595 top-down witnesses spanning both exact gutter seams,
twenty deck rays and twenty unobstructed channel rays under the foot crossing.
