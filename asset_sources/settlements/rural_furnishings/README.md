# Low wattle fence and weathered grave markers

Original editable Blender geometry at the settlement metre scale. The low
wattle panel is 2.14 m wide including the end posts (nominal 2 m post-center
spacing), approximately 0.83 m tall and 0.26 m deep. Seven irregular courses
of hazel rods interweave on alternate sides of nine rough stakes. Place it in
runs or turn panels at a corner; each of its eight true rotations has an
independently registered native footprint and physical solar shadow. In the
Village level editor, search **Low wicker fence** under **Fences and walls**.
The authored Village layout is not automatically fenced off.

Two smaller slanting/chipped stone marker designs supplement the earlier
mounded graves, representing old crowded burials whose raised turf is no
longer distinct. The resulting 50 memorials occupy interrupted clusters on
both cathedral lawns without covering the boundary-wall breaks, neighboring
objects or any street. All three source collections retain 24 native texels/m,
30° elevation, and the shared Vermis clustered palette/weathering treatment.
Their pigment and material alpha are identical; no floating alpha fragments.

Reproduce from repository root (Blender 4.3+, Pillow, NumPy):

```sh
blender -b -t 2 -P asset_sources/settlements/rural_furnishings/build.py
blender -b -t 2 -P asset_sources/settlements/rural_furnishings/bake.py
python - <<'PY'
import json
from pathlib import Path
out=Path('abbey4/art/settlements/rural_furnishings')
req=[]
for p in sorted(out.glob('*.json')):
    md=json.loads(p.read_text())
    for f in md['frames']:
        req.append(dict(collection=md['collection'],library=md['source'],rotation_deg=f['rotation_deg'],size=f['rect'][2:],anchor=f['anchor']))
Path('/tmp/rural-furnishing-requests.json').write_text(json.dumps(req))
PY
blender -b -t 2 -P asset_sources/settlements/pixel_town_preview/project_shadows.py -- --request /tmp/rural-furnishing-requests.json --out /tmp/rural-furnishing-shadow
python asset_sources/settlements/rural_furnishings/pack_shadows.py /tmp/rural-furnishing-shadow
```

Regenerate the Town runtime map and shared editor catalogue using the
[compiler guide](../runtime_maps/README.md), then run its validations plus
`python asset_sources/settlements/runtime_maps/test_rural_furnishings.py`.
The shared editor references the new native physical source atlas regions
directly; Village default ground and object records are unchanged.
