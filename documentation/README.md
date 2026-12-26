# Documentation

Use the guide for the system you are working on. Each guide records the current implementation and the rules for extending it.

- [Playable Demo](playable-demo.md)
- [Combat](combat.md)
- [Enemies](enemies.md)
- [Lighting](lighting.md)
- [Aesthetics and individual inspiration studies](aesthetics.md)
- [Design ideas and implementation status](ideas.md)
- [Asset creation pipeline](asset-pipeline.md)
- [Dungeon](dungeon.md)
- [Character creation](character-creation.md)
- [Game flow and settings](game-flow.md)
- [Equipment](equipment.md)
- [Tunic-slot clothing and historical art references](clothing.md)
- [World map, town and shop](world-map.md)
- [Settlement level editor controls](settlement-editor-ui.md)
- [Botanical inventory art](herb-icons.md)
- [Horse travel and mounted combat](horse.md)
- [Bandits](bandits.md)
- [Combustion and enemy tactics](combustion-and-tactics.md)
- [Camp cauldron](cauldron-camp.md)
- [Cynocephalus Sprite Studio](cynocephalus-studio.md)
- [Overnight implementation audit](overnight-gauntlet.md)
- [Performance and debugging gauntlet](performance-gauntlet.md)
- [Verification and test inventory](testing.md)
- [Update log](update-log.md)

## Rules for contributors

1. Work on Abbey4 for the playable game. Retired projects remain available in Git history.
2. Read the relevant guide before editing. Check source files when a guide and the implementation disagree.
3. Follow the Vermis style guide for every new asset. Keep the palette, pixel scale, lighting and silhouettes consistent with the game.
4. Update the relevant guide when behavior or production steps change. Clearly mark proposals and unfinished work.
5. Before each commit and push, add a timestamp with time zone, affected files or paths, and a short description to the update log. Include the log in the same commit.
6. Stage only the files belonging to your work. Preserve other contributors’ changes.
7. **Never add unnecessary pop-up text, flavor text, or explainers anywhere unless the user explicitly directs you to do so.**
