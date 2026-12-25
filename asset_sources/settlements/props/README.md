# Settlement props — editable Blender library

The 18 props in `Settlement Props.blend` are original human-scale source models for the late-medieval north and central European town and village kit. This is the **3D source pass**, not a change to the live game or a pixel-art atlas. The supplied materials are procedural, editable Blender materials with muted earth, ochre, slate, timber and iron variants suitable for a later native-pixel bake. All geometry is sculpted/modelled here; no external image textures or downloaded models are used.

## Collection library

* Water: open recessed masonry well, shingled timber windlass well, rural sweep/lever well, hewn livestock trough, stave bucket, open water barrel.
* Trade: lidded barrel, peg-framed cloth awning, produce counter with woven baskets.
* Streets: wooden wayfinding post (unlettered), hitch rail, modest medieval stone cross, simple oak bench.
* Boundaries and farmyard: woven hazel fence and pegged gate, low rubble wall and matching corner, rack of split firewood.

Append or drag an asset-marked `Prop_…` collection by name. `manifest.json` records the readable names, actual source bounds/dimensions, object counts, categories and referenced historical resources. Every collection has local XY footprint centre at `(0,0)`, lowest point at grade `z=0`, +Z up and a nominal entrance/front direction of −Y. Collection instance offsets remain zero. One Blender unit equals one metre. The overview in the source file is made exclusively from collection instances; it can be deleted without changing the source collections. The neutral 1.75 m mannequin is solely a scale guide. Meshes, curves, materials, bevel modifiers and the drawing mechanisms are all independently editable.

The masonry wells are not painted discs masquerading as holes: concentric courses and inner shaft walls enclose a recessed water surface. The source models contain the visible above-grade portion, rather than a many-metre underground shaft incompatible with a ground-pivot sprite. The rope and bucket placement, windlass and counterweighted sweep are interpretations of historical evidence for drawing mechanisms, not exact reconstructions of a specific excavated superstructure. The crossroads sign is deliberately blank and plain; a later baked town sign can add a locally styled pictogram. The stone Latin cross is a modest wayside/market interpretation of medieval cross forms, not a reconstruction of Binham's lost cross-head.

## Rebuild and review

From the asset folder (Blender 4.3+):

```sh
blender -b --python build.py -- --output-dir .
blender -b -t 4 --python build.py -- --output-dir . --preview-dir /tmp/settlement-props-preview --preview-engine CYCLES --preview-size 1450
blender -b 'Settlement Props.blend' --python audit.py
```

The two actual orthographic gallery renders show front and rear three-quarter geometry beside the same 1.75 m scale dummy. They are QA images, not sprites. For the later bake use a fixed camera based on the game's native projection, retain shared pixel pitch and local ground pivot, capture pigment and surface/material passes together, and test overlap against the player's native sprite. Reuse these exact material families across connected prop variants. Do not copy preview lighting or caption geometry into the game.

## Research

These are historical source references for construction and silhouette, not redistributed art. Period emphasis is the 14th–15th century, with comparable late-medieval/early Tudor evidence where specifically identified.

- [University of Wrocław: Baltic and Sudeten-Carpathian urban water supply, 13th–16th centuries](https://wratislavia.antiqua.uwr.edu.pl/wp-content/uploads/sites/573/2025/02/Water-supply-and-waste-disposal-in-cities-of-the-Baltic-and-Sudeten-Carpathians-zones-in-the-13th%E2%80%9316th-centuries.-Summary.pdf): rubble, cut masonry, timber and brick well linings; reconstruction of wellhead crane/pulley is interpretive because excavations do not preserve full superstructures.
- [The Power of Urban Water: Medieval and Post-Medieval Urban Water Supply and Sanitation](https://kh.aquaenergyexpo.com/wp-content/uploads/2023/01/The-Power-of-Urban-Water-1.pdf): illustrated construction of lever and windlass-operated wells.
- [London Museum: bucket](https://www.londonmuseum.org.uk/collections/v/object-408284/bucket/): thirteen tapered staves, hoops, wooden base; recovered from a medieval well. [York Archaeological Trust: Medieval Finds from York](https://www.collections.yorkarchaeologicaltrust.co.uk/files/original/74504/GB2837-PUB-AY-17-15-Medieval-Finds-from-York_P-Ottaway-N-Rogers.pdf): actual wooden buckets and iron fittings from medieval wells.
- [Weald & Downland Living Museum: Bayleaf farmstead booklet](https://www.wealddown.co.uk/wp-content/uploads/2020/12/The-Bayleaf-Medieval-Farmstead-booklet.pdf): farmstead yard, animal water, hearth wood storage, woven hazel and cleft-timber hurdles. Bayleaf's house is 15th-century, some replica farmyard context is early Tudor.
- [Middelaldercentret: Sundkøbing](https://www.middelaldercentret.dk/sundkoebing?lang=en): reconstructed fifteenth-century Danish market town with open stalls, shops and workshops.
- [English Heritage: Binham Market Cross](https://www.english-heritage.org.uk/visit/places/binham-market-cross/history/): raised stone crosses as public settlement landmarks and procession stations; this asset's head is a restrained design extrapolation, not the destroyed historical head.
