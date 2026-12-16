# Lord's Will — 3D demo

Launch Play.cmd or open project.godot in Godot 4.8. The game is silent.

Use WASD to move, aim with the mouse, click once for a wide slash or twice during windup for a long, narrow thrust and hold right click to guard. Raising the shield within 0.22 seconds of a hit parries. The white guard arc loses 34% per block or 8% per parry and starts repairing after 3.2 seconds without blocking. A full break hides the reticle and disables guarding for five seconds. Turning toward enemies pushes them to the pointed guard arc. The rear stays exposed. The knight's light flickers in a circle as you turn. Space jumps, F11 toggles fullscreen, Esc opens the pause and debug menu, R restarts and Q quits while paused. Save writes combat-tuning.json in the project root for both demos. Hold left click for repeated attacks. A swing costs five stamina. Space costs 20 by default. Turn with the mouse during a jump to attack or block independently of travel.

The pause menu offers a camera distance slider from 0 to 100 (default 20, equivalent to the old Far), God mode for infinite health and stamina, and Spawn random enemy. Resume to fight the new enemies. The limit is 12 active enemies.

- **F3** starts a fresh Amphisbaena duel in the eastern chapel, replacing the current encounter. The same dragon also appears in wave three.
- **T** clears the encounter for free exploration. Press T again to restart normal combat.
- **F2** toggles the CRT pass. The underlying image keeps its ordered dithering.
- Follow the red runner north from spawn to the giant skeleton. You can walk all the way around it. The ruined passage to the left of the king leads to the brazier. The right passage opens above the transverse wall. Both demos use the same camera slider and keep the knight centered.

## Rendering and source files

At distance 10 the 320 × 180 scene covers 640 × 360 gameplay units. Two orthographic cameras view the same world from different distances along one axis. Their images contain unlit colour and surface data. The camera pitch is 45 degrees. Scaling the ground depth and height by the square root of two preserves the 2D coordinates. The final light, dither and CRT shaders and 640 × 360 interface match the painted game.

- **north.gd** defines the ground collision shapes for the giant. **blade.gd** shares the six slash paths and hit sector with the 2D game.
- **combat.gd** contains the shared room layout, collision, routing, state machine, camera and input.
- **painting.gd** sets up the cameras and the F3 duel. **stage.gd** places the meshes, samples the imported animation and draws combat effects.
- **sanctuary.gd** builds 3D walls, rocks, floor, arches and brazier from the same world coordinates. The procedural engraving from **paving.gd** supplies the ground texture. The 2D portrait remains in the HUD.
- **patina.gdshader** supplies vertex colour, facet shading, material identity and height to the two cameras. **lantern.gdshader** casts light across the common gameplay footprints. Occlusion is an artistic ground-plane approximation. Foreground cover blends into the projected flagstone texture, and the knight has depth priority. Close-up intersections between limbs and scenery can still occur.
- **workshop/Amphisbaena Animated.blend** is a copy of the original 3D Model Test scene. **workshop/amphisbaena.py** exports the skinned mesh and its 29-bone rig to **assets/amphisbaena.glb**. Idle, Walk and Bite are the three existing actions. The game controls playback speed and samples the bite at 45% on impact. The original demonstration action translates the whole creature, so it is excluded. Blender material swatches become vertex colours.
- **workshop/Regent.blend** and **workshop/Cantor.blend** are the crowned skeleton and red-robed caster. They have separate generation scripts. **workshop/Vigil.blend** contains the earlier assembly with the knight and Grinning Penitent. The live scene assembles these models in Godot. The earlier basilica, single-headed Drake and tarnish shader are unused studies.

## Rebuilding and checks

The game runs entirely from this folder. From the project directory, run the following after changing the corresponding files. Regeneration overwrites generated outputs. Run each Blender script with the Blender 5.2 background interpreter. The Regent and Cantor scripts reuse mesh helpers from forge.py.

```text
blender -b --factory-startup --python workshop/amphisbaena.py
blender -b --factory-startup --python workshop/regent.py
blender -b --factory-startup --python workshop/cantor.py
godot --headless --import
godot --headless --fixed-fps 60 --script res://workshop/controls.gd
godot --headless --fixed-fps 60 --script res://workshop/passages.gd
godot --headless --script res://workshop/routes.gd
godot --headless --script res://workshop/routes.gd -- --elite
godot --headless --script res://workshop/rig_check.gd
godot --audio-driver Dummy --fixed-fps 60 --script res://workshop/lighting.gd
godot --audio-driver Dummy --fixed-fps 60 --script res://workshop/duel.gd
```

Run **workshop/sync.ps1** after changing shared sources in the adjacent abbey4 project. It copies abbey.gd into combat.gd, both post-processing shaders, the HUD, paving and the controls, passages and lighting tests. The projects are independent at runtime. The cameras track the same point and change orthographic size together.
