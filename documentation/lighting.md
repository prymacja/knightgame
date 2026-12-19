# Lighting

## Purpose and ownership

The active [abbey4](../abbey4/project.godot) demo renders a top-down 2D world with a moving, warm lantern. Surfaces respond as if they have depth, with localized light, contact shadows, occlusion and material highlights. Unlit spaces should fall to black. The light helps reveal a route and read an encounter without making the whole dungeon uniformly bright.

Start with these files.

- [abbey.gd](../abbey4/abbey.gd) owns the player and brazier light parameters, camera, blockers and per-frame updates.
- [lantern.gdshader](../abbey4/lantern.gdshader) lights the world and resolves material response, visibility, color bands and dithering.
- [painting.gd](../abbey4/painting.gd) draws the world and emits a matching material buffer alongside color. It also supplies sprite poses and slash-trail data.
- [paving.gd](../abbey4/paving.gd) records a tilt and bevel mask per floor slab. [masonry.gd](../abbey4/masonry.gd) draws wall courses and boulder facets with height and blocker identity.
- [weathering.gd](../abbey4/weathering.gd) and [weather.gdshader](../abbey4/weather.gdshader) generate repeatable defects, growth, puddles and spatially varying surface wear.
- [zoom.gdshader](../abbey4/zoom.gdshader) and [tube.gdshader](../abbey4/tube.gdshader) run after scene lighting. The tube pass adds the optional CRT presentation.

## Current render path

1. The color and material SubViewports draw registered pixels in the same world coordinates. The game uses one native texel per two world units. The material buffer contains different packed meanings for stone, actors and blood. Read both writers and shader branches before changing a channel.
2. The lantern shader maps a screen texel back into world space. A warm, radial falloff illuminates the playerÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢s surroundings. The fixed brazier has a smaller, warmer light. The shader rejects distant black pixels early.
3. The lightÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢s position and strength vary smoothly. The game combines several seeded, interpolated flicker rates into the lanternÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢s offset and power, then sends them as the `wick` uniform. The shader uses the same values for falloff, shadow visibility and highlights.
4. Visibility rays intersect the wall rectangles and boulder circles. Seven weighted samples across a finite lantern approximate a soft penumbra. Wall faces accept light from their exposed side and reject light from behind. The giant skeleton has special projected lighting and separate overlap handling.
5. The shader reconstructs normals from relief, sprite data or a simple body approximation. A diffuse incidence term and a Fresnel-weighted specular lobe create form and glints. Stone joints, dust and slab orientation interrupt the reflection. Blood and sparse water puddles have distinct reflection responses.
6. The result is quantized into bands using world-anchored ordered dithering. Zoom samples the lit image before the interface and optional CRT pass. Avoid moving the dither pattern with the camera.

The [procedural expedition](playable-demo.md) starts with dim candle-like player light. Equipping a torch restores the original lantern strength. Generated candles, torches, braziers and campfires cast separate lights with increasing radii. Expedition lights use signed distance to the blocker silhouette for a continuous penumbra. Wall footprints block rays at their joins, and the penumbra feathers into open space.

Wall faces ease into illumination as the knight crosses an edge, then get brighter as the knight approaches from the exposed side. Floor and masonry share the same lantern attenuation at the foot of the wall. A ray entirely on the open side of a wall reaches the paving right up to the contact edge. The distance beyond a blocking corner controls the width of its penumbra.

Expedition walls use a shared fade map. From the north, direct light clears the projection above each touched wall section over half a second. Horizontal and vertical wall bases stay solid and dark. Their one-pixel rim follows exposed edges and stops where another footprint meets the edge, even if its projected face has faded.

Short horizontal runs up to twice the wall height (224 world units) fade as one panel. Longer walls retain local sections. At a doorway, a clear ray to the jamb allows the fade to continue along that run within lantern reach. Openings separate runs. Mounted torches and their flames draw immediately after the host masonry in both buffers so a foreground wall cannot cover its own torch.

The south-facing brickwork gains light as the knight crosses to its exposed side. The fade checks the lit paving covered by the projected face, including its ends at corners. The stable lantern range is 94 world units, or 267 with the torch. Eight extra units of release distance prevent toggling at the edge. Wall and boulder intersections block activation. Gates, mounted torches and projecting joins share the host section's timing. Both buffers use the same world coordinates during the transition. The carried lantern's shadow fades with the section while the collision rim marks the barrier. Gate arches replace the brick relief with a continuous plane. A free vertical wall ends at its collision edge, keeping the opening clear of its projected cap. At a joined south-facing wall, the side highlight climbs to the top of the brickwork.

The launcher composites the HUD and menus with the scene before applying its final CRT pass. The entire frame gets the same phosphor fringing, haze, scanlines and signal noise. The CRT pass keeps flat coordinates in gameplay and menus so the scene does not move when pause opens. Proximity prompts use the floor title's HUD rendering and hide on pause.

Chests and fixture bodies sort by their ground position, with opaque coverage written to both the pigment and material buffers. Standing fixtures and their flames share a depth position. Wall-mounted candles draw with their supporting wall. A burning fixture illuminates its own flame and stand independently of the carried lantern. Burning candle wax carries a separate material tag so its warm reflection survives outside the player halo. Unlit wax still receives normal shadows. Wall-mounted torches sit at shoulder height and draw behind the actors. Candle pools center on the projected flame. Larger fixtures use three-dimensional distance to the wick. All fixtures trace shadows from their ground coordinates. The expedition does not inherit the curated arena's fixed fire.

The finite-source penumbra and grazing fade are approximations for the registered 2D relief buffer. [Area Lights](https://www.pbr-book.org/4ed/Light_Sources/Area_Lights) and [Diffuse Reflection](https://www.pbr-book.org/4ed/Reflection_Models/Diffuse_Reflection) describe the underlying lighting principles.

## Material data

The buffer is an implementation detail shared by the renderer and shader. Keep its writes and reads synchronized.

| Surface | Relevant data |
| --- | --- |
| Walls and boulders | Masonry writes height, blocker identity and relief into the material atlas. The shader uses these with neighboring samples and the painted silhouette to approximate bevels and surface normals. The solid ceiling cut should stay dark. |
| Floor slabs | The separate flagstone map stores per-slab tilt in red and green and the bevel response in blue. The shader limits gloss to the slab face. |
| Water | Paving encodes shallow puddles in the flagstone map with red below 0.1 and blue above 0.55. The shader adds a localized, elongated reflection from the actual light. |
| Blood | Floor marks write a material tag near 0.32 in blue. The shader uses the mark mask and a separate ripple response. Blood remains when optional wear is zero. |
| Actors | Pose tags distinguish the knight, giant and enemies. Some directional enemy sheets encode camera-space normal XY in red and green. The shader reconstructs the normal and rotates it into the ground frame. Other poses use an approximation. |
| Weathering | The seeded field packs moss, silt and wet stone into RGB. The shader applies it to appropriate substrates and reduces gloss in dusty areas. |

The shaderÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢s `shine` function uses a half-vector, a roughness-like lobe control and a refractive-index-derived Fresnel term. Refractive index and roughness affect different parts of the response. The values in this demo are artistic controls chosen for readability. Match floor and wall response under comparable light angles before changing either independently.

## Implementation guidance

- Keep blocker footprints, painted boundaries and receiver positions aligned. A surface can be bright only when the light reaches its exposed side. Test both sides of corners and walls, including nearly grazing angles.
- Keep shadow softness, light intensity and reflection strength coupled to the same lantern state. Changes should be gradual in time. No light should leak through a wall when the flame swells.
- For a new sprite, provide a matching material atlas with the same frame rectangles and pivots. Check the packed tag, normal convention, transparency and draw order. Only use baked normals where the shader explicitly decodes them.
- Use the same procedural seed for pigment and material placement. Keep joints and chips aligned with highlights. Avoid rectangular glints unrelated to the floor slabs.
- Preserve black in the lighting and CRT stages. The brightness slider scales lantern and brazier beams. Saturation and dithering have independent sliders. Wear zero removes optional generated defects and water while preserving combat blood.
- Cache static masonry and weather maps. Avoid rebuilding them each frame. Check wide zoom and the giant room for shader cost and excessive texture readbacks.

## Verification

Run the game using [Play.cmd](../abbey4/Play.cmd). Pause to adjust the debug sliders and use F2 to compare the CRT treatment. Walk beside both sides of a wall, circle a boulder, cross a doorway and approach the giant skeleton. Check the floor and wall glints at multiple angles and distances. Compare wear at zero and the default.

For automated renderer checks, run the following from the `abbey4` directory with Godot 4.8 available on PATH. Use a graphical renderer for these image-based tests.

~~~powershell
godot --path . --fixed-fps 60 --script res://tools/lighting.gd
godot --path . --fixed-fps 60 --script res://tools/zoom.gd
~~~

[lighting.gd](../abbey4/tools/lighting.gd) checks dark corners, front-facing brickwork, guard occlusion, skeleton overlap and trail compositing. [zoom.gd](../abbey4/tools/zoom.gd) covers zoom stability. Inspect a live session as well when changing a shader, since fixed fixtures cannot cover every angle.

## Diagnosing a lighting change

1. Isolate the material in a small scene or a reproducible position. Compare a floor slab, a wall face and a boulder under the same lantern. Check the color pass and its matching relief or material data before adjusting the shader.
2. Move the lantern from the exposed side of a wall to the opposite side and around the corner. A face should receive direct light only when visible from the source. Check the blocker footprint, blocker identity and receiver height together when a corner leaks.
3. For a missing glint, check the material tag, normal or slab tilt, light direction and roughness response. Move across a joint. The reflection should break at the joint and follow each face. Check a dusty patch against a smoother patch with Wear above zero.
4. Compare the same position at several camera distances with CRT on and off. Look for texel crawling, moving dither and unstable sprite edges. The zoom pass samples the lit image, so check the lighting buffer separately from the display treatment.
5. Set Wear to zero and inspect the scene again. Generated growth, grime and water should disappear. Intentional architecture and combat blood remain. Brightness controls light strength, while saturation and dithering affect separate aspects of the result.
