# Camp cooking rig

A lit campfire gains an iron tripod cauldron when at least one living hired Peasant Woman, Nun or Elderly Woman is in the expedition roster. It does not appear when the hearth is unlit, the party has only male followers, or the qualifying follower has died. An elderly woman's role uses the same hairstyle distinction as the existing follower-name roster. Nothing is added to the inventory or save format; the visual is derived from the existing persisted follower list.

The original reference was a photograph of a spherical iron hanging cauldron with a chain, bail, lid and three iron legs. The native art is generated in `abbey4/camp_cauldron.gd`. It shares the existing camp hearth origin and two-world-unit pixel pitch. The rig is compact: its apex is 35 native pixels above the hearth instead of 46; its front stance spans 28 instead of 36 and the iron vessel is re-authored at 17 x 14 native pixels. The three feet occupy transparent ground outside the existing, unchanged stone ring and bedrolls. The rear leg is placed in the left opening, clear of the entire 192-frame original flame cycle. The lifted lid opens the top to a shallow, foreshortened ellipse of soup. The bowl and iron rim stay still while a dozen simmer phases animate several bubble sites inside the soup.

The rendering order is the rear iron leg, chain/bail and lid, the existing continuous native fire, then the iron bowl. A small subset of the original fire's exact texels is redrawn on the bowl's front lip so the fire partly hides the iron underside. All three tripod rods use separate projected ground-depth submissions. In the dungeon a native textured material mesh interpolates the physical fixture height from the iron apex to each exact ground-contact foot (including the rear leg and the slightly different near-leg heights), rather than treating a complete raised object as if it were ground-level. The native cooking bounds keep a visible tripod apex submitted even when its hearth anchor is off-screen. The original fire clock, sparks, and single bright light fixture are unchanged. The dungeon close-up camera includes the compact tripod and seated avatar at all eight edges of the interaction radius; the surface clearing uses the same three native tripod contacts. Cooking camps use a separate eight-position follower formation, maintaining clearance both between actual visitor/player silhouettes and around every tripod rod; ordinary camp formations are unchanged.

The bounded cauldron textures are cached. The field camp keeps the existing cached static ground and player render; neither the rig nor the visual soup state is saved. No popup, interaction, cooking recipe or new follower behavior is implied.

Run `res://tools/camp_cauldron_test.gd` in Godot (headless or graphical) to check follower qualification, stable bowl silhouette, tripod ground contact, exact foreground flame sampling, both real expedition camp paths, actual surface-buffer fixture height, save/reload and frame budget. With an output directory supplied after `--` the graphical test captures the actual field and dungeon camp views.

Observed on Windows Godot 4.8: 29 headless checks and 36 graphical checks, all passing. The real graphical material buffer measured normalized apex height 1.0 and all three ground-contact tags 0.0078 (native sampling); the cached surface compositor remained well below its 21 fps budget. The maximum eight-person party had zero overlapping fine texels against rods or other actors, and the closest visitor-to-tripod-foot distance was 23.60 native pixels.


All native follower rigs sit facing the hearth in field and dungeon camps; male followers use the existing Sit clip and female/elder followers use the new folded-lap heel-sit. The wider seated silhouettes retain their original two-world-unit texel pitch. Field seating uses exact opaque sprite and cooking-rig masks to nudge conflicting anchor positions without resizing actors or altering the real follower equipment. Dungeon positions prefer an outer ring with wall-safe clearance for the projected knees and feet.


December 27 verification after safe-entry generation: the seeded Floor 1
can expose another bandit hearth inside the player's broad prop cull region.
The audit now selects the player hearth and rod records by their common
authoritative world anchor, not by assuming only one camp exists. It also
asserts the separate neighboring fixture records remain visible and
unchanged by player ignition/cook qualification. No production rendering or
camp behavior changed. The actual native and graphical checks passed
35/35 and 44/44, with the original apex and three feet material tags intact.
