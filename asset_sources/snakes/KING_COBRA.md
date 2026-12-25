# King Cobra

A fourth serpent type using the revised, longer native body centreline and original chest-high attack rhythm. The physical upper-neck rings widen to form a hood: each section retains its centre and tangent, expands along its local lateral axis, and becomes thinner along its perpendicular axis. The wide upper neck narrows into the skull and merges smoothly into the normal anterior torso. No sprite rescaling or overlay. The species uses an olive-brown and pale-ochre pigment family, restrained cervical bands and the same face/material model as its kin. Warm deep red and light-orange ventral flap pigments are actual physical cervical face materials, categorized as underside for editable palette swaps. The rear hood retains olive-brown scale bands.

The hood lies close to the ordinary neck while moving; the 16-pose strike clip opens the ribs as the front body arches, keeps them spread for the contact phase, then folds on recovery. Native cervical width (actual model geometry) is 6.45 texels folded, 23.97 at full spread (formerly 17.98), and 6.45 after recovery. The unchanged front body uses the same fixed-size head and raised attack height as Giant Snake. Exact contact, material normal and 3D shadow tiles come from those posed meshes.

Run from the checkout root with Blender's Python (4.3.2 verified; compatible with the shared source workflow):

```sh
blender -b --python-exit-code 1 --python asset_sources/snakes/bake_cobra.py -- /tmp/serpent-shadow
blender -b --python-exit-code 1 --python asset_sources/snakes/bake_cobra.py -- /tmp/serpent-shadow --audit-only
```

The shared source must be the revised head-to-tail gait and longer `bake.py` and 112-texel safety-cell `pack_atlases.py`. The command produces only King Cobra's editable `.blend`, exact registered native color/normal/palette atlases, lossless packed metadata, review/motion sheets, and per-species audit/packing JSON. It also writes `king_cobra_tiles.bin` and `king_cobra_bounds.json`; copy these as `asset_sources/enemy_shadows/creature_tiles/king_cobra.bin` and `.json`, then run the ordinary manifest-based shadow merge, mask bake and native preview bake described in `../enemy_shadows/README.md`.

Full bake: 50 animation poses and 400 directional frames. Exact three-plane reconstruction, 82.60% transparent area reduction, 768×1137 packed page, max/median projection error 2.043/0.641 native texels, no remaining detached texels. The new caster uses its own 50-frame geometry stream and must be appended after the existing 808 shadow frames; none of those original frames are altered by this addition. `king_cobra_test.gd` exercises the actual Game Flow/Dungeon stage, native registration, Studio Test movement/strike, timed ordinary bite damage and exact flared pose shadow binding. The independent stable ID `king_cobra` is available via Enemy Spawner and Sprite Studio, without introducing new natural spawn weights or poison-bite behavior.
