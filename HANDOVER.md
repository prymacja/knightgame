# Lord's Will · Godot 4.8 · 15 December 2026

**Develop and test abbey4 only.** Launch [abbey4/Play.cmd](abbey4/Play.cmd). The 3D demo is retired. Leave it untouched and do not run the old sync script.

- **abbey4** starts with a cape-free pixel knight and the 16-direction Grinning Penitent, Cantor and Amphisbaena. F4 swaps the knight and both demons to the older painted versions. The retired Warden sprites and sentinel experiment are inactive. The dragon appears in wave three and F3 starts a fresh duel.
- You start on the red runner. Follow it north through the passage to the enlarged crowned giant. T enters free exploration, T again restarts combat, F2 toggles the CRT, R restarts and Esc pauses. Go left through the breach around y=350 for the brazier. Go right around y=280 for the chapel.

## Handover for 16 December

Continue in abbey4 only. This folder has no local Git checkout. Use the GitHub connector for prymacja/knightgame and preserve unrelated changes. Attack linger now pauses the swing at full extension (zero-based atlas frame 9 of 14) for the selected number of physics ticks before playing recovery and fading the arc. The old code cached a recovered pose and applied an opacity floor. Run tools/attack_hold.gd with Godot 4.8 and --fixed-fps 60 using a renderer to verify the atlas cell, hold duration and fade. tools/slashes.gd disables intentional linger to detect impact stalls. If further tuning is requested, inspect moving and airborne attacks and double-click stabs at maximum attack speed. Preserve the existing inner and outer damage rules.

## Combat verification

Down-left blade and trail draw over boots. Penitent Strike has 60 frames. Point-blank blocks compress from rest, interrupted launches unwind the crouch and airborne blocks continue into a landing. Hits refresh hit_stun while separation and impulse decay keep running. Wind, lunge and chant preserve velocity and timers. Verified three consecutive blocks through shield break and inspected the down-left swing in Godot captures. tools/leap.gd passed 36 impact cases and 19 landing sequences. With a renderer at 60 fps, tools/slashes.gd passed all six swings and tools/stun.gd passed 12 sustained chains and three committed attacks.

## Penitent leap and combat effects

Abbey4 uses tools/bake_penitent.gd to read the archived model and generate 1,696 2D poses. Reimport after baking. The basic demon's spec atlas contains camera-space normal XY and a horn mask. The bake removes disconnected pixels in both layers. The demon takes off at 116 units without windup. During its 0.30 second leap each physics tick checks the extended arms against the shield or body before separation. Contact debits guard immediately and the reticle catches up at 360 points per second. A blocked Penitent continues from its contact pose through the last 0.32 seconds of landing with the original heading. Run tools/leap.gd for 36 impact cases. The dragon has independent bite timing.

Wear, saturation and lighting dithering sliders run from 0 to 2. Brightness scales the lantern and brazier from 0.1 to 2.5. Defaults are 1. Slash trails stay white. Floating combat text is disabled. Zero wear clears generated decorations and water while preserving combat blood. Blood uses its own floor material with blue tag 0.32. Hit particles follow swing direction, and chunks bounce before settling into the paving layer. The footage Abbey4-leap.mp4 shows a scripted fight and wear changes. Use the actual renderer for tools/slashes.gd, allowing at least 900 frames for the approach and leap tests.

## Weathering, shadows and zoom

The seed in abbey4/weathering.gd drives separate streams for each stone and type of detail. It sets the chipped edges, cracks, pebbles, root tufts, vines, webs and water. weather.gdshader bakes the lichen, silt and wetness field once per scene. Paving encodes shallow puddles in the slab map with red below 0.1 and blue above 0.55. The lantern shader combines the field with material data and calculates the flame reflection on each frame. Plants and puddles are visual details with no collision.

Wall receivers test the front plane of their own collider and reject light from behind. Adjacent walls sharing a baseline use a horizontal tie break. Zoom crops the fixed lit image before the HUD and CRT passes. Sword hits, blocks and basic demon impacts preserve the swing clock.

Run Godot 4.8 from abbey4 with --fixed-fps 60 --script res://tools/zoom.gd and the same options for lighting.gd and slashes.gd using the GPU. The zoom test freezes the wick and compares the central region during rapid distance changes. The lighting test checks the hall corner from behind and lit brickwork from the front. Abbey4-weathering.mp4 in the capture folder uses position cuts and scripted inputs.

## Verified wall depth and slash collisions

Abbey4 only. This supersedes older wall and slash notes. Walls below the knight still occlude him. When his feet are south of a wall, the wall stays opaque and draws before him and the trail. Floor specular strength now matches vertical masonry. Iron was rebuilt with a projected 45 degree downward blade along facing and persistent fading trail geometry. The projection was derived mathematically. Compared with the archived forge.py warden grip. Its blade follows facing and rises. Abbey4 uses the requested downward inclination.

The active renderer records enemy poses and tests trail alpha against sprite masks in painting.gd. The next physics sweep consumes those contacts once per swing and retains the line of sight check. Headless and F4 still use the sector. A GPU run of slashtest.gd in the capture folder reduced a demon from 3 to 2 HP. Contacts accumulate between physics ticks and clear on consumption. The shader blends the trail over lit surfaces without changing their light receivers. The reticle uses the same foreground walls as the knight. Masks are prepared at startup. Run Godot with --fixed-fps 60 --script res://tools/slashes.gd on a GPU. All six swings hit an approaching demon once and missed a distant target. Controls, passages, lighting and dragon passed. The capture folder contains Abbey4-six-slashes.mp4 at normal and half speed, plus corner0.png and corner3.png for wall depth.

## Previous abbey4 rendering pass

The knight now carries the sword on the anatomical right and shield on the left. The iron generator has been run and reimported. The trail is behind the knight. Both passes draw the knight before the giant and foreground walls. During overlap the whole skeleton fades to a minimum of 51% opacity so rib openings stay distinct. The guard_mask shader clips the reticle against wall and bone tags, including paths crossing a narrow wall.

Paving._slab writes a second cached texture with the actual stone outlines, a stable tilt for each stone and weaker edges. The lantern uses that texture for reflections and slower flame motion. Ceiling cuts use height code 100 and have no specular response. The front courses remain lit and opaque when approached from below.

Controls, passages, dragon and GPU lighting checks passed after this change. The new lighting checks cover guard clipping in the right hallway, black wall tops, lit faces, gaps in ribs and skull occlusion. The old expectation of a knight drawn in front of the ribs is obsolete. Abbey4-depth.mp4 and hand-match.png in the capture folder document this pass. The video uses scripted poses and position changes. The performance figures below predate this pass.

## Current controls and tuning

Esc opens the compact pause and debug menu. Save stores the combat and environment sliders, camera distance, blood trail toggle and God mode in the existing root combat-tuning.json. Reset defaults uses the player's December 15 tuning. Check the file before changing defaults again. Distance runs from 0 to 100 and keeps the knight centered even at map edges. The default distance is 40. God mode is on by default. Attack speed is 1.40× and the ground step multiplier is 0.20×. God mode supplies full health and stamina while the shield still takes damage. Spawn random enemy adds a Penitent, Cantor or Amphisbaena to the current level or exploration, up to 12 enemies. Resume to fight them.

The mouse wheel adjusts distance in steps of two. Space starts a glide lasting 0.54 seconds divided by jump speed (1.15× by default), about four art pixels high. Travel follows the current or last movement, falling back to aim before the first movement. The mouse turns the knight during the glide. Jumping costs 20 stamina by default. A slash costs five stamina and deals one damage. A stab costs 7.5 and deals 1.5. Slashes track aim throughout the swing and rotate the trail and collision mask together between sprite headings. Test the GPU path with tools/aim.gd at 60 fixed fps. Hold LMB to keep swinging. The attack and guard states carry through takeoff and landing. Space and LMB are latched independently. A simultaneous click and jump with enough stamina for the jump can spend down to zero. Grounded slashes step forward. Thrusts push farther. Hits and movement while injured add blood without black borders.

The old wetness comparison room is gone. Reflectivity varies across stone and drops on moss and dust. Recesses stay matte and floor highlights roll off to keep attacks visible. The warm glint follows the flame across stone. The red runner and deep joints stay matte.

## Rendering and gameplay

The lantern follows the knight with feathered radial falloff. The wick uniform drives flame motion, seven shadow samples, intensity, radius and specular reflections. The mouse turns the character independently of the camera. Hold RMB to raise the shield. The HUD uses the original art/objects/shield.png and combat reads its opaque pixel runs at the same scale. Facing a nearby enemy pushes it out to the edge. The rear stays open. Blocks cost 34 points and timed parries cost 8. Normal repair begins after 3.2 seconds without blocking at 14 points per second. Releasing guard preserves both wear and the timer. A break staggers the knight for 0.45 seconds and hides and disables the shield for 5 seconds. The green bar tracks stamina for jumping and attacking.

The Penitent leaps immediately. The dragon and Cantor prepare for 0.41 and 0.65 seconds respectively. The Cantor marks its target with a gold sigil. Kills add a randomized pool and fragments to the paving display list for the current run. Hits spray brief particles.

Static paving and two masonry atlases (pigment and material data) render once at startup. Blood, wall fades, lighting and shadows update live. Keep new dynamic details outside the cached artwork.

The pigment, material and lighting buffers stay at 1280 × 720. Distance 20 shows a central area of about 427 × 240 pixels. The HUD is composed before CRT processing. The blue channel in the material buffer selects the receiving surface. On masonry, red and green hold projected height and the collider index. Blue from 0.94 to 1.0 encodes fine relief for recessed mortar and raised brick faces. The lantern uses surface normals and Fresnel highlights on stone and sprites. On characters they hold reflection and gloss. The lamp tests a ray to the receiver using the same wall and boulder footprints as collision. Keep the shader arrays in sync with the 15 walls and 11 rocks. north.gd defines 18 capsules for the low ribs, forearms, hands and fingers at (824, −1100). Movement, pathfinding and melee use these capsules. The gap between the ribs is walkable up to the spine. Low bones cast short moving shadows. The mask in regent_fade.gd compares the knight's pose with the bones and fades the entire giant according to visible coverage during overlap. Walls and rocks fade independently.

## Northern hall verification

Abbey4 passed tools/controls.gd, tools/passages.gd and the GPU pixel checks in tools/lighting.gd. The movement checks cover entry into the ribs, contact with the spine and walking around the giant. Abbey4-update.mp4 uses scripted positions and inputs to show the jump, slash, thrust and northern hall. Stationary exploration at (824, −1030) at distance 100 on an RTX 3060 with VSync off fell from 3,621 to 31 draw calls and 60.22 to 0.97 ms per frame over 50 frames.

## Verification before the directional sprite update

- Both demos passed controls, three-wave autoplay, passages and GPU lighting checks. The lighting test reads actual pixels behind a wall during an attack, with and without the CRT effect, and formerly verified the knight remained in front of the ribs.
- Both enemy sizes reached attack range on 64 routes each. The 3D rig check observed motion on 29 bones for all three imported clips. The duel check saw the hit 0.9 seconds into Bite. The first attack was also parried during a separate input replay.
- The 3D geometry uses ground-plane occlusion to match the pixel game. Model extremities may overlap nearby scenery. The wall cutaway in 3D blends toward the ground texture. Both versions use the same dragon reach and bite timing.

## Pixel knight

The 2D knight uses original pixel patterns and 2D animation paths from abbey4/tools/iron.gd. From abbey4 run `godot --headless --script res://tools/iron.gd` then `godot --headless --import` to rebuild the color, specular and blade trail atlases with matching frame metadata. A single LMB press cycles the six wide slash animations (horizontal, rising and falling in both directions). A second press during windup (0.20 seconds divided by attack speed above 1×) converts the same attack into a 124-unit piercing thrust. All regular attacks use the 73-unit, 173-degree sector from blade.gd. The trail follows that sweep at the sprite’s facing, with a small height offset for diagonal cuts. Both include the target's body radius. Jump and AirGuard share hand anchors with walking and guarding across eight directions. Rear views draw the sword before the legs. Airborne attacks use the same leg pose. The iron atlas stores starting cell and direction count per clip. The other atlases store starting frame. F4 comparison mode has its earlier painted moves.

## Historical sprite generation notes

The existing sprites are ready to use. The following records the original bake process for provenance. Leave the archived project and generated enemy sheets alone during normal abbey4 work.

The project root archive Amphisbaena-before-pixel-pass.zip holds the Blender source, GLB, original sheets, atlas metadata and previous bake and drawing scripts. The source rig remains available in abbey3d/workshop.

Run the following from abbey3d with Godot 4.8 on a GPU. Each invocation replaces the matching sheets and metadata in abbey4/art. Reimport abbey4 once after baking.

```text
godot --fixed-fps 60 --script res://workshop/bake_sprites.gd -- penitent
godot --fixed-fps 60 --script res://workshop/bake_sprites.gd -- cantor
godot --fixed-fps 60 --script res://workshop/bake_sprites.gd -- amphisbaena
```

workshop/poses.gd samples the dragon's rig and poses the separate body parts of the two demons for each view. bake_sprites.gd reduces shading to color bands with ordered dithering anchored at the figure's ground origin and captures matching material maps. Each sprite texel covers one cell in the 320 × 180 scene.

## 2D Amphisbaena

The painted game uses only sprites at runtime. Run Godot 4.8 with a GPU from abbey3d using `--fixed-fps 60 --script res://workshop/bake_sprites.gd` to regenerate the two PNG sheets and the pivots in abbey4/art/amphisbaena.tres. This overwrites the generated sheets. Reimport abbey4 before testing. The 3D game still uses the original rig.

The 16 headings each have 40 idle, 20 walk and 32 bite poses from the original rig. The first atlas frame for each action is 0, 40 and 60 respectively, with directions interleaved. The registered pivot is at the rig's ground origin. Preserve lossless import without mipmaps to avoid bleeding between nearby cells. In abbey4 run `--headless --fixed-fps 60 --script res://tools/dragon.gd` for duel, contact and final-wave checks. A scripted 2D duel with a successful parry is recorded in Amphisbaena-2D.mp4 in the capture folder.
- The side-by-side scripted camera capture and a separate recorded dragon duel are in C:/Users/adrsk/.codex/visualizations/2026/12/14/01a274a6-3996-76a0-971d-f7db67e5d874/Throne-room-comparison.mp4 and Amphisbaena-in-Godot.mp4. The capture scripts in that folder are walkthrough.gd and parry.gd.
