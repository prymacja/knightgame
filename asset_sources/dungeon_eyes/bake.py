"""One registered native texel per visible eye of each approved wolf/rat pose.

Never modifies the existing sprite pages. Category 2 is the real eye region
from the original mesh raster, including every authored action.
"""
from pathlib import Path
import json,re
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[2]
art=root/'abbey4'/'art'
output={}
for family in ('wolf','giant_rat'):
    palette=np.asarray(Image.open(art/(family+'_turn_palette.png')).convert('RGBA'))
    pigment=np.asarray(Image.open(art/(family+'_turn.png')).convert('RGBA'))
    meta=(art/(family+'_turn.tres')).read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',meta)]
    records=[]
    for x,y,w,h in boxes:
        tag=palette[y:y+h,x:x+w]
        eye=(tag[:,:,0]==2)&(tag[:,:,3]>0)
        coords=set(map(tuple,np.argwhere(eye)))
        clusters=[]
        while coords:
            first=min(coords); coords.remove(first);group=[first];stack=[first]
            while stack:
                a,b=stack.pop()
                for dy in (-1,0,1):
                    for dx in (-1,0,1):
                        q=(a+dy,b+dx)
                        if q in coords:
                            coords.remove(q);group.append(q);stack.append(q)
            clusters.append(group)
        points=[]
        # More than two connected patches can occur in an authored
        # antialiased edge/gleam; retain the two principal anatomical eyes.
        for group in sorted(clusters,key=lambda g:(-len(g),min(g)))[:2]:
            center=np.mean(group,axis=0)
            q=min(group,key=lambda q:(float(np.linalg.norm(np.array(q)-center)),-int(pigment[y+q[0],x+q[1],:3].sum()),q))
            assert pigment[y+q[0],x+q[1],3]>0
            points.extend([int(q[1]),int(q[0])])
        assert len(points)<=4
        records.append(points)
    output[family]=records
    print(family,len(records),'poses;',sum(len(p)//2 for p in records),'registered eye pixels')
(art/'dungeon_eye_points.json').write_text(json.dumps(output,separators=(',',':'))+'\n')
