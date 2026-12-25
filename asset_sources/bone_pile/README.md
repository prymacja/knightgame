# Bone pile

A reusable 36 × 26 native-texel transparent static pigment asset for the wilderness setpiece (72 × 52 world units). This is a rough archaeological-looking heap, not a clean skeleton: overlapping splinters, incomplete bent ribs, partially buried skull/cheek fragments and a few exposed shafts, with uneven negative spaces. Stained grey-brown, umber, olive and dull ochre pigment replaces the clean skeleton ramp. Only a few chipped cross-sections use pale highlights; no repeated whole skull or intact ribcage remains.

Run `python asset_sources/bone_pile/bake.py` from the repository root with Pillow. The generated PNG is `abbey4/art/dungeon_props/bone_pile.png`; the native pixel-art source is retained as explicit editable strokes. The wilderness rare-hare site lazily converts the standalone pigment into exact horizontal run spans at world pitch two, using the existing paired Paving ground material layer, so dry bone still masks wet blood where it overlaps.
