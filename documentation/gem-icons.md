# Lapidary inventory art

The approved V2 gem shortlist, excluding Magnet and the five existing icons (Amber, Amethyst, Diamond, Emerald, Ruby), yields 22 new native 32 x 32 RGBA inventory drawings. The 46 prior atlas entries and their raw RGBA digests remain identical. Every new icon is independently painted on the same integer texel grid, with transparent padding; no photos are copied into assets. The game samples the shared atlas using nearest filtering. `asset_sources/item_icons/gem_art.py` contains the authored shapes and ramps; run `asset_sources/item_icons/bake.py` with Pillow to reproduce. See [final contact sheet](gem-icons-contact.png).

The designs use the appearance descriptions and linked historical illustrations/specimen references in the [Gemcyclopedia](https://github.com/prymacja/gemcyclopedia), plus examination of actual rock and crystal imagery, notably [University of Minnesota hematite](https://commonminerals.esci.umn.edu/minerals-h-s/hematite), [Smithsonian pyrite collection](https://www.si.edu/object/pyrite%3Anmnhmineralsciences_1085282), [prismatic golden topaz](https://www.fabreminerals.com/LargePhoto.php?FILE=XM2180NHB.jpg) and [hexagonal sapphire](https://www.mineralauctions.com/items/sapphire-67228). These references guided the interpretation; the icons are original art, not traced or rasterized reference photographs.

| Specimen | Distinct appearance |
|---|---|
| Agate | Dark cross-section with concentric ivory bands, subtle waxy rim. |
| Bezoar | Rounded vermilion-brown dusty concretion. |
| Chalazia | Pale hail-shaped opaque pebble. |
| Coral | Natural branching red marine growth, matte. |
| Emery | Rough iron-gray abrasive with ochre inclusions. |
| Eumetis | Dark flint with conchoidal chipped fracture ridges. |
| Fire Stones | Two separate warm-toned unlit stones, medieval bestiary interpretation. |
| Hematite Stone | Specular dark iron facets crossed by branching rust-red vein networks. |
| Heliotrope Stone | Elongated dark green chipped slab, irregular red inclusions and restrained waxy rim reflection. |
| Jasper | Roof-tile red historical subtype with darker veins, distinguished from Heliotrope. |
| Nusae | Milky off-white stone with rust-red wandering streaks. |
| Onyx | Black translucent cabochon and pale band near its base. |
| Pontica | Sea-blue translucent chipped crystal with red inclusions, historical analogue. |
| Pyrites | Brassy metallic cubic cluster with sharp reflected edges. |
| Sapphire | Deep azure faceted crystal with crisp glints and a clouded internal plane. |
| Sarcophagus | Rough Assos-like stone fragment, with natural cleavage and dusty inclusions. |
| Sard | Deep red-brown translucent stone with restrained polished edges. |
| Sardonyx | Clearly separate red, white and black bands on rounded stone. |
| Sideritis | Irregular iron-like nugget with metallic reflected planes. |
| Thirsitis | Short irregular coral-like red fragment, not a second branching Coral sprite. |
| Topaz | Golden prismatic crystal with sharp bright refracted edges. |
| Turquoise | Historical Turquesia depiction: pale yellow/cream milky veins, rather than modern blue-green turquoise. |

The new materials are registered as inert stackable specimens in EQ and debug item spawning. This pass does not alter natural drop probabilities or implement any speculative powers/socketing, status, or consumable effects. The 27 approved stones can be previewed, saved and restored together. `tools/gem_icons_test.gd` audits real inventory slots and save round-trip. `tools/item_icons_test.gd` verifies native atlas source hashes, padding and material-appropriate highlights.

Lesser-known specimens now use explicit Stone suffixes in item labels (including Bezoar Stone and Pyrite Stone). All original material and save IDs remain unchanged; Fire Stones and familiar jewels retain their previous labels. The refreshed contact sheet reflects the actual EQ names.
