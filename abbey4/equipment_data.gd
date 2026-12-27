extends RefCounted

signal changed

const GARMENTS := ["fine_tunic","cassock","habit","bishop_vestments","tattered_robes"]
const HABIT_COLORS := ["black","brown","white"]
const HABIT_DYES := ["45423d","69503a","a49980"]
# Saved test-era variants remain equippable and owned; new robe stock is hoodless.
const LEGACY_GARMENTS := ["habit_black","habit_brown","habit_white","habit_black_down","habit_brown_down","habit_white_down"]
const HOODS := ["hood_up","hood_down"]
const CLOAKS := ["cloak_down","cloak_up"]
const DEFAULT_CLOAK_COLOR:=Color("625040")
const HEAD_BASE := HOODS+["cap"]
const DECORATIVE_HATS := ["bycocket","straw_hat","calotte","pileus_cornutus","skullcap","golden_crown"]
const DYEABLE_HATS := ["bycocket","calotte","pileus_cornutus","skullcap"]
const DEFAULT_DECORATIVE_HAT_COLOR:=Color("69503a")
const BASCINETS := ["bascinet","plumed_bascinet"]
const HEAD_TOP := ["helmet","reinforced_helm","nasal","bascinet","plumed_bascinet","mitre","beekeeper_hat"]+DECORATIVE_HATS
const HEAD_LAYERS := ["hood","coif_layer","head"]
const JewelryArt=preload("res://jewelry_art.gd")
const BODY_LAYERS := ["under","padding","mail_layer","chest","outer","cape"]
const DEFAULT_HOOD_COLOR:=Color("625040")
const DEFAULT_CAPE_COLOR:=Color("7a3731")
const HORSE_SLOTS := ["caparison","armor"]
const HORSE_ITEMS := ["horse_caparison","heraldic_caparison","horse_armor"]
const DEFAULT_HORSE_CAPARISON_COLOR:=Color("7a3731")
const Dyes=preload("res://item_dyes.gd")
const ITEMS := {
	"fine_tunic": {"label":"Fine tunic","slot":"under","price":7,"description":"Dyed tunic with woven golden trim and belt."},
	"tunic": {"label": "Belted tunic", "slot": "under", "price": 3, "description": "Long sleeves, leather boots and belt."},
	"cassock": {"label":"Priestly cassock","slot":"under","price":4,"description":"Black cassock with a cross pendant."},
	"habit": {"label":"Monk's habit","slot":"under","price":3,"description":"Wool habit with knotted cord."},
	"habit_black": {"label":"Monk's habit (black)","slot":"under","price":3,"description":"Black wool habit with knotted cord."},
	"habit_brown": {"label":"Monk's habit (brown)","slot":"under","price":3,"description":"Brown wool habit with knotted cord."},
	"habit_white": {"label":"Monk's habit (white)","slot":"under","price":3,"description":"Undyed wool habit with knotted cord."},
	"bishop_vestments": {"label":"Bishop's vestments","slot":"under","price":9,"description":"Embroidered chasuble over a linen alb."},
	"tattered_robes": {"label":"Tattered robes","slot":"under","price":1,"description":"Worn patched cloth bound with a rope."},
	"habit_black_down": {"label":"Black habit (legacy)","slot":"under","price":3,"description":"Black wool habit with knotted cord."},
	"habit_brown_down": {"label":"Brown habit (legacy)","slot":"under","price":3,"description":"Brown wool habit with knotted cord."},
	"habit_white_down": {"label":"White habit (legacy)","slot":"under","price":3,"description":"Undyed wool habit with knotted cord."},
	"bycocket": {"label":"Bycocket","slot":"head","price":3,"description":"Felt cap with a pointed, turned-up brim."},
	"straw_hat": {"label":"Straw hat","slot":"head","price":2,"description":"Broad woven straw brim."},
	"calotte": {"label":"Calotte","slot":"head","price":3,"description":"Rounded medieval cloth cap."},
	"pileus_cornutus": {"label":"Pileus cornutus","slot":"head","price":3,"description":"Pointed medieval horned cap."},
	"skullcap": {"label":"Skullcap","slot":"head","price":2,"description":"Close-fitting cloth cap."},
	"golden_crown": {"label":"Golden crown","slot":"head","price":35,"description":"An open coronet of chased gold."},
	"mitre": {"label":"Bishop's mitre","slot":"head","price":4,"description":"White episcopal mitre with orphrey and lappets."},
	"beekeeper_hat": {"label":"Beekeeper's Hat","slot":"head","price":3,"description":"Woven wicker face screen against bee stings."},
	"hood_up": {"label":"Cloth cowl (raised)","slot":"hood","price":3,"description":"Separate raised hood and shoulder cape."},
	"hood_down": {"label":"Cloth cowl (folded)","slot":"hood","price":3,"description":"Separate lowered hood and shoulder cape."},
	"gambeson": {"label": "Gambeson", "slot": "padding", "price": 5, "description": "Sleeveless quilted padding.", "protection": 0.15},
	"mail": {"label": "Chainmail", "slot": "mail_layer", "price": 7, "description": "Linked rings over the torso.", "protection": 0.24},
	"plain_surcoat": {"label": "Plain surcoat", "slot": "outer", "price": 3, "description": "Unmarked single-color outer layer."},
	"simple_surcoat": {"label": "Heraldic surcoat (simple)", "slot": "outer", "price": 3, "description": "Sleeveless outer layer in your predominant heraldic field color."},
	"surcoat": {"label": "Heraldic surcoat (detailed)", "slot": "outer", "price": 4, "description": "Sleeveless outer layer bearing your full heraldic field and charge."},
	"cape": {"label":"Cape","slot":"cape","price":4,"description":"A wool cape."},
	"heraldic_cape": {"label":"Heraldic cape","slot":"cape","price":5,"description":"A wool cape bearing the personal crest."},
	"cloak_down": {"label":"Cloak (hood lowered)","slot":"cape","price":5,"description":"Long wool cloak with attached hood."},
	"cloak_up": {"label":"Cloak (hood raised)","slot":"cape","price":5,"description":"Long wool cloak with attached hood."},
	"cap": {"label": "Leather cap", "slot": "hood", "price": 2, "description": "Soft leather head cover.", "protection": 0.05},
	"coif": {"label": "Mail coif", "slot": "coif_layer", "price": 4, "description": "Linked hood with an open face.", "protection": 0.12},
	"nasal": {"label": "Nasal helm", "slot": "head", "price": 6, "description": "Conical iron helm with a nasal bar.", "protection": 0.18},
	"crozier": {"label": "Bishop's crozier", "slot": "hand", "price": 4, "description": "Plain wooden shepherd's crook."},
	"censer": {"label": "Censer", "slot": "hand", "price": 4, "description": "Iron incense vessel suspended from chains."},
	"lantern": {"label": "Lantern", "slot": "hand", "price": 5, "description": "Carry in either hand or mount atop a straight back pole just above the head."},
	"greatsword": {"label": "Two-handed sword", "slot": "right_arm", "price": 9, "description": "Locked for revision."},
	"rocket": {"label":"Rocket","slot":"right_arm","price":8,"description":"Single-use weapon."},
	"spear": {"label": "Spear", "slot": "right_arm", "price": 6, "description": "One-handed spear. Long thrust; double-click for a head-only sweeping strike."},
	"mace": {"label": "Mace", "slot": "right_arm", "price": 5, "description": "Head-only impact recoils on first enemy. Double-click for a charged overhead blow."},
	"halberd": {"label": "Halberd", "slot": "right_arm", "price": 28, "description": "Long single-edged sweep; double-click for a spear thrust."},
	"battle_axe": {"label": "Battle-axe", "slot": "right_arm", "price": 10, "description": "Single-edged sweeping and charged blows."},
	"plain_wooden_shield": {"label": "Plain wooden shield", "slot": "left_arm", "price": 4, "description": "Unpainted medium guard."},
	"round_wooden_shield": {"label": "Round wooden shield", "slot": "left_arm", "price": 4, "description": "Unpainted circular wooden guard with iron boss and rim."},
	"wooden_shield": {"label": "Heraldic wooden shield", "slot": "left_arm", "price": 4, "description": "Medium guard: 65 barrier points, rapid recovery; lower permanent durability."},
	"buckler": {"label": "Buckler", "slot": "left_arm", "price": 3, "description": "Small guard arc. Can parry."},
	"torch": {"label": "Torch", "slot": "hand", "price": 4, "description": "Carry in either hand for light. With a sword and no shield, it allows one weak block."},
	"sword": {"label": "Sword", "slot": "right_arm", "price": 5, "description": "Enables sword attacks."},
	"plain_shield": {"label": "Plain metal shield", "slot": "left_arm", "price": 5, "description": "Unmarked metal guard."},
	"shield": {"label": "Heraldic metal shield", "slot": "left_arm", "price": 5, "description": "Enables guard."},
	"bascinet": {"label":"Bascinet","slot":"head","price":7,"protection":0.24,"durability_scale":1.25,"description":"Forged pointed visor with a houndskull profile."},
	"plumed_bascinet": {"label":"Plumed Bascinet","slot":"head","price":9,"protection":0.24,"durability_scale":1.25,"description":"A bascinet with a tall plume in the crest field tincture."},
	"helmet": {"label": "Bucket helmet", "slot": "head", "price": 3, "protection": 0.20, "description": "Protects the head."},
	"chestplate": {"label": "Plate armor", "slot": "chest", "price": 4, "protection": 0.30, "description": "Protects the chest."},
	"reinforced_helm": {"label": "Fine Helmet", "slot": "head", "protection": 0.30, "durability_scale":1.6, "price": 5, "description": "Well-crafted bucket helmet with gilt lining and engraved ornament."},
	"reinforced_cuirass": {"label": "Fine Plate Armor", "slot": "chest", "protection": 0.45, "durability_scale":1.6, "price": 7, "description": "Well-crafted plate with gilt borders and ornamental inlays."},
	# Native jewelry, generated from the independent atlas manifest.
	"ring_bronze": {"label":"Bronze ring","slot":"accessories","price":3,"description":"","jewelry":"ring"},
	"pendant_bronze": {"label":"Bronze pendant","slot":"accessories","price":3,"description":"","jewelry":"pendant"},
	"cross_bronze": {"label":"Bronze cross pendant","slot":"accessories","price":3,"description":"","jewelry":"cross"},
	"ring_bronze_diamond": {"label":"Bronze diamond ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_diamond": {"label":"Bronze diamond amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_amethyst": {"label":"Bronze amethyst ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_amethyst": {"label":"Bronze amethyst amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_ruby": {"label":"Bronze ruby ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_ruby": {"label":"Bronze ruby amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_emerald": {"label":"Bronze emerald ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_emerald": {"label":"Bronze emerald amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_amber": {"label":"Bronze amber ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_amber": {"label":"Bronze amber amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_agate": {"label":"Bronze agate ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_agate": {"label":"Bronze agate amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_bezoar": {"label":"Bronze bezoar stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_bezoar": {"label":"Bronze bezoar stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_chalazia": {"label":"Bronze chalazia stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_chalazia": {"label":"Bronze chalazia stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_coral": {"label":"Bronze coral ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_coral": {"label":"Bronze coral amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_emery": {"label":"Bronze emery stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_emery": {"label":"Bronze emery stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_eumetis": {"label":"Bronze eumetis stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_eumetis": {"label":"Bronze eumetis stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_fire_stones": {"label":"Bronze fire stones ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_fire_stones": {"label":"Bronze fire stones amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_haematite": {"label":"Bronze hematite stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_haematite": {"label":"Bronze hematite stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_heliotrope": {"label":"Bronze heliotrope stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_heliotrope": {"label":"Bronze heliotrope stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_jasper": {"label":"Bronze jasper ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_jasper": {"label":"Bronze jasper amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_nusae": {"label":"Bronze nusae stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_nusae": {"label":"Bronze nusae stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_onyx": {"label":"Bronze onyx ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_onyx": {"label":"Bronze onyx amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_pontica": {"label":"Bronze pontica stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_pontica": {"label":"Bronze pontica stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_pyrites": {"label":"Bronze pyrite stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_pyrites": {"label":"Bronze pyrite stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_sapphire": {"label":"Bronze sapphire ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_sapphire": {"label":"Bronze sapphire amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_sarcophagus": {"label":"Bronze sarcophagus stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_sarcophagus": {"label":"Bronze sarcophagus stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_sard": {"label":"Bronze sard stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_sard": {"label":"Bronze sard stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_sardonyx": {"label":"Bronze sardonyx stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_sardonyx": {"label":"Bronze sardonyx stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_sideritis": {"label":"Bronze sideritis stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_sideritis": {"label":"Bronze sideritis stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_thirsitis": {"label":"Bronze thirsitis stone ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_thirsitis": {"label":"Bronze thirsitis stone amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_bronze_topaz": {"label":"Bronze topaz ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_bronze_topaz": {"label":"Bronze topaz amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_bronze_turquoise": {"label":"Bronze turquoise ring","slot":"accessories","price":4,"description":"","jewelry":"ring"},
	"pendant_bronze_turquoise": {"label":"Bronze turquoise amulet","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"ring_silver": {"label":"Silver ring","slot":"accessories","price":5,"description":"","jewelry":"ring"},
	"pendant_silver": {"label":"Silver pendant","slot":"accessories","price":5,"description":"","jewelry":"pendant"},
	"cross_silver": {"label":"Silver cross pendant","slot":"accessories","price":5,"description":"","jewelry":"cross"},
	"ring_silver_diamond": {"label":"Silver diamond ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_diamond": {"label":"Silver diamond amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_amethyst": {"label":"Silver amethyst ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_amethyst": {"label":"Silver amethyst amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_ruby": {"label":"Silver ruby ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_ruby": {"label":"Silver ruby amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_emerald": {"label":"Silver emerald ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_emerald": {"label":"Silver emerald amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_amber": {"label":"Silver amber ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_amber": {"label":"Silver amber amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_agate": {"label":"Silver agate ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_agate": {"label":"Silver agate amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_bezoar": {"label":"Silver bezoar stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_bezoar": {"label":"Silver bezoar stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_chalazia": {"label":"Silver chalazia stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_chalazia": {"label":"Silver chalazia stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_coral": {"label":"Silver coral ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_coral": {"label":"Silver coral amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_emery": {"label":"Silver emery stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_emery": {"label":"Silver emery stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_eumetis": {"label":"Silver eumetis stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_eumetis": {"label":"Silver eumetis stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_fire_stones": {"label":"Silver fire stones ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_fire_stones": {"label":"Silver fire stones amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_haematite": {"label":"Silver hematite stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_haematite": {"label":"Silver hematite stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_heliotrope": {"label":"Silver heliotrope stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_heliotrope": {"label":"Silver heliotrope stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_jasper": {"label":"Silver jasper ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_jasper": {"label":"Silver jasper amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_nusae": {"label":"Silver nusae stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_nusae": {"label":"Silver nusae stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_onyx": {"label":"Silver onyx ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_onyx": {"label":"Silver onyx amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_pontica": {"label":"Silver pontica stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_pontica": {"label":"Silver pontica stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_pyrites": {"label":"Silver pyrite stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_pyrites": {"label":"Silver pyrite stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_sapphire": {"label":"Silver sapphire ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_sapphire": {"label":"Silver sapphire amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_sarcophagus": {"label":"Silver sarcophagus stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_sarcophagus": {"label":"Silver sarcophagus stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_sard": {"label":"Silver sard stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_sard": {"label":"Silver sard stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_sardonyx": {"label":"Silver sardonyx stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_sardonyx": {"label":"Silver sardonyx stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_sideritis": {"label":"Silver sideritis stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_sideritis": {"label":"Silver sideritis stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_thirsitis": {"label":"Silver thirsitis stone ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_thirsitis": {"label":"Silver thirsitis stone amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_silver_topaz": {"label":"Silver topaz ring","slot":"accessories","price":8,"description":"","jewelry":"ring"},
	"pendant_silver_topaz": {"label":"Silver topaz amulet","slot":"accessories","price":8,"description":"","jewelry":"pendant"},
	"ring_silver_turquoise": {"label":"Silver turquoise ring","slot":"accessories","price":6,"description":"","jewelry":"ring"},
	"pendant_silver_turquoise": {"label":"Silver turquoise amulet","slot":"accessories","price":6,"description":"","jewelry":"pendant"},
	"ring_gold": {"label":"Gold ring","slot":"accessories","price":9,"description":"","jewelry":"ring"},
	"pendant_gold": {"label":"Gold pendant","slot":"accessories","price":9,"description":"","jewelry":"pendant"},
	"cross_gold": {"label":"Gold cross pendant","slot":"accessories","price":9,"description":"","jewelry":"cross"},
	"ring_gold_diamond": {"label":"Gold diamond ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_diamond": {"label":"Gold diamond amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_amethyst": {"label":"Gold amethyst ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_amethyst": {"label":"Gold amethyst amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_ruby": {"label":"Gold ruby ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_ruby": {"label":"Gold ruby amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_emerald": {"label":"Gold emerald ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_emerald": {"label":"Gold emerald amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_amber": {"label":"Gold amber ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_amber": {"label":"Gold amber amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_agate": {"label":"Gold agate ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_agate": {"label":"Gold agate amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_bezoar": {"label":"Gold bezoar stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_bezoar": {"label":"Gold bezoar stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_chalazia": {"label":"Gold chalazia stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_chalazia": {"label":"Gold chalazia stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_coral": {"label":"Gold coral ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_coral": {"label":"Gold coral amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_emery": {"label":"Gold emery stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_emery": {"label":"Gold emery stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_eumetis": {"label":"Gold eumetis stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_eumetis": {"label":"Gold eumetis stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_fire_stones": {"label":"Gold fire stones ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_fire_stones": {"label":"Gold fire stones amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_haematite": {"label":"Gold hematite stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_haematite": {"label":"Gold hematite stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_heliotrope": {"label":"Gold heliotrope stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_heliotrope": {"label":"Gold heliotrope stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_jasper": {"label":"Gold jasper ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_jasper": {"label":"Gold jasper amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_nusae": {"label":"Gold nusae stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_nusae": {"label":"Gold nusae stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_onyx": {"label":"Gold onyx ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_onyx": {"label":"Gold onyx amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_pontica": {"label":"Gold pontica stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_pontica": {"label":"Gold pontica stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_pyrites": {"label":"Gold pyrite stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_pyrites": {"label":"Gold pyrite stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_sapphire": {"label":"Gold sapphire ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_sapphire": {"label":"Gold sapphire amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_sarcophagus": {"label":"Gold sarcophagus stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_sarcophagus": {"label":"Gold sarcophagus stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_sard": {"label":"Gold sard stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_sard": {"label":"Gold sard stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_sardonyx": {"label":"Gold sardonyx stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_sardonyx": {"label":"Gold sardonyx stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_sideritis": {"label":"Gold sideritis stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_sideritis": {"label":"Gold sideritis stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_thirsitis": {"label":"Gold thirsitis stone ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_thirsitis": {"label":"Gold thirsitis stone amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"ring_gold_topaz": {"label":"Gold topaz ring","slot":"accessories","price":12,"description":"","jewelry":"ring"},
	"pendant_gold_topaz": {"label":"Gold topaz amulet","slot":"accessories","price":12,"description":"","jewelry":"pendant"},
	"ring_gold_turquoise": {"label":"Gold turquoise ring","slot":"accessories","price":10,"description":"","jewelry":"ring"},
	"pendant_gold_turquoise": {"label":"Gold turquoise amulet","slot":"accessories","price":10,"description":"","jewelry":"pendant"},
	"pendant_rope_diamond": {"label":"Diamond cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_amethyst": {"label":"Amethyst cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_ruby": {"label":"Ruby cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_emerald": {"label":"Emerald cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_amber": {"label":"Amber cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_agate": {"label":"Agate cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_bezoar": {"label":"Bezoar Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_chalazia": {"label":"Chalazia Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_coral": {"label":"Coral cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_emery": {"label":"Emery Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_eumetis": {"label":"Eumetis Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_fire_stones": {"label":"Fire Stones cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_haematite": {"label":"Hematite Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_heliotrope": {"label":"Heliotrope Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_jasper": {"label":"Jasper cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_nusae": {"label":"Nusae Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_onyx": {"label":"Onyx cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_pontica": {"label":"Pontica Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_pyrites": {"label":"Pyrite Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_sapphire": {"label":"Sapphire cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_sarcophagus": {"label":"Sarcophagus Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_sard": {"label":"Sard Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_sardonyx": {"label":"Sardonyx Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_sideritis": {"label":"Sideritis Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_thirsitis": {"label":"Thirsitis Stone cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"pendant_rope_topaz": {"label":"Topaz cord pendant","slot":"accessories","price":4,"description":"","jewelry":"pendant"},
	"pendant_rope_turquoise": {"label":"Turquoise cord pendant","slot":"accessories","price":2,"description":"","jewelry":"pendant"},
	"copper_ring": {"label": "Copper Ring", "slot": "accessories", "price": 3, "description": "An accessory for the equipped area."},
	"horse_caparison": {"label":"Caparison","slot":"caparison","price":8,"description":"Dyed draped horse cloth."},
	"heraldic_caparison": {"label":"Heraldic caparison","slot":"caparison","price":12,"description":"Draped horse cloth bearing the rider's heraldry."},
	"horse_armor": {"label":"Barding","slot":"armor","price":45,"description":"Protective horse barding."},
}
# Collectibles and future consumables are stackable backpack materials,
# separate from unique equipment. They currently have no active use effect.
const MATERIALS := {
	"key": {"label":"Key", "description":"An ornate warded key for locked chests."},
	"honeycomb": {"label":"Honeycomb", "description":"Wax cells filled with honey."},
	"toadstool": {"label":"Red toadstools", "description":"A harvested bunch of bright red mushrooms."},
	"chanterelle": {"label":"Chanterelles", "description":"A bunch of golden woodland mushrooms."},
	"brown_mushroom": {"label":"Brown mushrooms", "description":"A bunch of common edible-looking mushrooms."},
	"yarrow": {"label":"Dried yarrow", "description":"A tied bundle of dried yarrow."},
	"chamomile": {"label":"Dried chamomile", "description":"A tied bundle of dried chamomile blossoms."},
	"sage": {"label":"Dried sage", "description":"A bunch of dried sage leaves."},
	"incense": {"label":"Incense", "description":"Fragrant resin prepared for burning."},
	"grimoire": {"label":"Grimoire", "description":"A closed, leather-bound volume."},
	"sealed_scroll": {"label":"Sealed scroll", "description":"A rolled parchment bound with a wax seal."},
	"bandage": {"label":"Bandage", "description":"A roll of clean cloth for dressing wounds."},
	"water_bottle": {"label":"Water Flask", "description":"A stoppered glass bottle containing water."},
	"blood_bottle": {"label":"Blood bottle", "description":"A stoppered glass bottle filled with dark red liquid."},
	"ointment": {"label":"Herbal Ointment", "description":"A thick paste in a shallow ceramic bowl."},
	"flame_flask": {"label":"Fire Flash", "description":""},
	"poison_flask": {"label":"Poison Flask", "description":""},
	"gunpowder": {"label":"Gunpowder", "description":""},
	"bomb": {"label":"Bomb", "description":""},
	"holy_hand_grenade": {"label":"Holy Hand Grenade", "description":""},
	"ceramic_bowl": {"label":"Ceramic bowl", "description":"An empty earthenware bowl."},
	"diamond": {"label":"Diamond", "description":"A pale, hard gemstone."},
	"amethyst": {"label":"Amethyst", "description":"A violet gemstone."},
	"ruby": {"label":"Ruby", "description":"A deep red gemstone."},
	"emerald": {"label":"Emerald", "description":"A green gemstone."},
	"amber": {"label":"Amber", "description":"A piece of translucent golden resin."},
	"agate": {"label":"Agate","description":"Lapidary specimen."},
	"bezoar": {"label":"Bezoar Stone","description":"Lapidary specimen."},
	"chalazia": {"label":"Chalazia Stone","description":"Lapidary specimen."},
	"coral": {"label":"Coral","description":"Lapidary specimen."},
	"emery": {"label":"Emery Stone","description":"Lapidary specimen."},
	"eumetis": {"label":"Eumetis Stone","description":"Lapidary specimen."},
	"fire_stones": {"label":"Fire Stones","description":"Lapidary specimen."},
	"haematite": {"label":"Hematite Stone","description":"Lapidary specimen."},
	"heliotrope": {"label":"Heliotrope Stone","description":"Lapidary specimen."},
	"jasper": {"label":"Jasper","description":"Lapidary specimen."},
	"nusae": {"label":"Nusae Stone","description":"Lapidary specimen."},
	"onyx": {"label":"Onyx","description":"Lapidary specimen."},
	"pontica": {"label":"Pontica Stone","description":"Lapidary specimen."},
	"pyrites": {"label":"Pyrite Stone","description":"Lapidary specimen."},
	"sapphire": {"label":"Sapphire","description":"Lapidary specimen."},
	"sarcophagus": {"label":"Sarcophagus Stone","description":"Lapidary specimen."},
	"sard": {"label":"Sard Stone","description":"Lapidary specimen."},
	"sardonyx": {"label":"Sardonyx Stone","description":"Lapidary specimen."},
	"sideritis": {"label":"Sideritis Stone","description":"Lapidary specimen."},
	"thirsitis": {"label":"Thirsitis Stone","description":"Lapidary specimen."},
	"topaz": {"label":"Topaz","description":"Lapidary specimen."},
	"turquoise": {"label":"Turquoise","description":"Lapidary specimen."},
	"raw_meat": {"label":"Raw meat", "description":"Uncooked cuts of meat."},
	"cooked_meat": {"label":"Cooked meat", "description":"A browned portion of cooked meat."},
	# Workbook V2 retained harvested materials only; no recipe/effect wiring.
	# Rejected botanical rows have archive art, not registered items.
	"mugwort": {"label":"Mugwort","description":""},
	"betony": {"label":"Betony","description":""},
	"st_johns_wort": {"label":"St John's wort","description":""},
	"mandrake": {"label":"Mandrake root","description":""},
	"dwarf_elder": {"label":"Dwarf elder","description":""},
	"vervain": {"label":"Vervain","description":""},
	"valerian": {"label":"Valerian","description":""},
	"hounds_tongue": {"label":"Hound's-tongue","description":""},
	"henbane": {"label":"Henbane","description":""},
	"centaury": {"label":"Centaury","description":""},
	"tinder_fungus": {"label":"Tinder fungus","description":""},
	"tree_fungus": {"label":"Tree fungus","description":""},
}
const PROVISION_INFO := {
	"food": {"label":"Rations", "description":"Food for the road or camp."},
	# Historic saved-run key; the only displayed item is Oil.
	"fuel": {"label":"Oil", "description":"Lamp oil for refilling a lantern."},
	"potion": {"label":"Potion", "description":"Restores up to 35 health."},
}
const WEAPON_HANDS := ["sword","spear","greatsword","mace","halberd","battle_axe","rocket"]
const HAND_LIGHTS := ["torch","lantern"]
const CEREMONIAL_HANDS := ["crozier","censer"]
const MAX_STACK := 999999
const LOCKED := ["greatsword"]
const SHIELDS := ["shield","wooden_shield","plain_shield","plain_wooden_shield","buckler","round_wooden_shield"]
const HANDS := ["","sword","spear","mace","halberd","battle_axe","rocket","torch","lantern","shield","wooden_shield","plain_shield","plain_wooden_shield","buckler","round_wooden_shield"]+CEREMONIAL_HANDS
const RETIRED := ["greatsword","copper_ring","hood_down","cloak_up"]+LEGACY_GARMENTS
const SHOP_STOCK := ["reinforced_helm","bascinet","plumed_bascinet", "reinforced_cuirass", "sword","shield","helmet","chestplate","tunic","gambeson","mail","surcoat","simple_surcoat","cap","coif","nasal","lantern","spear","mace","halberd","battle_axe","rocket","wooden_shield","buckler","plain_shield","plain_wooden_shield","round_wooden_shield","plain_surcoat","mitre","beekeeper_hat"]+GARMENTS+["hood_up","cape","heraldic_cape","cloak_down"]+CEREMONIAL_HANDS+HORSE_ITEMS+DECORATIVE_HATS

var horse_gear:Dictionary[String,String]={"caparison":"","armor":""}
var body: Dictionary[String, String] = {
	"under":"", "outer":"", "cape":"", "padding":"", "mail_layer":"", "hood":"", "coif_layer":"", "head": "helmet", "chest": "chestplate", "right_arm": "sword", "left_arm": "shield"
}
# One unique active item per catalogue ID, plus spare full torches. A
# condition follows the item through equipment moves, not its body slot.
const CONDITION_KIND := {
	"torch":"Burn time", "lantern":"Oil", "sword":"Sharpness", "spear":"Sharpness",
	"greatsword":"Sharpness", "halberd":"Sharpness", "battle_axe":"Sharpness", "mace":"Durability", "shield":"Durability", "wooden_shield":"Durability", "plain_shield":"Durability", "plain_wooden_shield":"Durability", "round_wooden_shield":"Durability",
	"buckler":"Durability", "gambeson":"Durability", "mail":"Durability",
	"chestplate":"Durability", "reinforced_cuirass":"Durability", "cap":"Durability",
	"coif":"Durability", "nasal":"Durability", "helmet":"Durability", "reinforced_helm":"Durability", "bascinet":"Durability", "plumed_bascinet":"Durability"
}
const ARMOR_PRIORITY := ["reinforced_cuirass","chestplate","mail","gambeson","reinforced_helm","bascinet","plumed_bascinet","helmet","nasal","coif","cap"]
const SHARP_ITEMS := ["sword","spear","greatsword","halberd","battle_axe"]
const PROVISIONS := ["food","fuel","potion"]
const TORCH_SECONDS:=180.
# One oil fill lasts two full in-world days of actual lit play.
# The expedition passes its saved day length; standalone uses the default.
const CALENDAR_DAY_SECONDS:=1200.
const LANTERN_SECONDS:=2.*CALENDAR_DAY_SECONDS
var condition:Dictionary={}
# Manual wick state belongs to the unique lantern, independently of oil or slot.
var lantern_enabled:=true
# Physical censer state keyed by canonical or reserve item ID. Fractions
# measure elapsed in-world days, independent of configured day length.
const CENSER_FUELS := ["incense","amber","yarrow","chamomile","sage","mugwort","betony","st_johns_wort","mandrake","dwarf_elder","vervain","valerian","hounds_tongue","henbane","centaury","tinder_fungus","tree_fungus"]
var censer_charges:Dictionary={}
var materials: Dictionary={}
var torch_reserve:=0
# Debug-granted spare equipment keeps a physical, condition-bearing backpack
# cell; only canonical catalogue IDs reach combat, wear layers and presets.
const COPY_PREFIX:="reserve:"
const MAX_GEAR_COPIES:=4096
var gear_reserves:Dictionary={}
var accessories: Array[String] = []
var backpack: Array[String] = []
var gold: int = 0
var appearance := {}
var item_colors:Dictionary={}
const Loadouts=preload("res://quick_loadouts.gd")
var loadouts:Dictionary={}

# Explicit administrative loadout helper. Sprite Studio is isolated. Inventory IDs are unique.
# Store explicit dyes on physical IDs, while current appearance remains
# the established actor-rendering contract. Old saves resolve the existing
# appearance until an item first moves or receives its own dye.
func item_color(id:String)->Variant:
	var base:=catalog_id(id)
	var field:=Dyes.field(base)
	if field.is_empty():return null
	if id in body.values() or id in horse_gear.values():return Dyes.current(base,appearance)
	return item_colors.get(id,Dyes.current(base,appearance))

func capture_worn_dyes()->void:
	for id:String in body.values()+horse_gear.values():
		var base:=catalog_id(id)
		if not Dyes.field(base).is_empty():item_colors[id]=Dyes.current(base,appearance)

func remember_item_dye(id:String)->void:
	var base:=catalog_id(id)
	if not Dyes.field(base).is_empty() and not item_colors.has(id):item_colors[id]=Dyes.current(base,appearance)

func sync_worn_dyes()->void:
	for id:String in body.values()+horse_gear.values():
		var base:=catalog_id(id)
		var field:=Dyes.field(base)
		if field.is_empty() or not item_colors.has(id):continue
		var value:Variant=item_colors[id]
		if appearance.has(field) or value!=Dyes.default_value(base):appearance[field]=value

func set_item_dye(id:String,value:Variant,notify:=true)->bool:
	var base:=catalog_id(id)
	if not owns(id) or not Dyes.valid(base,value):return false
	item_colors[id]=value
	if id in body.values() or id in horse_gear.values():appearance[Dyes.field(base)]=value
	if notify:changed.emit()
	return true

func rename_item_dye(from:String,to:String)->void:
	if item_colors.has(from):
		item_colors[to]=item_colors[from]
		item_colors.erase(from)

func swap_item_dyes(a:String,b:String)->void:
	if Dyes.field(catalog_id(a)).is_empty():return
	remember_item_dye(a)
	remember_item_dye(b)
	var value:Variant=item_colors[a]
	item_colors[a]=item_colors[b]
	item_colors[b]=value

func restore_item_dyes(raw:Variant)->void:
	item_colors={}
	if not raw is Dictionary:return
	for id in raw:
		if id is String and owns(id) and Dyes.valid(catalog_id(id),raw[id]):item_colors[id]=raw[id]
	sync_worn_dyes()

func equip_studio(look: Dictionary) -> bool:
	var state:=_wear_state()
	var next:Dictionary=state.body
	var requested_head:=str(look.get("head",next.head))
	var requested_chest:=str(look.get("chest",next.chest))
	next.hood=str(look.get("hood",next.hood))
	next.coif_layer=str(look.get("coif_layer",next.coif_layer))
	next.padding=str(look.get("padding_layer",next.padding))
	next.mail_layer=str(look.get("mail_layer",next.mail_layer))
	# Legacy Studio clients chose cap/coif and gambeson/mail in the visible
	# top dropdown. Route these by item category, leaving lower layers intact.
	next.head=requested_head
	if requested_head in HEAD_BASE:
		if next.hood!="" and next.hood!=requested_head: return false
		next.hood=requested_head
		next.head=""
	elif requested_head=="coif":
		next.coif_layer="coif"
		next.head=""
	next.chest=requested_chest
	if requested_chest=="gambeson":
		next.padding="gambeson"
		next.chest=""
	elif requested_chest=="mail":
		next.mail_layer="mail"
		next.chest=""
	var garment:=str(look.get("garment",""))
	next.under=garment if garment in GARMENTS+LEGACY_GARMENTS else ("tunic" if look.get("tunic",false) else "")
	next.outer=preload("res://surcoat_art.gd").type_for(look)
	next.cape=str(look.get("cape",next.cape))
	next.right_arm=str(look.get("right_arm",next.right_arm))
	next.left_arm=str(look.get("left_arm",next.left_arm))
	# A deliberately chosen exclusive liturgical piece replaces its whole
	# column, even when a legacy Studio caller provided stale lower layers.
	if next.head=="mitre":
		next.hood=""
		next.coif_layer=""
	if next.head in DECORATIVE_HATS:
		next.coif_layer=""
		if next.head=="golden_crown" or next.hood!="hood_down":next.hood=""
	if next.head=="beekeeper_hat":
		next.coif_layer=""
		if next.hood=="cap":next.hood=""
	if next.cape in CLOAKS:
		if next.hood in HOODS:next.hood=""
		if next.cape=="cloak_up" and next.head in ["mitre"]+DECORATIVE_HATS:next.head=""
	if next.under=="bishop_vestments":
		for slot in ["padding","mail_layer","chest","outer"]: next[slot]=""
	if not legal_hands(next.right_arm,next.left_arm,"lantern" in accessories) or not _legal_wear(next): return false
	for slot in next:
		if next[slot]!="" and not _accepts(next[slot],slot): return false
	normalize_wear_layers()
	# Switching the state of a single owned cowl in Studio is a toggle,
	# not a grant of a second physical garment. Legacy saves with both
	# state IDs retain both items.
	if is_cowl(next.hood) and not owns(next.hood):
		var other_cowl:=_other_cowl(next.hood)
		if owns(other_cowl): toggle_cowl(other_cowl,false)
	if is_cloak(next.cape) and not owns(next.cape):
		var other_cloak:=_other_cloak(next.cape)
		if owns(other_cloak):toggle_cloak(other_cloak,false)
	for i in backpack.size():
		if backpack[i] in next.values(): backpack[i]=""
	for item in body.values():
		if item!="" and item not in next.values() and item not in backpack and item not in accessories:
			_put("backpack",_first_free("backpack"),item)
	body.assign(next)
	for key in ["skin","hair","beard","hair_color","beard_color","cloth","padding","steel"]:
		if look.has(key): appearance[key]=look[key]
	if look.has("surcoat_color"):appearance.surcoat_color=look.surcoat_color
	elif look.has("cloth") and appearance.has("surcoat_color"):appearance.surcoat_color=look.cloth
	if garment=="habit":appearance.habit_color=look.get("habit_color","brown")
	appearance.hood_color=look.get("hood_color",appearance.get("hood_color",DEFAULT_HOOD_COLOR))
	appearance.cape_color=look.get("cape_color",appearance.get("cape_color",DEFAULT_CAPE_COLOR))
	appearance.cloak_color=look.get("cloak_color",appearance.get("cloak_color",DEFAULT_CLOAK_COLOR))
	if look.has("decorative_hat_color"):appearance.decorative_hat_color=look.decorative_hat_color
	if Dyes.valid("bascinet",look.get("bascinet_finish")):appearance.bascinet_finish=look.bascinet_finish
	capture_worn_dyes()
	return true

# Empty hands and single items are valid. A full two-hand loadout
# needs a weapon with either a shield or a light; a carried ceremonial
# object may coexist with a distinct other hand item without being a weapon.
static func legal_hands(right: String, left: String, mounted := false) -> bool:
	for item: String in [right,left]:
		if not item.is_empty() and not (item in WEAPON_HANDS or item in SHIELDS or item in HAND_LIGHTS or item in CEREMONIAL_HANDS): return false
	if mounted and (right in HAND_LIGHTS or left in HAND_LIGHTS): return false
	if right.is_empty() or left.is_empty(): return true
	if right in CEREMONIAL_HANDS or left in CEREMONIAL_HANDS:return right!=left
	return (right in WEAPON_HANDS and (left in SHIELDS or left in HAND_LIGHTS)) or (left in WEAPON_HANDS and (right in SHIELDS or right in HAND_LIGHTS)) or (right=="torch" and left in SHIELDS) or (left=="torch" and right in SHIELDS)

static func legal_headwear(head:String,hood:String,coif_layer:="")->bool:
	# Legacy callers supplied cap/coif in head. The canonical slots still
	# accept those signatures without accepting two base items at once.
	if head in HEAD_BASE:
		if hood!="" and hood!=head: return false
		hood=head
		head=""
	elif head=="coif":
		coif_layer="coif"
		head=""
	if head in DECORATIVE_HATS and (hood not in ["","hood_down"] or not coif_layer.is_empty() or (head=="golden_crown" and hood!="")):return false
	return (head=="" or head in HEAD_TOP) and (hood=="" or hood in HEAD_BASE) and coif_layer in ["","coif"] and not (head=="mitre" and (hood!="" or coif_layer!="")) and not (head=="beekeeper_hat" and (hood=="cap" or coif_layer!=""))

static func _legal_wear(b:Dictionary)->bool:
	if not legal_headwear(b.get("head",""),b.get("hood",""),b.get("coif_layer","")): return false
	if b.get("cape","") in CLOAKS and b.get("hood","") in HOODS:return false
	if b.get("cape","")=="cloak_up" and b.get("head","") in ["mitre"]+DECORATIVE_HATS:return false
	if b.get("under","")=="bishop_vestments":
		for slot in ["padding","mail_layer","chest","outer"]:
			if b.get(slot,"")!="": return false
	return true

static func _wear_slot(id:String)->String:
	var slot:=str(ITEMS.get(id,{}).get("slot",""))
	return slot if slot in HEAD_LAYERS+BODY_LAYERS else ""

# Canonicalize only real wear slots. First prefer items already in the
# correct slot, then route legacy head cap/coif and chest gambeson/mail.
# If a malformed save contained two items for a layer or armor with
# exclusive liturgical clothing, preserve the displaced item in a bag.
func _wear_state()->Dictionary:
	var next:Dictionary=body.duplicate()
	var stowed:Array[String]=[]
	var slots:=HEAD_LAYERS+BODY_LAYERS
	for slot in slots: next[slot]=""
	for slot in slots:
		var id:=str(body.get(slot,""))
		if id!="" and _wear_slot(id)==slot: next[slot]=id
	for slot in slots:
		var id:=str(body.get(slot,""))
		if id=="": continue
		if id in next.values():
			if id=="torch": stowed.append(id)
			continue
		var target:=_wear_slot(id)
		if target!="" and next[target]=="": next[target]=id
		elif id not in stowed or id=="torch": stowed.append(id)
	if next.cape in CLOAKS and next.hood in HOODS:
		stowed.append(next.hood);next.hood=""
	if next.cape=="cloak_up" and next.head in ["mitre"]+DECORATIVE_HATS:
		stowed.append(next.head);next.head=""
	if next.head in DECORATIVE_HATS:
		if next.hood!="" and (next.head=="golden_crown" or next.hood!="hood_down"):stowed.append(next.hood);next.hood=""
		if not next.coif_layer.is_empty():stowed.append(next.coif_layer);next.coif_layer=""
	if next.head=="mitre":
		for slot in ["hood","coif_layer"]:
			if next[slot]!="": stowed.append(next[slot]); next[slot]=""
	if next.head=="beekeeper_hat":
		for slot in ["hood","coif_layer"]:
			if next[slot]!="" and next[slot] not in HOODS: stowed.append(next[slot]); next[slot]=""
	if next.under=="bishop_vestments":
		for slot in ["padding","mail_layer","chest","outer"]:
			if next[slot]!="": stowed.append(next[slot]); next[slot]=""
	return {"body":next,"stowed":stowed}

func normalize_wear_layers()->void:
	var state:=_wear_state()
	body.assign(state.body)
	for id in state.stowed:
		if id=="torch" and owns(id): torch_reserve=mini(MAX_STACK-1,torch_reserve+1)
		elif id!="" and not owns(id): _put("backpack",_first_free("backpack"),id)

func legal_loadout() -> bool:
	for slot:String in HORSE_SLOTS:
		var id:String=horse_gear.get(slot,"")
		if not id.is_empty() and not _accepts(id,slot):return false
	var state:=_wear_state()
	return legal_hands(body.right_arm,body.left_arm,"lantern" in accessories) and state.stowed.is_empty() and _legal_wear(state.body) and JewelryArt.ring_count(accessories)<=JewelryArt.RINGS_MAX

func column_layers(column:String)->Array[String]:
	# Actual occupied slots are returned in visible bottom-to-top order.
	normalize_wear_layers()
	var result:Array[String]=[]
	for slot in (HEAD_LAYERS if column=="head" else (BODY_LAYERS if column=="body" else [])):
		if body.get(slot,"")!="": result.append(slot)
	return result

func column_can_expand(column:String)->bool:
	var state:=_wear_state()
	if column=="head":
		if state.body.head=="beekeeper_hat":return state.body.hood==""
		return state.body.head not in ["mitre","golden_crown"] and column_layers(column).size()<HEAD_LAYERS.size()
	if column=="body": return state.body.cape.is_empty() if state.body.under=="bishop_vestments" else column_layers(column).size()<BODY_LAYERS.size()
	return false

func column_drop_slot(id:String,column:String)->String:
	id=catalog_id(id)
	var slot:=_wear_slot(id)
	if slot=="" or not (slot in (HEAD_LAYERS if column=="head" else (BODY_LAYERS if column=="body" else []))): return ""
	# Exclusive garments intentionally replace the whole column.
	if id in ["mitre","bishop_vestments","beekeeper_hat"]+CLOAKS+DECORATIVE_HATS: return slot
	var b:Dictionary=_wear_state().body
	if id in HOODS and b.cape in CLOAKS:b.cape=""
	if b.head in DECORATIVE_HATS and (id in ["hood_up","cap","coif"] or (b.head=="golden_crown" and id=="hood_down")):b.head=""
	b[slot]=id
	return slot if _legal_wear(b) else ""

# Preserve every distinct old item and its condition. Prefer the already
# mounted light, then a weapon, then the right hand when both conflict.
func normalize_hand_loadout() -> void:
	normalize_wear_layers()
	# Older programmatic callers could create a synthetic "hand" key.
	# Stow its contents rather than treating an invisible slot as equipped.
	for slot: String in body.keys():
		if slot in ["under","outer","cape","padding","mail_layer","hood","coif_layer","head","chest","right_arm","left_arm"]: continue
		var id: String=body[slot]
		body.erase(slot)
		if id=="torch" and owns(id): torch_reserve=mini(MAX_STACK-1,torch_reserve+1)
		elif not id.is_empty() and not owns(id): _put("backpack",_first_free("backpack"),id)
	for slot in ["right_arm","left_arm"]:
		if body[slot]=="": continue
		if not _accepts(body[slot],slot) or ("lantern" in accessories and body[slot] in HAND_LIGHTS):
			_stow_hand(slot)
	if not legal_hands(body.right_arm,body.left_arm,"lantern" in accessories):
		if body.left_arm in WEAPON_HANDS and body.right_arm not in WEAPON_HANDS: _stow_hand("right_arm")
		else: _stow_hand("left_arm")

# Earlier inventories allowed repeated catalogue IDs. Keep the equipped
# unique item over duplicate backpack cells; all additional torches
# remain actual spare torches, with their original active burn unchanged.
func normalize_unique_items() -> void:
	var seen: Dictionary={}
	for slot:String in HORSE_SLOTS:
		var id:String=horse_gear.get(slot,"")
		if id.is_empty():continue
		if not _accepts(id,slot):
			horse_gear[slot]=""
			if ITEMS.has(id) and not owns(id):_put("backpack",_first_free("backpack"),id)
		elif seen.has(id):horse_gear[slot]=""
		else:seen[id]=true
	for slot in body:
		var id: String=body[slot]
		if not ITEMS.has(id): continue
		if seen.has(id):
			body[slot]=""
			if id=="torch": torch_reserve=mini(MAX_STACK-1,torch_reserve+1)
		else: seen[id]=true
	for cells in [accessories,backpack]:
		for i in cells.size():
			var id: String=cells[i]
			if not ITEMS.has(id): continue
			if seen.has(id):
				cells[i]=""
				if id=="torch": torch_reserve=mini(MAX_STACK-1,torch_reserve+1)
			else: seen[id]=true

	# Malformed/imported saves retain their physical jewelry rather than
	# deleting the excess: only the first ten rings stay worn.
	var rings:=0
	for i in accessories.size():
		var ring:String=accessories[i]
		if not JewelryArt.is_ring(ring):continue
		rings+=1
		if rings>JewelryArt.RINGS_MAX:
			accessories[i]=""
			_put("backpack",_first_free("backpack"),ring)

func _stow_hand(slot: String) -> void:
	var item: String=body[slot]
	body[slot]=""
	# Identical legacy torches still count as physical spares; identical
	# unique items use the single existing catalogue ID.
	if item=="torch" and owns(item): torch_reserve+=1
	elif not item.is_empty() and not owns(item): _put("backpack",_first_free("backpack"),item)

static func registered_ids() -> Array:
	var regular:=ITEMS.keys().filter(func(id):return id not in RETIRED and not ITEMS[id].has("jewelry"))
	# Keep existing gear and materials at the front of the scrollable picker.
	return regular+PROVISION_INFO.keys()+MATERIALS.keys()+ITEMS.keys().filter(func(id):return ITEMS[id].has("jewelry"))

static func spawn_ids()->Array:
	return ["gold"]+registered_ids()

# Catalogue constants never change at runtime. Build membership once rather
# than regenerating/filtering the entire ordered array for each thumbnail.
static var _spawn_membership:Dictionary={}
static func spawnable_id(id:String)->bool:
	if _spawn_membership.is_empty():
		for key:String in spawn_ids():_spawn_membership[key]=true
	return _spawn_membership.has(id)

static func catalog_id(item_id:String)->String:
	if not item_id.begins_with(COPY_PREFIX):return item_id
	var parts:=item_id.split(":")
	if parts.size()==3 and ITEMS.has(parts[1]) and parts[1]!="torch" and parts[2].is_valid_int() and int(parts[2])>0:return parts[1]
	return ""

static func item_info(item_id: String) -> Dictionary:
	item_id=catalog_id(item_id)
	if item_id=="gold":return {"label":"Gold"}
	return ITEMS.get(item_id,PROVISION_INFO.get(item_id,MATERIALS.get(item_id,{})))

static func stackable(item_id: String) -> bool:
	return item_id=="torch" or item_id in PROVISIONS or MATERIALS.has(item_id)

func material_count(item_id: String) -> int:
	return int(materials.get(item_id,0)) if MATERIALS.has(item_id) else 0

const THROWABLES := ["water_bottle","flame_flask","poison_flask","holy_hand_grenade","bomb"]

func sync_materials() -> void:
	# A single accessory or backpack square represents each throwable stack.
	for item_id: String in MATERIALS:
		var first:=backpack.find(item_id)
		if item_id in THROWABLES and item_id in accessories:
			var slot:=accessories.find(item_id)
			for i in accessories.size():
				if accessories[i]==item_id and (material_count(item_id)<=0 or i!=slot):accessories[i]=""
			for i in backpack.size():
				if backpack[i]==item_id:backpack[i]=""
			if material_count(item_id)<=0:materials.erase(item_id)
			continue
		if material_count(item_id)>0:
			if first<0:
				_put("backpack",_first_free("backpack"),item_id)
			else:
				for i in range(first+1,backpack.size()):
					if backpack[i]==item_id: backpack[i]=""
		else:
			materials.erase(item_id)
			for i in backpack.size():
				if backpack[i]==item_id: backpack[i]=""

func has_weapon() -> bool:
	var item:=weapon_item()
	return item in ["sword","spear","halberd","battle_axe","rocket"] or (item=="mace" and condition_of(item)>0.)

func can_attack() -> bool:
	var item:=weapon_item()
	return has_weapon() or (item=="torch" and is_lit(item))

func shield_item() -> String:
	for item in [body.right_arm,body.left_arm]:
		if item in SHIELDS and condition_of(item)>0.: return item
	return ""

func can_guard() -> bool:
	return shield_item()!=""

static func shield_type(item: String) -> String:
	if item=="round_wooden_shield": return "wooden_shield"
	return item.trim_prefix("plain_") if item in ["plain_shield","plain_wooden_shield"] else item

func guard_speed_factor() -> float:
	match shield_type(shield_item()):
		"shield": return .46
		"wooden_shield": return .58
		"buckler": return .70
		_: return .80

func is_lit(item:String) -> bool:
	return item in ["torch","lantern"] and condition_of(item)>0. and (item!="lantern" or lantern_enabled)

func toggle_lantern(notify:=true)->bool:
	if not owns("lantern") or condition_of("lantern")<=0.: return false
	lantern_enabled=not lantern_enabled
	if notify: changed.emit()
	return true

# A distinct spare is independently stowable and has its own persistent wick.
func toggle_lantern_copy(id:String,notify:=true)->bool:
	if id=="lantern":return toggle_lantern(notify)
	if catalog_id(id)!="lantern" or not gear_reserves.has(id) or not owns(id) or condition_of(id)<=0.:return false
	gear_reserves[id].lantern_enabled=not bool(gear_reserves[id].get("lantern_enabled",true))
	if notify:changed.emit()
	return true

# Empty charges are absent; new and legacy vessels begin empty/off.
static func valid_censer_charge(raw:Variant)->Dictionary:
	if not raw is Dictionary or str(raw.get("fuel","")) not in CENSER_FUELS:return {}
	var remaining:Variant=raw.get("remaining")
	if not remaining is float and not remaining is int:return {}
	var fraction:=float(remaining)
	if not is_finite(fraction) or fraction<=0.:return {}
	return {"fuel":str(raw.fuel),"remaining":minf(1.,fraction),"enabled":bool(raw.get("enabled",false))}

func restore_censer_charges(raw:Variant)->void:
	censer_charges={}
	if not raw is Dictionary:return
	for id in raw:
		if not id is String or catalog_id(id)!="censer" or not owns(id):continue
		if id!="censer" and not gear_reserves.has(id):continue
		var charge:=valid_censer_charge(raw[id])
		if not charge.is_empty():censer_charges[id]=charge

func censer_fuel(id: String="censer")->String:
	return str(censer_charges.get(id,{}).get("fuel",""))

func censer_remaining(id: String="censer")->float:
	return float(censer_charges.get(id,{}).get("remaining",0.))

func censer_lit(id: String="censer")->bool:
	return catalog_id(id)=="censer" and owns(id) and censer_remaining(id)>0. and bool(censer_charges.get(id,{}).get("enabled",false))

func censer_active()->bool:
	return censer_lit(body.right_arm) or censer_lit(body.left_arm)

func can_load_censer(id:String,fuel:String)->bool:
	return catalog_id(id)=="censer" and owns(id) and fuel in CENSER_FUELS and material_count(fuel)>0 and location(fuel)=="backpack"

func load_censer(id:String,fuel:String,notify:=true)->bool:
	if not can_load_censer(id,fuel):return false
	var enabled:=censer_lit(id)
	materials[fuel]=material_count(fuel)-1
	sync_materials()
	censer_charges[id]={"fuel":fuel,"remaining":1.,"enabled":enabled}
	if notify:changed.emit()
	return true

func empty_censer(id:String,notify:=true)->bool:
	if catalog_id(id)!="censer" or not owns(id) or not censer_charges.has(id):return false
	censer_charges.erase(id)
	if notify:changed.emit()
	return true

func toggle_censer(id:String="censer",notify:=true)->bool:
	if catalog_id(id)!="censer" or not owns(id) or censer_remaining(id)<=0.:return false
	censer_charges[id].enabled=not censer_lit(id)
	if notify:changed.emit()
	return true

func burn_censer(days:float,notify:=true,excluded_hand:String="")->bool:
	if not is_finite(days) or days<=0.:return false
	var consumed:=false
	for hand:String in ["right_arm","left_arm"]:
		if hand==excluded_hand:continue
		var id:String=body[hand]
		if not censer_lit(id):continue
		var remaining:=censer_remaining(id)-days
		if remaining<=0.000000001:censer_charges.erase(id)
		else:censer_charges[id].remaining=remaining
		consumed=true
	if consumed and notify:changed.emit()
	return consumed

# The alias stores a separate physical vessel, even when exchanged with
# the canonical equipable ID. Move its charge along with the same object.
func _swap_censer_charges(a:String,b:String)->void:
	var first:Dictionary=censer_charges.get(a,{})
	var second:Dictionary=censer_charges.get(b,{})
	censer_charges.erase(a)
	censer_charges.erase(b)
	if not first.is_empty():censer_charges[b]=first
	if not second.is_empty():censer_charges[a]=second

func lantern_mounted() -> bool:
	return "lantern" in accessories

func light_in_hands() -> bool:
	return is_lit(body.right_arm) or is_lit(body.left_arm)

func has_torch_equipped() -> bool:
	return light_in_hands() or (lantern_mounted() and is_lit("lantern"))

func has_weak_guard() -> bool:
	# Only a light physically held in the off hand contributes to a weak
	# guard. The overhead mount provides light, not another blocking arm.
	return not can_guard() and has_weapon() and light_in_hands()

func condition_of(item:String) -> float:
	if gear_reserves.has(item):return clampf(float(gear_reserves[item].condition),0.,1.)
	return clampf(float(condition.get(item,1.)),0.,1.) if CONDITION_KIND.has(item) else 1.

func gear_copy_count(id:String)->int:
	var count:=int(owns(id))
	for key:String in gear_reserves:
		if catalog_id(key)==id:count+=1
	return count

func copy_lit(id:String)->bool:
	return bool(gear_reserves[id].get("lantern_enabled",true)) and condition_of(id)>0. if gear_reserves.has(id) else is_lit(id)

func _new_copy_id(id:String)->String:
	var n:=1
	while gear_reserves.has(COPY_PREFIX+id+":"+str(n)):n+=1
	return COPY_PREFIX+id+":"+str(n)

func add_gear_copy(id:String,amount:=1,value:=1.,wick:=true,censer_charge:Dictionary={},dye:Variant=null)->bool:
	if not ITEMS.has(id) or id=="torch" or amount<=0 or gear_reserves.size()+amount-int(not owns(id))>MAX_GEAR_COPIES:return false
	if not owns(id):
		_put("backpack",_first_free("backpack"),id)
		if Dyes.valid(id,dye):item_colors[id]=dye
		else:remember_item_dye(id)
		set_condition(id,value,false)
		if id=="lantern":lantern_enabled=wick
		if id=="censer":
			censer_charges.erase(id)
			var charge:=valid_censer_charge(censer_charge)
			if not charge.is_empty():censer_charges[id]=charge
		amount-=1
	for i in amount:
		var copy:=_new_copy_id(id)
		gear_reserves[copy]={"condition":clampf(value,0.,1.),"lantern_enabled":wick}
		if id=="censer":
			var charge:=valid_censer_charge(censer_charge)
			if not charge.is_empty():censer_charges[copy]=charge
		_put("backpack",_first_free("backpack"),copy)
		if Dyes.valid(id,dye):item_colors[copy]=dye
		else:remember_item_dye(copy)
	return true

func _promote_spare(id:String)->void:
	if owns(id):return
	for i in backpack.size():
		var copy:=backpack[i]
		if not gear_reserves.has(copy) or catalog_id(copy)!=id:continue
		var data:Dictionary=gear_reserves[copy]
		backpack[i]=id
		rename_item_dye(copy,id)
		gear_reserves.erase(copy)
		set_condition(id,float(data.condition),false)
		if id=="lantern":lantern_enabled=bool(data.lantern_enabled)
		if id=="censer":_swap_censer_charges(id,copy)
		return

func restore_gear_reserves(raw:Variant)->void:
	gear_reserves={}
	var bases:Dictionary={}
	for i in backpack.size():
		var copy:=backpack[i]
		if not copy.begins_with(COPY_PREFIX):continue
		var base:=catalog_id(copy)
		var data:Variant=raw.get(copy) if raw is Dictionary else null
		if base.is_empty() or not data is Dictionary or gear_reserves.has(copy) or gear_reserves.size()>=MAX_GEAR_COPIES or not data.get("condition") is float and not data.get("condition") is int:
			backpack[i]=""
			continue
		var value:=float(data.condition)
		if not is_finite(value):value=1.
		gear_reserves[copy]={"condition":clampf(value,0.,1.),"lantern_enabled":bool(data.get("lantern_enabled",true))}
		bases[base]=true
	for base:String in bases:_promote_spare(base)

func set_condition(item:String,value:float,notify:=true) -> void:
	if not CONDITION_KIND.has(item): return
	condition[item]=clampf(value,0.,1.) if is_finite(value) else 1.
	if notify: changed.emit()

func weapon_item() -> String:
	for item in [body.right_arm,body.left_arm]:
		if item in WEAPON_HANDS: return item
	for item in [body.right_arm,body.left_arm]:
		if item=="torch": return item
	return ""

func weapon_multiplier(item:String="") -> float:
	if item=="": item=weapon_item()
	return .5+.5*condition_of(item) if item in SHARP_ITEMS else 1.

func wear_weapon(item:String) -> void:
	if item in SHARP_ITEMS: set_condition(item,condition_of(item)-.02)
	elif item=="mace": set_condition(item,condition_of(item)-.01)

func can_sharpen() -> bool:
	for item in SHARP_ITEMS:
		if owns(item) and condition_of(item)<1.: return true
	return false

func sharpen_weapons() -> bool:
	if not can_sharpen(): return false
	for item in SHARP_ITEMS:
		if owns(item): set_condition(item,1.,false)
	changed.emit()
	return true

func damage_multiplier() -> float:
	var factor:=1.5
	var b:Dictionary=_wear_state().body
	for slot in HEAD_LAYERS+BODY_LAYERS:
		var item:String=b.get(slot,"")
		if condition_of(item)>0.: factor-=float(ITEMS.get(item,{}).get("protection",0.))
	return maxf(.25,factor)

# Fine armor keeps its historical save IDs, normalized condition and repair
# rules, but each point of raw impact takes only 1/1.6 of ordinary wear.
static func armor_wear_cost(item:String,raw_damage:float)->float:
	return maxf(0.,raw_damage)*.005/float(ITEMS.get(item,{}).get("durability_scale",1.))

func wear_armor(raw_damage:float) -> void:
	var b:Dictionary=_wear_state().body
	for item in ARMOR_PRIORITY:
		if item in b.values() and condition_of(item)>0.:
			set_condition(item,condition_of(item)-armor_wear_cost(item,raw_damage))
			return

# Normalized condition consumption is independent of the temporary
# barrier. Metal and wooden full-size shields now last five times longer;
# the small buckler keeps its existing distinct wear.
static func shield_wear_cost(item:String,perfect:bool)->float:
	var cost:=.018 if perfect else .06
	match shield_type(item):
		"shield": return cost/5.
		"wooden_shield": return cost*1.55/5.
		"buckler": return cost*1.2
	return 0.

func wear_shield(item:String,perfect:bool) -> void:
	if item in SHIELDS:
		set_condition(item,condition_of(item)-shield_wear_cost(item,perfect))

func torch_count() -> int:
	return int(owns("torch"))+torch_reserve

func burn_lights(seconds:float,lantern_seconds:float=LANTERN_SECONDS) -> void:
	if seconds<=0.: return
	for slot in ["right_arm","left_arm"]:
		var item:=body[slot]
		if item=="torch":
			var remaining:=condition_of("torch")-seconds/TORCH_SECONDS
			# Consume the actual elapsed time even over multiple replacements.
			while remaining<=0. and torch_reserve>0:
				torch_reserve-=1
				remaining+=1.
				set_condition("torch",remaining,false)
				changed.emit()
			if remaining<=0.:
				body[slot]=""
				condition.erase("torch")
				changed.emit()
			else: set_condition("torch",remaining,false)
	# There is one unique lantern, whether held or clipped into its mount.
	# Consume oil once even when recovering a malformed legacy loadout.
	if ("lantern" in body.values() or lantern_mounted()) and is_lit("lantern"):
		var previous:=condition_of("lantern")
		set_condition("lantern",previous-seconds/maxf(1.,lantern_seconds),false)
		if condition_of("lantern")==0.: changed.emit()

func can_refill_lantern() -> bool:
	return owns("lantern") and condition_of("lantern")<1.

func refill_lantern() -> bool:
	if not can_refill_lantern(): return false
	set_condition("lantern",1.)
	return true

func repair_price(item:String) -> int:
	if not owns(item) or CONDITION_KIND.get(item)!="Durability" or condition_of(item)>=1.: return 0
	return maxi(1,ceili(ITEMS[item].price*(1.-condition_of(item))*.6))

func repair(item:String) -> bool:
	var price:=repair_price(item)
	if price<=0 or gold<price: return false
	gold-=price
	set_condition(item,1.)
	return true

func award_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	changed.emit()

func owns(item_id: String) -> bool:
	return not item_id.is_empty() and (item_id in body.values() or item_id in horse_gear.values() or item_id in accessories or item_id in backpack)

func horse_armored()->bool:
	return horse_gear.get("armor","")=="horse_armor"

func restore_horse_gear(raw:Variant)->void:
	horse_gear.assign({"caparison":"","armor":""})
	if not raw is Dictionary:return
	for slot:String in HORSE_SLOTS:
		var value:Variant=raw.get(slot,"")
		if value is String and _accepts(value,slot):horse_gear[slot]=value
		elif value is String and ITEMS.has(value) and not owns(value):_put("backpack",_first_free("backpack"),value)

func item_label(item_id: String) -> String:
	var item: Dictionary = item_info(item_id)
	return item.get("label", "Empty")

func item_description(item_id: String) -> String:
	var item: Dictionary = item_info(item_id)
	return item.get("description", "")

func item_tooltip(item_id: String) -> String:
	var item: Dictionary = item_info(item_id)
	if item.is_empty(): return ""
	if MATERIALS.has(item_id):
		return "%s ×%d" % [item.label,material_count(item_id)]
	if PROVISION_INFO.has(item_id): return item.label
	var base:=catalog_id(item_id)
	var slot_label := "Hand / Equipped accessories" if base=="lantern" else ("Either hand" if base in HANDS else ("Head" if _wear_slot(base) in HEAD_LAYERS else ("Body" if _wear_slot(base) in BODY_LAYERS else String(item.slot).replace("_", " ").capitalize())))
	if base in HORSE_ITEMS:slot_label="Horse"
	var lines := PackedStringArray([item.label])
	if slot_label!="Either hand":lines.append("Slot  %s" % slot_label)
	if item.has("protection"):
		lines.append("Protection  %d%%" % roundi(item.protection * 100))
	if CONDITION_KIND.has(base) and base not in SHARP_ITEMS:
		var durability:=float(item.get("durability_scale",1.))
		var capacity:=" (%d%% capacity)"%roundi(durability*100.) if durability>1. else ""
		lines.append("%s  %d%%%s" % [CONDITION_KIND[base],roundi(condition_of(item_id)*100.),capacity])
		if item_id=="torch": lines.append("Torches available  %d" % torch_count())
		if base=="lantern": lines.append("Wick  %s" % ("Lit" if copy_lit(item_id) else "Unlit"))
	if base in CLOAKS+DYEABLE_HATS+BASCINETS:lines.append("Shift + RMB  Dye")
	if base=="censer":
		var fuel:=censer_fuel(item_id)
		lines.append("Loaded  %s" % (item_label(fuel) if not fuel.is_empty() else "Empty"))
		lines.append("Burning  %s" % ("On" if censer_lit(item_id) else "Off"))
		if not fuel.is_empty():lines.append("Fuel  %d%%" % roundi(censer_remaining(item_id)*100.))
	return "\n".join(lines)

func shop_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item_id in SHOP_STOCK:
		var item: Dictionary = ITEMS[item_id].duplicate()
		item["id"] = item_id
		result.append(item)
	return result

static func purchasable_equipment(item_id:String)->bool:
	return item_id in SHOP_STOCK or (ITEMS.has(item_id) and ITEMS[item_id].has("jewelry") and item_id not in RETIRED)

func buy(item_id: String) -> bool:
	if not purchasable_equipment(item_id) or acquisition_owns(item_id):
		return false
	var price: int = ITEMS[item_id].price
	if gold < price:
		return false
	gold -= price
	add_to_backpack(item_id)
	changed.emit()
	return true

static func is_cowl(id:String)->bool:
	return catalog_id(id) in HOODS

static func _other_cowl(id:String)->String:
	return "hood_down" if id=="hood_up" else "hood_up"

# Ownership of physical legacy IDs stays exact; new stock treats either
# state as the same unique cowl to avoid buying/granting a second item.
func acquisition_owns(id:String)->bool:
	return owns(id) or (is_cowl(id) and owns(_other_cowl(id))) or (is_cloak(id) and owns(_other_cloak(id)))

func toggle_cowl(id:String,notify:=true)->bool:
	capture_worn_dyes()
	if is_cowl(id) and owns(id):remember_item_dye(id)
	# A reserve is a physical backpack item, so toggle only that cell.
	if gear_reserves.has(id) and is_cowl(id):
		var slot:=backpack.find(id)
		if slot<0:return false
		var alternate_copy:=_other_cowl(catalog_id(id))
		var data:Dictionary=gear_reserves[id]
		gear_reserves.erase(id)
		if owns(alternate_copy):
			var alias:=_new_copy_id(alternate_copy)
			gear_reserves[alias]=data
			rename_item_dye(id,alias)
			backpack[slot]=alias
		else:
			rename_item_dye(id,alternate_copy)
			backpack[slot]=alternate_copy
			set_condition(alternate_copy,float(data.condition),false)
		if notify:changed.emit()
		return true
	if not is_cowl(id): return false
	var source:=location(id)
	if source=="": return false
	var source_index:=_slot_index(id,source)
	var alternate:=_other_cowl(id)
	var other_location:=location(alternate)
	var other_index:=_slot_index(alternate,other_location)
	_put(source,source_index,alternate)
	# Old saves may legitimately contain two physical cowls. Since the
	# old unique-ID catalogue cannot represent two of the same state, swap
	# their state IDs in place rather than duplicate or destroy either.
	if other_location!="":
		remember_item_dye(alternate)
		swap_item_dyes(id,alternate)
		_put(other_location,other_index,id)
	else:rename_item_dye(id,alternate)
	# Preserve any condition data carried by either physical legacy ID.
	var had_id:=condition.has(id)
	var had_other:=condition.has(alternate)
	var old_id=condition.get(id)
	var old_other=condition.get(alternate)
	if had_id: condition[alternate]=old_id
	else: condition.erase(alternate)
	if had_other: condition[id]=old_other
	else: condition.erase(id)
	# The old state may still have physical spares; promote one in place.
	_promote_spare(id)
	if body.head in DECORATIVE_HATS and (body.hood=="hood_up" or (body.head=="golden_crown" and body.hood in HOODS)):
		var hat:=body.head
		body.head=""
		_put("backpack",_first_free("backpack"),hat)
	sync_worn_dyes()
	if notify: changed.emit()
	return true

static func is_cloak(id:String)->bool:
	return catalog_id(id) in CLOAKS

static func _other_cloak(id:String)->String:
	return "cloak_down" if catalog_id(id)=="cloak_up" else "cloak_up"

func toggle_cloak(id:String,notify:=true)->bool:
	if not is_cloak(id):return false
	capture_worn_dyes()
	if owns(id):remember_item_dye(id)
	if gear_reserves.has(id):
		var slot:=backpack.find(id)
		if slot<0:return false
		var alternate:=_other_cloak(id)
		var data:Dictionary=gear_reserves[id]
		gear_reserves.erase(id)
		if owns(alternate):
			var alias:=_new_copy_id(alternate)
			gear_reserves[alias]=data
			rename_item_dye(id,alias)
			backpack[slot]=alias
		else:
			rename_item_dye(id,alternate)
			backpack[slot]=alternate
		_promote_spare(catalog_id(id))
	else:
		var source:=location(id)
		if source.is_empty():return false
		var alternate:=_other_cloak(id)
		var other_location:=location(alternate)
		var index:=_slot_index(id,source)
		if other_location.is_empty():
			rename_item_dye(id,alternate)
			_put(source,index,alternate)
		elif source=="backpack":
			# The other physical cloak keeps its original state and slot.
			# A newly matching backpack copy receives its own reserve ID.
			var alias:=_new_copy_id(alternate)
			gear_reserves[alias]={"condition":1.,"lantern_enabled":true}
			rename_item_dye(id,alias)
			_put(source,index,alias)
		else:
			# Worn state IDs are canonical. Move the other, already-stowed
			# cloak to a reserve without changing its hood position.
			var alias:=_new_copy_id(alternate)
			gear_reserves[alias]={"condition":1.,"lantern_enabled":true}
			remember_item_dye(alternate)
			rename_item_dye(alternate,alias)
			rename_item_dye(id,alternate)
			_put(other_location,_slot_index(alternate,other_location),alias)
			_put(source,index,alternate)
		_promote_spare(id)
	# If the raised hood is now worn, remove the incompatible mitre and
	# keep all other worn head layers physically present under the cloth.
	normalize_wear_layers()
	sync_worn_dyes()
	if notify:changed.emit()
	return true

func set_cloak_color(dye:Color,notify:=true)->bool:
	var id:String=body.cape if body.cape in CLOAKS else "cloak_down" if owns("cloak_down") else "cloak_up"
	return set_item_dye(id,dye,notify)

func location(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	if item_id in backpack:
		return "backpack"
	if item_id in accessories:
		return "accessories"
	for slot in HORSE_SLOTS:
		if horse_gear.get(slot,"")==item_id:return slot
	for slot in body:
		if body[slot] == item_id:
			return slot
	return ""

func _grid(area: String) -> Array[String]:
	return backpack if area == "backpack" else accessories

func _first_free(area: String) -> int:
	var cells := _grid(area)
	var vacancy := cells.find("")
	return vacancy if vacancy >= 0 else cells.size()

func _slot_index(item_id: String, area: String) -> int:
	return _grid(area).find(item_id) if area in ["backpack","accessories"] else -1

func item_at(area: String, index: int = -1) -> String:
	if area in ["backpack","accessories"]:
		var cells := _grid(area)
		return cells[index] if index >= 0 and index < cells.size() else ""
	return horse_gear.get(area,"") if area in HORSE_SLOTS else body.get(area,"")

func _put(area: String, index: int, item_id: String) -> void:
	if area in ["backpack","accessories"]:
		var cells := _grid(area)
		while cells.size() <= index:
			cells.append("")
		cells[index] = item_id
	elif area in HORSE_SLOTS:
		horse_gear[area]=item_id
	else:
		body[area] = item_id

func add_to_backpack(item_id: String, amount := 1) -> void:
	if amount<=0: return
	if (is_cowl(item_id) or is_cloak(item_id)) and acquisition_owns(item_id): return
	if MATERIALS.has(item_id):
		materials[item_id]=mini(MAX_STACK,material_count(item_id)+amount)
		if item_id not in backpack and item_id not in accessories: _put("backpack",_first_free("backpack"),item_id)
		return
	if item_id=="torch":
		if owns("torch"):
			torch_reserve=mini(MAX_STACK-1,torch_reserve+amount)
			return
		torch_reserve=mini(MAX_STACK-1,torch_reserve+amount-1)
	elif owns(item_id): return
	_put("backpack",_first_free("backpack"),item_id)
	remember_item_dye(item_id)

# Ground transfer owns the same physical cell and all its represented units.
# Provisions live on the run and are cleared by its transaction, not here.
func take_for_ground(id:String,area:String,index:int=-1)->Dictionary:
	if gear_reserves.has(id):
		if area!="backpack" or item_at(area,index)!=id:return {}
		var copy:Dictionary=gear_reserves[id]
		var result:Dictionary={"id":catalog_id(id),"count":1,"condition":copy.condition}
		if not Dyes.field(catalog_id(id)).is_empty():result.dye=item_color(id);item_colors.erase(id)
		if result.id=="lantern":result.lantern_enabled=copy.lantern_enabled
		if result.id=="censer":
			result.censer_charge=censer_charges.get(id,{}).duplicate()
			censer_charges.erase(id)
		_put(area,index,"")
		gear_reserves.erase(id)
		return result
	if id.is_empty() or id in PROVISIONS or (not ITEMS.has(id) and not MATERIALS.has(id)) or item_at(area,index)!=id: return {}
	var item:Dictionary={"count":1,"condition":condition_of(id)}
	if not Dyes.field(id).is_empty():item.dye=item_color(id);item_colors.erase(id)
	if MATERIALS.has(id):
		item.count=material_count(id)
		if item.count<=0:return {}
		materials.erase(id)
	elif id=="torch":
		item.count=torch_count()
		torch_reserve=0
	elif id=="lantern":
		item.lantern_enabled=lantern_enabled
		lantern_enabled=true
	elif id=="censer":
		item.censer_charge=censer_charges.get(id,{}).duplicate()
		censer_charges.erase(id)
	_put(area,index,"")
	condition.erase(id)
	_promote_spare(id)
	return item

func sync_provisions(stacks: Dictionary) -> void:
	# Counts belong to the run; their backpack squares belong to equipment.
	for item_id in PROVISIONS:
		var index := backpack.find(item_id)
		if int(stacks.get(item_id,0)) > 0:
			if index < 0:
				add_to_backpack(item_id)
			else:
				for i in range(index+1,backpack.size()):
					if backpack[i]==item_id: backpack[i]=""
		else:
			for i in backpack.size():
				if backpack[i]==item_id: backpack[i]=""

func _accepts(item_id: String, area: String) -> bool:
	if area == "backpack":
		return ITEMS.has(item_id) or item_id in PROVISIONS or MATERIALS.has(item_id) or gear_reserves.has(item_id)
	if area=="accessories" and item_id in THROWABLES:return true
	if not ITEMS.has(item_id) or item_id in LOCKED: return false
	if area in HORSE_SLOTS:return item_id in HORSE_ITEMS and ITEMS[item_id].slot==area
	if area=="accessories" and item_id=="lantern": return true
	if area in ["left_arm","right_arm"] and item_id in HANDS: return true
	return (area in HEAD_LAYERS+BODY_LAYERS or area=="accessories") and ITEMS[item_id].slot == area

func _destination_for(item_id:String,destination:String)->String:
	if destination=="head": return _wear_slot(item_id) if _wear_slot(item_id) in HEAD_LAYERS else ""
	if destination in ["body","chest"]: return _wear_slot(item_id) if _wear_slot(item_id) in BODY_LAYERS else ""
	return destination

func _draft_location(draft:Dictionary,id:String)->String:
	if id in draft.backpack: return "backpack"
	if id in draft.accessories: return "accessories"
	for slot in HORSE_SLOTS:
		if draft.horse_gear.get(slot,"")==id:return slot
	for slot in draft.body:
		if draft.body[slot]==id: return slot
	return ""

func _draft_put(draft:Dictionary,area:String,index:int,id:String)->void:
	if area in ["backpack","accessories"]:
		var cells:Array[String]=draft[area]
		while cells.size()<=index: cells.append("")
		cells[index]=id
	elif area in HORSE_SLOTS:draft.horse_gear[area]=id
	else: draft.body[area]=id

func _draft_stow(draft:Dictionary,id:String)->void:
	if id=="": return
	if _draft_location(draft,id)!="":
		if id=="torch": draft.torch_reserve=mini(MAX_STACK-1,draft.torch_reserve+1)
		return
	var cells:Array[String]=draft.backpack
	var where:=cells.find("")
	_draft_put(draft,"backpack",where if where>=0 else cells.size(),id)

# Simulate the complete drop against a canonical copy. Rejected moves
# must not mutate inventory, even when the caller supplied a legacy slot.
func _move_plan(item_id:String,destination:String,index:int)->Dictionary:
	if item_id=="": return {}
	destination=_destination_for(item_id,destination)
	if not _accepts(item_id,destination): return {}
	var state:=_wear_state()
	var draft:Dictionary={"body":state.body,"horse_gear":horse_gear.duplicate(),"backpack":backpack.duplicate(),"accessories":accessories.duplicate(),"torch_reserve":torch_reserve}
	for id in state.stowed: _draft_stow(draft,id)
	var source:=_draft_location(draft,item_id)
	if source=="": return {}
	var source_index:int=draft[source].find(item_id) if source in ["backpack","accessories"] else -1
	if source==destination and source_index==index: return {}
	if destination in ["backpack","accessories"] and index<0: return {}
	var other:String=""
	if destination in ["backpack","accessories"]:
		if index<draft[destination].size(): other=draft[destination][index]
	else: other=draft.horse_gear.get(destination,"") if destination in HORSE_SLOTS else draft.body.get(destination,"")
	if other!="" and not _accepts(other,source) and not draft.body.has(destination) and destination not in HORSE_SLOTS and destination!="accessories": return {}
	_draft_put(draft,destination,index,item_id)
	if other=="" or _accepts(other,source):
		_draft_put(draft,source,source_index,other)
	else:
		_draft_put(draft,source,source_index,"")
		_draft_stow(draft,other)
	# Equipping an exclusive garment replaces every other layer in its
	# column. Do this inside the simulated draft; can_move_to never
	# mutates the actual bag or condition data.
	var clear_slots:Array=[]
	if item_id=="mitre" and destination=="head": clear_slots=["hood","coif_layer"]
	elif item_id=="beekeeper_hat" and destination=="head":
		clear_slots=["coif_layer"]
		if draft.body.hood=="cap":clear_slots.append("hood")
	elif item_id=="bishop_vestments" and destination=="under": clear_slots=["padding","mail_layer","chest","outer"]
	if item_id in CLOAKS and destination=="cape":
		if draft.body.hood in HOODS:clear_slots.append("hood")
		if item_id=="cloak_up" and draft.body.head in ["mitre"]+DECORATIVE_HATS:clear_slots.append("head")
	if item_id in HOODS and destination=="hood" and draft.body.cape in CLOAKS:clear_slots.append("cape")
	if destination=="head" and item_id in ["mitre"]+DECORATIVE_HATS and draft.body.cape=="cloak_up":clear_slots.append("cape")
	if destination=="head" and item_id in DECORATIVE_HATS:
		if draft.body.hood!="" and (item_id=="golden_crown" or draft.body.hood!="hood_down"):clear_slots.append("hood")
		clear_slots.append("coif_layer")
	if draft.body.head in DECORATIVE_HATS and (item_id in ["hood_up","cap","coif"] or (draft.body.head=="golden_crown" and item_id=="hood_down")) and destination in ["hood","coif_layer"]:clear_slots.append("head")
	for slot in clear_slots:
		var old_id:String=draft.body[slot]
		draft.body[slot]=""
		_draft_stow(draft,old_id)
	if destination=="accessories" and item_id=="lantern":
		for slot in ["right_arm","left_arm"]:
			if draft.body[slot]=="torch":
				draft.body[slot]=""
				_draft_stow(draft,"torch")
	if not legal_hands(draft.body.right_arm,draft.body.left_arm,"lantern" in draft.accessories) or not _legal_wear(draft.body): return {}
	if JewelryArt.ring_count(draft.accessories)>JewelryArt.RINGS_MAX:return {}
	return draft

func _copy_move_plan(item_id:String,destination:String,index:int)->Dictionary:
	if not gear_reserves.has(item_id) or destination=="backpack":return _move_plan(item_id,destination,index)
	var base:=catalog_id(item_id)
	if not owns(base):return {}
	destination=_destination_for(base,destination)
	if not _accepts(base,destination):return {}
	var where:=location(base)
	var draft:Dictionary={}
	if where==destination and _slot_index(base,where)==index:
		if not legal_loadout():return {}
		draft={"body":body.duplicate(),"horse_gear":horse_gear.duplicate(),"backpack":backpack.duplicate(),"accessories":accessories.duplicate(),"torch_reserve":torch_reserve}
	else:draft=_move_plan(base,destination,index)
	if not draft.is_empty():draft.copy_swap=item_id
	return draft

func can_move_to(item_id:String,destination:String,index:int=-1)->bool:
	return not _copy_move_plan(item_id,destination,index).is_empty()

func move_to(item_id:String,destination:String,index:int=-1)->bool:
	var draft:=_copy_move_plan(item_id,destination,index)
	if draft.is_empty(): return false
	capture_worn_dyes()
	remember_item_dye(item_id)
	if draft.has("copy_swap"):
		var alias:String=draft.copy_swap
		var base:=catalog_id(alias)
		var replacement:Dictionary=gear_reserves[alias]
		gear_reserves[alias]={"condition":condition_of(base),"lantern_enabled":lantern_enabled if base=="lantern" else true}
		set_condition(base,float(replacement.condition),false)
		if base=="lantern":lantern_enabled=bool(replacement.lantern_enabled)
		if base=="censer":_swap_censer_charges(base,alias)
		swap_item_dyes(base,alias)
	body.assign(draft.body)
	horse_gear.assign(draft.horse_gear)
	backpack.assign(draft.backpack)
	accessories.assign(draft.accessories)
	torch_reserve=draft.torch_reserve
	sync_worn_dyes()
	changed.emit()
	return true

func can_move(item_id:String,destination:String)->bool:
	if location(item_id)==destination: return false
	var index:=_first_free(destination) if destination in ["backpack","accessories"] else -1
	return can_move_to(item_id,destination,index)

func move(item_id:String,destination:String)->bool:
	if location(item_id)==destination: return false
	var index:=_first_free(destination) if destination in ["backpack","accessories"] else -1
	return move_to(item_id,destination,index)


# The backpack click follows the same legal move/swap transaction as drag.
# No silent stowing of an unrelated hand item just to make a loadout legal.
func quick_equip(item_id:String)->bool:
	if location(item_id)!="backpack":return false
	var base:=catalog_id(item_id)
	# If a physical reserve's canonical copy is already worn, exchange
	# their exact condition/identity in that same slot, not a second hand.
	if gear_reserves.has(item_id):
		var current:=location(base)
		if current!="" and current!="backpack":
			return move_to(item_id,current,_slot_index(base,current))
	if base in HORSE_ITEMS:return move(item_id,str(ITEMS[base].slot))
	var wear_slot:=_wear_slot(base)
	if wear_slot in HEAD_LAYERS:
		var slot:=column_drop_slot(base,"head")
		return not slot.is_empty() and move(item_id,slot)
	if wear_slot in BODY_LAYERS:
		var slot:=column_drop_slot(base,"body")
		return not slot.is_empty() and move(item_id,slot)
	if base in THROWABLES or str(ITEMS.get(base,{}).get("slot",""))=="accessories":
		return move(item_id,"accessories")
	if base not in HANDS:return false
	var preferred:="left_arm" if base in SHIELDS+HAND_LIGHTS else "right_arm"
	var alternate:="right_arm" if preferred=="left_arm" else "left_arm"
	var sides:=[preferred,alternate]
	# Replace weapons, shields and hand lights in the hand where they
	# actually reside, including intentionally mirrored player loadouts.
	var group:Array=WEAPON_HANDS if base in WEAPON_HANDS else (SHIELDS if base in SHIELDS else (HAND_LIGHTS if base in HAND_LIGHTS else []))
	var choices:Array[String]=[]
	for side:String in sides:
		if body[side] in group:choices.append(side)
	for side:String in sides:
		if body[side].is_empty() and side not in choices:choices.append(side)
	# The back pole is a legal lantern placement and preserves an already
	# occupied sword and shield pair instead of needlessly replacing one.
	if base=="lantern":choices.append("accessories")
	for side:String in sides:
		if side not in choices:choices.append(side)
	for choice:String in choices:
		if move(item_id,choice):return true
	return false


func save_loadout(index:int)->bool:
	return Loadouts.capture(self,index)

func can_apply_loadout(index:int)->bool:
	return not Loadouts.plan(self,index).is_empty()

func apply_loadout(index:int,notify:=true)->bool:
	return Loadouts.apply(self,index,notify)

func restore_loadouts(raw:Variant)->void:
	loadouts=Loadouts.restore(self,raw)
