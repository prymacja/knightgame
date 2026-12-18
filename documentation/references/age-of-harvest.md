# Age of Harvest

## Visual language

The exploration screenshots show a top-down dungeon with a low-fidelity raster appearance. The scene is largely drawn in pale gray edges and fine stipple against black. The view reveals both floor surfaces and the faces of walls. Straight architectural boundaries and dark gaps divide the traversable area. This is a more graphic, line-heavy treatment than the colored stone in Dungeon Lurker.

The palette is restrained. Gray outlines and muted red stains sit against near black. A narrow bright region reveals the character and nearby architecture. In the larger group scene, several small figures occupy the floor. Their relative scale makes the room feel larger than the immediate field of light.

## Rendering and motion

The visible pixel structure is especially clear in the masonry. Alternating dots and short clusters suggest rough material and shadow. The light appears as a directional band in one screenshot, with a sharply bounded brighter region. Slight colored fringes sit along high-contrast edges. The stills do not establish whether the effect uses a light texture, a shader or precomputed art. Our own lighting can use a feathered circular field while retaining the limited values and patterned transition.

The [official Steam description](https://store.steampowered.com/app/5276910/Age_of_Harvest/) calls the game a 2D simulation roguelike. The storefront also lists pixel graphics among its user-defined tags. The outlined architecture and screen-like texture described here are observations from the frames.

The geometry reads through alternating light and dark edges. Keep this relationship when making new walls and slabs. Repeated tiles should vary in wear and value without changing the apparent pixel size. Inspect the joins in motion so the scene does not shimmer as the camera moves.

## Interface

The exploration frame leaves most of the view to the world. The Skills screen overlays a large bordered panel containing labeled nodes, radial connections and a description box. Illustrated equipment and a row of ability icons remain visible behind and below it. The diagram is a useful reference for the planned Codex or a map view.

## Application

Borrow the clear room boundaries, patterned surfaces and readable route through darkness. Use the diagram’s visual vocabulary for future systems only where it helps the player navigate information. Our action HUD should remain compact. Compare a new room at the default camera distance and at a wide zoom to check that the floor does not become a field of competing dots.

## Frame studies

- [Interior stonework](../../insp/game-references/age-of-harvest/interior-stonework.jpg) places a small bright figure among horizontal floorboards, stairs, barrels and repeated stone cells. The black gaps between rooms make the plan readable at a glance. Notice how brick seams and plank lines use the same thin value range, while sparse dark red marks distinguish damaged areas.
- [Directional visibility](../../insp/game-references/age-of-harvest/directional-visibility.jpg) shows a broad diagonal band cutting across the architecture. The band makes the character legible against a dense stippled floor. The colored edge offsets are most visible where bright geometry meets black. For our circular lantern, compare the light boundary against a doorway and a wall corner.
- [The Skills panel](../../insp/game-references/age-of-harvest/steam-06-9f3bb5f2.jpg) changes the scale of the information. Larger hubs, fine spokes, icons and a boxed explanation form a visual hierarchy. The panel is a separate reading mode, and its dense labels would be difficult to use during a fight.

The primary lesson is the relationship between line weight, contrast and access to information. A white contour around every object would make our scene busier than this reference. Reserve the strongest edges for the knight and interactive silhouettes, and let masonry recede through clustered value changes.
