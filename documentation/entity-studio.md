# Entity Sprite Studio

The Entity picker separates Male, Female, Elderly, Horse, Cynocephalus, Bandit and Skeleton wardrobes from the genuine enemy sheets. It includes Leaping Demon, Sorcerer Demon, Amphisbaena, Drake and Small Demon. The archived Warden is not a selectable entity. Skeleton is instead a fully equipable body on the standard humanoid rig, independent of the existing Skeleton Warrior enemy atlas. Boss-floor Amphisbaena uses the same sprite as its standard counterpart, so it is one Entity. The stationary Regent decoration is not a controllable enemy.

Wolf, Dog and Giant Rat each appear only once in the Entity picker. Their separate Variant selector switches between the original authored fur/eye color atlases (four wolves, five dogs, four rats); custom material colors and saved palettes remain associated with the exact selected variant. Switching species remembers the last variant and current edits; switching the Variant keeps the animation and heading. The gameplay Enemy Spawner retains separate cards and stable IDs for every coat.

The original atlas cells, eight headings and ground anchors are reused, including alternate heading columns on older sixteen-direction sheets. Test copies the selected look into a detached, unsaved grey area; movement and mouse aim operate as in gameplay, attack and block use the normal remapped inputs, and extra authored poses such as recoil, fall and reanimation are available through the bottom-right buttons. Horses can walk slowly using Sneak while moving, or graze.

Physical enemies have native material-specific color controls. Drake uses a baked geometry-ID map from the actual mesh and camera in `asset_sources/workshop/drake_animated.py --palette-only`; scales, horns/talons, wing membranes, eyes and underside are independently editable. Legacy sprites use their original pigment ramps as masks; their boundaries are approximate because the older color sheets have no separately authored IDs. Skeleton and Small Demon do not expose an enemy material palette. Skeleton keeps aged-bone anatomy and supports the ordinary Head, Body and Hands controls, including clothing dyes; selected equipment follows the modular collapse and reanimation in the preview and Test area. Changes preserve source alpha, shading variation, cell coordinates and specular/material maps; baseline art is untouched.

Use Name and Save palette to store a reusable variant per enemy in `user://studio-enemy-palettes.cfg` (a Godot ConfigFile with enemy sections and named dictionaries of group-to-hex-color values). Choose the named palette in the dropdown to restore it. Original palette always restores baseline pigments. Palette variants remain editor presets; they do not replace the ordinary enemy in a live run. To generate a variant from a saved palette, initialize `enemy_studio_rig.gd` using `select_entity(id)`, assign its `look.palette`, and render the original clip/frame/heading; each result provides exact native color and unchanged relief images plus its ground anchor.

The focused `tools/entity_studio_test.gd` checks the actual picker, native frame crops for every available clip and direction, detached movement/attack/guards, anatomical Drake mask isolation, save/reload and palette isolation. `tools/cynocephalus_studio_test.gd` audits native dog art and the separate Entity controls. The dedicated `tools/skeleton_body_test.gd` audits native skeletal anatomy and equipment in all headings, material alignment, selected-gear assembly, and the actual Game Flow Test entry point.

## Angel Aetherial state

The Angel's State dropdown offers Normal and Aetherial (Light). Light
keeps the original native pigment at 40% opacity throughout, including
the original silhouette, with no separate opaque white contour. The normal white field is hidden
while previewing this ghostlike state and returns immediately on Normal.
The Test area uses the same detached selection; no saved expedition actor
or equipment is changed. The Leaping Demon separately offers Normal and Aetherial (Dark), with
a 35% opaque black native inner contour and 40% original interior pigment.
It retains the palette and pose controls in both Studio and detached Test.
Other body types and enemies expose no state selector yet.
