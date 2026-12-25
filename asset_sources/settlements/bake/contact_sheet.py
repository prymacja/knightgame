"""Generate native-size overview or 8-heading contact sheets (not runtime)."""
from pathlib import Path
import argparse, json, math
from PIL import Image,ImageDraw,ImageFont
BASE=Path(__file__).resolve().parent
def load(path):
    meta=json.loads(path.read_text())
    atlas=Image.open(path.parent/meta['pigment']).convert('RGBA')
    def item(h):
        f=next(f for f in meta['frames'] if f['heading']==h)
        x,y,w,ht=f['rect']
        return atlas.crop((x,y,x+w,y+ht)),f['anchor']
    return meta,item
def main():
    a=argparse.ArgumentParser()
    a.add_argument('--sprites',type=Path,default=BASE/'sprites');a.add_argument('--out',type=Path,required=True)
    a.add_argument('--kit');a.add_argument('--asset');a.add_argument('--headings',default='SE,S,SW')
    a.add_argument('--cols',type=int,default=3);a.add_argument('--zoom',type=int,default=1)
    cfg=a.parse_args();headings=cfg.headings.split(',')
    all_rows=[]
    for f in sorted(cfg.sprites.glob('*.json')):
        m,item=load(f)
        if cfg.kit and not m['source'].startswith(cfg.kit+'/'):continue
        if cfg.asset and cfg.asset.lower() not in f.stem.lower():continue
        all_rows.append((m['collection'],[(h,*item(h)) for h in headings]))
    if not all_rows:raise RuntimeError('No matching sprites')
    # Each asset's frames share one physical ground anchor and slot pitch;
    # frame crops never get resized or vertically center-aligned.
    col=max(max(s[1].width for s in r) for _,r in all_rows)+20
    above=max(max(a[1] for _,i,a in r) for _,r in all_rows)
    below=max(max(i.height-a[1] for _,i,a in r) for _,r in all_rows)
    rowh=above+below+43
    blockw=col*len(headings)+12
    W=cfg.cols*blockw
    H=math.ceil(len(all_rows)/cfg.cols)*rowh
    out=Image.new('RGB',(W,H),(47,50,40));d=ImageDraw.Draw(out)
    for n,(name,r) in enumerate(all_rows):
        x0=n%cfg.cols*blockw;y0=n//cfg.cols*rowh
        label=name.replace('_',' ')
        d.text((x0+8,y0+5),label,fill=(193,185,158))
        for j,(h,im,anchor) in enumerate(r):
            ax=x0+j*col+col//2;ay=y0+above+25
            d.line((ax-5,ay,ax+5,ay),fill=(83,82,62))
            out.paste(im,(ax-anchor[0],ay-anchor[1]),im)
            d.text((x0+j*col+8,y0+rowh-13),h,fill=(170,159,137))
    if cfg.zoom>1:out=out.resize((W*cfg.zoom,H*cfg.zoom),Image.Resampling.NEAREST)
    cfg.out.parent.mkdir(parents=True,exist_ok=True);out.save(cfg.out)
if __name__=='__main__':main()
