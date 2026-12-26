# Settlement editor terrain

`editor_ground.py` compiles the editor-only native pigment in
`abbey4/art/settlements/editor_ground/{town,village}`. Run from the repository root:

```sh
python asset_sources/settlements/runtime_maps/editor_ground.py
```

This calls the same production Builder unshaded-ground function and existing
drainage composer; it does not rewrite either shipped layout or shaded tile.
The actual ground uses exact RGB bytes (lossless indexed PNG only if a complete
round-trip equality check succeeds). Original animated drain pixels are retained
in a separate raw, unshaded alpha-masked atlas. This allows buildings and trees
to move without leaving a former baked shadow. The editor-only paint materials
are small native world-registered repeat tiles: terrain source pigment plus
periodic jittered stone cells (336×348 cobbles, 408×360 setts), whose owner hash
and broad warp wrap at whole physical stone counts. No resampling or mirrored
lighting. The existing actual base never receives them until painted.

`settlement_editor_ground.gd` lazy loads this editor-only art. Coordinates from
the layout and stroke history are projected world units. Exactly 2 units = 1
pixel, ground depth is half horizontal. Strokes store `material`, `width` (world
diameter), and `points` (world coordinates). The first dab and swept segments
are deterministic, using native world-position grit and a ragged edge. Erase
restores the original pigment. A UI can paint incremental strokes, acknowledge
a finished matching history via `accept_strokes`, or undo and replay using
`reset_strokes`. Edits never modify source images in-place.

Dirty native regions affected by brush or old/new object bounds are composed
by a max union of catalog grayscale shadow masks at their original frame and
anchor; masks never add together. The original ground equation uses the exact
production RGB byte rounding for the 29% solar shade. Raw water animation
frames receive the same mask; terrain-brushed sections no longer repaint the
old water through new ground. Unedited tile images remain the built-in original
bytes rather than extra saved copies. Export writes updated ground and flow
images to the caller's staged revision directory and returns manifest paths; the
layout model owns atomic publication and save/override policy.

Verification with the full catalog:
```sh
godot --headless --path abbey4 --script res://tools/settlement_editor_ground_test.gd
```
This independently recomposes every native tile and water frame, compares all
bytes against the shipped maps, deletes and restores an object, tests a
stroke across a tile seam against the live preview, replays history/undo, and
reads the actual exported PNGs back. Source terrain/brush material is also
audited visually at 1× and 2× native texel pitch.
