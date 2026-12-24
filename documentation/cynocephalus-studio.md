# Cynocephalus in the Sprite Studio

The new **Cynocephalus** Head choice is an anatomical variant, not a helmet or a gameplay item. Select it for the male, female or elderly body in the detached Sprite Studio. The ordinary headwear choices and human hair and beard selectors/dyes are disabled while the dog head is selected; switching it off permits ordinary choices again. The selected look is copied into the existing grey test area without changing the saved player's inventory or appearance.

## Art

The five original native-pixel master plates in `abbey4/cynocephalus_art.gd` show the hound in front, front-quarter, profile, rear-quarter and back views; the anatomical reflection supplies the opposite three headings, with the upper-left illumination reapplied to the actual screen direction. The dark sparse mane, chipped ivory teeth, blood-red eyes and elongated muzzle draw on medieval accounts of dog-headed people, not on a specific modern game design. The two frontal eyes sit on either side of the muzzle bridge, with one additional native texel of separation per eye. Profile and front-quarter eyes use a two-texel near-eye red ramp for legibility; the distant eye remains darker, and the rear view has no visible eyes.

Visual references (motif studies only, not copied textures):

- [British Library, Cotton MS Vitellius A XV, including Wonders of the East](https://searcharchives.bl.uk/catalog/041-001102975).
- [Alexander fighting the dog-headed Cynocephali, medieval manuscript illumination from the National Library of Wales](https://commons.wikimedia.org/wiki/File:Alexander_fighting_the_dog-headed_Cynocephali.jpg).

Each plate writes only native pigment cells and the matching material cells. Wardrobe uses its existing body pose, neck anchor and part depth; female and elderly rigs likewise attach at their solved neck anchor. Human hair, cap, hood, coif, veil, helmet and mitre are suppressed even in an incompatible preview snapshot. No new UI window or gameplay equipment is introduced.

## Verification

Run the graphical or headless Godot tool `res://tools/cynocephalus_studio_test.gd`. It audits native silhouette connectivity and direction, pigment/material alpha and visibility, all 288 directional idle/walk body frames and 64 armed guard/rest frames, exclusive head-layer controls, body type switching and the detached Test renderer. Graphical mode writes screenshots of the actual Studio and Test scenes in its temporary directory.

Observed on Windows Godot 4.8: 15 headless checks and 21 graphical checks, all passing, including the actual Head dropdown, five master-derived plates reflected to eight headings, and the isolated real test area.
