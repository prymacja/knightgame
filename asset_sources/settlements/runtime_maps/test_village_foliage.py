"""Audit geometry, registration, native silhouette and deterministic art."""
import argparse
from pathlib import Path
import numpy as np
from scipy.ndimage import label
from PIL import Image,ImageDraw
from combat_scenery import CombatScenery
import village_foliage as f

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args()
    art=CombatScenery();checks=0
    def check(value,msg):
        nonlocal checks
        checks+=1
        assert value,msg
    base=Image.open(art.art/'settlements'/'village'/'ground_0_0.png').convert('RGBA')
    # Unobstructed repeat of the actual rural ground, for isolated visual audit.
    sample=base.crop((5,5,85,80))
    canvas=Image.new('RGBA',(240,150));draw=ImageDraw.Draw(canvas)
    for i,k in enumerate(f.CATALOG):
        image,a,md=art.pose(k,0)
        alpha=np.array(image)[:,:,3]
        check(art.owns(k),k+' registered')
        check(image.getbbox()==(0,0,image.width,image.height),k+' tightly cropped')
        check(set(np.unique(alpha))=={0,255},k+' exact hard native alpha')
        check(label(alpha>0,np.ones((3,3)))[1]==1,k+' no detached islands')
        check(.25<=md['metric_bounds'][1][2]<=1.0,k+' proper human-scale height')
        check(md['px_per_m']==24 and md['elevation_deg']==30,k+' native perspective')
        check(all(isinstance(v,int) for v in a),k+' integer anchor')
        check(art.collisions(k,.234,-2.678)==[],k+' decorative nonblocking')
        for rot in range(0,360,45):
            im,anchor,_=art.pose(k,rot)
            check(im.tobytes()==image.tobytes() and a==anchor,k+' no fabricated rotations')
        for solar in (f.SOLAR,(-.63,.88)):
            sh,sa=art.shadow(k,solar=solar,feather=False)
            soft,sfa=art.shadow(k,solar=solar,feather=True)
            check(sa==sfa and soft.size==sh.size,k+' shadow anchored through feather')
            check(set(np.unique(np.asarray(sh)))=={0,255},k+' physical raw coverage')
            for root in f.plant(k).roots:
                x,y=f.project(root)
                xy=(round(x)+sa[0],round(y)+sa[1])
                check(sh.getpixel(xy)==255,k+' true stem root ground contact')
                px=(round(x)+a[0],round(y)+a[1])
                check(image.getpixel(px)[3]==255,k+' visible root registered')
        b=f.bounds_native(k)
        fp=art.footprint(k,.234,-2.678)
        native=[(round(x*24),round(-y*12)) for x,y in fp]
        check((min(x for x,y in native),min(y for x,y in native),max(x for x,y in native),max(y for x,y in native))==(round(.234*24)+b[0],round(2.678*12)+b[1],round(.234*24)+b[2],round(2.678*12)+b[3]),k+' exact off-grid footprint')
        x,y=i%3*80,i//3*75
        canvas.alpha_composite(sample,(x,y));p=(x+40,y+40)
        sh,sa=art.shadow(k);tint=Image.new('RGBA',sh.size,(0,0,0,0));tint.putalpha(sh.point(lambda v:round(.29*v)))
        canvas.alpha_composite(tint,(p[0]-sa[0],p[1]-sa[1]));canvas.alpha_composite(image,(p[0]-a[0],p[1]-a[1]))
        draw.text((x+3,y+58),k.removeprefix('Village_').replace('_',' '),fill=(217,209,175,255))
    if args.preview:canvas.resize((960,600),Image.Resampling.NEAREST).save(args.preview)
    print(f'Village foliage: {len(f.CATALOG)} assets, {checks} checks, zero failures')
if __name__=='__main__':main()
