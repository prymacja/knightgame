# Lord’s Will

Lord’s Will is a dark medieval action RPG and roguelike about a knight sent into the Underworld to recover the Oil of Mercy and save a dying queen. The long-term vision combines deliberate sword and shield combat, descending dungeon expeditions, a living medieval town, companions and a moral system informed by Catholic theology. Choices of piety and sin shape encounters and the knight’s eventual fate. The [Playable Demo](documentation/playable-demo.md) connects town preparation with a four-floor procedural expedition.

On Windows, install Godot 4.8 and double-click [Play.cmd](Play.cmd). The launcher prepares resources and checks both demos before opening the game. To work in the editor, import [abbey4/project.godot](abbey4/project.godot).

## Repository map

| Location | Role |
| --- | --- |
| [abbey4](abbey4/Play.cmd) | Active Godot 4.8 project. Startup opens the [Dungeon Demo, Game Demo and Settings launcher](documentation/game-flow.md). |
| [documentation](documentation/README.md) | System guides, working rules and update history. Start here for focused work. |
| [abbey3d](abbey3d/README.md) | Retired 3D experiment. Keep for reference. |
| [insp/game-references](insp/game-references/README.md) | Game screenshots and visual references. |
| [insp/planning-visuals](insp/planning-visuals/torchlight-reveal.html) | Early torchlight planning study. |
| [saints](saints/FINAL_DATASETS_README.md) | Research, curated saint datasets and character creator inputs. |
| [character_creator_preview.html](character_creator_preview.html) | Browser reference for the [in-game character creator](documentation/character-creation.md). |
| art, scenes, scripts, project.godot3 | Earlier Godot 3 project and assets, retained for reference. Rename the configuration to project.godot to open it with Godot 3. |
| combat-tuning.json | Saved Abbey4 tuning preferences. |
| HANDOVER.md | Historical development notes and handover. |

## Working rules

Read [the documentation index](documentation/README.md) and the guide for the system you are changing. Develop the active game in Abbey4. Follow [the aesthetic guide](documentation/aesthetics.md) for every new visual asset and [the asset pipeline](documentation/asset-pipeline.md) for production.

Every commit and push must include an entry in [the update log](documentation/update-log.md) with the timestamp and time zone, affected files or paths, and a short description of the change. Review the log and relevant system guide before starting. Update the guide when behavior or workflow changes. Keep unrelated work out of the commit.

## Design background

The original Lord’s Will planning document describes a town and overworld, handcrafted dungeon layouts with randomized details, combat, looting and resting phases, noncombat companions, layered armor, crafting, hunger and sanity, and a persistent Codex after permadeath. Abbey4 includes the original dungeon combat demo, the procedural expedition, and prototypes for character creation, equipment and travel. The planned guardian of the Oil of Mercy is the Archangel Jophiel.
