# Enemy death: ground marks and finite animations

Normal flesh deaths now retain the complete native actor rather than emitting flesh fragments. A restrained differently sized ground wash and dark droplets communicate a fatal wound; the body plays its native collapse, holds briefly, then becomes a noninteractive native ground decal in the current stage. Stain pigment stays on the actor through the transition. Older saved stains, ordinary nonfatal bleeds, and the independent prop/bone debris systems are preserved.

Small, Leaping and Sorcerer Demons do not bleed, receive flesh-stain tints, leave pools, produce flesh chunks or leave a corpse or corpse flies. They break up into a native dark cloud based on their actual fatal pose, then disperse fully. The compact dither smoke stamps load lazily. Neither the cloud nor a finished ground body acts as a live caster, blocker or target.

The old `Paving.spill` and `spill_enemy` helpers remain in source for existing ground-wash and historical fragment behavior, but the normal fatal-hit hook no longer calls the exploding-body helper. Run `godot --headless --path abbey4 --script res://tools/enemy_gore_test.gd` for actual roster death lifecycle, reward idempotence, pools and caster checks, and `demon_dispersal_test.gd` for bloodless demon contact and save/resume. Run without `--headless` for real scene captures.
