# International Heraldry research report

## Purpose and conclusion

The [International Heraldry & Heralds](https://www.internationalheraldry.com/) site is a useful illustrated introduction to heraldic vocabulary and composition. It is particularly helpful for distinguishing a field division, a geometric ordinary, a charge, and the ornaments of a full achievement. It is a modern secondary reference containing material from many periods and jurisdictions. It should guide the editor's vocabulary and research leads, while a dated armorial or object record should support each item marked historically attested.

For **Lord’s Will**, begin with simple, high-contrast field designs and a small set of recognizable charges. Keep a historically curated mode separate from a free fantasy mode. The game’s [aesthetic guide](../documentation/aesthetics.md) calls for low-resolution silhouettes, restrained values, worn surfaces and readable forms. Those choices can be applied to historically informed designs without treating the site's polished illustrations as in-game textures.

## What the site looks like

The [home page](https://www.internationalheraldry.com/) has a fixed-width, pale page centered between black margins on a desktop display. A tall, mostly white header holds a centered serif title and small gray heraldic icons. A narrow charcoal navigation strip uses compact uppercase labels. Below it, small social buttons sit above a long, text-heavy illustrated reference. The opening paragraphs use small sans-serif type, with a red-and-gold shield beside the text and elaborate color achievements on the right. The arms of Luxembourg show a central shield, crowned lion supporters, a crown and a red mantle lined with an ermine-like pattern. The Canadian achievement below illustrates how much ornament can surround a shield. See the [Luxembourg illustration](https://www.internationalheraldry.com/pics/luxemburg.jpg) and [Canadian illustration](https://www.internationalheraldry.com/pics/canada_02.jpg).

The home page is a single long lesson with jump links. Its sections cover shields and lozenges, tinctures, field divisions, ordinaries, charges, blazon, helms and crests, mottoes, supporters, hatchments, marshalling, cadency and related subjects. The top navigation also opens separate [national practice](https://www.internationalheraldry.com/national.htm), [examples](https://www.internationalheraldry.com/examples.htm), [books](https://www.internationalheraldry.com/books.htm) and [FAQ](https://www.internationalheraldry.com/faqs.htm) pages.

The examples page uses columns of small, black-outlined shield illustrations with captions and blazons. Its first row makes differences visible at a glance. The [John de Vaux example](https://www.internationalheraldry.com/pics/vaux.gif) is a red-and-white checkerboard. [John de Warenne](https://www.internationalheraldry.com/pics/warenne.gif) uses a gold-and-blue checkerboard. The [John de Beauchamp example](https://www.internationalheraldry.com/pics/beauchamp_02.gif) shows repeated blue-and-white fur shapes. The gallery groups further examples under fesses, pales, chevrons, bends, crosses, lions, bordures and quartered arms. The examples are useful visual teaching aids; their image credits often identify modern illustrators.

## Findings and applications

| Topic | What the reference illustrates | Application in the game |
| --- | --- | --- |
| Shield | The escutcheon is the shield. Lozenges and other display shapes vary by context. [Shield and lozenge](https://www.internationalheraldry.com/#shield) | Store the outline separately from the design. Reuse a house design on a shield, hanging banner and seal. Treat each display shape as a presentation option. |
| Tinctures | Or and Argent are metals. Gules, Azure, Vert, Sable and Purpure are commonly listed colors. Ermine and vair are furs. The [tincture section](https://www.internationalheraldry.com/#tincture) also shows black-and-white hatching and discusses exceptions to the rule of tincture. | Store semantic names, then map them to distinct render palettes. Use bone and ochre for metals, muted red and blue-green for colors, with a light/dark separation test at gameplay scale. Give fur its own repeat pattern. |
| Field | Per pale, per fess, per bend and quarterly divide the field. Barry, paly, bendy and chequy describe repeated patterns. The site also shows wavy, indented and embattled lines. [Field divisions](https://www.internationalheraldry.com/#divisions) | Represent a field as division, tinctures and line style. Use vector clipping for the preview and generate simple pixel masks for game assets. A first pass can support straight lines and add variants later. |
| Ordinaries | A fess crosses horizontally, a pale vertically, a bend diagonally and a chevron rises to a point. Cross, saltire and bordure are other prominent forms. [Ordinaries](https://www.internationalheraldry.com/#ordinaries) | Render these as geometry above the field. Distinguish a single fess from alternating stripes, and two bars from a field divided into four bands. |
| Charges | Lions and eagles feature prominently, alongside boars, stags, birds, plants, towers and other objects. A beast's pose is part of the description. [Charges](https://www.internationalheraldry.com/#charges) | Index species and posture independently. Start with a rampant lion, displayed eagle, stag, boar, rose, fleur-de-lis and tower. Use large silhouettes with clear negative spaces. Add fantasy creatures in a separately tagged collection. |
| Blazon | The field is described first, followed by divisions, ordinaries and charges. Counterchanged elements reverse the field tinctures across a division. Shield shape and artistic treatment can vary. [Blazon](https://www.internationalheraldry.com/#blazon) | Generate a readable description from structured data. Generate an original design from the same data. The game can reuse the description in a house record or codex entry. |
| Achievement | A crest sits above the helm, often on a torse. Mantling, coronets, supporters and mottoes have distinct roles and vary across traditions. [Helms and crests](https://www.internationalheraldry.com/#helms), [mottoes](https://www.internationalheraldry.com/#mottoes), [supporters](https://www.internationalheraldry.com/#supporters) | Model the shield and external ornaments separately. Reserve elaborate achievements for important institutions or narrative figures. Let a painted shield or pennon carry just the core design. |
| Relationships | Marshalling combines arms, and cadency can distinguish related bearers. Canting arms make a visual pun on a name. [Marshalling](https://www.internationalheraldry.com/#marshalling), [differencing](https://www.internationalheraldry.com/#differencing), [canting](https://www.internationalheraldry.com/#canting) | Save a parent house ID and explicit changes for branches. Offer a small label or another mark as a selectable convention. Use paired fields for alliances when the story justifies them. Name-based charges can help generate memorable fictional houses. |

### Three useful composition studies

1. **Simple field**. The gallery's de Vaux checkerboard demonstrates how a repeating field can identify arms without any animal charge. Build it from alternating cells clipped to the shield. At small scale, reduce the number of cells to avoid flicker.
2. **Ordinary plus charge**. The gallery includes Walter de Coleville with a gold field and red fess, and examples with charges on or beside ordinaries. Begin with a broad horizontal band and reserve room above and below for distinct figures. The result can remain recognizable on a knight's small equipment texture. [Gallery](https://www.internationalheraldry.com/examples.htm)
3. **Full achievement**. The Luxembourg image shows how external supporters and a mantle frame a smaller shield. The game can use this degree of ornament on a ceremonial wall or in the codex while retaining only the shield design on the playable character. [Home page](https://www.internationalheraldry.com/)

## Historical scope and evidence

The reference itself spans medieval through modern examples. It includes present-day state and institutional arms, discussion of modern grants, and attributed arms assigned to figures who lived before heraldry. A modern illustration of an older blazon can be useful evidence for a design's interpretation, but the illustration's exact shape, shading and pose may be modern. The site's account of early heraldic origins and its broad regional classifications should be treated as starting points for research.

The distinction matters for the requested medieval catalog. A charge such as a lion or fleur-de-lis has many historical examples. A particular fantasy rendition of a dragon, a mechanically repeated layout, or a modern logo is a separate claim. Record the date and region of the evidence, the source item and its shelfmark or object number, the specific posture or arrangement, and whether an illustrator reconstructed missing details. Mark an invented variation as fantasy even when its component shapes have precedents.

The site's [attributed arms discussion](https://www.internationalheraldry.com/#attributed) notes that medieval writers assigned arms to earlier figures and legendary characters. Such examples can document medieval imagination without proving that the named figure actually bore the arms. The [national practice page](https://www.internationalheraldry.com/national.htm) also shows why rules should be scoped by place and time. For example, it describes a difference between the customary position of English and Scottish mottoes. Avoid treating one region's convention as universal.

The tincture rule is best implemented as a warning with context. The site describes the usual contrast between metals and colors and discusses exceptions involving divided fields, furs and the arms of Jerusalem. A single foreground/background test cannot decide every case. A design for a fictional realm can intentionally depart from the convention, and an attested exception should retain its provenance.

For a stronger primary-source trail, the [British Library catalogue entry for the Dering Roll](https://searcharchives.bl.uk/catalog/032-002170730) identifies Add Roll 77720, dated about 1270–1280. It describes 324 painted shields in 54 rows of six, predominantly associated with knights of Kent and Sussex, with the final group from northern France and the Low Countries. The [Library’s overview](https://support.bl.uk/Page/The-Dering-Roll) explains its importance. These records establish the roll's context. Individual designs still need an identified shield or a reliable edition before entering a verified catalog.

The site's images have mixed credits, including Wikipedia and named illustrators who supplied permission. Linking to examples does not grant permission to copy those images into the game. Use original artwork or independently licensed assets, retaining attribution and license records. The website's [bibliography](https://www.internationalheraldry.com/#bibliography) provides further leads, including published armorials and heraldic reference works.

## Suggested data and workflow

### Separate design data from rendering

Store a design as structured data with a field, optional ordinaries, charges and their arrangements, plus optional achievement ornaments. Keep a stable design ID, a deterministic generation seed and a palette ID. Store the generated blazon alongside the editable data or regenerate it when the design changes. The same record can drive the browser editor and a later Godot import.

For each historical catalog entry, record its display name, category, dates, region, citation URL, evidence type, confidence and artwork ID. Include notes on what the source actually supports. Keep the historical evidence independent of the SVG artwork license. If the evidence is only a seal or uncolored engraving, mark the tinctures unknown unless another source establishes them.

### Implement in stages

1. **Historical selection.** Offer a compact set of fields, ordinaries and charges with source links. Let the user filter by period and region. Place a single principal charge by default and supply a small set of deliberate arrangements.
2. **Readable variation.** Use two or three tinctures and a seeded palette. Check contrast and silhouette at the native texture size. Warn about color-on-color or metal-on-metal where the rule applies, while allowing documented exceptions and explicit overrides.
3. **Game integration.** Export a structured design and a transparent shield or banner image. Keep the source vector or generator parameters editable. Convert into the game's pixel grid with nearest-neighbor sampling and inspect the result at normal camera distance. The [asset pipeline](../documentation/asset-pipeline.md) calls for registered material data when an asset needs a lighting response.
4. **Narrative use.** Assign stable arms to houses and institutions. Derive branch variants deliberately, store their lineage and expose a concise blazon in the codex. Give the shield a simple silhouette in play and allow more detail in large illustrations.
5. **Fantasy expansion.** Add supernatural charges, unusual tinctures and nonhistorical arrangements in an explicitly labeled collection. Avoid assigning fixed universal meanings to animals or colors. Give fictional associations to the setting and record them as such.

## Verification checklist

- Check a few generated designs against cited historical examples before labeling them authentic.
- Confirm that a repeated field, a band and a divided field produce different structured descriptions.
- Inspect the charge and field at actual gameplay size under the game's lighting and degradation effects.
- Keep provenance for every historical claim and a separate license record for every artwork asset.
- Test that a saved design reloads deterministically and that branch variants preserve their parent relationship.
