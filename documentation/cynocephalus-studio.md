# Cynocephalus in the Sprite Studio

**Cynocephalus** is a distinct male-derived body type in the detached Sprite Studio Entity selector, not headwear or a gameplay item. The body uses the established dark-brown human skin and all compatible male clothing, armor, hands and actions. Its own appearance is kept separate from the human body; the ordinary headwear, human skin, hair and beard selectors do not apply. The selected look can be copied into the existing grey test area without changing the saved player's inventory or appearance.

## Art

The five native-pixel master plates in `abbey4/cynocephalus_art.gd` show the hound in front, front-quarter, profile, rear-quarter and back views; the anatomical reflection supplies the opposite three headings, with the upper-left illumination reapplied to the actual screen direction. The dark sparse mane, chipped ivory teeth, blood-red eyes and elongated muzzle draw on medieval accounts of dog-headed people, not on a specific modern game design. The two frontal eyes sit on either side of the muzzle bridge, with one additional native texel of separation per eye. The front-quarter muzzle projects down and forward with separate far and near brow planes; the rear-quarter snout projects away beside the enlarged occiput and remains connected behind the two ear roots. These four diagonal plates have consistent foreshortening and may extend to 13 native texels in width; the original cardinal profiles, five-texel crown difference and feet stay unchanged. Profile and front-quarter eyes use a two-texel near-eye red ramp for legibility; the distant eye remains darker, and the rear view has no visible eyes.

Visual references (motif studies only, not copied textures):

- [British Library, Cotton MS Vitellius A XV, including Wonders of the East](https://searcharchives.bl.uk/catalog/041-001102975).
- [Alexander fighting the dog-headed Cynocephali, medieval manuscript illumination from the National Library of Wales](https://commons.wikimedia.org/wiki/File:Alexander_fighting_the_dog-headed_Cynocephali.jpg).

Each plate writes only native pigment cells and the matching material cells. The male rig uses the solved pose landmarks and part depth, with hip, torso, shoulder and neck landmarks raised two native texels above the ordinary human body and the taller skull adding the remaining three. Feet retain the same anchors, preserving scale and contact throughout locomotion. Parts are re-rendered with these landmarks; the existing fabric and metal art uses the same native pixel pitch, without resampling. Seated and downed poses taper the standing extension into their existing joint solutions. Cut paths retain the canonical physical wrist height during contact; jab masks are derived from the actual projected wrist. Human hair, cap, hood, coif, veil, helmet and mitre are suppressed even in an incompatible preview. Legacy detached snapshots may render the original head flag on other rigs, but the Entity selector no longer exposes this as headwear.

## Verification

Run the graphical or headless Godot tool `res://tools/cynocephalus_studio_test.gd`. It audits native silhouette connectivity and direction, pigment/material alpha and visibility, all 288 directional idle/walk body frames and 64 armed guard/rest frames, exclusive head-layer controls, body type switching and the detached Test renderer. Graphical mode writes screenshots of the actual Studio and Test scenes in its temporary directory.

Run `res://tools/cynocephalus_height_test.gd` to audit the taller male rig. On Windows Godot 4.8, 10/10 checks passed: all 96 native bare idle/walk comparisons measured exactly five texels taller with unchanged foot anchors; all clothing and armor, cape, rest, guard, jump, both-handed attacks and material maps remained registered. The tool writes a native-scale turnaround comparison and checks that shared geometry caches do not leak between human and dog bodies.
