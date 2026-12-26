"""Pack exact original source mesh shadows in per-asset native atlases."""
import json,sys
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'abbey4/art/settlements/rural_furnishings'
S=Path(sys.argv[1])
idx=json.loads((S/'shadows.json').read_text())
for path in OUT.glob('*.json'):
    md=json.loads(path.read_text());key=md['collection'];masks=[]
    for f in md['frames']:
        q=idx[f"{key}:{f['rotation_deg']%360}"]
        assert q['source_sha256']==md['source_sha256']
        masks.append((Image.open(S/q['file']).convert('L'),q['anchor']))
    w=max(im.width for im,a in masks)+2;h=max(im.height for im,a in masks)+2
    canvas=Image.new('L',(4*w,2*h));filename=key+'_shadow.png'
    for i,(im,anchor) in enumerate(masks):
        x=i%4*w+1;y=i//4*h+1;canvas.paste(im,(x,y))
        md['frames'][i]['shadow']={'file':filename,'rect':[x,y,im.width,im.height],'anchor':anchor}
    canvas.save(OUT/filename,optimize=True)
    path.write_text(json.dumps(md,indent=2)+'\n')
