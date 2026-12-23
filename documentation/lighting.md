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

1. The color and material SubViewports draw registered pixels in the same world coordinates. The game uses one native texel per two world units. The material buffer contains different packed meanings for stone, actors and blood. Read both writers and shader branches before changing a channel. Categorical owner/material IDs must never be alpha-blended with black shadow ink: contact shade belongs in pigment, while the actual shape-matched caster handles light occlusion. In particular wet blood must not be reclassified as emissive flame by a small demon crossing it. The renderer regression compares the native material IDs and actual framebuffer over pooled blood.
2. The lantern shader maps a screen texel back into world space. A warm, radial falloff illuminates the player’s surroundings. The fixed brazier has a smaller, warmer light. The shader rejects distant black pixels early.
3. The player’s physical source is centered over the ground position at torso height (39 world units), independent of heading, carried item, occluded art or attack pose. The expedition restores the eight equally weighted, six-world-unit disk-rim visibility samples introduced in commit `f86930f`; their centroid is always the knight, never a screen-space wick. One original falloff and synchronized intensity flicker are applied after averaging the visibility, preserving full open-space energy without eightfold brightening. The `wick` vector now has zero spatial offset and a smoothly varying power. Color bands ease within moving penumbras.
4. Visibility rays intersect the wall rectangles and boulder circles. In the arena, seven weighted samples across a finite lantern approximate a soft penumbra. Wall faces accept light from their exposed side and reject light from behind. The giant skeleton has special projected lighting and separate overlap handling.
5. The shader reconstructs normals from relief, sprite data or a simple body approximation. A diffuse incidence term and a Fresnel-weighted specular lobe create form and glints. Stone joints, dust and slab orientation interrupt the reflection. Blood and sparse water puddles have distinct reflection responses.
6. The result is quantized into bands using world-anchored ordered dithering. Zoom samples the lit image before the interface and optional CRT pass. Avoid moving the dither pattern with the camera.

The [procedural expedition](playable-demo.md) starts with dim candle-like player light. Equipping a torch restores the original lantern strength. Generated candles, torches, braziers and campfires cast separate lights with increasing radii. Boulder-mounted candles and wax drips draw directly after their sorted host stone; their feet sit on the upper facets, with the flame/light bound to each native wick and the caster ground at the rock center. The dungeon bonfire reserves a single fixture slot and has 360-world-unit radius, a 30-unit emitter height and 1.65× output, versus the 200-unit normal-power brazier. Only that indexed fixture receives the power multiplier; the native flame atlas remains self-luminous. Expedition lights use signed distance to the blocker silhouette for a continuous penumbra. Wall footprints block rays at their joins. Reject a wall outside the bounds of the finite light segment before computing penumbra. Extending the ray beyond its receiver causes false shadows on exposed faces.

### Expedition wall perspective

The knight is a foot-pivoted billboard. The expedition projects masonry from a virtual eye 224 world units high, eight units south of the knight’s snapped ground position. The slight tilt keeps the eye inside the knight’s collision clearance. Camera scrolling, jumping and zoom leave the brick layout fixed. Gameplay sightlines and light blockers still use physical ground coordinates.

[wall_projection.gdshaderinc](../abbey4/wall_projection.gdshaderinc) intersects each pixel ray with the movement rectangles. The nearest entry fraction t identifies the visible face at height 224 × (1 − t). Rays that miss all walls show the floor. Pigment, bevels, moss, silt and dampness use distance along this face and height above its base. The weather field has a stable offset per plane, so adjoining sections share the same pattern. Ground shadows draw before the masonry.

[ink.gdshader](../abbey4/ink.gdshader) integrates up to 16 samples along the compressed direction of the brick texture. One native pixel still covers two world units. The material pass filters relief separately from wall identity and height. Lighting reads bevels from the masonry atlas and attenuates fine relief under compression. The lantern shader exposes dry_gloss and damp_gloss for direct light highlights. The floor retains its own weather and reflection response.

Each native row of a wall torch projects onto the same plane as the bricks. The torch starts 24 world units above the sill, and the flame rises from its projected wick. Only the shared eye snaps to the grid. Nearer walls clip the mount. A quarter-slot offset in the green material channel identifies a torch mount while preserving the rounded wall ID. The physical wick and its shadow rays remain fixed as the knight moves. Enemies and props use ground sightlines, with a deliberate exception for Highlight enemies. A horizontal wall approached from the north restores its near face over the knight and weapon, including the material data used to attenuate the guard. Guard pixels over masonry and lintels retain half their normal opacity. Adjacent pixels over open ground retain full opacity. The curated arena retains its original camera and cover behavior. The expedition adds paired native normal/height atlases for physical dungeon props, with 48 separate height-limited shape-matched shadow volumes and banked discrete owner tags; the AABB is solely a broad-phase check, with actual rotated boxes, curved vessels, and open-frame furnishings intersected in local space. See [dungeon props](dungeon-props.md).

Above the eighth course the wall continues across the doorway. The overhead pass selects the nearest span and rejects any nearer wall. Material IDs 26–30 identify the five spans, which share the ordinary wall texture, relief, weathering and lighting. Both use the same prism intersection and fixed top at height 196, where wall lighting reaches black. The lintel begins at height 112. The overhead stone fades smoothly from full opacity 80 world units away to half opacity inside the doorway. Distance is measured from the knight’s feet to the nearest point of each opening. Two additional views of the same canvases exclude the overhead layer and update only near a passage. The shader lights the exposed scene separately before blending, keeping material IDs intact.

Expedition boulders stay opaque. Shadows taper as the rock moves alongside the light ray and disappear when the ray points away from the rock. This keeps the open side of the lantern bright at contact.

### Intentional light openings

Generated floors currently have solid walls and walkable doorways. A custom layout may supply up to eight rectangular light openings in `plan.light_openings`. Each dictionary uses `wall` for the footprint index, `span` for a Vector4 of along-wall minimum, maximum, sill height and lintel height, and optional `transmission` from zero to one. Use world X along a horizontal wall or world Y along a vertical wall. Heights are above the ground in world units.

For example, `{"wall": 2, "span": Vector4(300, 306, 8, 36), "transmission": 0.4}` admits attenuated rays through a six-unit slit. A ray must fit inside the same opening at both planes of the wall. Every other blocker still participates. This defines optical transmission only. Supply the corresponding art separately. Keep full doorways as gaps in the collision geometry.

Run `godot --path abbey4 --fixed-fps 60 --script res://tools/expedition_render.gd` with a renderer to check projected depth, lower-course motion, bracket registration, independent weather and gloss, wick stability, mirrored bends, fixture shadows, aperture bounds and reticle alignment. The headless generation check in [Playable Demo](playable-demo.md) compares exposed runs against the collision layout.

The launcher composites the HUD and menus with the scene before applying its final CRT pass. The entire frame gets the same phosphor fringing, haze, scanlines and signal noise. The CRT pass keeps flat coordinates in gameplay and menus so the scene does not move when pause opens. Proximity prompts use the floor title's HUD rendering and hide on pause.

Chests and fixture bodies sort by their ground position, with opaque coverage written to both the pigment and material buffers. Standing fixtures and their flames share a depth position. Candles and braziers near walls use the chest sprite path, with bases 28 and 36 world units from the masonry respectively. A burning fixture illuminates its own flame and stand independently of the carried lantern. Burning candle wax carries a separate material tag so its warm reflection survives outside the player halo. Unlit wax still receives normal shadows. Wall-mounted torches sit at shoulder height and draw behind the actors. Floor and boulder candle pools center on the visible wick. Wall fixtures and larger lights use three-dimensional distance to the physical wick. All fixtures trace shadows from their ground coordinates. The expedition does not inherit the curated arena's fixed fire.

The finite-source penumbra and grazing fade are approximations for the registered 2D relief buffer. [Area Lights](https://www.pbr-book.org/4ed/Light_Sources/Area_Lights) and [Diffuse Reflection](https://www.pbr-book.org/4ed/Reflection_Models/Diffuse_Reflection) describe the underlying lighting principles.

## Material data

The buffer is an implementation detail shared by the renderer and shader. Keep its writes and reads synchronized.

| Surface | Relevant data |
| --- | --- |
| Walls and boulders | Masonry writes height, blocker identity and relief into the material atlas. The shader uses these with neighboring samples and the painted silhouette to approximate bevels and surface normals. Expedition walls store normalized projected height in red. |
| Floor slabs | The separate flagstone map stores per-slab tilt in red and green and the bevel response in blue. The shader limits gloss to the slab face. |
| Water | Paving encodes shallow puddles in the flagstone map with red below 0.1 and blue above 0.55. The shader adds a localized, elongated reflection from the actual light. |
| Blood | Floor marks write a material tag near 0.32 in blue. The shader uses the mark mask and a separate ripple response. Blood remains when optional wear is zero. |
| Actors | Pose tags distinguish the knight, giant and enemies. Some directional enemy sheets encode camera-space normal XY in red and green. The shader reconstructs the normal and rotates it into the ground frame. Other poses use an approximation. |
| Weathering | The seeded field packs moss, silt and wet stone into RGB. The shader applies it to appropriate substrates and reduces gloss in dusty areas. |

The shader’s `shine` function uses a half-vector, a roughness-like lobe control and a refractive-index-derived Fresnel term. Refractive index and roughness affect different parts of the response. The values in this demo are artistic controls chosen for readability. Match floor and wall response under comparable light angles before changing either independently.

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

### Player-centered light and self-luminous flame sprites

Wall-mounted and resting hand-held torches use the same six authored 11×16 native-pixel flame cells from `art/wall_torch_flame.png` at 14 FPS. The brighter core stays anchored while tongues of flame lean, fork and collapse. Both pigment and registered material change together without moving the player-centered light. Active torch strikes instead use a compact bright authored head and eight directional native trailing tongues, selected from the current strike tangent and six flame ticks; the old white slash is not rendered for torch attacks. The collision sweep is still calculated unchanged. The reserved low-green hero material subtype identifies only luminous flame texels in both torch and lantern. Mounted flames use their quarter-slot host tag. These pixels have a fixed pigment-based emission independent of scene light strength, visibility or wick pulse; the frame/shaft and body receive ordinary light. Body animations do not restart the flame clock; gameplay and travel share the loop, and Sprite Studio pauses its preview clock with its animation controls. The torch remains behind foreground layers when its carrying arm is occluded.


The body-centered emitting disk does **not** illuminate the registered player silhouette itself. A separate set of up to three projected self-light points (`hero_lamps`, `hero_sprite_foot`) follows the actual equipped flame centers in the native rig: hand lantern in front, held torch further above, mounted lamp over the head. These virtual points exist through pose occlusion and use local projected relief, signed facing depth, close-range attenuation, material gloss and the same flicker energy. The old additive body-centered halo remains removed; a soft warm reflected fill reaches the entire silhouette, including distant weapon tips and dark garment pigments, only while an equipped light is burning. A bright golden haze instead tracks each actual projected wick and is clipped to the player material; the stronger illumination remains directional. The fill is not a second point source and is not multiplied by carrying two lights. All wall, pavement, prop, enemy and corpse shading still uses the original body-centered physical lamp unchanged; external fixtures and placed lights still illuminate the knight, excluding only the explicitly indexed duplicate world contribution of a second carried light. Emissive flame/ember texels remain independent; empty or unequipped lights add no self-light. The high-resolution heraldic detail inherits the parent material's resulting light, never a separate emission. Run `tools/hero_equipment_light_test.gd` for 2,818 headless actual stage/pose binding checks; `asset_sources/dungeon_props/validate_hero_lighting.py` exercises the real complete shader with Mesa/EGL, including all non-player material invariance, source direction, emitter isolation, independent flame, external fixture and placed light tests. The optional exported native proof is a software GLES material render, not a gameplay screenshot.

`torch_flame.gd` also implements occasional, independently seeded ember births. Each spark rises slowly, drifts horizontally, cools through four colors and disappears after 0.75–1.35 seconds. The particle is one native texel (2×2 world units) and is emitted into the registered pigment and emissive material passes; it neither casts light nor causes damage. Wall sparks follow their projected mount and share its jamb clipping. The held rig reports only flame cores still visible after compositing the body, while the physical light stays centered in the knight. A carried ember remembers its birth position, rises without following the hand, and is subsequently covered by nearer geometry. The same emitter is used in the travel view. Birth time and cooling depend on elapsed gameplay time, not render rate or the combat RNG. Pausing freezes particles.

Near expedition passages only, projected **jamb top caps** are progressively cut away using a four-by-four, world-registered native pixel mask. The cutaway applies identically to pigment, discrete material tags, and the lintel visibility pass. This prevents a close eightfold-projected top plane from swallowing the view while leaving the dark upper wall courses, vertical faces, physical fixture clipping, collisions, and light-ray occlusion intact. The cutaway restores distant caps as the knight leaves the doorway; it never illuminates the solid cap or changes physical receiver coordinates.

Run `tools/player_area_light_test.gd` to check live area-center bindings across equipment, heading and attack phases, normalized disk energy, synchronized flicker and a doorway sweep. `tools/torch_attack_test.gd` checks authored head/tail variants, emissive materials and the unchanged contact trace. The graphical `tools/studio_combat.gd` and `tools/expedition_render.gd` verify that visible held and mounted flame cores remain bright even with physical light brightness set to zero.

### Dynamic living enemy shadows

All five living mobile enemy species cast height-aware shadows. For Penitent, Cantor, Amphisbaena and Drake the shadow is based on the original animated 3D mesh, sampled from the actual native sprite's current animation frame and facing. The archive GLBs and original pose program for the Cantor and Amphisbaena were recovered from Git history, and the Drake uses its animated workshop export. The 338 live model poses are stored as 48×48 columns of 32 vertical occupancy bits at four world units per voxel (two native sprite texels). Model geometry, including the wings, horns, arms, legs, raised feet and tail, determines the ray intersections. Only the small black demon uses a simple cylinder. [Rebuild the mesh volume atlas](../asset_sources/enemy_shadows/README.md).

Each existing physical light checks a finite ray through the caster's rotated model volume after wall, rock and prop visibility. The shader traverses only columns within the bounded caster extent, testing the vertical bit interval rather than extrapolating a flat sprite or blocking with a solid hull. Model ground pivots and discrete headings follow the actual native sprite choices. No extra light, 3D viewport, or runtime mesh loading is needed. The receiver's own slot is excluded; dead and vacant slots remain inactive; the dedicated hero equipment lighting and emissive flames are untouched. The separate environmental Regent bones retain their existing occlusion.

`tools/enemy_shadow_binding_test.gd` verifies exact registered pose, heading, anchor and slot identity for all five mobile species. `tools/enemy_shadow_voxel_test.gd` checks the real GPU against independent dense CPU sampling over 16 model/pose/heading projections; `tools/enemy_shadow_gameplay.gd` verifies actual arena shadow movement and unaffected clear rays. The prior physical light and empty-slot regressions remain intact.

## Loading and Compatibility performance

Generated floor pigment and relief pages crop to the actual 1440×928 world-unit bounds (720×464 native texels each), rather than allocating the old arena's 864×1300 pages. Flagstone sampling uses the identical aligned world rectangle. The flow keeps one immutable weather page throughout the application; standalone scenes retain a local fallback. The launcher warms the costly lighting and ink programs into two tiny offscreen pages. Rebuild the three exact alpha contact masks after changing enemy sprite sheets using `godot --headless --path abbey4 --script res://tools/bake_enemy_masks.gd`; this avoids GPU readbacks and repeated thresholding on floor load. `tools/floor_loading_test.gd` checks matching source masks, exact navigation occupancy, cached-plan isolation, actual cold and warm transitions, and aligned texture extents. The optional/CI cold GLES audit catches outsized full-lighting shader link time, not hardware-specific rendering correctness.

## Wearable lantern

Place the lantern in Equipped accessories. The native wardrobe draws a back-anchored iron stem with a short forward curve suspending a pierced brass cage, just above the head in all eight headings, including directional guard/strike/aerial poses. The mount uses the same lantern oil condition and three optically self-luminous wick texels; empty oil leaves the dark cage. The environmental area light is still centred at the player's body/ground anchor, not the elevated cage; only the player’s own surface lighting uses the actual elevated wick. Mounted lantern oil burns once, as in either hand. A held weapon and shield can coexist with the mount, but a second equipped light is disallowed. `tools/mounted_lantern_test.gd` audits physical light bindings, art and save/load, not full GPU frame timing. [Native directional render sheet](mounted-lantern-preview.png).
