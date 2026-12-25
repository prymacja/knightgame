# Tunic-slot garments

The Clothing (formerly Tunic) equipment slot accepts the existing belted tunic
and six additional non-armored articles. Each is a unique, ordinary inventory
item; all can be granted in the item spawner, bought at the armorer, traded
between backpack and equipped slot, and saved/restored like the original tunic.
Sprite Studio can preview and save each choice. The traditional tunic retains
its editable dye. The clerical/monastic and ragged variants retain authored
fixed pigments instead of inheriting the last tunic dye.

| ID | Visual construction |
| --- | --- |
| `fine_tunic` | Same belted tunic silhouette and natural dye, with woven gold neckline, cuffs, waist belt and lower hem. |
| `cassock` | Near-black long cassock, front buttoned seam and small gold-toned Latin cross pendant. |
| `habit_black` | Charcoal-black ankle-length frock with flared sleeves and cord cincture; hood separate. |
| `habit_brown` | Dark ochre/brown wool, same construction, distinct cloth palette. |
| `habit_white` | Warm undyed wool with ash/bone shadows, broad sleeves and cord; hood separate. |
| `bishop_vestments` | Layered medieval-style alb and deep red embroidered chasuble; the mitre is separate headwear. |
| `tattered_robes` | Faded dirt-brown/olive ragged garment with visible patchwork, pierced lower hem and rope waist. |
| `habit_black_down`, `habit_brown_down`, `habit_white_down` | Retired test-era IDs, preserved as equivalent hoodless robes in saved inventories. |
| `mitre` | Independently equipped non-protective head item, pale mitre with gold orphrey and reverse lappets. |
| `hood_up`, `hood_down` | Independent cloth head-base items (in the Head stack), raised or folded cowl, reusable dye, and compact shoulder cape. |

All actor components are rasterized from the current arm and body joints at the existing native pitch, with matching pigment and material coverage. Equipment shows the Head column as a stack of three gear layers: base cloth cowl or leather cap, mail coif, then helmet or mitre. The cowl is a compact base layer: its raised head cloth is completely concealed by a mail coif or helmet, while its short wool shoulder cape remains separate. No cowl outline is drawn around the helmet. The raised cowl has a short rearward, nape-drooping cloth point at native pitch: the pure profile shows its triangular extension, diagonals foreshorten it, the frontal view hides it, and the rear view reads as a folded central cloth panel. Female points are slimmer; an overlaid veil conceals the underlying point. Folded cowls expose the head. Leather caps and cloth cowls share a base slot; compatible coifs and rigid helmets occupy their own layers. The mitre is a ceremonial independent head item. Bishop vestments cannot be stacked with combat armor/surcoat. Other garments retain armor occlusion. The longer hem remains visible below sleeveless chest layers.

The clothing icons use the revised clean-lighting tunic cell as their exact 32x32 alpha silhouette and engraved luminance reference. New garment pigments, cross, button seam, cord, embroidery and patches maintain the native texel pitch. Independent raised and folded cowl icons retain their original asymmetric hand-sewn hem and coarse wool fold shading; the new rear point applies only to the directional wearer sprites, not the equipment icon. Hood dye is shared between actor sprite and its equipment icon, selected in Studio with fixed swatches and the full color picker (`hood_color`). Monk habits and bishop vestments use the same upper-body widths and unpadded three-pixel shoulder strokes as the tunic; only the lower cuffs flare. Cassock sleeve geometry is narrower at the shoulder and lower arm; robe torso/sleeve joins deliberately share medium pigment values instead of an artificial dark seam.
## Fine clothing

The Fine tunic is a separate dyeable, non-armoring Body-base item. It is sold by the Armorer, listed in Item Spawner and Sprite Studio, and follows the same equipment, reserve, preset and save paths as the ordinary tunic. Gold embroidery follows the native base garment silhouette: matte woven gold neckline and cuff bands, a narrow single-texel-high belt with brighter buckle, and the lower hem extends exactly one native texel at each side. Ordinary armor and surcoats obscure the visible trim through their established layers; the lower edge remains visible where the base tunic extends below armor. The inventory icon uses the same native 32×32 tunic art and shared cloth dye with thinner gold belt and two connected extended hem texels.

The Fine dress repeats the female dress's native floor-length skirt, fitted waist and exposed neckline, but its sleeves use the same natural cloth dye as the bodice and skirt rather than the ordinary dress's white linen. Gold trim retains its independent palette. The hem tracks the solved dress edge in idle, walking, kneeling and seated poses; the cuffs track the actual wrist plane as a narrow one-texel ribbon. It is available in the existing female Sprite Studio and detached Test area, with the same natural dress dyes. Apron, veil, cowl, cape and headwear layering remain unchanged. As with the ordinary female dress, it has no separate playable-inventory integration.

Run `tools/fine_clothing_test.gd` for all eight headings, standing, walking, combat and resting poses, fixed native alpha/material coverage, identity and save round trip, dyeable 32×32 icon, actual Equipment, dungeon and Studio/Test selection.

## Outer capes

Three surcoat choices occupy the same Body outer slot. Plain surcoats retain their independent cloth dye, including the saved dominant-field starter color. **Heraldic surcoat (simple)** uses the current crest's dominant full-field tincture (a deterministic crest-specific choice among ties) and has no charge. **Heraldic surcoat (detailed)** preserves the old `surcoat` item ID; it projects the same complete rectangular field as the heraldic cape across every native garment texel, from neck to hem. The curved torso sampler anatomically reverses the field on the back, foreshortens it in profile, and keeps mirroring independent of handedness. Complex simple patterns and advanced fields/ordinaries, including checks and angled seams, keep their field colors beyond the central breast. Transparent 9×7 breast and 9×9 back charge reductions are sampled separately, preserving silhouette, folds, material response, and all animation layers. EQ icons use their own 32×32 field projection and 14×13 charge. The three choices are mutually exclusive in Sprite Studio. Existing plain and detailed IDs, dyes and saves remain unchanged. The focused `tools/surcoat_styles_test.gd` covers the actual Studio, equipment, five full fields and all native directions/handednesses in animated poses and Compatibility dungeon captures.

The cape and heraldic cape are independent decorative garments, worn over the surcoat and all armor. A plain cape has all eight shared natural dye swatches; its own dye is independent of tunic/cowl. The heraldic version projects the independently baked rectangular field across the entire cloth from neck to hem. The full-field atlas preserves all 232 simple vector patterns without their heater-shield clipping; advanced designs render their field/ordinaries separately from charges. Only the transparent charge receives a native 13x16 back and 19x23 inventory reduction; its back placement is raised by approximately three native texels, with no rectangular field patch around it. The field reverses anatomically on the back and follows the shoulder collar as the actor turns. The projected shoulders lead into a unified back panel, curving around the heels with an open front, narrow neckline drape and small golden pin. Its native raster follows the solved walking, attack, guard, resting and mounted poses; wind-up and gait flare the bottom rather than stretching a bitmap. Idle, walking, airborne, and galloping states produce progressively stronger lift and directional blowback from the horse travel axis, animated by the existing authored horse gait phases; cape and covered upper-arm cache pages alone vary by mounted phase. Foreground hands, weapons, shields and headwear retain their depth; the cape only clips covered upper-arm pixels, and cloth pigment and material coverage share the same mask. Female Studio clothing offers the plain cape with the same natural dye palette; the drape follows the feminine torso and neck joints. The native icon and actor cape are procedurally authored in `abbey4/cape_art.gd`; `tools/cape_test.gd` covers gear, legacy save/preset migration, eight directions, materials, swatches, actual Equipment input, four representative full-field patterns, transparent charge separation, jumping/mounted gait variation and the lit game scene. The full-field resource is reproducibly baked by running `node heraldry-studio/tools/game-catalog.cjs`, then `abbey4/tools/bake_cape_fields.gd` in Godot.

## Historical and visual references

* [Franciscan Friar Monk Habit, 1250 reproduction by Ida Lundy, SCA Garb Guide](https://garbguide.org/2021/01/14/1250-ce-franciscan-friar-monk-habit-1/)
  guided the hood and long tunic with broad sleeves.
* [Franciscan Order history of its habit](https://www.ofm.org.hk/public/esource/tra/habit/franciscan-habit.html)
  supports the pointed hood and knotted cord.
* [Franciscan habit physical reconstruction photography](https://www.andracor.com/de/p/moenchskutte-franziskaner--614269)
  and the [Hungarian National Film Institute costume warehouse](https://nfi.hu/en/nfi-costume-warehouse)
  helped establish drape, cuffs, and belt shape.
* [Manresa Fira de l'Aixada medieval fair, municipal reenactment photograph](https://web.manresa.cat/web/menu/7263-fira-de-l-aixada-%28medieval-fair-and-market%29)
  shows the silhouette of a bishop with white under-robe, rich red and gold vestments and pointed mitre.
* [Bishop Frumauld's 1180 vestment reproduction, Musée d'Arras (photograph)](https://costume.mrugala.net/Autres/1180%2C%20France%2C%20Vetement%20d%27eveque%20%28reconstitution%20d%27apres%20la%20dalle%20funeraire%20de%20l%27eveque%20Frumauld%2C%20musee%20d%27Arras%29.jpg)
  informed the wide drape and ornamental borders.
* [The Metropolitan Museum's Middle Ages ecclesiastical vestment exhibition bulletin](https://resources.metmuseum.org/resources/metpublications/pdf/Ecclesiastical_Vestments_of_the_Middle_Ages_An_Exhibition_The_Metropolitan_Museum_of_Art_Bulletin_v_29_no_7_March_1971.pdf)
  substantiates the white linen alb, chasuble, decorative orphreys and episcopal layers.

These references inform original, simplified pixel art, not copied images.
The cassock and colorful habits are a stylized gameplay garment family rather
than an exact order-specific reconstruction. The bishop's mitre is a separate non-protective head item. The old three lowered-habit IDs remain equippable and preserved on load but are no longer in shop or item-spawner stock. Ordinary armor is available
over every garment; no new combat bonuses or save migration are required.

## Audit

`godot --headless --path abbey4 --script res://tools/garment_test.gd` checks
catalog registration, purchase, equip, serialization, Studio selection and
save, distinct native art, matching material coverage and eight-heading
Idle/Walk/Guard/Across/Fall poses. `godot --headless --path abbey4 --script res://tools/hood_test.gd` independently checks color-matched hood icons, compatibility, the Head stack base cell, selector choices, safe save migration, all native directions and helmet/coif readability. Run graphically with `-- --preview` to
add actual Abbey4 scene lighting and save final screenshots and native art
proofs to the system temporary directory.


The cassock pendant keeps the recognizable cross on the front and the existing diagonal projection; on the direct east and west profiles the chain follows only the forward collar and the pendant becomes a single five-native-texel edge-on strip at the front chest edge. The upper collar follows the projected neck, and every cassock row snaps as a single contiguous native unit before its individual pixels are authored. During walking the lower cloth flare follows the projected stance and gait, with broad folds traveling with the actual hem rather than alternating disconnected-looking dither columns. `tools/cassock_walk_test.gd` audits all 64 walking frames, normalized east/west neck stability, source and fully composed profile pendant geometry, connected cloth rows and pigment/material alignment, 96 additional rest/combat poses, and the actual Navigation Sprite Studio layer/heading/frame controls.

A male cowl retains the approved unarmored silhouette and hood size. Over rigid chest armor its shoulder cape flares by up to two native texels on each side so the cloth covers the shoulder plates; the exposed metal pauldron is not independently stamped above it. The same native coat mask clips only the upper arm in front poses. The lower arm, shield, weapon and underlying helmet/coif remain independent layers, including during guard, strikes, leaping and seated rest. A mounted lantern keeps the existing geometry and pivot: its post is behind body/head for southern and profile headings, exterior to the hood and helmet in northern headings, and before any foreground arm crossing. The wick, cage, strap and material response remain unchanged. `tools/cowl_lantern_depth_test.gd` audits actual fixture pigment/relief overlap and layered cape masks across all motion clips and eight headings; `-- --preview --visual-only` opens the actual Sprite Studio and Dungeon Demo for finished in-game captures.

## Habit dyes

Sprite Studio presents one Monk's habit and one Nun habit. Choose black, brown or white using the Body dye swatches (the compact control beside Body or the expanded picker). Each choice retains the authored native pigment and material pixels rather than applying a generic tint. The male EQ/shop/spawner use one canonical `habit` equipment item, with the selected `habit_color` saved in the run appearance. The nun habit is Studio-only for now. Historic `habit_black`, `habit_brown`, `habit_white`, and their earlier `_down` variants remain valid owned items and retain their original appearance; they are retired from new stock. Existing settlement and follower looks using these historical art IDs continue to render as before.


At directly south-facing headings, mirror the two anatomical shoulder silhouettes but not the lighting; the normal upper-left reflection and actual held-item depth remain independent. Plate upper arms and pauldrons go beneath the sleeveless surcoat seams, and the two inner edges remain cloth even during rest poses. The southern plate stamp includes its matching axilla texel. The south clothing audit checks fourteen canonical garment/headwear/armor outfits and four poses for registered material and symmetrical idle upper geometry, excluding intentional heraldry patterns and independently held gear.

While the female sits with folded hands, the relaxed shoulder cape is capped at four native texels on each side so crown-to-shoulder rounding never exceeds the established eleven-texel cowl width despite the shortened projected torso. Veil width and standing/walking/prayer poses remain unchanged.

### Hennin and embroidered cap (female Sprite Studio)

Two mutually exclusive female headwear choices use the native neck anchor for every idle, walking, kneeling/praying and seated frame. The rear-leaning conical hennin has a tapered linen veil; the lower embroidered cap has directional foreshortening and restrained gilt thread. Each has an integrated white linen forehead band, face-framing wimple and fitted breast-cloth that follows the solved neck and covers the real dress neckline. They do not require a separate cowl. Both take the shared eight natural dyes while the linen and gilt stay unchanged. Selecting one clears any cowl or separate veil; either of those replaces the headwear when selected. Hair is concealed under both, independent of hair length. The collapsed Head color chip targets the selected crown. The detached Studio Test copies the full outfit, with no change to inventory or randomized townspeople. See `abbey4/female_headwear_art.gd` and `abbey4/tools/female_headwear_test.gd`. Historical reference: [Getty hennins](https://www.getty.edu/news/hennins-medieval-princess-hats-royalty/), [FIT 1450–1459 dress](https://fashionhistory.fitnyc.edu/1450-1459/); embroidered cap silhouette follows the supplied reference.

The female Studio also supports the same independently woven Beekeeper's Hat as the male rig. With a raised cowl, the circular screen sits flush against the head, becomes a two-native-pixel rim in true profile, and vanishes on rear headings; no cylinder or face-sized opening protrudes through the cloth. The wicker color is fixed, either cowl state may coexist, cowl dye remains selectable, and incompatible veil/crown selections replace the basket. Hair is concealed. All native idle, walk, pray and sit frames and the detached Test share the same neck pivot.

### Elder Sprite Studio headwear

The elderly figure uses the same native headwear categories as the adult rigs: leather cap or raised/folded cowl, optional mail coif, bucket/nasal/reinforced helm, mitre, and Beekeeper’s Hat with either cowl state. An independently selected linen veil or either female crown (hennin, embroidered cap) is also supported. The usual exclusivity rules apply: rigid helmets conceal a raised hood while its mantle remains, wicker excludes cap/coif but can be worn with a cowl, and integrated crowns replace other headwear. The veil can sit over a raised cowl. The Elder’s stooped, moving head and shoulder anchors determine neckcloth and cap placement; no adult sprite is rescaled or body/cane joint altered. The three cloth dye choices retain all eight natural colors. Hair is concealed under enclosing headwear; a lowered cowl alone does not hide it. All choices carry to the detached Studio Test, including sitting, without altering randomized residents. Source: `abbey4/elder_headwear_art.gd`; `abbey4/tools/elder_headwear_test.gd` audits the sixteen hatted looks plus bare head in eight headings and three motions, the actual selector, compatibility, palette and detached Test.

The elderly Body selector additionally offers Bishop’s vestments, fitted directly to the stooped Elder’s native joints with the adult bishop’s fixed red/gold chasuble and white alb colors, slim shoulders and an ankle-length drape. The separately remembered coat dye is available only in the ordinary coat selection. The mitre is independent. See [Elder bishop](elderly-studio.md#elder-bishop) for the corresponding crozier support pose and Test coverage.

### Male hair and Elder beard styles

Sprite Studio only: Male Hair has a Very long choice with shoulder-length rear drape and two separate face-framing strands. It retains the existing boolean hair flag, independently stores the Studio-only style and reverts on Shaved or Short; Character Creator is unchanged. Opaque helmets, coifs, raised cowls and the wicker beekeeping mask conceal long hair. Elder Beard uses None, Short, Medium and Long; all share the current hair pigment, and the long beard is solved from the jaw to two native pixels above the ground. Rear views foreshorten the beard behind the torso: north reveals small wisps around both sides of the collar, the rear-quarter directions show the visible jaw-side lock increasing with beard length. Cane and hands cross in front, and full-face hats suppress the beard. Both use native hair/material planes through the existing animations and detached Test. See `abbey4/studio_hair_beard_art.gd` and `abbey4/tools/studio_hair_beard_test.gd`.
