"""Actual directional civic, graveyard and rural furnishings, never resampled."""
import json
from pathlib import Path
from functools import lru_cache
from PIL import Image
OUT=Path(__file__).resolve().parents[3]/'abbey4/art/settlements/churchyard'
RURAL=OUT.parent/'rural_furnishings'
GRAVES=('Town_Grave_Arched','Town_Grave_Stone_Cross','Town_Grave_Wood_Cross')
MARKERS=('Town_Grave_Marker_Slab','Town_Grave_Marker_Cross')
FENCE='Village_Wattle_Fence_Low'
KEYS=('Town_Gallows','Town_Wooden_Stocks')+GRAVES+MARKERS+(FENCE,)

def folder(key):
    return RURAL if key in MARKERS or key==FENCE else OUT

@lru_cache(maxsize=len(KEYS))
def metadata(key):
    return json.loads((folder(key)/(key+'.json')).read_text())
def pose(key,rot):
    md=metadata(key);f=next(f for f in md['frames'] if f["rotation_deg"]%360==rot%360)
    x,y,w,h=f['rect']
    return Image.open(folder(key)/md['pigment']).convert('RGBA').crop((x,y,x+w,y+h)),f['anchor'],md
def shadow(key,rot):
    f=next(f for f in metadata(key)['frames'] if f["rotation_deg"]%360==rot%360)
    q=f['shadow'];x,y,w,h=q['rect']
    return Image.open(folder(key)/q['file']).convert('L').crop((x,y,x+w,y+h)),q['anchor']

def sites():
    """Crowded, irregular medieval churchyard plots, with smaller weathered
    older markers between the newer mounds. Keep the original close wall
    breaks and access routes empty rather than extending graves into roads."""
    from village_plan import row
    out=[row(KEYS[0],-35.85,42.1,0,'prop','town_gallows'),row(KEYS[1],-35.7,39.0,0,'prop','town_stocks')]
    # Four interrupted grave clusters in the narrower west plot. Full-size
    # burials run along that strip while isolated headstones sit off-axis.
    west=[
        (10.87,5.25,270,0),(10.03,4.55,0,3),(10.05,6.1,180,4),(10.89,7.45,0,3),
        (10.47,13.2,270,1),(11.17,12.4,0,4),(10.1,15.2,0,3),(10.96,15.68,180,4),
        (10.92,21.18,270,0),(10.12,21.6,0,4),(10.75,24.08,270,2),(10.02,23.5,180,3),
        (10.38,27.17,270,1),(11.15,26.8,0,3),(10.82,30.4,270,0),(10.01,28.5,0,4),(10.07,31.25,180,3),
        (10.88,37.3,270,1),(10.02,37.65,0,3),(10.68,39.82,270,0),(10.91,42.6,270,2),
        (10.03,42.2,0,4),
    ]
    # The broader eastern plot has staggered clusters of east-west burials
    # and older loose stones. The linden's trunk is deliberately left free.
    east=[
        (37.85,4.9,0,1),(39.55,7.05,270,0),(37.1,7.05,180,3),(37.9,9.3,0,0),
        (39.65,11.63,270,2),(37.01,12.1,0,4),(38.2,14.42,0,1),(39.58,15.57,180,3),
        (39.67,4.65,0,3),(37.18,10.64,0,4),(38.25,11.12,180,3),
        (37.76,21.05,0,0),(39.49,23.5,270,1),(37.04,23.8,0,3),(37.76,25.92,0,2),
        (38.37,29.05,0,0),(39.56,30.83,270,1),(37.01,28.25,0,4),(38.1,23.1,180,4),
        (39.54,26.96,0,3),(39.69,21.05,180,4),(37.35,31.2,0,3),
        (37.87,36.72,0,1),(39.55,39.05,270,0),(37.01,38.85,0,4),(36.99,41.72,180,3),
        (37.83,43.02,0,2),(39.54,42.57,0,3),
    ]
    kinds=GRAVES+MARKERS
    for side,placements in (('west',west),('east',east)):
        for i,(x,y,rot,variant) in enumerate(placements):
            out.append(row(kinds[variant],x,y,rot,'prop',f'town_grave_{side}_{i+1:02}'))
    return out
