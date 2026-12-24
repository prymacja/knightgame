# Native woodland beasts

The original procedural low-poly animal models share one camera and ground pivot with the enemy shader's shear projection. The adult brown bear has a bulky load-bearing shoulder, low rump, rounded ears and face, plantigrade feet and separate articulated fore/hind limb joints. The boar has descending haunches, a wedge head, upward-turned ivory tusks, triangular ears, bristly mane and split hooves. No existing sprite is enlarged or copied. The bear is approximately 44 native texels long in side view, and the boar roughly 40; each texel occupies two world units. The bear's height at the shoulder is approximately 25 native model units, and the boar about 20. Both use a subdued natural-body ramp with quantized facet and fur variation, and distinct higher-gloss nose, tusk and hoof finish.

Rebuild from repository root with Blender 5.3 (including NumPy):

    blender -b --python asset_sources/woodland_beasts/bake.py

Use `-- --bear-only` after the Blender script for the independent bear rebuild. The editable .blend files preserve named mesh parts, material assignments, and shape-keyed animations. Cell dimensions 80x80; anchor (40,55) never moves. Eight native directions are east, southeast, south, southwest, west, northwest, north, northeast, in gameplay order. The runtime atlas images are under abbey4/art/. Each clip offset and size is identical for both species:

- Idle 0/8, Walk 8/12 (staggered grounded forward/back footfalls).
- Strike 20/12. Index 6 of Strike (normalized phase 0.5) gives maximum forward reach; lowering/gathering windup and opened jaw/gore lead into the attack. Final frame has neutral rest geometry.
- Recoil 32/6 restores neutral stance; Fall 38/10 rolls the body onto its side and grounds the transformed geometry.
- One frame per heading in every clip, 384 registered color/material/palette cells per animal.

Palette channels use red values 1 for fur, 2 for eyes, 3 for teeth/claws/hooves, with exact silhouette alpha. The gameplay surface map records the material gloss and reflectance, not palette labels. The hit masks are generated from actual alpha using the existing Godot bake tool.

The shared cast-shadow pack can consume each creature's shadow.bin as 48 successive, tightly packed 48x48 RGBA8 tiles in the above clip order. Each tile is a 48x48 floor grid, one column per 4 world units with 32 vertical bits in little-endian RGBA, z origin -16 world units; bounds JSON contains one conservative occupied-world-space AABB per frame. Canonical direction is east; surfaces are triangle-sampled at no more than one world unit before voxelization, preserving separate grounded legs and gaps. Sprite pigment and cast-shadow surface geometry are from identical procedural mesh poses, at two world units per native texel.

The eight-direction sheets and frame-by-frame motion sheets are direct native render outputs, not alternative mockups. Larger turnaround sheets use integer 3x nearest-neighbor solely for inspection. Run the Godot woodland_beast_art_test.gd regression after import to check the actual imported atlas registrations, pivot, clip offsets, opaque contact bitmap, material mask and neutral recovery. Runtime registration and real scene combat checks are supplied by the integrated enemy behavior pass.
