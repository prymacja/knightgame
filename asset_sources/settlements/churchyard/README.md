# Churchyard and civic furnishings

Five independently editable original Blender collections: empty timber gallows,
empty wooden stocks, old arched stone grave, stone-cross burial, timber-cross
burial. Scale is 1 metre per unit; native camera uses 24 pixels/m horizontally,
12 pixels/m ground-depth and 30° elevation. All eight true directional poses
share the same native pivot, material response and Vermis finish. These are
static background objects; they implement no functional punishment mechanic.

Rebuild from repository root:

```sh
blender -b -t 2 -P asset_sources/settlements/churchyard/build.py
blender -b -t 2 -P asset_sources/settlements/churchyard/bake.py
python - <<'PY'
import json
from pathlib import Path
out=Path('abbey4/art/settlements/churchyard')
r=[]
for p in sorted(out.glob('*.json')):
    md=json.loads(p.read_text())
    for f in md['frames']:
        r.append(dict(collection=md['collection'],library=md['source'],rotation_deg=f['rotation_deg'],size=f['rect'][2:],anchor=f['anchor']))
Path('/tmp/churchyard-requests.json').write_text(json.dumps(r))
PY
blender -b -t 2 -P asset_sources/settlements/pixel_town_preview/project_shadows.py -- --request /tmp/churchyard-requests.json --out /tmp/churchyard-shadow
python asset_sources/settlements/churchyard/pack_shadows.py /tmp/churchyard-shadow
```

The runtime-map compiler instantiates the gallows and stocks on the lawn
southwest of the castle forecourt. The three full-mound grave forms are
interspersed among the two smaller [weathered markers](../rural_furnishings/README.md)
in 50 irregular sites (22 west, 28 east) within the existing cathedral close
walls, without blocking the thoroughfares. The shared editor catalogue directly uses the new
directional atlas regions (no general atlas-page repack). Physical projected
shadows are unioned exactly once, in the same shader-independent native
ground pipeline as the other town furnishings. The village is unchanged.
