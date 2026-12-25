# Bone pile

A reusable 36 × 26 native-texel transparent static pigment asset for the wilderness setpiece (72 × 52 world units). Two distinct exposed ribcages, three adult skulls, a pelvis, broken long bones and small joints lie in a compact overlapping heap. The five-value bone ramp matches the modular skeleton warrior's bone pigment; highlights are upper-left and internal rib/skull cavities remain shaded. No re-scaled fallen skeleton texture is used.

Run `python asset_sources/bone_pile/bake.py` from the repository root with Pillow. The generated PNG is `abbey4/art/dungeon_props/bone_pile.png`; the native pixel-art source is retained as explicit editable strokes. The wilderness rare-hare site lazily converts the standalone pigment into exact horizontal run spans at world pitch two, using the existing paired Paving ground material layer, so dry bone still masks wet blood where it overlaps.
