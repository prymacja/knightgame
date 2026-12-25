# Standalone diseased wanderer figures

Original reproducible low-poly procedural art with a fixed orthographic camera. This is separate from the equippable Wardrobe body types, preserving all existing people.

Run from the root with Python 3, numpy, Pillow:

```sh
python asset_sources/lepers/bake.py
godot --headless --path abbey4 --editor --import
godot --headless --path abbey4 --script res://tools/leper_art_test.gd
```

The source builds articulated mesh geometry for three mobility rigs, each with three individually shaded dirty brown/beige robe, linen wrap, skin and head treatments. The cases are 0–2 (single-leg knee-level stump and two-handed staff), 3–5 (upper-arm stump), and 6–8 (two knee-level stumps, low crawling). A fixed eye patch and two bandage styles distinguish the heads. Wraps have real geometry; different arm/leg loss sides are real separate bakes. The hobbler alternates shaft and intact foot support, without lifting both at once. The crawler alternates hand reach with its body supported on the bandaged knees, the head lifted to see ahead. No wound gore is applied.

Each of 15 geometry groups contains eight headings with four idle and eight gait poses: 1,440 frames. Pixel scale is one native texel / two world units, fixed 42 × 48 atlas cells with a (21,40) ground pivot. The accompanying RGBA material map uses the shared low-gloss clothing, bandage, flesh and wood convention with identical alpha. No post-bake scaling, flipped heading shading, or random loose pixels. All frames use the same camera-space upper-left light and per-depth occlusion.

Runtime `abbey4/leper_art.gd` exposes the detached resident render interface (`look.variant` = 0–8 and `look.missing_side` = -1/+1, `render(clip,frame,heading)`, `pixels/relief`, `ANCHOR=(72,90)`). Native texture copies use exact atlas cells; there is no procedural meshing in the game. Ordinary settlement actors can crop the art through the same existing resident cache path. The sprite test verifies registered alpha, connectivity, dimensions, directional/frame distinction, and mirrored amputation variants in a real Godot renderer.
