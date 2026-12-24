# Enemies

The [Playable Demo](playable-demo.md) uses weighted enemy roles and native directional sprite sets, including the recovered Drake and Small Demon on new middle/deep visits. Its enemies use limited initial detection and remember pursuit briefly. The expedition persists survivors and kills independently of the original arena.

## Scope and ownership

Enemy behavior is implemented in [abbey4/abbey.gd](../abbey4/abbey.gd). The nested `Devil` class stores per-enemy state and `_devil()` advances it in physics. `_spawn()` builds the normal waves, while `spawn_random()` supports the debug menu. [painting.gd](../abbey4/painting.gd) selects and draws directional poses and handles hit particles. [north.gd](../abbey4/north.gd) defines the large stationary skeleton and its obstacle geometry. The skeleton is scenery and does not use the enemy AI.

## Current roster

| Enemy | Behavior | Assets |
| --- | --- | --- |
| Leaping Demon | Basic demon with 3 health and a 13-unit collision radius. It shelters from the light carried by the player until a clean leap is available. Then it becomes permanently angry, pounces, extends its arms for contact, and lands into recovery. | `abbey4/art/penitent_turn.png`, matching `_spec.png` and `.tres` metadata |
| Sorcerer Demon | Ranged caster with 3 health. It approaches slowly, retreats from close targets, marks the player's position from safe casting range, then erupts at that fixed point. The marked area has a 56-unit radius. | `abbey4/art/cantor_turn.png`, matching `_spec.png` and `.tres` metadata |
| Amphisbaena | Two-headed dragon with 7 health and an 18-unit collision radius. It approaches and winds up a bite timed to the contact frame. At low health it tries to flee or, rarely, enrages and attacks faster. | `abbey4/art/amphisbaena.png`, matching `_spec.png` and `.tres` metadata |
| Drake | Single-headed winged dragon, base 8 health, 20-unit radius; visible wing-flare windup, short snap forward and recovery; wounded flight or rare enrage follows the Amphisbaena rule. | `drake_turn` pigment/material/metadata and native hit mask; [editable pipeline](drake-assets.md). |
| Small Demon | Near-black, red-eyed scurrying creature, base 2.5 health, 10-unit radius; quick close-reaching claw swipe and brief recovery. | small_demon_turn pigment/material/metadata and native hit mask; [reconstruction](../asset_sources/small_demon/README.md). |
| Bandit | Human using the native knight's wardrobe, base 100 human HP, 11-unit radius; groups flank, attempt delayed imperfect guards, strike and retreat when badly wounded. | Modular Wardrobe pigment, material, and body/contact mask; [human bandits](bandits.md). |

Normal play has three waves. The second introduces the Small Demon; the third includes both the Drake and the original Amphisbaena. [Recovered enemy implementation and verification](recovered-enemies.md). F3 starts a dragon duel. Pause → Settings → Admin Commands can enable [Limitless mode](game-flow.md). Pause / Navigation / Enemy Spawner selects an enemy near the player, up to 12 active enemies. T enables exploration and clears the current fight. The scene uses sprite atlases at runtime. Asset creation and source model guidance belong in the asset pipeline document.

## Movement and attacks

[Combustion and adaptive enemy tactics](combustion-and-tactics.md) documents the shared burn status, finite-light shadow response, ranged retreat, wounded dragon decisions and their persistence.

Enemies use direct pursuit when there is a clear path. Otherwise `_approach()` follows an `AStarGrid2D` route. Separate grids account for the 13- and 18-unit radii. Collision and path checks share the wall, rock and northern skeleton footprints. Separation forces keep enemies from stacking. Velocity decays each tick, including after an impact.

The Leaping Demon enters `lunge` without an idle pause at close range. Its reach increases as its arms extend. Contact is checked against the shield or body before separation can move it away. On contact it records the pose and heading, then carries momentum into landing or shield recoil. The Sorcerer Demon uses `chant` and a stationary target marker. The dragon uses `wind`, `lunge` and `recover` for its bite. Both have independent timing from the Leaping Demon. Drake and Small Demon capture their actual presented directional heading before recoil rather than reusing a historic attack vector. This heading remains fixed throughout recoil and is persisted in expedition snapshots; Drake retains its native pigment during hit feedback and retains its native recoil heading in the death ledger.

`_receive()` resolves shield contact, parries, shield break and player damage. A block preserves the player's health and sends force back toward the attacker. Unblocked hits push and injure the player, with a brief invulnerability period. The player can still be hit from the rear while guarding.

Player attacks set `hit_stun` on the enemy. While stunned, an enemy cannot start a new attack. Existing `wind`, `lunge` and `chant` actions remain committed, including their timers and movement. A qualifying inner hit adds knockback. An outer-only hit still damages and refreshes stun without adding knockback. A kill calls `_finish_enemy_death` and immediately removes the actor from the live render/shadow list. `painting.spill_enemy()` samples opaque pigment from the actual presented native atlas cell and creates irregular flesh, skin, scale or textile fragments; bouncing fragments bleed into a persistent pool and settle into saved native marks. Small Demon uses 0.52� burst scale, Leaping Demon and Sorcerer Demon 1�, Amphisbaena and Drake 1.65�. No death animation or whole enemy corpse is displayed for now; existing Fall clips remain in the native sources for future use. Damaged enemies leave blood based on the distance they move.

## Implementation guidance

1. Add behavior through explicit states and timers. Keep attack contact, animation phase and recovery aligned, especially when an attack meets a shield mid-flight.
2. Apply stun to new intent only. Keep physics, collision resolution and committed attack motion running. Preserve `last_hit` protection against duplicate damage from overlapping slash masks.
3. Update route clearance and body radius together when introducing a larger enemy. Check paths around wall corners and skeleton bones. Keep the shield contact test ahead of separation.
4. Keep each sprite's color and specular maps registered with the same atlas cells and ground anchors. Use directional poses and avoid detached pixels. Verify enemy sprites remain correctly occluded at corners.
5. Test both unblocked and blocked contact, point-blank impacts, repeated hits and a committed attack during stun. Record changes in the update log.

## Verification

From `abbey4`, run Godot 4.8 with `--fixed-fps 60 --script res://tools/leap.gd` for leap and shield cases, `tools/stun.gd` for sustained chains and committed attacks, and `tools/dragon.gd` for the duel, atlas bounds and bite timing. `tools/slashes.gd` checks moving targets with the rendered slash mask. Use a display and GPU for visual and mask checks. Inspect corners and impacts in play as well as running the scripts. `tools/enemy_gore_test.gd` checks all five species, actual pigment provenance, relative size, once-only lifetime and persistent marks; graphical `-- --preview` captures the actual in-game death bursts.

## State and collision checklist

- Start with `_devil` and the enemy's `mode`, `timer`, `cooldown`, `hit_stun`, `velocity` and landing fields. Attack speed scales active attack timers. Recovery tuning changes recovery timing. Check both timer expiry and movement when adding a state.
- The Leaping Demon can commit to a lunge from pursuit. A blocked leap retains its landing pose and motion long enough to finish the impact. Check shield contact before the separation pass and test a glancing hit on either side of the guard.
- The Sorcerer Demon stores a target position for its cast. Moving the knight after the cast begins should leave the marked blast at that position. The dragon has a larger footprint and a distinct bite timing. Verify route clearance with the larger radius.
- Repeated player hits refresh stun. Existing windups, lunges and casts continue. Test a new attack request during stun separately from an attack that was already committed.
- Inspect the sprite and material atlas at a wall corner. The visible upper body can extend beyond its ground footprint. Check both the collision path and the drawing order when a limb passes behind masonry.

For a reproducible encounter, use the pause menu's random spawn control or F3 for the dragon duel. The normal waves provide a separate check of spawn placement and transitions. Debug spawns require a clear nearby location and stop at the active enemy limit.

### Skeleton Warrior

The legacy Skeleton Warrior in the Dungeon Demo uses its own native 8-heading `skeleton_turn` atlas. New versioned middle-floor expedition skeletons and expedition debug spawns instead use the actual modular skeletal Wardrobe. The original articulated bone meshes, editable animation timeline and reproducible 30-degree orthographic bake are in `asset_sources/skeleton`. On spawn it assembles from a grounded heap; the 1.4-second reanimation completes into idle, then a short sword slash (0.62-second wind, 0.55-second recovery), followed by an optional 0.52-second frontal shield guard if the target is still close. Behind the shield or during the raise/lower, attacks can reach the bones. It can recoil and fall; live deaths scatter dry bone fragments with no blood pool, and expedition loot is its worn sword and buckler. Historical fixed-atlas sources retain their original sword/buckler, pose and cylindrical shadow. New tier-versioned middle floors use deterministic independent poor gear, predominantly swords and helmets, with occasional shields and very rare plate. Shieldless skeletons cannot block. Equipped shields and armor wear down on contact; the actual remaining equipment and condition persist through save/resume and loot. New modular skeletons use a bone-specific slender articulated dynamic shadow (including the current shield), with a low heap caster while dormant or assembling.

In Sprite Studio, Skeleton is instead an independent modular humanoid body. Its exposed skeleton is rendered at the established Wardrobe joint landmarks (skull, cervical spine, paired rib arcs, pelvis, articulated upper/lower limbs, hands and feet), with fixed aged bone pigments and registered material. It can wear the same independent head, clothing, armor, shield and weapon layers as the human rig, with its own detachable appearance. The Test area accepts the same weapon/block controls. Fall and Reanimate scatter/reassemble the actual selected gear and body plates; the final frame is identical to modular idle. This detached editor does not replace the legacy enemy atlas or mutate the active game inventory. The same Wardrobe anatomy serves modular dungeon skeletons. Fresh generated enemies lie dormant until the player approaches within 165 world units and a clear path, then assemble with their chosen gear. Deep-tier rare explorer-remains placements become fallen warriors with the native collapsed-gear sprite, deterministic jewelry and more gold; their existing one-time loot path stays unchanged. Clothing and metal dyes remain available; the former whole-enemy palette editor is no longer available for Skeleton.
