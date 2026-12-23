# Directional hair placement and grey pigments

The six long-hair styles retain their identifiers (`shoulder`, `mid_torso`, `waist`, and the corresponding `_braided` variants), native canvas, pigment ramps and lengths. Adult female Studio labels are **Short**, **Medium**, **Long**, **Short Braided**, **Medium Braided**, **Long Braided**. Elderly Studio uses those labels with ` (F)` appended; its thinning, bald, bowl cut and tonsure labels and identifiers are unchanged.

## Adult female: rear drape

The six adult female styles attach at the nape, then follow the **actual posed back plane** from the shoulder to the hip in the rear three headings. The drape's lateral center is interpolated toward that plane instead of hanging vertically from a forward-facing head. Two plaits are foreshortened in diagonal rear views, with the far plait drawn first and subdued; all lengths retain tapered loose ends and braid bindings. Front/profile drape remains behind the body: no new chest locks.

## Elderly: parted front drape

The elderly female-equivalent hair is a deliberate different hairstyle arrangement. The paired long locks part at the hair cap, run over the visible chest, and follow the angled shoulder-to-hip **front plane** of the bent elderly body. Front-quarter locks are foreshortened, side profiles expose a single near lock, and rear headings see the cap on the back of the head, not a long fall over the back. Rear front locks are painted before the coat and sleeves, so tiny silhouette-edge tips may be visible naturally. Loose locks and profile views are painted after the coat but below the near arm. The three braided styles in SE/S/SW are painted over the front sleeves, notably the anatomical right sleeve in the south view, then composited with the exact native skin/cane material as the occlusion boundary. The hand and visible cane remain unobscured. No hair is painted across the visible cane or over the back surface. The four elderly male styles and the adult female rear hair remain unchanged.

The right elbow is solved along the actual projected shoulder-to-grip chain, with a perpendicular rearward flex bounded by the relative reach and vertical clearance. This prevents the south-east walking arm from bending backward when the cane grip moves across the projected body; the anatomical right hand and cane contacts remain intact in all headings. Cane plant/swing coordinates, underlying gait, walking speed and foot/cane shadow anchors are unchanged.

## Dyes

Neutral grey `#85878a` remains appended to the male hair and beard swatches and the shared female/elderly hair swatches. All prior swatch order and values are retained. Character Creator already has a distinct Gray and White; those appearance identifiers, colors and cognomen eligibility remain unchanged, and Gray still maps to both the real game hair and beard.

## Audits

`tools/rear_hair_test.gd` checks 192 long-hair walk poses for each female and elderly rig (six styles, eight directions, four gait phases), art/material alignment, and actual rear-diagonal placement relative to the hairless body silhouette below the shoulder. Adult female rear coverage remains at least 94%; elderly front chest coverage is at least 87%, with zero hair overlapping the back surface facing north, fewer visible below-collar pixels in rear headings than south, and preserved cane material. The actual Studio and detached Test Area are captured in rear and front orientations; their equivalent rendered poses are compared byte-for-byte, not via a second mockup.

`tools/elderly_front_hair_test.gd` captures all ten elderly styles in eight headings and all 64 walking heading/frame combinations, checks both right arm segments remain coherent, and confirms visible grip contact when the cane arm is near. Existing `female_hair_test.gd` and `elderly_studio_test.gd` independently audit style labels, all directions, material support, facing, and preview selection. Rear-facing long lengths are naturally occluded in elderly only and should not be forced into visibly different back drapes to satisfy a hash test.


`tools/elderly_braid_overlap_test.gd` verifies the exact native braid plate against the composed renderer in 108 front-heading idle/walk poses, checks real overlap over the right sleeve for each of the three lengths, and compares visible grip/shaft pigment and material with the hairless rig. Actual Studio selection and detached Test Area matching are captured for all three south-facing braids.
