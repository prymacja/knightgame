# Menu art: Lord's Will

## Main-menu hanging textiles

The two original floral textile illustrations are `abbey4/art/menu/millefleur_left.png` and `millefleur_right.png`. They are 104 x 252 native transparent texel canvases, drawn at exactly 208 x 504 logical pixels with nearest sampling, matching the inventory's two logical pixels per texel (32 native item texels in a 64-pixel image footprint). Both hangings remain outside the central launcher. They are noninteractive and only visible at the startup title menu.

Historical studies used for the craft and motif, not copied pixel-for-pixel:

- [The Falcon Hunt, Southern Netherlands, Metropolitan Museum of Art](https://www.metmuseum.org/art/collection/search/459953): dark wool field, individually articulated floral stems and naturally flat botanical decoration. Detail photographs show the weave and worn trimmed edges.
- [Millefleurs Tapestry with Medici Coat of Arms, Cleveland Museum of Art](https://www.clevelandart.org/art/1942.824): small floral border and densely patterned field, muted cream, rose and greens. The game designs omit the coats of arms.

Original illustrations generated using the built-in image generation tool from two separate prompts: a bottle-green millefleur with madder-red dog roses, cream lilies, ochre blossoms and faded gold border; and a complementary dark madder field with olive scrolling leaves, pale wildflowers, gold fleurs and dusty rose flowers. Both required a flat front elevation, frayed lower edge, no text, creatures or surrounding scenery, muted Vermis-like palette, native-scale legibility, and a transparent exterior.

Production reduction: crop around opaque silhouette, preserve its aspect ratio, area-sample to the centered native canvas, threshold alpha to the shared pixel grid, and map to 28 clustered muted pigment values (plus transparency) with restrained ordered dithering. No smooth resampling in Godot. This keeps woven flowers distinct without relying on photographic noise or a different texel pitch.

`tools/menu_tapestry_test.gd` checks asset dimensions, nearest 2x scaling, distinct designs, tattered lower alpha, in-viewport non-overlap, noninteractive art, and correct startup/settings/pause visibility. In graphical mode it also captures the actual Godot title view.
