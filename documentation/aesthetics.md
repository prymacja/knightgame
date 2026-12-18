# Aesthetics

## Direction

Lord’s Will should look like a decayed, illustrated medieval dark-fantasy relic. The visual target is the **Vermis** aesthetic associated with Plastiboo’s illustrated books. It should remain readable as an overhead action game. Use [the Vermis cover](../insp/vermis1cover_1800x1800_png.png) and the [reference index](../insp/game-references/README.md) for visual comparison.

### The target image

The image should feel as though it has survived a destructive chain of reduction, compression and decay. Only a murky, grainy and hauntingly legible version remains. Build this quality into every landscape, creature, object and diagram.

- **Tonal reduction.** Crush smooth gradients into a handful of discrete values through palette quantization and posterization. Use ordered dithering, error diffusion, stippled clusters and coarse halftone screens to describe depth and volume. Let dot density carry form. Keep stepped shadow boundaries and graphic transitions even in fog and light.
- **Resolution.** Aim for visibly low resolution, chunky pixels, hard nearest neighbor edges and slight aliasing. Maintain consistent apparent pixel size across the scene. The image should suggest a small source enlarged without smoothing.
- **Color and light.** Restrict each scene to a few related hues. Bottle green, swamp green and sickly olive are the core midtones, falling into flat, absorbing near-black. Use isolated amber, rust or brick red accents and muted, dingy highlights. Vary the limited palette between materials and locations using subdued related hues. Sparse torchlight and faint rim light fall quickly through stepped, dithered transitions. Heavy vignette and layered haze flatten depth and push the edges into black.
- **Signal damage.** Layer fine grain, faint moiré from overlapping screens, slight channel misregistration, chromatic fringing, soft CRT halation and scanline noise over the reduced image. Suggest compression blocks and posterization in dark areas. Keep these effects subtle enough to preserve silhouettes and text.
- **Surface decay.** Integrate crackle and craquelure, scratches, dust, speckle, scuffs, creases, stains and uneven density into the forms. Erode edges and vary the pattern of exposed detail. Texture should feel part of the image, with figures and architecture emerging from the grain and shadow.
- **Subjects and composition.** Favor crumbling corridors, catacombs, graveyards, fetid swamps, overgrown forests and ruined fortresses. Populate them with solitary knights, skeletons, witches, grotesque corpse amalgams and tragic wanderers. Use iconic, frontal compositions, dominant silhouettes, receding walls and narrow passages wherever the gameplay camera permits.
- **Interface.** Use thick rounded borders in oxidized rust red, small schematic icons, sparse labels and diagrammatic layouts. Corroded or moss-covered lettering can frame the world while essential interface text stays readable.

The goal is a cohesive cursed relic appearance. These are art direction targets. Error diffusion, overlapping screens and full surface damage are options for future work, not claims that every effect is already implemented in the current shader.

The 3D Model Test Codex chat (thread 01a26ed8-a2a3-7610-8b4a-66538a1e9b34) established the asset direction through the Amphisbaena and the Grinning Penitent. Its working brief combined recognizable silhouettes, plausible joints and motion, a PS1/PS2 level of geometric detail, and a deliberately degraded render. The original model brief emphasized swamp green and olive with sparse rust and amber. For the game, use a varied, muted palette across spaces and materials. A single green tint across the whole dungeon would lose the distinction between stone, fabric, flesh and metal.

### Visual rules for new assets

- Build the silhouette first. Favor broad planes, restrained detail, legible negative space and asymmetry that survives at the normal camera distance. Retain the distinctive features of a manuscript creature while allowing anatomically useful reinterpretation.
- Use near-black, desaturated slate, moss and olive for the base. Introduce subdued ochre, bone, rust, blood red or cool blue-green where the material or focal point warrants it. Reserve bright, saturated color for small purposeful accents.
- Keep a coherent pixel grid and comparable apparent texel density across actors, masonry, props and effects. Work at the game’s native two-world-unit texel grid where possible. Avoid fine noise that disappears at normal zoom or unmotivated black outlines around every sprite.
- Shade form with a few broad values, stepped transitions and selective highlights. Bake or paint a material response separately from pigment. Damp stone has broken, rough highlights across individual faces, with darker joints and dusty areas.
- Apply degradation in layers. Use ordered dithering for tonal transitions, occasional chips, cracks, moss, roots, vines, sparse puddles and cobwebs, and restrained CRT bleed at the end of the render. Keep combat silhouettes and UI text readable.
- Test a new asset in motion under the player’s lantern, from several directions and zoom levels. Check the unlit view, contact points, occlusion and light response. Make the same design hold together with CRT enabled and disabled.

## Rendering in abbey4

The active game uses 2D Godot sprites and procedural canvas drawing. The renderer simulates volume with relief, light incidence and specular response. The retired 3D demo is reference material. See [lighting](lighting.md) for the lighting implementation.

- [painting.gd](../abbey4/painting.gd) assembles actors, atlas poses, effects and separate material data. The directional atlases and companion maps live in [abbey4/art](../abbey4/art). Some legacy sprite constants remain in the file, so check the current draw paths before replacing an asset.
- [paving.gd](../abbey4/paving.gd) draws floor courses and records each slab’s tilt. [masonry.gd](../abbey4/masonry.gd) creates wall courses and boulder facets with registered height and blocker data.
- [weathering.gd](../abbey4/weathering.gd) creates repeatable defects using position-based random streams. [weather.gdshader](../abbey4/weather.gdshader) supplies a seeded moss, dirt and wetness field. Keep seeds stable when adjusting an individual feature.
- [lantern.gdshader](../abbey4/lantern.gdshader) combines world-space light, shadow visibility, normal and material response, color quantization and ordered Bayer-style dithering. The debug controls expose wear, brightness, saturation and dithering.
- [zoom.gdshader](../abbey4/zoom.gdshader) samples the already-lit scene at the camera distance and blends near texel boundaries. [tube.gdshader](../abbey4/tube.gdshader) adds curved framing, scanlines, chromatic offset, neighboring-pixel haze, slight signal jitter and bleed. F2 toggles the CRT treatment.

Keep the CRT pass subordinate to the image. True unlit black should remain black, and blur should not erase sprite silhouettes. The current shader applies screen effects after the UI is composited, so interface legibility is part of the test.

## Inspirations

The [screenshot index](../insp/game-references/README.md) lists local images and links to their original Steam screenshots. The observations below come from inspecting those images. The files are references for study. Make original game assets and review rights before redistributing reference material in a release.

### Primary references

#### Dungeon Lurker

The screenshots show a high-angle combat view, chunky character silhouettes, dark shadows and rough, varied stone. Purple and green ruin lighting separates spaces, while torchlit arches frame the route. Boss scale is immediately readable against the player. Borrow the contrast between a quiet floor and clearly grouped threats, the broken stone contours, and localized warm light. Avoid copying interface icons or flooding every room with the same purple.

#### Scorched Sun

The reference images show cold, dim interiors with localized red accents, red danger areas and tightly framed figures. The detailed illustrated encounter views also use dark frames around the play area. Borrow the contrast between a dim route and a lit focal point, and the restraint in the surrounding architecture. Keep combat readability through position and silhouette without depending on red warning overlays.

### Secondary references

#### Mondrayn

The portraits have dense tarnished detail, imposing asymmetric shapes and ornate frames. The overhead views are mostly dark with rust and muted violet focal points. Borrow the silhouette hierarchy and weathered metal treatment. Reduce fine detail for small sprites.

#### Your Debt Is Paid

The screenshots place brightly colored outlined creatures against dim masonry inside a rounded CRT frame. Scanlines, chromatic separation and soft bleed give the picture a worn display quality. Borrow the subtle signal distortion and limited pools of color, while preserving the game’s own pixel scale and readable UI.

#### Ichorous

The side-view screenshots use sparse black negative space, red and bone-colored edges, and sharply contrasting attack arcs. Dense organic growth frames the playfield. Borrow the separation of attack effects from the background and the restrained highlights on edges. Adapt the ideas to the overhead camera.

#### Age of Harvest

Dark overhead stonework and narrow bands of visibility make corridors and floor patterns legible. The screenshots also show diagrammatic interface elements. Borrow the readable architecture under limited light and the use of distinct floor materials. Preserve a clear route through the dark.

#### Cyclopean: The Great Abyss

The reference screens use green, ochre or cyan monochrome palettes, dense dithering and ornate framed panels. The first-person dungeon views emphasize textures, distance and bright doorways. Borrow limited value ramps and patterned shading. Lord’s Will should vary its muted hues by material and location.

#### Cyclopean II: The Dreamlands

Brick-red dungeon frames and cyan creatures or water form strong complementary pairs. The interface and world share fine engraved textures and narrow value ranges. Borrow the warm and cool separation, especially for silhouettes against masonry. Use the high contrast sparingly.

#### Darkwood

The overhead views show organic silhouettes, heavy occlusion, desaturated greens and isolated pools of light. Red illumination can mark an unsettling location. The illustrated journal has a physical, hand-drawn quality. Borrow uneven natural contours and partial visibility. The cone in some images is a reference for contrast, not a requirement for the knight’s circular light.

#### Fear & Hunger

The screenshots alternate between dim overhead corridors and large, hand-illustrated enemy portraits. Bone, gray stone, brown and muted red support a grim tone. The dungeon light pool makes a small portion of the scene readable. Borrow the sense of scale, unsettling anatomical shapes and sparse light. Preserve enough detail for combat at the game camera distance.

## Review checklist

1. Compare the asset at native scale and in a normal play session. Check 8-direction consistency for actors and avoid outlines that do not match neighboring sprites.
2. Place it in light and shadow. Check the normal or relief data against the color silhouette and inspect corners for light leaks.
3. Check wear at zero and at the default setting. The zero setting should remove optional procedural debris and growth.
4. Toggle CRT and vary camera distance, brightness, saturation and dithering. Check readability, stable pixel placement and preserved black levels.
5. Update [the change log](update-log.md) when committing work. If the intended appearance changes, update this guide and the relevant source reference.
