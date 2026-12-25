# Directional natural animal idle actions

These stand-alone additive sources use the original canine, woodland-beast and rat procedural rigs and their native authored shaders/material maps. No scale changes, mirrored light, rotated flat sprites, generated pixels, or replacement of approved Idle/Walk/Strike/Recoil/Fall/Bow/Play/Stalk/Leap art. All five action-only Blender files retain named editable anatomical pieces, one shape key per action frame, timeline, materials and orthographic setup. The original source rigs are left intact.

## Natural motion references

- [Romero et al., Social Modulation of Contagious Yawning in Wolves](https://pmc.ncbi.nlm.nih.gov/articles/PMC4146576/), and [free-ranging dog ethogram](https://pmc.ncbi.nlm.nih.gov/articles/PMC12396295/): natural canid yawning opens the mouth while the eyes narrow/close, unlike an aggressive tooth-baring expression. These are prolonged stationary actions: lowered mandible rotates from its real hinge, skull slightly lifts and stretches forward, eyes narrow, incisors/canines emerge within the actual 3D oral geometry, then it returns to rest. No redrawn attack frame or tail-wag replacement.
- [Alaska Department of Fish and Game, Living in Harmony with Bears](https://www.adfg.alaska.gov/static/home/library/pdfs/wildlife/research_pdfs/living_harmony_bears.pdf) and [observed non-vocal open-mouth behavior in bears](https://www.mdpi.com/2673-7159/6/1/17): the bear yawn is a distinct, stationary open-jaw shape, keeping four planted feet; authored muzzle, hinge, palate, narrow eyes and warm ivory teeth move coherently.
- [Wild Pigs: Biology, Damage, Control Techniques and Management](https://www.wildpiginfo.msstate.edu/pdfs/SRNL-Mayer-Biology%20Damage%20Control.pdf), rooting behaviour section: a boar forages by using its snout for pushing/scooping motions. The neck and head pitch down to natural soil height, then perform repeated restrained forward and lateral snout sweeps; existing upward tusk arc rotates with the head, not independently. Tail tip flicks while hooves remain planted.
- [Kalueff et al., Neurobiology of rodent self-grooming](https://pmc.ncbi.nlm.nih.gov/articles/PMC4840777/) and [rat grooming syntax lesion study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6579135/): paw/nose, unilateral cheek, and bilateral head wash are distinct phases. Giant Rat stands/sits over its rear haunches, with grounded hind feet and tapering tail maintaining the existing ground origin; the bent forelimbs lift toward its mouth and sweep alternating cheeks and then the head.

These references inform motion anatomy and sequencing, not a tracing of third-party frame art. All mesh surfaces, trajectories, materials and native rasters are original project geometry.

## Native atlas contract

| Canonical family | Clip | Appended frame index | Added frames | Playback |
| --- | --- | ---: | ---: | ---: |
| wolf, dog | Idle Yawn | 100 | 16 × 8 headings | 1.60 s |
| bear | Idle Yawn | 48 | 16 × 8 headings | 1.80 s |
| boar | Idle Root | 48 | 20 × 8 headings | 2.40 s |
| giant_rat | Idle Groom | 38 | 24 × 8 headings | 2.40 s |

Each coat receives the same native contact geometry and material regions, with its approved pigment. All 2,208 additional coat-specific frames are opaque-alpha registered with specular/relief and palette resources. The 27,552 original pigment/material/palette cells were decoded and compared byte-for-byte against the approved baseline; none changed. All additional cells are nonempty, connected, and padded by at least one transparent native texel. The first and last new frames copy the exact approved native Idle frame 0, including source bytes. Imported texture alpha-border processing can populate RGB in hidden transparent texels; every visible endpoint remains identical. Yawning exposes additional ivory pixels in the relevant face-visible headings and physically occludes teeth behind the skull.

The separate canonical occupancy tile streams contain 92 additional real triangle-derived 48×48 RGBA height columns. Their endpoint tiles and bounds exactly match the old canonical neutral pose; all 1,102 previously packed tiles were verified unchanged during the scoped append. The ordinary runtime shadow packer gets a separate model key per family rather than extending/reindexing the old model ranges. Detached Test uses actual near-floor occupancy on these actions, not the generic circular patch at an outdated center; raised rat paws no longer appear disconnected from the ground.

## Reproduction

From the repository root, using Python + NumPy + Pillow and Blender with NumPy:

```sh
python asset_sources/animal_idles/bake.py
blender -b --python asset_sources/animal_idles/bake.py -- --models-only
godot --headless --path abbey4 --editor --import
godot --headless --path abbey4 --script res://tools/bake_enemy_masks.gd -- --animal-idles-only
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- "$PWD/asset_sources/animal_idles/shadow_manifest.json"
godot --headless --path abbey4 --script res://tools/animal_idle_art_test.gd
```

Append is idempotent and preserves the existing source prefixes; `--kind wolf` (or any of the five canonical names) rebuilds just one. Original scripts' Blender entry points still run on direct invocation; import guards allow this additive bake to call their original pose/raster helpers. The rat color variants use the exact established material-response formula; runtime shares the canonical rat hit mask. The source contact sheets are native-grid views; runtime Test button names are Yawn, Root and Groom. Movement or a deliberate attack interrupts a voluntary idle action; combat animations retain their existing timing. The common Studio path also accepts Hare/Doe/Stag's independent Idle Dig/Alert/Paw clips.
