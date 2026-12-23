# Lord’s Will ideas

The Obsidian draft is organized below by implementation status and then by theme. Strikethrough identifies features already present in Abbey4. Grey, indented notes describe their scope and link to supporting guides. Where a proposal is partly complete, the existing behavior appears in the first section and the remaining work appears in the second. The original draft is preserved in the appendix.

## Implemented in Abbey4

### Dungeon Demo visuals

- ~~Settings includes a Style tab with Default and ten treatments named after reference games.~~

  > <span style="color: #808080">The [style catalog](../abbey4/styles/catalog.gd) and [game flow](game-flow.md) describe the presets.</span>

- ~~The treatments preserve the dungeon layout, camera, lighting and core mechanics while changing shading and the HUD.~~

  > <span style="color: #808080">They apply to Dungeon Demo. Game Demo retains its original rendering.</span>


### Character sprites and equipment

- ~~The knight and enemies are displayed in eight cardinal and diagonal headings.~~

  > <span style="color: #808080">Some source atlases retain sixteen directions.</span>

- ~~The modular knight supports idle, walk, jump, slash, stab and guard poses.~~

  > <span style="color: #808080">The [wardrobe](../abbey4/wardrobe.gd) composes body and equipment parts. The [Sprite Studio](../abbey4/sprite_studio.gd) previews clips and headings.</span>

- ~~Studio previews a crouched cower pose and right-, left- or both-arms-raised variants.~~

  > <span style="color: #808080">Cower and manual raises are preview controls. Heater shields raise through Guard. See the [asset pipeline](asset-pipeline.md).</span>

- ~~Studio offers a Loincloth base selection.~~

  > <span style="color: #808080">Select no armor, no surcoat and empty hands to inspect the base.</span>

- ~~Body and equipment parts are composed with adjustable clothing and metal colors.~~

  > <span style="color: #808080">The game does not need a separate sheet for every combination.</span>

- ~~The wardrobe offers pale, tanned and dark-brown skin, with separate hair and beard colors.~~
- ~~A belted tunic with sleeves and boots and a quilted sleeveless gambeson are available.~~

  > <span style="color: #808080">Clothing and padding colors can be changed.</span>

- ~~Chainmail, plate armor and a sleeveless heraldic tunic are available.~~

  > <span style="color: #808080">The padding, mail and chest slots allow simultaneous armor layers. The tunic and surcoat have separate slots; fit refinements remain open.</span>

- ~~Leather cap, mail coif, bucket helmet and nasal helm are available.~~
- ~~The cap and coif leave the beard visible, while the bucket helmet covers the head.~~
- ~~Sprite Studio opens from Navigation and can save and equip a loadout.~~

  > <span style="color: #808080">See [Equipment](equipment.md) and [Character creation](character-creation.md).</span>

- ~~The sword, spear, metal shield, wooden shield, buckler, torch, lantern and mace have equipment definitions and rendered representations. Native 32×32 inventory icons cover the full registered item catalogue.~~
- ~~Heraldic and plain heater shields and surcoats have distinct item IDs; native inventory icons derive the actual editable crest and generic gear remains unmarked.~~
- ~~Only one shield can be equipped at a time.~~

### Combat and light

- ~~Sword slashes and double-click stabs work, including attacks while jumping and directional guard.~~
- ~~Wooden shields consume more of the blocking meter and slow movement less than metal shields.~~

  > <span style="color: #808080">Wood has a narrower physical guard, 65-point barrier, faster regeneration and a shorter break recovery. Permanent wood condition wear is 1.55 times normal.</span>

- ~~The buckler has a compact guard.~~
- ~~The mace is usable, and a torch can strike when no other weapon is equipped.~~

  > <span style="color: #808080">Sword, spear and mace have distinct actual damage, timing, reach and alternate attacks. Mace strikes stop and recoil on their first enemy; the spear sweep uses only the spearhead. See [Equipment](equipment.md) and [Combat](combat.md).</span>

- ~~A torch or lantern can be carried in either hand. A torch can light dungeon fixtures and campfires.~~

  > <span style="color: #808080">Held and mounted torches share animated flames and world-space embers. See [Lighting](lighting.md) and commit a043614.</span>

- ~~An unlit knight retains a dim area of visibility.~~
- ~~A back-mounted lantern frees both hands.~~
- ~~The one-handed spear and mace have distinct basic and double-click attacks.~~
- ~~Hand combinations reject two weapons, two shields or two light sources.~~
- ~~Torches burn out and auto-replace from spares, and oil refills a retained lantern.~~
- ~~Armor layers all protect, with the outermost layer wearing first. Sword and spear can be sharpened at a dungeon camp; shield wear and mace condition persist.~~

### Heraldry and character creation

- ~~The character creator can randomize appearance and offers beard lengths.~~
- ~~Heraldry Studio opens from Character Creator with a standard shield shape, patterns, charges, colors and random generation.~~

  > <span style="color: #808080">The [editor](../abbey4/heraldry_studio.gd) saves editable designs.</span>

- ~~The crest is projected onto standard shields and the heraldic tunic and appears in the HUD.~~

  > <span style="color: #808080">Straight Per pale and Per fess divisions also color the full surcoat. See the [heraldry renderer](../abbey4/heraldry.gd) and commits 64e9660 and efb612c.</span>

- ~~The admin R randomizer rolls an editable crest and cosmetic swatches.~~

  > <span style="color: #808080">See [Equipment](equipment.md) and commit d3696da.</span>

- ~~The creator recognizes Christian names, assigns a patron and rolls names from the 366-day roster.~~

  > <span style="color: #808080">It accepts unrecognized names after confirmation and uses a wider catalog for recognition. See [Character creation](character-creation.md).</span>


### Travel, camps and dungeon exploration

- ~~World and town maps connect the town and monastery.~~

  > <span style="color: #808080">World Map V4 also provides a persistent decorative prop editor. See [World map](world-map.md) and commit 499d7c0.</span>

- ~~Designated dungeon camps offer food and sleep until dawn.~~

  > <span style="color: #808080">A torch lights the campfire without a separate cost. A Calm floor unlocks its camp anchor.</span>

- ~~Rations and lamp oil are tracked as counted stacks; generic fuel is no longer an item.~~
- ~~All five villages can be entered, with a working provisioner.~~
- ~~C opens a field camp on the World Map, with a close-up bonfire, exit and overnight rest. The calendar advances across travel and resting.~~
- ~~Destructible wooden, ceramic and stone props reveal loot; intact opened chests retain their raised lids.~~
- ~~Upper monastery, catacomb and deepest cavern have distinct native paving, masonry and thematic props.~~
- ~~Crystal deposits and silk cocoons are breakable; an occasional long-dead explorer is searchable.~~
- ~~Persistent non-demonic corpses, seeded loot and gold/red post-light loot markers persist across floor transitions and save/reload.~~
  > <span style="color: #808080">See [Dungeon progression](dungeon-progression.md) and [Playable Demo](playable-demo.md). Existing enemy art is reused; human gear drops are simplified, and old visited layouts and previously awarded rewards are preserved.</span>
- ~~Attacks can break marked dungeon rubble.~~

  > <span style="color: #808080">The [expedition](playable-demo.md) also preserves searched caches and other floor changes when the player returns.</span>


- ~~Hire a randomized party at Town/Village Taverns: combat knights and noncombat women, elderly herbalists, priests, monks and nuns.~~

  > <span style="color: #808080">Upfront payment, persisted roles/appearance/HP, surface breadcrumb formation, camps and safe dungeon entry waiting/regrouping are implemented. Vocation effects and affinity remain planned.</span>

- ~~Trigger a terrain-sensitive one-enemy wilderness encounter with V on the World Map, retain its state and loot, then return to the exact entry point.~~

  > <span style="color: #808080">The provisional forest/plains/road combat scene uses native trees, outdoor illumination, solid obstacles and the existing combat/loot engine. Natural random trigger rates and pacification remain future work.</span>

## Not yet implemented

### Visual direction

- Explore additional textures and character artwork where they add a strong visual identity. A distinct, slowly rotating representative enemy for each reference style remains open.
- Keep any further style experiment focused on Dungeon Demo and the strongest features of the [reference studies](references/).

### Character sprites and equipment

- Refine the unshielded cover pose with the left arm bent over the head. Use the raised-arm motions for carried objects during gameplay.
- Finish or verify the loincloth artwork on the minimally clothed base used for clothing layers.
- Refine hair and beard overlays across poses and add more distinct styles.
- Refine the fit of the surcoat over plate across headings.
- Add a distinct Norse helmet design if the nasal helm does not meet the intended appearance.
- The two-handed sword is still locked for revision. Add other carried items with their corresponding poses and combat behavior.

### Combat

- Refine buckler parry and recovery behavior as needed.
- Let a torch used as the only weapon make a weak mace-like strike that applies burning. It can be held with a shield.
- Unlock a two-handed weapon with appropriate poses and hand occupancy. The torch + shield exception remains open.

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
- Add a Cemetery screen and stables; refine the provisional village maps.

### Camping and supplies

- Extend the existing shared camp menu with future follower skills, affinity and prayer.
- Balance torch burn duration against the game day; the current provisional duration is 180 active seconds.
- Let the player delay sleep for prayer at camp. Prayer consumes time and reduces the rest gained.

### Wilderness encounters

- Extend the provisional Woods/Plains/Road combat scenes with richer obstacle and encounter variety.
- Expand the existing entry-side noncombat and fighting-follower formation for more varied encounter sizes and situations.
- Keep the encounter active until all enemies are killed or pacified, including by fear or sleep. Limit loot to enemy drops and occasional herbs.

### Followers and skills

- Recruit a Squire voluntarily after reaching a suitable reputation. He starts as a non-combat follower with medium Mend and low Cook and Heal. High affinity unlocks his combat option.
- Let any follower improve an existing skill by reading a suitable book. Town services can translate Latin books into the vernacular for a price.
- If an Alchemy- or Medicine-skilled follower is present, offer the player the option to harvest animal ingredients.
- Consider a priest follower who enters combat when demons are present, exorcises them and uses holy water as a weapon.

### Dungeon breakables and loot

- Extend the simplified persistent corpse tables into actual enemy equipment instances, recipe-gated harvesting, priest/follower skills and distinct creatures.
- Let animals and monsters yield alchemical ingredients after the relevant recipe is known. Raw meat already drops occasionally; cooking it into a ration remains open.
- Further balance enemy-specific and depth-dependent rewards, including rarity and the economics of selling damaged equipment.

### Darkness and fear

- Consider a one-bit, touch-like view for navigating without a light source.
- Build insanity effects gradually. Begin with movement at the edge of shadows, fleeting grimacing outlines or reflected eyes that disappear when investigated. Add auditory and visual hallucinations as the condition worsens.

### Light and item wear

- Allow illumination gems to be set in a shield to cast a conical beam.
- Give oil medicinal and culinary uses. Consider throwing it as an incendiary weapon.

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

## Appendix — Original Obsidian document

>The original draft is reproduced below in full, including its original headings and wording. Trailing whitespace has been normalized.

<details open>
<summary>Lord’s Will — original draft</summary>


## Aesthetic variants experiment
I want to experiment with trying out different aesthetics for the game. I want you to prepare several demo version based on aesthetics derived from each of the game from the reference folder (their artstyles are described here: C:\Users\adrsk\Documents\GitHub\knightgame\documentation\references). What should absolutely remain the same: the core game mechanics, the lighting engine, the dungeon layout, the camera position and perspective. What is subject to change: textures, shaders, visual processing effects, color grading, post-processing effects, UI elements, main character sprite, you can also create one new enemy sprite of your choosing that would best represent a typical enemy from that game (no animations for now, just let it slowly rotate around to showcase the sprite), just rendered such as to fit in with the game world. So try to derive the core aesthetic markers of each of the reference game and do an overhaul. The overhaul should only be made for the Demo Dungeon - don't worry about things like world map etc.. Add a new tab to the Settings menu called "Style" in which I will able to select either the Default (current) style or any of the game-derived styles, named after their source game. Make sure to clearly lay out the scope of the work and not waste tokens in overhauling things I didn't ask for. We should strive for maximal visually impactful changes with minimal expenditure.


## Sprite generation
Come up with a way to "modularize" the player character sprite. First of all, let's limit the degrees of rotation of this sprite and also all currently existing enemy sprites to 8 directions (4 cardinal and 4 diagonal) to save on processing cost of creating further assets. The modular approach I envision as such: There will be a base silhouette model of a human, 8-directional, with animations for walking, jumping, slashing, stabbing, cowering (reused for shield raised, but also available without a shield, kind of a slightly crouched, left arm raised and bend, as if covering the head from an incoming blow), and also variants for walking etc. with right arm raised, left arm raised and both arms raised (the "arm raised" states will be used for carrying torches, lanterns and similar items). Once we have a refined silhouette, I want you to create the following states and textures based on those silhouettes:
-nude, i.e. only loincloth, make it for 3 skin tones (pale, tanned/swarthy and dark brown/black) - also come up with a way to overlay hair and beard of any color over top of the head realistically for all positions and animations. The hair itself shouldn't be animated in any way.
-basic clothing, i.e. a medieval tunic tied in the waist with a belt, knee-length, long sleeves, boots. Make it so that the color of the tunic can easily be switched without having to regenerate a whole asset sheet
-gambeson; a thicker tunic with no sleeves, shorter than basic clothing tunic, can be overlaid on top of a tunic (so that the hem and sleeves are still showing), has a faint piqueting texture (pillow shapes). Also make it possible to be any color, but standard should be beige
-chainmail; covering the entire gambeson (so basically overwrites its texture) - faint chain texturing, metallic highlights glimmer as the animation of an action plays;
-plate armor - a head to toe metallic covering in high medieval, realistic style; by default missing the helmet. Pay attention to metallic reflections glimmering on the armor as the various animations play; it would be nice if it had color variants, like from light grey to dark grey to almost black
-heraldry tunic - a sleeveless, knee-length version of the basic tunic to be worn over plate armor. It display's the player's crest/coat of arms - but that will be developed later. Should be possible to render in any color

head items:
-leather cap - covers the hair, but doesn't obscure the beard
-chainmail coif that also covers the hair but doesn't obscure the beard
-bucket helmet - obscures the entire head
-Norse type helmet

hand items:
-one-handed sword (currently implemented)
-torch
-lantern
-two-handed sword
-spear
-mace
-metal shield (currently implemented)
-wooden shield (differs in back-texture and functionality only)
-small buckler shield

The goal is to come up with a way to render all of those elements with a high quality and level of polish, without overspending on tokens. There are many configurations, so obviously don't generate/save a given combo of equipment as a separate spritesheet. There should be spritesheets for individual items or elements, that are then composited into a single sprite by the game. I want all the items listed to be available as items in the game, but also I want a purely visual editor of the player sprite added as an element into the Navigation tab - a "Sprite Studio" of sorts that opens a menu with all the customization options (with fully implemented color variant picker for the items for which I outlined that need)

## Combat update
Implement the following:
-round wooden shield (slightly smaller/narrower reticle, less "shield durability" but faster bar regeneration and recovery time)
-spear; carried in one arm, so can be combined with shield, does a stabbing attack akin to the sword stab by default, but with a longer range and stronger knockback; double-clicking does a slash attack reminiscent of the sword slash attach, but with the slash trail present only for the tip of the spear, and the hurtbox limited to that area; the slash can be longer and reach further than the sword slash, but also should deal less damage then the sword slash.
-mace; smash attack by default, which has a shorter range than the sword but deals more damage (the slash trail should be adjusted appropriately) - the attack stops and recoils on first enemy hit, so the attack doesn't "pass through" multiple enemies at once. To compensate, attack speed is slightly faster than the sword. A double click produces a slower top-down attack which also hits a single enemy but deals devastating triple damage.
-if the torch is equipped by itself or with a shield (i.e. with no real weapon equipped), it should function like the mace, but also apply a burning status effect to the enemy hit. It should deal much less damage than the mace
We're not allowing the player to dual-wield weapons or light-sources or shields. So only weapon+shield, weapon+light source, weapon+empty hand and two-handed weapon are allowed configurations.

## Heraldry
Add a randomization option to the character face creator. Also add more beard styles.

Implement the heraldry editor which is a secondary window opening from the Character creator menu. Add an option to randomly generate the crest obviously. We're only allowing for a single crest shape (standard shield), but there should be a lot of possible patterns and features to choose from.

The player's crest will be visible as the background of a player's portrait, whenever it is present (we'll think about where later), but also on the heraldry tunic and the wooden and metal (standard) shields.

Then come up with a way to programmatically generate a sort of "sprite" or "overlay" out of the user-generated coat of arms to then overlay modularly over the aforementioned textures of the crest tunic and shields (there may also be a banner texture I will consider later). So the end result doesn't have to be very high resolution, but should have recognizable colors and features.


## Travel
Make it possible for the player to buy a horse from the stables in the Town and Village, making it much faster to travel the world map and aiding the player in above-ground combat. During above ground combat the horse starts out slow but quickly builds up speed if travelling in a single direction, then decelerates quite slowly, enticing the player for "drive-by hits" followed by a slowdown, repositioning and another charge in the other direction. The player may use any attack he normally would. The attack's damage is multiplied by the speed. Weaker enemies also take damage from being rammed by the horse. We may consider adding horse armor and a cloth over the horse as well. The horse doesn't need to eat, doesn't have a health bar, doesn't require any maintenance. At the monastery entry screen the player is already dismounted with the horse visible, grazing sporadically. At the town map view the player travels on horseback normally.

On the world map, the player may click c to set up camp anywhere. Then there is a fade-to transition into a strong closeup of the player and his followers around a bonfire, on a plain background of grass. The normal camp-rest menu is shown. The player may not set up camp from the Town Map menu.


## General remarks
Remove fuel as an item for the game, we don't need it. Torches will simply have a limited durability of 1 day. Making a campfire will be free (but in the dungeon you can only do it in designated spots). Also we'll have a lantern item possible to be mounted on a pole over the player's head, letting him use two hands for combat. Later in the game the player will acquire gems for illumination and will be able to encase them into his shield, thus casting a conical flashlight-like light.

The random wilderness encounters will take place on small "scenes" representing the area currently visited. For now we'll have two variants: "Woods" and "Plains" - and let's call them "combat scenes" for now. Also let's prepare a separate screen for "Cemetery" as well as a "Village map" reminiscent of the town map.

Add a Squire follower that joins the player of his own volution after reaching a certain level of repute. He is non-combat by default, but unlock a combat option upon reaching a high affinity. His default skills is Mend (medium level), Cook (low level) and Heal (low level). His skills may be improved by giving him books - and actually we should extend that mechanic to all followers - i.e. if a follower already has a skill at any level, giving him a book he is able to read increases that skill by a level. Latin books may be translated into vernacular for a certain price in the Town.

"Combat scenes" should generate with random obstacles such as boulders or fallen trees. The player's non-combat followers should stay on the side of the screen the player entered from (i.e. if he was travelling eastward, the player's party appears on the left side of the combat scene, which extends further to the right and has enemies on the right, and the opposite for the opposite case), while the combat followers normally follow. The player is not able to exit the combat scene until it's "Calm" i.e. all enemies have been pacified (e.g. scared off or put to sleep) or killed. There shouldn't be any lootables other than the drops from the enemies and occasionally herbs.

The dungeon should be filled with breakable items with theming approperiate for the area. For example, the upper levels will have wooden crates, barrels and chests, as well as broken wooden furniture, all of which the player can smash to pieces, revealing the loot. Middle levels will have ceramic urns and sarcophagi, while the bottom levels will only have natural gems sticking out of walls or outgrowths, and maybe breakable spider cocoons and a rare former explorer's corpse.

The player should be notified by the presence of a lootable item by a small golden circle drawn on the ground, smoothly growing smaller and larger, as if pulsating. Maybe we'll do varied colors to indicate rarity of the item, like red for rare/epic items. Also there is a line of the same color extending from the center of the circle upwards. Those markers should still be visible even if fully enveloped by shadow.

The general idea for drops:
-Upper level: bandits drop all of their gear (just basic clothing is not lootable), but usually the gear is on the verge of breaking, so there is no point in picking it up, the resell value is also low. Sometimes they have gold or provisions. The various wild animals and monsters can be harvested for alchemical ingredients, but only after a recipe is made known. Keep in mind that we're having corpses persist on the levels they were killed, so the player may learn of an alchemical recipe deeper down in the dungeon, then return to an upper level to harvest this ingredient from a previously killed foe. Also some wild animals like rats sometimes drop a generic "raw meat" item which may be cooked on a fire to stand-in for a single ration unit.
-middle level: monsters drop meat, gems, sometimes gold, and can be harvested for better alchemical ingredients. Demonic enemies don't drop anything or leave behind a corpse, they just disperse. There may also be some re-animated human corpses or skeletons, which may drop loot similar to bandits
-bottom level; the same as the middle level, just the loot is more scarce but of higher quality, and more demonic enemies which drop nothing

Insanity should result not only in auditory and visual hallucinations, but should start out more subtly with something moving at the edge of shadows, never fully visible. Or outlines of grimacing faces seen flashing in the shadows. Or eyes seen in the darkness, as if reflecting the light, but nothing is there when checked.

If a player has high morality and gets the oil of mercy "for free" - should there be a different bossfight instead? Like a demon prince blocks the way and fights the player, or a hand reaches out from over the edge of hell and pulls the player into a hellish arena? Maybe purgatorial souls can help the player fight?

With high saintliness, there will sometimes appear the player's guardian angel, blocking attacks that would normally go through - or maybe just those attacks that would normally kill him, up to a certain point. Also, a saintly character gains the ability to heal himself and others, perform a powerful exorcism that is an AOE attack against demons (thought - can you make a priest-follower enter a combat scenario when demons are present, so that he exorcises and uses holy water as a weapon?)

Holy water bottles should be usable as "grenades" creating a pool of water the lesser demons cannot enter for some time. Also, drawing a circle of exorcism salt around a camp would prevent lesser demons from attacking the player at night. Interesting shift from "fire grenades" that kill organic enemies to those "water grenades".

Allow the player to make occult engravings on weapons/armor but flag that as potentially superstitious and immoral.

Also, the confessor should be able to give penance according to the severity of the crime. The regular penance should be a longer form of prayer (I haven't mentioned this system yet but when setting up camp, there is an option to either sleep or delay sleep and pray - this uses up time and makes the player less rested, so it's usually a tradeoff; the confessor may give an even longer prayer as penance); another standard would be to give out some alms. A more severe one would be to make a pilgrimage to the forest hermitage or some other place of note, which would risk dangerous encounters. Not fulfilling the penance stops the player from confessing again until it's done? Consider.

There may be a number of relics or holy items which can be used for some time, but encountering any clergyman or nun will prompt their asking to return the relic. In mind I have: some significant swords belonging to warrior saints, the Spear of Longinus, The Spear of St. Maurice, the flaming Sword of Michael. The Belt of St. Thomas (stops impure thoughts altogether), The Sling of David? The Ass-Bone of Samson? Check online for significant artifacts that can potentially be used for combat.

All saints that are the patrons of some disease should just give some generic health related bonus: HP amount, HP recovery rate, HP healed by resting mult, HP healed by medicine mult, Stamina amount, Stamina recovery rate, Stamina healed by resting mult, Stamina healed by medicine mult. Saints related to food or cooking could add Hunger drainage rate reduction, amount of Hunger recovered by eating, lesser debuffs from Hungry state. Saints related to specific skills or professions would both increase the efficacy of followers with those skills, increase the rate at which they gain affinity, and also affect pricing in shops related to that skill. Saints without a patronage should derive their bonuses from their profession - a contemplative monk will boost the efficacy of prayer, a nun could aid in purity, a warrior-saint could buff fighting demons, a bishop could increase affinity gain with followers of good moral standing etc. Saint Anthony increases loot rates. Saint Thomas may increase drop rates of books. Saint John the Baptist may increase the efficacy of Holy Water. I now think we should provide the entire larger list of saints as the random pool in the character creator, and also let the player choose between several patrons of the same name. If the player didn't choose a recognized Christian name, let's let him pick a patron saint? To avoid cases where a name is derived from a more modern saint and is listed as "not recognized". Typing in "John" should assign a random "Saint John" as the patron, but also let the player chose between Johns.

There should be an incense burner weapon that also emits smoke which slows down demons. Uses up incense obviously.

If the player has a follower skilled in Alchemy or Medicine, he is also given the prompt to loot various animal-derived ingredients.

A portion of items should have a form durability. Torches use up durability as they are lit. Armor uses up durability when being hit (first the outer layer takes on all the durability damage e.g. plate armor, even though all layers apply their damager-reducing effect, so it's opportune to layer, but the more expensive armor choices get used up first). The sword doesn't use durability so much as sharpness - and upon Camping, the player has the option to sharpen the sword which returns it to full damage numbers. The spear needs to be sharpened as well, the mace of course doesn't. The shield is used up by blocking. Some items are consumables which don't have a durability but rather an "amount", like N rations, N potions etc. A lantern uses durability as it's lit but doesn't disappear on depletion like the torch, but rather has to be re-filled with Oil.

Oil may have a few uses - medicinal, culinary, for filling lanterns, and maybe for throwing "molotov cocktails".

Entering the dungeon without a light source should make a 1-bit "pseudo-light" area around the player, implying that he can sense his immediate surroundings and thus can navigate to the exit by touch. This is so that a player running out of torches doesn't end the run.
## Bosses
A boss room should always be entered from below, going northward. Upon crossing the threshold, the player pauses and there is a cinematic pan up and zoom out, revealing the boss monster, followed by the appearance of its health bar. Bosses will all have unique combat mechanics which will be outlined later.
</details>
