"""Actual directional civic and graveyard furnishings, no independent resampling."""
import json
from pathlib import Path
from functools import lru_cache
from PIL import Image
OUT=Path(__file__).resolve().parents[3]/'abbey4/art/settlements/churchyard'
KEYS=('Town_Gallows','Town_Wooden_Stocks','Town_Grave_Arched','Town_Grave_Stone_Cross','Town_Grave_Wood_Cross')
@lru_cache(maxsize=5)
def metadata(key):
    return json.loads((OUT/(key+'.json')).read_text())
def pose(key,rot):
    md=metadata(key);f=next(f for f in md['frames'] if f["rotation_deg"]%360==rot%360)
    x,y,w,h=f['rect']
    return Image.open(OUT/md['pigment']).convert('RGBA').crop((x,y,x+w,y+h)),f['anchor'],md
def shadow(key,rot):
    f=next(f for f in metadata(key)['frames'] if f["rotation_deg"]%360==rot%360)
    q=f['shadow'];x,y,w,h=q['rect']
    return Image.open(OUT/q['file']).convert('L').crop((x,y,x+w,y+h)),q['anchor']
def sites():
    """Grass just west of castle avenue and narrow graveyard strips either
    side of the cathedral. Leave gates and cemetery wall breaks clear."""
    from village_plan import row
    out=[row(KEYS[0],-35.85,42.1,0,'prop','town_gallows'),row(KEYS[1],-35.7,39.0,0,'prop','town_stocks')]
    for side,x,rot,ys in [('west',10.58,270,[5,7.8,13,15.8,21,24,27,30,37,40,43]),('east',38.36,270,[4.7,7.2,9.5,13.3,15.6,21.2,24,26.8,29.4,32,37.2,43.6])]:
        for i,y in enumerate(ys):
            key=KEYS[2+(i*2+(side=='east'))%3]
            out.append(row(key,x+(.09 if i%3==1 else -.07 if i%3==2 else 0),y,rot,'prop',f'town_grave_{side}_{i+1:02}'))
    return out
