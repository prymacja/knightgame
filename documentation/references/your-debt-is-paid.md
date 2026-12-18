# Your Debt Is Paid

## Visual language

The game presents a framed dungeon encounter inside a rounded, dark screen. The world and interface share a low resolution pixel art appearance. Brick walls are built from repeated small clusters, while creatures occupy a larger central panel. The creatures use sharply outlined shapes and limited colors against almost black backgrounds. Green, red, blue and pale highlights appear in separate encounter images.

The display frame is a major part of the composition. Rounded corners, dark borders and slight color misregistration make the image resemble a worn monitor. Orange brown brick panels contrast with cyan, violet and green interface details. The central encounter view has a clear silhouette even when the background recedes into black.

## Rendering and motion

Visible pixels and stepped contours give the art its hard edges. The screen treatment softens bright points and introduces faint color fringes near text and borders. Fine horizontal lines and uneven brightness add a signal texture. The images suggest CRT simulation, but stills cannot establish the exact shader, filter kernel or timing of the distortion.

The [creator’s itch page](https://cmski.itch.io/your-debt-is-paid) identifies pixel art and retro presentation. The [developer’s v0.5.0 note](https://cmski.itch.io/your-debt-is-paid/devlog/1627434/devlog-v050) describes an old CRT monitor in the game’s intro and outro. The framed encounter images are the visual evidence for the display treatment discussed here.

Separate the base sprite from the display treatment when studying this effect. A clean silhouette can support a soft halo without blurring the actual pixel grid. Dark areas should retain their black level. If a shader lifts all blacks or creates bright noise everywhere, the image loses the reference’s strong contrast. Test the result at several zoom levels to avoid unstable scanlines.

## Interface

A narrow status column sits at the left, while action and navigation controls occupy the right. Central panels present a creature, a room or a choice. The ability selection image uses rectangular choices and a separate description. The relic selection screen gives each item an icon and label. Small counters and status symbols frame the central view.

## Application

This is a principal reference for the CRT presentation in Lord’s Will. Use the existing tube pass for restrained scanlines, color offset and bleed. Keep the underlying sprites on a consistent pixel grid. Reserve the strongest color for a small focal area. The reference’s dense side panels suit a stationary dungeon interface. Our action view needs a wider unobstructed center. Check text with the CRT pass both enabled and disabled.

## Frame studies

- [Enemy silhouette](../../insp/game-references/your-debt-is-paid/enemy-silhouette.jpg) shows a rust-colored humanoid against dark masonry. The face, claws and torso use small separated marks. A near-black central background keeps the silhouette readable. Along the edge, a curved screen boundary and colored fringes make the white labels look like a phosphor display.
- [Green encounter](../../insp/game-references/your-debt-is-paid/green-encounter.jpg) places a coiled green creature in a warmer brick chamber. The complementary color difference is concentrated in the encounter. The bright creature remains distinct from the orange-brown wall even where their values are close.
- [Ability selection](../../insp/game-references/your-debt-is-paid/steam-03-af828e4e.jpg) presents bordered choices beside a description. [Relic selection](../../insp/game-references/your-debt-is-paid/steam-06-761221d7.jpg) uses icons and short labels. The interface remains readable because its panels have dark backing and regular alignment.

For the tube pass, compare a sharp sprite with the CRT effect off and on. Look for slight red and blue separation near bright edges, faint scanlines, a soft adjacent bleed and dark rounded framing. Keep the base pixels intact. Check a black room, small text and a bright lantern at several zoom levels. Any light in a truly unlit area should be investigated.
