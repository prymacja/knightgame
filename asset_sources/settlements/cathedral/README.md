# Gothic cathedral — metric source architecture

One complete editable exterior model, conceived as the principal church of a small late-medieval diocesan town. It is an original design, not a reconstruction of Notre-Dame or an attempt to compress a full-sized metropolitan cathedral. The westwork, nave, projecting transepts, clerestory, choir and polygonal ambulatory make a Latin-cross plan. The twin belfries rise to about 28 metres; the entrance doors, stairs, masonry courses and neighbouring standees are all human-scale.

| Collection | Width × depth × height (m) | Purpose |
|---|---:|---|
| `Cathedral_Gothic` | 24.800 × 48.340 × 28.292 | Landmark for a market town's church close, with three great west portals, two transept portals and a six-sided east end |

## Editing and bake convention

Open `Gothic Cathedral.blend`. The only **asset-marked** collection is the cathedral; the source scene additionally contains the neutral studio ground, four independent 1.75 m people, light and camera. Append just the collection (or instance it in an assembled scene). No offset or scaling is required: +Z up, -Y frontage and origin centered on its complete ground footprint, accurately grounded at Z=0. Roof, masonry, recessed aperture panels, window tracery, statue groups, louvres, buttresses, towers, slates and crosses are separate native, editable meshes. All materials are original generated procedural surfaces, no linked external assets or textures. There is no modeled interior or accessible tower staircase; later game interactions can use a separate interior.

The great west front faces -Y in game-local coordinates; the source geometry retains wall and stair projections, and the final footprint includes the outer buttress feet. At the project's current provisional 24 native texels/metre calibration a full cathedral sprite is necessarily large; keep the shared scale rather than shrinking it to a house-sized icon. The scene's sunlight is a study fixture, not baked material: use the common directional sprite baker's own lighting, orthographic elevation and pivot.

The architectural review was refined after first renders: shortened west nave construction so it never clips the inner belfry lancets, verified the corner windows with actual geometry rays, curved the flying-buttress intrados and matched the external pier height to the arch coping, and moved the transept windows clear of lower aisle roofs and horizontal string courses. The review camera uses actual geometry bounds for full views and separate orthographic details of the west façade and transept.

Regenerate deterministically with Blender 4.3+:
```sh
blender -b -t 2 --python build.py
blender -b -t 2 --python build.py -- --render-dir /tmp/cathedral-review
blender -b -t 2 "Gothic Cathedral.blend" --python validate.py
```

The audit checks measured geometry and transform identity, exact dimensions, local material assignments and dependencies, ground pivot, scale figures, required Gothic feature groups and 48 geometric rays through the corrected four west-tower lancets, plus door/rose aperture rays. The review renders are scratch output, not game art.

## Historical and visual references

The model is an invented northern-European cathedral whose proportions suit a small fictional town, informed by 13th–15th-century Gothic architecture. Visual references were studied directly, especially photos of Paris's Notre-Dame south elevation, western façade and eastern arcs, and Bourges's polygonal chevet. No source photographs or copyrighted model data are included.

- [Notre-Dame de Paris — Plans and elevations](https://www.notredamedeparis.fr/en/understand/architecture/plans/): the French Gothic Latin-cross plan, contrasting main and transept elevations.
- [Notre-Dame de Paris — The western façade](https://www.notredamedeparis.fr/en/understand/architecture/the-western-facade/): two square towers, three pointed portals, a rose, sculptural gallery, balustrades, measured horizontal and vertical subdivisions. The model's gallery is a reduced original seven-niche composition at a different scale.
- [Notre-Dame de Paris — Exterior architecture](https://www.notredamedeparis.fr/en/understand/architecture/exterior-architecture/) and [Saint Stephen portal](https://www.notredamedeparis.fr/en/understand/architecture/the-saint-stephen-portal/): nave roof levels, crossing and high windows, flying arches, spouts, transept rose and buttress pinnacles.
- [Cathédrale de Chartres — The 13th-century cathedral](https://www.cathedrale-chartres.org/en/cathedrale/monument/architecture/the-13th-century-cathedral/) and [monument guide](https://www.cathedrale-chartres.org/en/visite/discover/the-cathedral/): the relation between buttresses and high clerestory openings, paired lancets with a foiled upper motif, stone support structure, stained glass and rose windows.
- [Centre des monuments nationaux — Bourges Cathedral](https://www.bourges-cathedrale.fr/en/discover/bourges-cathedral): the semicircular east termination, stone buttress piers, lower ambulatory and richly carved architecture. Bourges actually has no transept; only the east-end vocabulary is used here.
- [English Heritage — Medieval architecture](https://www.english-heritage.org.uk/learn/story-of-england/medieval/architecture/), [Thetford Priory](https://www.english-heritage.org.uk/visit/places/thetford-priory/history/description/) and [St Davids Cathedral history](https://www.stdavidscathedral.org.uk/history-cathedral): provincial scale, twin-tower ecclesiastical frontages and historic Gothic additions rather than Victorian revival embellishment.

These sources are references for structural language and form, not exact design templates. The slate relief is intentional and color/material fidelity remains subject to the later common native-pixel bake.
