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
- **Interface.** Menus use dark charcoal windows, subdued antique-gold rims, gilded foliate borders and corner ornamentation, native-grid pixel lettering, and restrained warm-gold highlight for actionable hover. Inventory icons define the two-logical-pixel menu texel pitch. Reserve floral millefleurs wall hangings for the main menu. Keep the gameplay HUD distinct: screen-native dark organ medallions, original gilded shield crest and restrained labels. Do not mix high-resolution or smooth modern meter artwork into it. Use small schematic icons, sparse labels and diagrammatic layouts. Do not introduce gameplay pop-ups, flourishes, tutorial/explanation labels, or unsolicited messages unless explicitly requested; communicate state through established visuals, item tooltips and minimal necessary controls. Corroded or moss-covered lettering can frame the world while essential interface text stays readable.

The goal is a cohesive cursed relic appearance. These are art direction targets. Error diffusion, overlapping screens and full surface damage are options for future work, not claims that every effect is already implemented in the current shader.

The 3D Model Test Codex chat (thread 01a26ed8-a2a3-7610-8b4a-66538a1e9b34) established the asset direction through the Amphisbaena and the Leaping Demon. Its working brief combined recognizable silhouettes, plausible joints and motion, a PS1/PS2 level of geometric detail, and a deliberately degraded render. The original model brief emphasized swamp green and olive with sparse rust and amber. For the game, use a varied, muted palette across spaces and materials. A single green tint across the whole dungeon would lose the distinction between stone, fabric, flesh and metal.

### Visual rules for new assets

- Build the silhouette first. Favor broad planes, restrained detail, legible negative space and asymmetry that survives at the normal camera distance. Retain the distinctive features of a manuscript creature while allowing anatomically useful reinterpretation.
- Use near-black, desaturated slate, moss and olive for the base. Introduce subdued ochre, bone, rust, blood red or cool blue-green where the material or focal point warrants it. Reserve bright, saturated color for small purposeful accents.
- All world art and in-world indicators must share one pixel grid at every zoom level. One native texel covers two world units. Rasterize actors, masonry, props, effects, the world-space sword ring and both guards before the shared zoom pass. The root mouse reticle is HUD ink with its own fixed two-logical-screen-pixel pitch, independent of world zoom. For a smaller silhouette, author fewer texels at native scale. Keep screen-space text and menu controls readable independently of camera zoom. Avoid fine noise that disappears at normal zoom or unmotivated black outlines around every sprite.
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

The [screenshot index](../insp/game-references/README.md) contains local frames and links to the original storefront images. The guides below describe the visible art, framing, rendering cues and interface, with links to individual frames. They distinguish observations from suggested techniques. Still images cannot establish an engine's shader implementation or animation timing. Reference images are for study. Review rights before redistributing them.

| Reference | Role | Detailed study |
| --- | --- | --- |
| Dungeon Lurker | Primary action staging, scale and room readability | [Study](references/dungeon-lurker.md) |
| Scorched Sun | Primary cold exploration and distressed encounter illustration | [Study](references/scorched-sun.md) |
| Your Debt Is Paid | Primary CRT framing, color separation and pixel bleed | [Study](references/your-debt-is-paid.md) |
| Mondrayn | Textured portraits and asymmetrical creature silhouettes | [Study](references/mondrayn.md) |
| Ichorous | Organic edges, black space and strong attack shapes | [Study](references/ichorous.md) |
| Age of Harvest | Graphic overhead architecture and diagrammatic menus | [Study](references/age-of-harvest.md) |
| Cyclopean: The Great Abyss | Limited value ramps and patterned shading | [Study](references/cyclopean-the-great-abyss.md) |
| Cyclopean II: The Dreamlands | Rust and cyan separation, framed maps and encounters | [Study](references/cyclopean-ii-the-dreamlands.md) |
| Darkwood | Partial visibility, environmental storytelling and journal | [Study](references/darkwood.md) |
| Fear & Hunger | Creature illustration, sparse light and ritual diagrams | [Study](references/fear-and-hunger.md) |

Use Vermis as the shared direction when references disagree. Choose the reference's relevant feature for the scene, such as a silhouette, surface or menu treatment. Compare the result at gameplay scale and under the lantern. Keep varied muted hues across materials and locations, with isolated warm accents.
## Review checklist

1. Compare the asset at native scale and in a normal play session. Check 8-direction consistency for actors and avoid outlines that do not match neighboring sprites.
2. Place it in light and shadow. Check the normal or relief data against the color silhouette and inspect corners for light leaks.
3. Check wear at zero and at the default setting. The zero setting should remove optional procedural debris and growth.
4. Toggle CRT and vary camera distance, brightness, saturation and dithering. Check readability, stable pixel placement and preserved black levels.
5. Inspect the native sprite alpha channel and perimeter at nearest-neighbor magnification. Every opaque pixel should have a visual purpose: remove accidental detached components, one-pixel spikes and edge debris, unless intentionally depicting a separate object, spark or naturally jagged material. Keep wear and grain inside the intended silhouette instead of adding random floating pixels.
6. For directional equipment, compare every heading and both hands in one turnaround, then check actual Idle, walking, guard and attack frames in-game. Check near/far occlusion, foreshortening, grip position, silhouette continuity and light direction; do not infer correct art from a successful code test. For metallic items, use a common projected viewing angle and coherent near/far wall shading. Compare the rendered result against the neighboring assets at normal zoom before approving it.
7. Update [the change log](update-log.md) when committing work. If the intended appearance changes, update this guide and the relevant source reference.
