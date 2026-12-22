# Lord’s Will ideas

This is the organized design backlog from the Obsidian draft. Strikethrough marks work already present in Abbey4, sometimes within a limited scope. The notes beside those entries describe what is implemented and what remains. An unstruck item is a proposal or an unfinished part of a feature.

## Visual direction

### Dungeon Demo style experiment

- ~~Add a Style tab in Settings with Default and presets named after the reference games.~~ The [style catalog](../abbey4/styles/catalog.gd) and [game flow](game-flow.md) document ten reference treatments and the Default view.
- ~~Keep the dungeon layout, camera, lighting engine and core mechanics while varying the presentation.~~ The Dungeon Demo treatments use the existing scene and lighting, with style-specific shading and HUDs. Game Demo retains its original rendering.
- Explore additional textures, visual processing, color grading and character artwork where they add a strong visual identity. A distinct, slowly rotating representative enemy for each reference style remains an idea.
- Limit the experiment to the Dungeon Demo. Derive the strongest visual features from the [reference studies](references/) and keep the work focused on changes with a visible effect.

## Characters and modular sprites

### Figure and motion

- ~~Use eight cardinal and diagonal headings for the knight and enemy display.~~ The renderer samples eight headings. Some source atlases retain sixteen directions.
- ~~Provide a modular knight with idle, walk, jump, slash, stab and guard poses.~~ The [wardrobe](../abbey4/wardrobe.gd) composes the figure and equipment in the game. The [Sprite Studio](../abbey4/sprite_studio.gd) previews clips and headings.
- ~~Preview a crouched cower pose and right-, left- or both-arms-raised variants in Studio.~~ Develop the unshielded cover pose and use the raised-arm motions for carried objects during gameplay.
- ~~Compose individual body and equipment parts and change clothing and metal colors without storing a sheet for every combination.~~ Studio can preview and equip the supported layers and dyes. Preserve the shared anchors and directional alignment when adding parts.

### Clothing, armor and appearance

- Use a minimally clothed base figure with a loincloth as the starting point for the clothing layers.
- ~~Offer pale, tanned and dark-brown skin, with separate hair and beard colors.~~ Continue refining hair and beard overlays across poses and add more styles. Headwear should hide hair while leaving the beard visible where appropriate.
- ~~Provide a belted tunic with sleeves and boots, and a quilted sleeveless gambeson with adjustable color and a beige default.~~ The current wardrobe includes these pieces. Check their fit when adding more layers.
- ~~Provide chainmail and plate armor with distinct surface detail.~~ Expand the layering so mail can cover the gambeson and plate can cover the appropriate underlayers at once. The current chest slot selects one armor type.
- ~~Provide a sleeveless heraldic tunic and color controls.~~ Refine its fit over plate and the visibility of the arms on the garment in every heading.
- ~~Provide leather cap, mail coif and bucket helmet options.~~ Add a distinct Norse helmet design if the existing nasal helm does not meet the intended appearance.
- ~~Expose a visual Sprite Studio through Navigation.~~ Keep its preview, color controls and Save & Equip behavior as the supported items expand. See [Equipment](equipment.md) and [Character creation](character-creation.md).

### Hand items

- ~~Offer a one-handed sword, metal shield, wooden shield, buckler, torch, lantern and mace as equipment.~~ Each has an item definition and a rendered representation. The spear and two-handed sword remain locked for revision.
- Add usable spear and two-handed sword equipment. Add any additional carried lights or weapons only with their corresponding poses and combat behavior.

## Combat

### Weapons and guards

- ~~Support sword slashes and double-click stabs.~~ The current combat system also supports jumping while attacking and directional guard.
- ~~Provide a wooden shield with lower blocking durability and a smaller movement penalty than metal.~~ Consider a narrower reticle and faster regeneration and recovery for wood.
- ~~Provide a small buckler with a compact guard.~~ Tune its parry and recovery behavior as needed.
- Give the spear a one-handed stab with longer reach and stronger knockback. A double-click should produce a longer, lower-damage slash whose trail and hit area are restricted to the tip. It should work with a shield.
- Give the mace its own short, heavy smash. The first target should stop the attack and cause recoil. Its normal attack should be slightly faster than the sword. A double-click should perform a slower, single-target overhead strike for triple damage. The mace item exists, but these distinct rules remain to be implemented.
- When a torch is the only weapon, allow a weak mace-like strike that applies burning. It can be held with a shield. The current torch can strike, but burning remains proposed.
- Limit hand combinations to one weapon with a shield, light or empty hand, or one two-handed weapon. Prevent dual-wielding weapons, lights or shields.

### Sacred and occult weapons

- Let holy-water bottles break into a temporary pool that lesser demons cannot enter.
- Add an incense burner that consumes incense and emits smoke to slow demons.
- Allow occult engravings on weapons and armor, with a warning that their use may be superstitious and immoral.

## Heraldry and identity

- ~~Add a character-face randomizer and beard choices.~~ The creator currently offers several beard lengths. Add more distinct beard styles.
- ~~Open a Heraldry Studio from Character Creator with a standard shield shape, selectable patterns and charges, color controls and random generation.~~ The [heraldry editor](../abbey4/heraldry_studio.gd) saves editable designs.
- ~~Generate a reusable crest and project it onto the standard shields and heraldic tunic.~~ The [heraldry renderer](../abbey4/heraldry.gd) and wardrobe handle the projection. The HUD also shows the crest.
- Consider using the crest as the portrait background and on a future banner. Keep the colors and shapes recognizable at the game’s pixel scale.

## Travel and camps

### Horses and wilderness travel

- Sell a horse at the Town and Village stables. It should speed up world travel and appear grazing beside the dismounted player at the monastery entrance. Town travel can remain mounted.
- In above-ground combat, accelerate in a straight line and decelerate slowly. Scale normal attacks with speed and let a charge damage weaker enemies. Repositioning should make repeated passes possible.
- Consider horse armor and a cloth covering. Horses need no food, health bar or maintenance.
- ~~Provide a world map and town map for travel between destinations.~~ The [world map](world-map.md) currently connects the town and monastery. A separate village map and stables remain open.

### Camping and supplies

- ~~Allow resting and eating at designated dungeon camps.~~ A torch lights the campfire without a separate campfire cost, and a Calm floor unlocks its camp anchor. The current camp offers food and sleep until dawn.
- Allow camping anywhere on the world map with C. Fade into a close view of the player and followers around a bonfire against grass. Show the normal camp menu. Do not allow this from the Town Map.
- Remove fuel as a provision. Give a torch one day of use and make campfires free at designated dungeon spots. Fuel is still tracked in the current expedition.
- Add a choice to delay sleep for prayer at camp. Prayer consumes time and reduces the rest gained, creating a tradeoff.

## Wilderness encounters and followers

### Combat scenes

- Generate small Woods and Plains encounters with varied obstacles such as boulders and fallen trees.
- Place non-combat followers on the side from which the party entered. For eastward travel, the party begins on the left and enemies on the right. Combat followers may advance normally.
- Keep the encounter active until all enemies are killed or pacified, including by fear or sleep. Limit loot to enemy drops and occasional herbs.

### Followers and skills

- Recruit a Squire voluntarily after reaching a suitable reputation. He starts as a non-combat follower with medium Mend and low Cook and Heal. High affinity unlocks his combat option.
- Let any follower improve an existing skill by reading a suitable book. Town services can translate Latin books into the vernacular for a price.
- If an Alchemy- or Medicine-skilled follower is present, offer the player the option to harvest animal ingredients.
- Consider a priest follower who enters combat when demons are present, exorcises them and uses holy water as a weapon.

## Dungeon exploration and loot

### Breakables and discoveries

- ~~Allow attacks to break marked dungeon rubble.~~ The [expedition](playable-demo.md) also has persistent searched caches and floor state.
- Add themed breakables that reveal loot. Upper floors can use crates, barrels, chests and damaged furniture. Middle floors can use urns and sarcophagi. Deep floors can use natural gems, spider cocoons and rare former explorers’ corpses.
- Mark loot with a pulsing golden circle on the ground and a vertical line from its center. Consider rarity colors such as red for rare or epic items. Markers should remain visible in complete shadow.
- ~~Preserve floor changes when the player leaves and returns.~~ Extend persistence to corpses so a player can return after learning a recipe and harvest a previously killed creature.

### Drops and harvesting

- Upper-floor bandits should drop their gear except basic clothing. Most gear should be close to breaking and worth little on resale. Occasionally include gold or provisions.
- Let animals and monsters yield alchemical ingredients once the relevant recipe is known. Rats and similar animals may drop raw meat that can be cooked into one ration.
- Middle-floor monsters may drop meat, gems, occasional gold and better ingredients. Reanimated people and skeletons may drop bandit-like gear. Demons disperse without a corpse or loot.
- Deep floors should have scarcer, higher-quality loot and more demons that drop nothing.

### Darkness and fear

- ~~Keep a dim area of visibility around an unlit knight.~~ The current lighting permits movement without an equipped torch. Consider a one-bit, touch-like view for a distinct darkness experience.
- Build insanity effects gradually. Begin with movement at the edge of shadows, fleeting grimacing outlines or reflected eyes that disappear when investigated. Add auditory and visual hallucinations as the condition worsens.

## Light and item wear

### Light sources

- ~~Carry a torch or lantern in either hand. Light dungeon fixtures and campfires with a torch.~~ The [lighting guide](lighting.md) covers the current carried light and fixtures.
- Add a pole-mounted lantern above the player so both hands remain free. Later, allow illumination gems to be set in a shield to cast a conical beam.
- Give torches limited burn time and make them disappear when spent. Let lanterns survive depletion and refill them with oil.
- Give oil medicinal and culinary uses. Consider throwing it as an incendiary weapon.

### Durability and consumables

- Give armor durability. Each hit wears the outermost layer first, while all worn layers contribute protection. Expensive outer layers therefore wear out first.
- Track sword and spear sharpness and let the player sharpen them at camp to restore damage. Maces need no sharpening. Shields wear through blocking.
- ~~Represent food and other supplies as counted stacks.~~ Keep consumable quantities separate from equipment wear. The expedition currently tracks food and fuel counts.

## Saints, morality and confession

### Patron saints

- ~~Recognize Christian names, assign a patron and roll a name from the 366-day roster.~~ The [character creator](character-creation.md) also accepts unrecognized names after confirmation. The wider catalog is used for recognition.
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

## Boss encounters

- Enter boss rooms from the south, moving north. At the threshold, pause the player, pan upward and zoom out to reveal the boss, then show its health bar.
- Give each boss distinct combat mechanics. Define those mechanics when designing the individual encounter.
