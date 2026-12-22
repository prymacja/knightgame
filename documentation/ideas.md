# Lord’s Will ideas

The Obsidian draft is organized below by implementation status and then by theme. Strikethrough identifies features already present in Abbey4. Where a proposal is partly complete, the existing behavior appears in the first section and the remaining work appears in the second.

## Implemented in Abbey4

### Dungeon Demo visuals

- ~~Settings includes a Style tab with Default and ten treatments named after reference games.~~ The [style catalog](../abbey4/styles/catalog.gd) and [game flow](game-flow.md) describe the presets.
- ~~The treatments preserve the dungeon layout, camera, lighting and core mechanics while changing shading and the HUD.~~ They apply to Dungeon Demo. Game Demo retains its original rendering.

### Character sprites and equipment

- ~~The knight and enemies are displayed in eight cardinal and diagonal headings.~~ Some source atlases retain sixteen directions.
- ~~The modular knight supports idle, walk, jump, slash, stab and guard poses.~~ The [wardrobe](../abbey4/wardrobe.gd) composes body and equipment parts. The [Sprite Studio](../abbey4/sprite_studio.gd) previews clips and headings.
- ~~Studio previews a crouched cower pose and right-, left- or both-arms-raised variants.~~ The manual raise controls are preview options.
- ~~Body and equipment parts are composed with adjustable clothing and metal colors.~~ The game does not need a separate sheet for every combination.
- ~~The wardrobe offers pale, tanned and dark-brown skin, with separate hair and beard colors.~~
- ~~A belted tunic with sleeves and boots and a quilted sleeveless gambeson are available.~~ Clothing and padding colors can be changed.
- ~~Chainmail, plate armor and a sleeveless heraldic tunic are available.~~ The chest slot selects one armor type. The tunic and surcoat have separate slots.
- ~~Leather cap, mail coif, bucket helmet and nasal helm are available.~~
- ~~Sprite Studio opens from Navigation and can save and equip a loadout.~~ See [Equipment](equipment.md) and [Character creation](character-creation.md).
- ~~The sword, metal shield, wooden shield, buckler, torch, lantern and mace have equipment definitions and rendered representations.~~

### Combat and light

- ~~Sword slashes and double-click stabs work, including attacks while jumping and directional guard.~~
- ~~Wooden shields consume more of the blocking meter and slow movement less than metal shields.~~
- ~~The buckler has a compact guard.~~
- ~~A torch can be used to strike when no other weapon is equipped.~~
- ~~A torch or lantern can be carried in either hand. A torch can light dungeon fixtures and campfires.~~ See [Lighting](lighting.md).
- ~~An unlit knight retains a dim area of visibility.~~

### Heraldry and character creation

- ~~The character creator can randomize appearance and offers beard lengths.~~
- ~~Heraldry Studio opens from Character Creator with a standard shield shape, patterns, charges, colors and random generation.~~ The [editor](../abbey4/heraldry_studio.gd) saves editable designs.
- ~~The crest is projected onto standard shields and the heraldic tunic and appears in the HUD.~~ See the [heraldry renderer](../abbey4/heraldry.gd).
- ~~The creator recognizes Christian names, assigns a patron and rolls names from the 366-day roster.~~ It accepts unrecognized names after confirmation and uses a wider catalog for recognition. See [Character creation](character-creation.md).

### Travel, camps and dungeon exploration

- ~~World and town maps connect the town and monastery.~~ See [World map](world-map.md).
- ~~Designated dungeon camps offer food and sleep until dawn.~~ A torch lights the campfire without a separate cost. A Calm floor unlocks its camp anchor.
- ~~Food and fuel are tracked as counted stacks.~~
- ~~Attacks can break marked dungeon rubble.~~ The [expedition](playable-demo.md) also preserves searched caches and other floor changes when the player returns.

## Not yet implemented

### Visual direction

- Explore additional textures and character artwork where they add a strong visual identity. A distinct, slowly rotating representative enemy for each reference style remains open.
- Keep any further style experiment focused on Dungeon Demo and the strongest features of the [reference studies](references/).

### Character sprites and equipment

- Refine the unshielded cover pose with the left arm bent over the head. Use the raised-arm motions for carried objects during gameplay.
- Use a minimally clothed base figure with a loincloth as the starting point for clothing layers.
- Refine hair and beard overlays across poses and add more distinct styles. Headwear should hide hair while leaving the beard visible where appropriate.
- Support simultaneous armor layers so mail can cover the gambeson and plate can cover the appropriate underlayers. Refine the fit of the surcoat over plate across headings.
- Add a distinct Norse helmet design if the nasal helm does not meet the intended appearance.
- Make the spear and two-handed sword usable. They are currently locked for revision. Add other carried items with their corresponding poses and combat behavior.

### Combat

- Give the wooden shield a narrower reticle and faster regeneration and recovery. Refine buckler parry and recovery behavior as needed.
- Give the one-handed spear a longer stab with stronger knockback. A double-click should produce a longer, lower-damage slash with its trail and hit area restricted to the tip. It should work with a shield.
- Give the mace a short, heavy smash that stops and recoils on the first target. Make it slightly faster than the sword. A double-click should perform a slower, single-target overhead strike for triple damage.
- Let a torch used as the only weapon make a weak mace-like strike that applies burning. It can be held with a shield.
- Limit hand combinations to one weapon with a shield, light or empty hand, or one two-handed weapon. Prevent dual-wielding weapons, lights or shields.

### Sacred and occult weapons

- Let holy-water bottles break into a temporary pool that lesser demons cannot enter.
- Add an incense burner that consumes incense and emits smoke to slow demons.
- Allow occult engravings on weapons and armor, with a warning that their use may be superstitious and immoral.

### Heraldry

- Use the crest as the portrait background and consider a future banner. Keep the colors and shapes recognizable at the game’s pixel scale.

### Horses and travel

- Sell a horse at the Town and Village stables. It should speed up world travel and appear grazing beside the dismounted player at the monastery entrance. Town travel can remain mounted.
- In above-ground combat, accelerate in a straight line and decelerate slowly. Scale normal attacks with speed and let a charge damage weaker enemies. Repositioning should make repeated passes possible.
- Consider horse armor and a cloth covering. Horses need no food, health bar or maintenance.
- Add a separate village map and stables.

### Camping and supplies

- Allow camping anywhere on the world map with C. Fade into a close view of the player and followers around a bonfire against grass. Show the normal camp menu. Do not allow this from Town Map.
- Remove fuel as a provision. Give a torch one day of use.
- Let the player delay sleep for prayer at camp. Prayer consumes time and reduces the rest gained.

### Wilderness encounters

- Generate small Woods and Plains combat scenes with varied obstacles such as boulders and fallen trees.
- Place non-combat followers on the side from which the party entered. For eastward travel, the party begins on the left and enemies on the right. Combat followers may advance normally.
- Keep the encounter active until all enemies are killed or pacified, including by fear or sleep. Limit loot to enemy drops and occasional herbs.

### Followers and skills

- Recruit a Squire voluntarily after reaching a suitable reputation. He starts as a non-combat follower with medium Mend and low Cook and Heal. High affinity unlocks his combat option.
- Let any follower improve an existing skill by reading a suitable book. Town services can translate Latin books into the vernacular for a price.
- If an Alchemy- or Medicine-skilled follower is present, offer the player the option to harvest animal ingredients.
- Consider a priest follower who enters combat when demons are present, exorcises them and uses holy water as a weapon.

### Dungeon breakables and loot

- Add themed breakables that reveal loot. Upper floors can use crates, barrels, chests and damaged furniture. Middle floors can use urns and sarcophagi. Deep floors can use natural gems, spider cocoons and rare former explorers’ corpses.
- Mark loot with a pulsing golden circle on the ground and a vertical line from its center. Consider rarity colors such as red for rare or epic items. Markers should remain visible in complete shadow.
- Keep corpses persistent so a player can return after learning a recipe and harvest a previously killed creature.
- Upper-floor bandits should drop their gear except basic clothing. Most gear should be close to breaking and worth little on resale. Occasionally include gold or provisions.
- Let animals and monsters yield alchemical ingredients once the relevant recipe is known. Rats and similar animals may drop raw meat that can be cooked into one ration.
- Middle-floor monsters may drop meat, gems, occasional gold and better ingredients. Reanimated people and skeletons may drop bandit-like gear. Demons disperse without a corpse or loot.
- Deep floors should have scarcer, higher-quality loot and more demons that drop nothing.

### Darkness and fear

- Consider a one-bit, touch-like view for navigating without a light source.
- Build insanity effects gradually. Begin with movement at the edge of shadows, fleeting grimacing outlines or reflected eyes that disappear when investigated. Add auditory and visual hallucinations as the condition worsens.

### Light and item wear

- Add a pole-mounted lantern above the player so both hands remain free. Later, allow illumination gems to be set in a shield to cast a conical beam.
- Give torches limited burn time and make them disappear when spent. Let lanterns survive depletion and refill them with oil.
- Give oil medicinal and culinary uses. Consider throwing it as an incendiary weapon.
- Give armor durability. Each hit wears the outermost layer first, while all worn layers contribute protection. Expensive outer layers therefore wear out first.
- Track sword and spear sharpness and let the player sharpen them at camp to restore damage. Maces need no sharpening. Add persistent shield wear from blocking.

### Patron saints

- Let the player choose among multiple saints with the same name. For an unrecognized name, offer a separate patron choice. Consider expanding random rolls to the wider saint catalog.
- Give disease patrons generic bonuses to health or stamina capacity, recovery and restoration from rest or medicine. Food patrons could reduce hunger drain, improve food recovery or soften hunger penalties.
- Tie skill and profession patrons to follower skill effectiveness, affinity gain and related shop prices. Where patronage is absent, use a saint’s profession to guide bonuses.
- Examples include prayer for contemplative monks, purity for nuns, demon fighting for warrior saints and affinity with morally good followers for bishops. Saint Anthony could improve loot rates, Saint Thomas book drops, and Saint John the Baptist holy-water effectiveness.

### Saintliness and the Oil of Mercy

- At high saintliness, let the guardian angel occasionally block attacks, especially otherwise lethal hits, within a limited allowance.
- Grant saintly characters healing for themselves and others and an area exorcism against demons.
- If the player receives the Oil of Mercy freely because of high morality, consider a different final challenge. A demon prince might block the way, or the player might be pulled into a hellish arena with help from purgatorial souls.

### Confession and penance

- Let the confessor assign penance according to the severity of the sin. Standard options include extended prayer and almsgiving.
- Severe penance could require a pilgrimage to a forest hermitage or another holy place, with dangerous encounters on the journey.
- Consider withholding further confession until an outstanding penance is completed.

### Relics

- Introduce temporary use of holy relics. Clergy and nuns may ask the player to return them when encountered.
- Possible relics include swords of warrior saints, the Spear of Longinus, the Spear of Saint Maurice, Michael’s flaming sword, the Belt of Saint Thomas, David’s sling and Samson’s jawbone. The belt could suppress impure thoughts.
- Research historically significant artifacts and their associations before deciding which can serve as combat items.

### Boss encounters

- Enter boss rooms from the south, moving north. At the threshold, pause the player, pan upward and zoom out to reveal the boss, then show its health bar.
- Give each boss distinct combat mechanics. Define those mechanics when designing the individual encounter.
