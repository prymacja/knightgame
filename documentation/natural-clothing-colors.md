# Natural clothing colors

The shared palette in `abbey4/natural_cloth.gd` supplies the generic tunic (including plain surcoat dye), medieval dress, elderly coat, generic cowl and veil choices in Sprite Studio. The eight muted textile pigments are brown, beige/yellow, warm linen-white, charcoal-black, madder-like red, olive-green, slate-blue and grey. Native sprite shading uses the existing per-rig value contrast; the common ramp helper preserves the existing math, including arbitrary older custom dyes. No saved color is migrated, rounded, or recolored.

New random player looks, decorative settlement people and hired followers draw generic dye from the same finite palette. Habit colors remain restricted to brown/white/black; monastic hood and nun veil colors used for procedural religious characters remain matched to the specific habit pigment. Cassock, bishop vestments, apron and veil lining retain their specific pigments. Hair and armor/padding palettes are separate.

Run `res://tools/natural_cloth_test.gd` to check common Studio swatches; seeded player, settlement and recruited follower looks; fixed habits; preserved arbitrary legacy colors; all eight elderly directions and native material maps; real Studio coat selection. The GL run captures the actual white and black coat previews.
