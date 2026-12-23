# Optional campfire alternatives

The selected default is **C: Ragged Flare**, shared by dungeon and field camping. The former flame remains archived at camp_flame.png. These three candidate atlases are standalone choices for the same **36×30 native texel** frame, hearth anchor (18, 26), four 32-frame banks, 16 columns and 14 FPS. No camera scale, camp ground, spark cadence, material setup, or physical illumination differs between the comparison captures.

| Choice | Asset | Burning pattern |
|---|---|---|
| A — Forked updraft | `abbey4/art/dungeon_props/flame_candidates/camp_flame_forked.png` | Two irregular tall fronts that converge, split and fold around one hot fuel bed. |
| B — Rolling hearth | `abbey4/art/dungeon_props/flame_candidates/camp_flame_rolling.png` | Lower, broader bed of turbulent coalescing fire, moving through the crossed logs. |
| C — Ragged flare (selected) | `abbey4/art/dungeon_props/flame_candidates/camp_flame_flare.png` | Stronger directional draught, with a higher asymmetric rolling crest and cooler torn edges. |

The reproducible source is `asset_sources/dungeon_props/bake_campfire_alternatives.py` (NumPy and Pillow). It evaluates a combined burning parcel field in three projected depth slices, advected multi-scale periodic noise, temperature folds, breakup at thin edges and a compact bright core. No supersampling, anime-like tendrils, uniform opaque silhouette, or copied photographs. Natural fire silhouette references: [Wikimedia Commons' Bonfire flames](https://commons.wikimedia.org/wiki/File:Bonfire_flames_(Unsplash).jpg) and [Campfire Flames](https://commons.wikimedia.org/wiki/File:Campfire_Flames.jpg). All artwork is original procedural geometry.

Run `python asset_sources/dungeon_props/bake_campfire_alternatives.py` from the repository root to regenerate the candidates without touching `camp_flame.png`; optionally set `--previews` to an output folder to generate the native contact sheet and looping GIFs. The optional test script `abbey4/tools/bonfire_alternatives_preview.gd` validates all three sprite atlases, their bank seams, native draw path and the chosen default. Run it with Godot's actual Compatibility renderer to capture the same in-context camp, with frozen camera and lighting, to the temporary output folder. The test only assigns `CampFlame.preview_atlas` in its own session; clearing it restores Ragged Flare. The two unused candidates and the previous atlas remain available for comparison; no save option is needed.
