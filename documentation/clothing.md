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
| `cassock` | Near-black long cassock, front buttoned seam and small gold-toned Latin cross pendant. |
| `habit_black` | Charcoal-black ankle-length frock with flared sleeves and cord cincture; hood separate. |
| `habit_brown` | Dark ochre/brown wool, same construction, distinct cloth palette. |
| `habit_white` | Warm undyed wool with ash/bone shadows, broad sleeves and cord; hood separate. |
| `bishop_vestments` | Layered medieval-style alb and deep red embroidered chasuble; the mitre is separate headwear. |
| `tattered_robes` | Faded dirt-brown/olive ragged garment with visible patchwork, pierced lower hem and rope waist. |
| `habit_black_down`, `habit_brown_down`, `habit_white_down` | Retired test-era IDs, preserved as equivalent hoodless robes in saved inventories. |
| `mitre` | Independently equipped non-protective head item, pale mitre with gold orphrey and reverse lappets. |
| `hood_up`, `hood_down` | Independent cloth Hood-slot items with raised or folded cowl, reusable dye, and mid-chest shoulder cape. |

All actor components are rasterized from the current arm and body joints at the
existing native pitch, with matching pigment and material coverage. The Hood layer is separate from all robes, alongside the Head equipment slot. Its generous face opening and flaring shoulder cape use the same fixed native pixel pitch, without resizing existing actor components. Raised hoods can frame a mail coif or sit beneath a rigid helmet, while folded hoods leave the head exposed with a visible draped cloth panel. Leather caps and cloth hoods are mutually exclusive; a conflicting drag is rejected and malformed legacy saves retain both items by safely stowing the conflicting cap. The mitre is an independent Head item. Armor and surcoat retain normal occlusion; the special clothing's
longer hem remains visible below sleeveless chest layers. The clothing icons take the existing tunic cell as their exact 32x32 alpha silhouette and engraved luminance reference, then supply new garment-specific details: cross, button seam, cord, cowl folds, embroidery and patches. The standalone mitre and hood positions have their own native 32x32 icons. Hood dye is shared between the actor sprite and its equipment icon, selected in Studio with black, brown, cream, red and green swatches plus the full color picker; any Color value is supported through the same reusable `hood_color` appearance parameter. All retain nearest filtering. The body and articulated sleeves share native pixels at the shoulder junction, with no unnaturally dark artificial seam.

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
Idle/Walk/Guard/Across/Fall poses. `godot --headless --path abbey4 --script res://tools/hood_test.gd` independently checks color-matched hood icons, compatibility, the Hood cell, selector choices, safe save migration, all native directions and helmet/coif readability. Run graphically with `-- --preview` to
add actual Abbey4 scene lighting and save final screenshots and native art
proofs to the system temporary directory.
