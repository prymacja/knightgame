# Playable Demo

Open Abbey4 in Godot 4.8 or run [Play.cmd](../abbey4/Play.cmd). Choose **Game Demo** on the launcher. **Dungeon Demo** opens the standalone curated combat arena.

## First expedition

1. Choose one of three run slots. A new slot opens Character Creator immediately. Confirm the knight to enter town. The optional signed 32-bit world seed reproduces the initial layout, enemies, and loot.
2. In town, walk to the **Provisioner**. Open the marker with Space or Enter, or click it while nearby. Every newly created run includes one full torch and a surcoat in the backpack, free of charge; existing equipment remains equipped. Buy rations, spare torches, oil and/or potions. Equip a torch in either hand before descending, or mount a lantern in Equipped accessories and keep both hands available. Rations, oil and potions are stacks in the backpack. A torch burns out after active use and auto-replaces from your spares; oil refills a retained lantern. The Armorer sells the existing equipment, and the Tavern offers a paid bed.
3. Leave by the town gate. Walk east a short distance to the monastery on the fixed world map. Confirm **Embark** to enter Floor 1 immediately. Ascending from Floor 1 returns to the monastery marker on the world map.
4. Move with WASD, hold Shift to sneak, click for the equipped weapon’s basic attack, double-click for its alternate attack (sword slash/stab, spear thrust/sweep, mace strike/charged overhead), hold right-click to block, and press Space to jump. Use **F** at gates, caches, camps and unlit fixtures. **M** opens the floor survey. **E** opens equipment. During playtesting, equipment can be edited on Alert floors. **F3** toggles the readouts and control hints, which start hidden.
5. Descend through four floors. Stairs work while enemies are alive. Use the lowest floor's stair marker to mark the descent complete, then return by the upstairs or a Calm camp anchor. Go back to the monastery after restocking to continue the same expedition.

## Playtest teleports

During a run, **Esc → Navigation** opens the teleport menu. Choose the character creator, world map, town services, or any of the four floors. A visited floor restores its last saved position and state. Navigation is available from the active run's Settings tab as well. **Admin Commands** offers **Show path to exit**, **Global light** and **Highlight enemies**, and **Spawn Destructibles** on a dungeon floor (five random props across rooms, route-safe and persisted). Enemy highlighting also places red dots on the Survey. See [Game flow and settings](game-flow.md).

## Floor safety, supplies and time

**Alert** means the floor still contains hostile enemies. Reaching the stairs in Alert keeps the floor and its return route open. It leaves the anchor locked. **Calm** means there are no surviving enemies. A visited Calm floor unlocks its camp anchor. Floor 2 is a naturally empty storage floor that provides a return route on a pacifist run.

At a Calm camp, use an equipped lit torch or lantern to light the persistent campfire and sleep until dawn. Sharpen Edged Weapons restores sword and spear sharpness; refill lanterns with one oil or drink a potion to restore up to 35 HP. The same oil and potion actions are available from Equipment, and the Armorer repairs worn armor, shields and maces. An active camp anchor also connects to other unlocked camp anchors or town. A meal uses one food and advances the clock ten game minutes. During active gameplay, recover 1 HP per 10 damage-free seconds, capped at 100; no recovery while paused, dead, loading, or in a modal/shop. Rest restores health and stamina, while going too long without a meal or sleep lowers the stamina cap. The default 20-minute cycle starts at 06:00, with ten real minutes from 06:00 to 18:00. Choose shorter cycles under **Esc → Settings → Admin Commands → Day–night cycle**.

The upper two floors contain weathered monastery paving, wooden storage and furniture; the third uses catacomb paving, urns and sarcophagi; the deepest has natural scree, occasional crystal outgrowths, silk cocoons and rarely long-dead explorers. See [dungeon progression](dungeon-progression.md). Existing visited floor layouts are kept intact; all previously unvisited floors receive the new themes. Strike destructible crates, casks, chests, furniture, urns and sarcophagi to reveal persistent loot, then press F to collect; chests can also be opened directly and remain visibly open. Occasional bonus equipment and supplies are seeded per object, with better odds in chests. Larger crate and cask stacks require multiple separate hits, with all components breaking together. Attacks can break marked loose rubble. See [dungeon props](dungeon-props.md). The knight has a dim light by default. Equipping a torch restores the original lantern range and lets you light fixtures and campfires. Newly generated fixtures start off. Candles stand on the floor or on boulders. Nearby chests and fixtures show an interaction prompt in the HUD. Pause hides these prompts. Braziers use a directionally lit, indestructible native iron tripod sprite with a physical hitbox, shadow and lightable wick. Candles and solid props sort by their ground position. Wall torches stay on the wall behind the knight. Unlit candles receive light through the same shadow checks as nearby props, and lit candles cast light from their wicks. With a sword and torch equipped, guard has an extended, tapered arc with an outward point and matching collision. The knight's silhouette covers the arc when facing north. Weak guard blocks one hit before a five-second recovery. Campfires have the widest light radius. Enemies sense the knight within a limited radius and need a clear view for initial detection. Sneaking reduces that radius.

## Corpses and loot

Defeated non-demonic enemies leave prone native sprites derived from the existing enemy poses. Demons disperse without a body or reward. A gold ground circle and stem pulse when loot is available; unusually valuable gem drops use red. Markers are composited after lighting on the native grid but remain hidden behind opaque walls. Nearby **F** searches a corpse once; the body remains after collection and on return visits. Existing enemy families use deterministic simplified loot tables: human gear may have low condition, beasts sometimes yield raw meat, cultists may carry coins and materials. Unique duplicate gear converts to a condition-adjusted small amount of gold (possibly zero), never overwriting the owned item's condition. Gear is provisional rather than literally drawn from a separate enemy inventory. Older saved dead actors receive remains without retroactively granting loot already rewarded.

## Saves and outcomes

A run tracks its knight, inventory and gear condition (including torch reserves, lantern fuel and sharpness), gold, supply stacks, time, unlocked floors and anchors, plus state per visited floor. Legacy inventories load at full condition. Floors store enemies and their state (including admin spawns), persistent non-demonic corpses with deterministic unclaimed or claimed loot, searched caches, broken rubble and props, partial stack damage, spawned props, discovered exits, survey coverage, lit wall fixtures, campfires, and blood and settled or in-flight debris. The base geometry, actual enemy population and stable legacy floor IDs are preserved. Leaving a floor saves it. Returning uses a deep copy of its deterministic layout (prefetched on a low-priority worker while playing), then restores its changes. A cold interactive descent displays a responsive preparation panel while the layout is generated. Gates and fixture slots attach to the south-facing sides of generated walls.

**Esc → Save and quit** writes the save and returns to the run list. Resume the same slot after restarting Godot. Stage changes, periodic checkpoints and normal window close also save. Files live under `user://expeditions`. Death records one Codex outcome and removes the resumable slot. Removing a save externally creates no outcome. The Codex shows the most recent outcomes, one per dead expedition.

## Implementation and verification

- [layout.gd](../abbey4/expedition/layout.gd) partitions continuous space into rooms with a crooked divider and a connecting corridor. Random doorway positions, room sizes, rotations by a quarter turn, reflections and stair placement vary routes. It places loot, actors and rock obstacles with separate random streams and validates routes on a clearance grid, including a test with enemies treated as occupied space. Invalid layouts retry with deterministic seeds.
- [floor.gd](../abbey4/expedition/floor.gd) adapts the layout to the shared actor, combat and painting code. Each valid floor has 15 wall footprints and at most 11 rock footprints. Off-map slots fill unused rock entries, including destroyed rubble. The renderer and swept collision read the same positions and dimensions. No Regent or fixed arena waves are loaded.
- [expedition.gd](../abbey4/expedition/expedition.gd) owns expedition navigation, town services, the clock and floor transitions. [run_store.gd](../abbey4/expedition/run_store.gd) stores saves and the Codex. Version the generator when geometry or stable IDs change so older saves can be recognized.

From the repository root with Godot 4.8 on PATH, run the checks below. The second and third commands use a separate test directory and should run in order.

```text
godot --path abbey4 --headless --script res://tools/expedition.gd -- generate
godot --path abbey4 --headless --fixed-fps 60 --script res://tools/expedition.gd
godot --path abbey4 --headless --fixed-fps 60 --script res://tools/expedition.gd -- resume
godot --path abbey4 --fixed-fps 60 --script res://tools/expedition_render.gd
```

The slice reuses the demo bestiary for cultists, bandits, beasts and later threats. Floor themes carry encounter identities and weights. Room and service labels, the survey and supplies are functional placeholders. Negotiation, temporary Calm, recruitable followers, the liturgical calendar, and the narrative ending are deferred.

### Field camp and villages

Press C on the overland World Map to rest at a temporary grassy field camp. A short fade reveals the actual current knight beside an animated bonfire. Exit camp returns to the same map point, and Rest until sunrise advances the clock to the next dawn, restores health/stamina and saves the run. The temporary camp is an overlay, not a new saved location; opening an old save never strands the player in camp. All five village landmarks (Village A–E) can be entered via Space/Enter or click confirmation. Their reusable provisional sub-map has a working provisioner and a path returning to the exact world approach. The top-centre date (Day, weekday and date) is always visible on world, town and village maps.

New placeholder gathered goods, bottles, gems, bandages and other items are persisted counted collections in Equipment; use Navigation’s Item Spawner to playtest any registered item without paying.
