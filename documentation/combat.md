# Combat

## Scope and ownership

The active implementation is [abbey4/abbey.gd](../abbey4/abbey.gd). It owns input, physics, attack and guard state, damage, movement and hit resolution. [blade.gd](../abbey4/blade.gd) defines shared reach and sweep geometry. [painting.gd](../abbey4/painting.gd) draws the knight, trails and effects, and samples the combat mask against enemy sprite masks. [lantern.gdshader](../abbey4/lantern.gdshader) composites the trail. The debug settings live in [tuning.gd](../abbey4/tuning.gd). Work in `abbey4` and leave the retired 3D demo unchanged.

## Current operation

- The directional knight paints a three-stage ribbon along the projected weapon tip during frames 4–9, then fades it in recovery. The sword and mace retain their different visible sweep lengths. Torch attacks instead render a compact bright torchhead with a directional licking flame tail as part of the held sprite. The same native collision trace remains active. The profile Rise and Rise Reverse arcs use 68% of their original angular travel and recover in front of the visor. A thrust tapers from the grip to seven art pixels beyond the weapon tip.
- The torch and lantern use the same torso-centered, synchronized eight-sample area light across movement, heading and attack frames. Actual light power pulses, while the self-luminous flame pigment remains bright even if the physical emitter is dark. Torchheads animate with the striking hand using compact native directional tails during frames 2–11 and return to the six-frame 14 FPS standing loop during recovery. Occasional embers leave the visible striking flame, rise in world space, cool through four pigment steps, and expire; they carry no hit or light source. The near shield keeps its depth during side-on attacks.
- Run `tools/weapon_layers.gd` headlessly for south shield coverage, either hand, all eight headings, ground and aerial strikes, torch position and trail contact. It writes `knight-weapons.png` in the Windows temporary directory.

- The standard HUD shows the full crest beside the health and stamina bars. A small circular marker follows the aim direction at the regular slash range of 73 world units from the swing pivot. It tracks jumps and zoom. Attacking or guarding hides the marker. The marker, shield and weak guard fade over 120 ms while combat uses the immediate input state.
- Right mouse retains 46% walking speed with metal, 58% with wood, 70% with a buckler and 80% without a shield. Shieldless aim shows the small reticle and keeps normal idle, walk and jump poses. Only an eligible weapon and light combination gets the existing single weak block.
- Left click starts a slash and holding repeats it when recovery and the pose hold allow. A second click during the tap window converts the attack to a stab. Ordinary attacks cycle through six horizontal and diagonal cuts. A held button never selects the stab by itself.
- Reach changes with the projected weapon and pose. A slash costs 5 stamina and deals 1 damage. A stab costs 7.5 and deals 1.5 damage. The first click pays the slash cost, and converting to a stab charges the difference.
- `swing` advances in physics. `swing_phase()` accelerates the cut through its strike and eases recovery. `attack_linger_frames` holds the full-extension pose for a number of physics ticks. The held frame is index 9 of the 14-frame attack clip. The sword/mace trail remains visible during the hold and fades during recovery through `trail_alpha`; torch strikes suppress only this visual alpha, not the trace used for combat.
- The renderer and hit test share the same per-frame attack trace; the torch flame tail is visual-only. The physics tick consumes overlap between its painted pixels and the posed enemy. During recovery the mask remains active while visible. An inset overlap controls knockback. Clear paths and one hit per target per swing still apply. The same mask checks the generated outlines of breakable rocks. Headless checks reuse the pose transforms, and the F4 comparison view uses the modular knight during strikes.
- Right mouse holds guard when the knight is able to raise it. The shield silhouette is read from `abbey4/art/shield.png` as pixel runs and expanded by enemy radius for contact. The shield pushes away frontal enemies. Rear attacks can reach the player. A block costs 34 shield points, or 8 within the 0.22-second parry window. The displayed bar follows the true value quickly. After 3.2 seconds without a block, normal repair is 14 points per second. Releasing guard does not reset damage. A broken shield is unavailable and hidden for 5 seconds.
- Space queues a short directional jump. Travel locks to the preceding movement direction while the sprite can face the mouse. Jump and attack inputs are latched independently, so simultaneous input can trigger both. An attack can continue in the air. Guard is compatible with a jump when the guard conditions permit it. Movement and jump tuning affect distance, duration and stamina use.
- A slash can step the knight forward. Hits emit directional particles and blood on the floor. A kill spills blood and sends chunks into a short simulated bounce. Injured actors leave a trail based on damage and distance traveled. The floor retains the marks for the current run.

Settings → Visuals → VHS / CRT strength adjusts the shared screen effect from 0% to 100% in menus and gameplay. Save persists the value. The stationary menu stock and stippling are independent of CRT motion. Wear and Dithering adjust their intensity.

Pause → Settings → Mechanics controls movement, attack speed, jump, push strength and pose linger. Save writes the values to the root `combat-tuning.json`. God mode under Admin Commands supplies health and stamina while leaving shield damage active. `tuning.gd` contains fallback defaults and ranges, while an existing saved file takes precedence.

The [equipment model](equipment.md) gates new attacks and guard, and scales player damage from equipped armor. The starting loadout preserves previous combat values. Kills award 5 gold for a Penitent, 8 for a Cantor and 15 for a dragon. Gold carries to the [town shop](world-map.md) during the session.

## Reticle scale

The sword ring, pointer and guards draw into the lit viewport before zoom. Each mask texel occupies two world units. The weak guard uses a compact 21 × 10 mask in `abbey.gd` with a 46-unit forward tip. Rendering, contact and impact particles use the same mask geometry. The shield uses its original texture. Check both guard silhouettes, north-facing overlap and the ring at multiple zoom levels with `tools/expedition_render.gd`.

## Implementation guidance

1. Keep input collection separate from physics resolution. Preserve simultaneous jump and attack and the double-click distinction. Track one hit per target per swing across both masks.
2. Check the painted tip against its sprite and test contact on both sides of the last visible pixel. Test both a moving enemy and a corner occluded by a wall. Headless tests cannot verify the rendered mask path.
3. Use physics ticks for pose linger and preserve the fractional attack time for recovery. Keep the hold and fade independent of display frame rate. Avoid resetting the shield on release or changing a committed enemy attack when applying hit stun.
4. When adjusting assets, keep blade, shield and body anchors consistent across directions. Preserve the existing directional atlas metadata and matching specular and trail sheets.
5. Add a focused regression check for any changed rule. Record the change and affected files in the documentation update log before committing.

## Verification

From `abbey4`, run the Godot 4.8 executable with `--fixed-fps 60 --script res://tools/attack_hold.gd` to check the held pose and trail fade. This test needs a renderer. Use `tools/slashes.gd` for the six swings and contact stalls, `tools/aim.gd` for aim, `tools/controls.gd` for input and guarding, and `tools/stun.gd` for repeated hits and committed attacks. `tools/leap.gd` covers leap and shield impacts. Run mask and visual checks with a display and GPU, and use `--headless` only for tests that support it. See [enemies.md](enemies.md) for enemy state behavior.

## Tracing an attack

1. Follow `_input` for the mouse press, release and double-click window. The queue is consumed by `_knight` in the physics step. Holding the button requests further ordinary cuts. Check the queued stab and stamina adjustment when changing input timing.
2. Follow `swing`, `swing_duration`, `attack_linger_frames_left` and `attack_pose_hold` together. `swing_phase()` maps time into the baked animation. The hold freezes the attack clock at the endpoint, then recovery consumes the remaining time. Changing the clip length or endpoint requires checking the held frame and trail opacity together.
3. Follow the renderer's touched and inner-touched dictionaries into `_sweep`. The dictionaries collect contacts between physics ticks. The target's `last_hit` is set once per `swing_id`, so overlapping masks cannot apply a second hit. Inner contact adds knockback only when the target is free to move. Stabs use a separate narrow geometric check.
4. Follow `_receive` for incoming damage and `_contact_distance` for shield contact. The shield mask is transformed into the facing frame. Guard separation and attack contact share that shape, so test the front tip, sides and rear after any change.

For visual regressions, compare one stationary target and one crossing the edge of a slash. Watch the final extension, the first recovery frame and the last visible trail. Repeat while jumping and while facing diagonally beside a wall. Save debug settings only when they should become the intended local preferences.
