# Wild nest and honeycomb

Wild hanging nest with irregular layered wax/paper surfaces, a narrow upper attachment and dark recessed entrance. The source mesh is editable; the native orthographic capture uses the established wilderness y−z projection and directional upper-left lighting. Its 32×40 native frame anchors at (16,30) on the lower base; the trunk/branch attachment point is (16,10), and the rendered bounds are x7–23 and y9–30 inclusive. It is not a ground-blocking prop (no collision capsules). The material map shares exact binary pigment alpha; its blue encodes visible local height. The canonical surface samples may be used for solar projection with the integration's physical hang offset.

Standing trees use a second mesh at 65% of the original volume dimensions, captured into a 24×30 native frame with its own attachment (12,9), foot anchor (12,22), material height and solar samples; fallen timber keeps the original bake byte-for-byte. The passive buzzing emitter is drawn in the host’s existing paired depth/opacity pass; its bounded procedural native texels are not enemy actors and do not alter collision, loot or save state.

The honeycomb pickup is a standalone 32×32 RGBA inventory icon, not part of the existing packed item atlas. Exposed amber honey cells use repeated wax hexagons on a rough, broken slab, with an ochre shaded thickness. Integration can return its texture directly in ItemIcons without affecting the existing atlas manifest.

Rebuild using the existing Blender Python with Pillow:
```
blender -b -t 1 --python asset_sources/wilderness_beehive/bake.py
```

Audited pigment and icon: binary alpha, single 4-connected shape (288 and 528 opaque native texels respectively), no clipping or detached pixels, exact hive pigment/material alpha and 3,279 unique native half-grid shadow samples. Four generated files reproduced byte-for-byte in an independent rebuild. Runtime registration, interaction and attachment are managed by the integrator.
