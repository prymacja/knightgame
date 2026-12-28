# Native woodland beasts

The original procedural low-poly animal models share one camera and ground pivot with the enemy shader's shear projection. The adult brown bear has a bulky load-bearing shoulder, low rump, rounded ears and face, plantigrade feet and separate articulated fore/hind limb joints. The boar has descending haunches, a wedge head, upward-turned ivory tusks, triangular ears, bristly mane and split hooves. No existing sprite is enlarged or copied. The bear is approximately 44 native texels long in side view, and the boar roughly 40; each texel occupies two world units. The bear's height at the shoulder is approximately 25 native model units, and the boar about 20. Both use a subdued natural-body ramp with quantized facet and fur variation, and distinct higher-gloss nose, tusk and hoof finish.

Rebuild from repository root with Blender 5.3 (including NumPy):

    blender -b --python asset_sources/woodland_beasts/bake.py

Use `-- --bear-only` or `-- --boar-only` after the Blender script to rebuild only the corresponding animal. The updated boar is also rebuilt successfully with Blender 4.3.2 and NumPy 2.2.4. The two lower canines are closed tapered seven-ring curved tubes anchored to the mandible throughout the bite; their tips rise 6.55 native units above the root and curve backward. A restrained tusk-only shading floor keeps the narrow ivory hooks readable without brightening the background body. The editable .blend files preserve named mesh parts, material assignments, and shape-keyed animations. Boar cells are 80x80 with anchor (40,55); bear cells are 96x96 with anchor (48,70), preserving every approved non-strike pixel via integer (8,15) translation without resampling. Eight native directions are east, southeast, south, southwest, west, northwest, north, northeast, in gameplay order. The runtime atlas images are under abbey4/art/. Each clip offset and size is identical for both species:

- Idle 0/8, Walk 8/12 (staggered grounded forward/back footfalls).
- Strike 20/12. Boar index 6 gives maximum forward reach during its old goring windup. Bear’s frame 4 is upright on its planted hind pair; frames 5 and 9 are two opposite-paw downward swipes, separated by an independently loaded forelimb; frame 10 returns the body toward all fours. Both final frames have exactly neutral geometry. The raised bear preserves body proportions, shape-key topology, and fixed native pixel pitch.
- Recoil 32/6 restores neutral stance; Fall 38/10 rolls the body onto its side and grounds the transformed geometry.
- One frame per heading in every clip, 384 registered color/material/palette cells per animal.

For an exact cross-platform bear re-bake preserving the previously approved non-strike pigments (including one-native-pixel floating rounding differences), extract the old native atlas from commit `3cb91d3` into a temporary file and pass it to the bake:

    git show 3cb91d3:abbey4/art/bear_turn.png > /tmp/old-bear.png
    blender -b --python asset_sources/woodland_beasts/bake.py -- --bear-only --bear-rest-pigment /tmp/old-bear.png

The optional input only preserves the unchanged poses and neutral endpoints: coverage is asserted equal before copying exact source pigment. The native alpha/material/palette and mesh-derived shadow remain independently derived from the same geometry. The edited model’s other 36 shadow tiles remain byte-identical to their prior source. The original sprite Idle bank is still the exact crop at its original foot pivot.

Palette channels use red values 1 for fur, 2 for eyes, 3 for teeth/claws/hooves, with exact silhouette alpha. The gameplay surface map records the material gloss and reflectance, not palette labels. The hit masks are generated from actual alpha using the existing Godot bake tool.

The shared cast-shadow pack can consume each creature's shadow.bin as 48 successive, tightly packed 48x48 RGBA8 tiles in the above clip order. Each tile is a 48x48 floor grid, one column per 4 world units with 32 vertical bits in little-endian RGBA, z origin -16 world units; bounds JSON contains one conservative occupied-world-space AABB per frame. Canonical direction is east; surfaces are triangle-sampled at no more than one world unit before voxelization, preserving separate grounded legs and gaps. Sprite pigment and cast-shadow surface geometry are from identical procedural mesh poses, at two world units per native texel.

The eight-direction sheets and frame-by-frame motion sheets are direct native render outputs, not alternative mockups. Larger turnaround sheets use integer 3x nearest-neighbor solely for inspection. Run the Godot woodland_beast_art_test.gd regression after import to check the actual imported atlas registrations, pivot, clip offsets, opaque contact bitmap, material mask and neutral recovery. Runtime registration and real scene combat checks are supplied by the integrated enemy behavior pass.

For a scoped boar regeneration after importing the native sheets:

    godot --headless --path abbey4 --script res://tools/bake_enemy_masks.gd -- --boar-only
    godot --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd -- --boar-only
    godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- /absolute/path/to/boar-manifest.json

The last one takes a single-entry copy of the boar record from the shared manifest, with absolute tile/bounds paths. Boar retains frames 624–671 in the shared shadow atlas. The artwork regression checks that both actual bright ivory hooks occupy at least five contiguous native rows in every standing pose (304 directed frames excluding the deliberately rotated Fall poses); an old downward-looking three-row tusk fails this check.

Run `godot --headless --path abbey4 --fixed-fps 60 --script res://tools/bear_double_attack_test.gd` to verify both distinct contact frames, normal armor/guard/invulnerability, floor re-entry and Studio playback; omit `--headless` for actual Demo screenshots and graphical proof.

The 10-frame Fall clips now buckle their legs, lower the muzzle and then roll onto a flank with independently flexed and outstretched paws. Run `blender -b --python asset_sources/woodland_beasts/rebake_fall.py` to replace only the 80 Fall cells per species and corresponding 10 physical caster tiles. Original Idle, Walk, Strike, Recoil and sporadic idle-action pixels and pose indices are unchanged.
