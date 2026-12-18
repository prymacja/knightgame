# Game flow and settings

[game_flow.tscn](../abbey4/game_flow.tscn) is Abbey4's startup scene. [game_flow.gd](../abbey4/game_flow.gd) owns navigation, pause and the shared session inventory. Startup opens the Navigation tab. It offers Demo Dungeon, Character Creator, World Map, Town Map, Shop view and [Playable Demo](playable-demo.md). Selecting a destination replaces the active stage. Selecting Demo Dungeon starts a fresh encounter at the abbey starting point. The dungeon scene remains directly runnable for its regression tools.

## Pause and settings

Escape opens the pause menu. Continue returns to the current stage. Save writes tuning values to the root `combat-tuning.json`. Settings opens the developer controls. Escape or Back returns from Settings to Pause. An active map prompt can be dismissed with Escape before opening Pause.

| Tab | Controls |
| --- | --- |
| Visuals | Camera distance, wear, saturation, brightness and dithering |
| Mechanics | Player movement, attacks, jump, enemy attack and recovery timing, knockback and pose linger |
| Admin Commands | God mode, Spawn random enemy and Limitless mode |
| Navigation | Direct access to the five prototype destinations and Playable Demo |

Admin spawning and Limitless mode require an active dungeon. Limitless mode skips the inter-wave rest and starts the next wave immediately. The first three waves use the existing roster. Later waves increase enemy health and add enemies up to the number of fixed spawn positions. Turning the mode off lets the active wave finish under the normal stage rules. R restarts the active dungeon with its current Limitless setting. A fresh selection from Navigation starts in standard mode.

Developer destinations share session inventory, earned gold and the confirmed character profile. The Playable Demo stores separate profiles, inventories and run state in three resumable slots. Its pause screen offers Suspend and Return. Developer spawning, God mode and Limitless are available in the original arena. The Save button stores tuning preferences. Stage transitions preserve session data, and launching the game again creates a fresh session. See [Equipment](equipment.md), [World map and shop](world-map.md) and [Character creation](character-creation.md) for the corresponding stage behavior.

Run `godot --path abbey4 --headless --fixed-fps 60 --script res://tools/game_flow.gd` from the repository root to verify startup, pause, equipment effects, limitless waves, navigation and purchases.
