# Dungeon Lurker

## Visual language

The reference has a pixel-art appearance in a high angle action view. The camera shows the upper surfaces of paving and the front faces of walls together. Small characters read through bright edge clusters, a compact dark core and a shadow at the feet. Larger creatures occupy several character widths. Their outlines and limbs establish the threat before individual details become legible. The screenshots use crisp stepped contours and clusters of pixels.

The crypt scenes separate floor, wall and actor values. Purple stone and greenish floor surfaces provide a middle value field, while nearly black recesses separate wall blocks. In the torchlit arch image, warm yellow light creates a local focus against a darker opening. The town square uses warmer ochre and brown surfaces and more exposed space. These shifts make locations distinct while retaining a shared pixel scale. Bright cyan or red details on enemies draw the eye toward the current threat.

## Rendering and motion

The screenshots show hard pixel boundaries, stepped tonal changes and patches of patterned shading. Some surfaces appear to use multiple value bands and scattered texture clusters. These are visible results. The exact engine, shader and dither algorithm cannot be established from still images. The foreground and background have different apparent scales because of perspective and object size. Keep the knight and nearby floor at a consistent native pixel density in Lord’s Will.

The [developer’s Steam description](https://store.steampowered.com/app/4669960/Dungeon_Lurker/) advertises 3D graphics and 256 colors in its retro presentation. This establishes the intended visual framing. It does not specify the engine’s internal rendering resolution, texture filters or dithering algorithm. The visible pixel structure is useful for our 2D game even though the underlying production approach can differ.

The boss view demonstrates the value of a strong silhouette against a quieter floor. The static images cannot establish animation timing. In our own attacks, compare the silhouette at windup, contact and recovery and ensure the trail does not cover the head without a reason.

## Interface

The upper left contains a portrait and a green health bar with a numeric value. Smaller icons sit below it. A compact counter appears near the lower left and a diamond arrangement occupies the lower right. The colossus encounter adds a long labeled boss bar along the bottom. These elements keep the center available for combat. Our interface can adopt the separation of player and boss information while reducing the number of always visible widgets.

## Application

Use this reference for room readability, large enemy silhouettes, localized warm light and clear combat staging. Keep the Vermis palette darker and less saturated than the brighter town and purple combat scenes. When testing a room, view it at normal zoom and check that enemies remain recognizable against its paving. Compare a doorway, an open room and a boss encounter. The floor should provide visual information without competing with the player’s blade.

## Frame studies

- [Crypt combat](../../insp/game-references/dungeon-lurker/crypt-combat.jpg) places a green lunging creature between the knight and smaller enemies. A pale sweep separates the moving body from the cracked floor. The dark ellipse beneath the creature makes its height readable. Blood red appears in isolated pools and along the creature, while purple masonry frames the fight.
- [The colossus](../../insp/game-references/dungeon-lurker/colossus.jpg) uses a large cyan body, gold fittings and an exaggerated tusk-like curve. The knight remains a distinct blue and pale-metal shape at its feet. The boss name and long red bar sit below the action. The scattered pale rubble is concentrated in patches, leaving a usable central fighting surface.
- [Purple ruins](../../insp/game-references/dungeon-lurker/purple-ruins.jpg) shows wall fragments and open passages against a broad magenta floor. Top faces, front faces and dark vertical gaps distinguish elevation. [The torchlit arch](../../insp/game-references/dungeon-lurker/torchlit-arch.jpg) uses warm flames to frame an opening, with olive stone receding behind the knight.
- [Town square](../../insp/game-references/dungeon-lurker/town-square.jpg) uses ochre buildings and a brighter open plaza. The cyan fountain provides a compact color accent. Compare it with the crypt to see how a location can change temperature while keeping the same sprite vocabulary.

For our implementation, make a test room with a dark wall, a lit opening and a clear floor patch. Check the silhouettes at combat distance with the lantern moving across the masonry. Use separate shadow shapes for grounded actors and airborne attacks. Keep broad colored accents smaller than the dominant silhouette, and let the existing lighting system determine visibility.
