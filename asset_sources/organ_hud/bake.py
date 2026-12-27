#!/usr/bin/env python3
"""Native hand-painted organ HUD anatomy and registered hard-pixel pump cells."""
from pathlib import Path
from PIL import Image,ImageDraw
BASE=Path(__file__).resolve().parents[2]/"abbey4/art/organ_hud"
BASE.mkdir(parents=True,exist_ok=True)
SIZE=32
def canvas():
    im=Image.new("RGBA",(SIZE,SIZE));return im,ImageDraw.Draw(im)
def heart():
    image,d=canvas()
    ink,shadow,deep,mid,light,high=("#3d1818","#572120","#77302b","#9d3b31","#bb5040","#ce7256")
    # Anatomy: aortic arch and branches, atria, pulmonary trunk, two
    # ventricular masses and coronary branches. No blue vessel pigment.
    d.polygon([(14,11),(13,7),(14,4),(17,3),(21,4),(23,7),(23,10),(20,10),(20,7),(18,6),(17,7),(17,11)],fill=shadow)
    d.line([(14,8),(14,6),(16,4),(20,4),(22,6),(22,9)],fill=mid)
    d.line([(17,4),(17,2),(18,2),(18,4)],fill=mid);d.line([(20,4),(21,2),(22,2),(21,5)],fill=light)
    d.polygon([(8,12),(8,7),(9,6),(11,6),(11,9),(13,11)],fill=deep);d.line([(9,7),(9,11)],fill=light)
    d.polygon([(16,10),(17,8),(20,8),(22,10),(25,10),(27,12),(27,14),(22,15),(20,12),(18,12)],fill=deep)
    d.line([(17,10),(19,9),(21,10),(22,11),(25,11)],fill=high)
    d.polygon([(9,10),(13,9),(16,11),(20,10),(24,11),(27,15),(27,19),(25,24),(23,28),(21,30),(18,28),(13,25),(9,23),(7,20),(6,16),(7,13)], fill=ink)
    d.polygon([(10,11),(13,10),(16,12),(20,11),(24,12),(26,15),(26,20),(24,24),(22,28),(21,29),(18,27),(13,24),(9,22),(8,19),(7,16),(8,13)],fill=deep)
    d.polygon([(9,12),(13,11),(16,13),(17,17),(16,21),(15,23),(12,23),(9,21),(8,17)],fill=mid)
    d.polygon([(18,13),(21,12),(24,13),(26,16),(25,21),(23,26),(21,28),(17,25),(16,23),(18,19)],fill=mid)
    d.polygon([(9,13),(12,12),(14,13),(15,16),(14,19),(11,20),(9,18)],fill=light)
    d.polygon([(19,15),(21,13),(24,15),(24,19),(22,23),(20,24),(18,21)],fill=light)
    d.line([(10,13),(12,12),(13,13)],fill=high);d.line([(21,14),(23,15),(23,17)],fill=high)
    d.line([(16,12),(16,14),(18,17),(17,21),(18,23),(20,25)],fill=shadow)
    d.line([(16,13),(17,15),(17,17),(16,19)],fill=high)
    d.line([(18,17),(20,18),(22,18),(24,20)],fill=deep)
    d.line([(17,20),(14,20),(12,22)],fill=deep);d.line([(15,16),(13,15),(12,16),(10,16)],fill=deep)
    for p in [(9,15),(10,18),(13,18),(12,21),(19,16),(20,20),(19,24),(22,25),(24,22),(11,22)]:d.point(p,fill=deep if sum(p)%3 else light)
    return image
def lungs():
    image,d=canvas()
    ink,deep,mid,lite,high,tube=("#392722","#5d3b33","#87594c","#ad7764","#c79b80","#c19d87")
    d.polygon([(14,3),(17,3),(17,11),(21,14),(20,17),(16,14),(15,14),(11,17),(10,15),(14,11)],fill=deep)
    d.line([(15,4),(15,11),(12,14)],fill=tube,width=2);d.line([(16,11),(19,13),(20,15)],fill=tube,width=2)
    for y in [5,7,9]:d.line([(14,y),(16,y)],fill=mid)
    # Right lower lobe broader; left has cardiac notch, not mirrored balloons.
    d.polygon([(12,7),(9,7),(6,10),(4,14),(3,20),(4,24),(7,27),(11,27),(14,25),(15,20),(14,16),(13,13),(13,9)],fill=ink)
    d.polygon([(20,7),(22,7),(26,11),(28,16),(29,21),(28,25),(25,27),(21,27),(18,25),(17,23),(18,19),(17,17),(18,13),(19,9)],fill=ink)
    d.polygon([(12,8),(9,8),(6,11),(5,15),(4,20),(5,24),(7,26),(11,26),(13,24),(14,20),(13,16),(12,12)],fill=deep)
    d.polygon([(20,8),(22,8),(25,11),(27,16),(28,21),(27,24),(25,26),(21,26),(19,24),(18,23),(19,19),(18,17),(19,13)],fill=deep)
    d.polygon([(10,9),(7,12),(5,16),(5,21),(7,25),(10,25),(12,23),(13,20),(12,16),(11,12)],fill=mid)
    d.polygon([(21,9),(24,11),(26,16),(27,20),(26,24),(24,25),(21,24),(20,22),(20,18),(19,16)],fill=mid)
    d.polygon([(9,10),(7,12),(6,15),(6,19),(8,20),(10,18),(11,15),(10,12)],fill=lite)
    d.polygon([(21,10),(23,11),(25,15),(25,18),(23,19),(21,17),(20,14)],fill=lite)
    d.line([(7,13),(8,11),(9,11)],fill=high);d.line([(21,11),(23,12),(23,14)],fill=high)
    d.line([(5,20),(8,20),(11,18),(13,17)],fill=deep);d.line([(19,20),(22,22),(26,23)],fill=deep)
    d.line([(13,15),(11,16),(9,16),(8,15)],fill=lite);d.line([(11,16),(10,19),(9,21)],fill=lite)
    d.line([(19,15),(21,16),(23,18)],fill=lite);d.line([(21,16),(22,14)],fill=lite);d.line([(21,17),(21,20),(22,21)],fill=lite)
    for p in [(6,17),(7,22),(8,24),(11,24),(11,14),(24,14),(23,20),(24,23),(25,24),(21,23),(26,19),(12,22)]:d.point(p,fill=lite if sum(p)%3 else deep)
    return image
def brain():
    image,d=canvas()
    ink,deep,mid,light,high,shade=("#4e3439","#785158","#a67478","#bf8d8d","#d5a5a0","#916266")
    # Lateral silhouette, continuous cortex: shallow rounded lobules,
    # no artificial partition or jagged cracks.
    d.polygon([(5,11),(6,8),(9,7),(11,5),(15,5),(17,4),(21,5),(24,7),(27,9),(29,13),(28,17),(29,19),(27,23),(24,25),(21,26),(20,28),(17,28),(16,25),(12,24),(8,23),(5,21),(3,17),(3,14)],fill=ink)
    d.polygon([(5,12),(7,9),(10,8),(12,6),(16,6),(18,5),(21,6),(24,8),(27,10),(28,13),(27,17),(28,19),(26,22),(23,24),(20,25),(19,27),(17,27),(17,24),(12,23),(8,22),(5,20),(4,17),(4,14)],fill=deep)
    d.polygon([(7,10),(10,9),(12,7),(16,7),(18,6),(21,7),(24,9),(27,12),(26,16),(27,19),(25,22),(22,24),(18,23),(12,22),(8,21),(6,19),(5,16)],fill=mid)
    for path in [
        [(7,12),(9,10),(11,11),(11,13),(9,14)],[(12,9),(14,8),(16,9),(16,11),(14,12)],
        [(18,8),(21,8),(23,10),(22,12),(20,12)],[(24,11),(26,12),(26,15),(24,16),(23,14)],
        [(7,15),(9,15),(11,17),(9,19),(7,18)],[(13,13),(16,13),(18,15),(17,17),(14,17),(12,15)],
        [(20,14),(22,15),(22,18),(20,19),(18,17)],[(11,19),(13,18),(16,19),(17,21),(14,22),(12,21)],
        [(23,18),(25,17),(26,20),(24,22),(22,21)],[(19,21),(21,20),(23,22),(21,24),(19,23)]
    ]:d.polygon(path,fill=light)
    for path in [[(8,12),(9,11)],[(13,9),(15,9)],[(18,8),(21,9)],[(14,14),(16,14)],[(7,16),(8,16)],[(20,15),(21,16)],[(12,19),(14,19)],[(24,18),(25,19)]]:d.line(path,fill=high)
    for p in [(9,13),(10,19),(12,12),(15,15),(16,20),(21,10),(19,18),(23,20),(24,15),(18,22),(8,20)]:d.point(p,fill=shade)
    d.line([(18,24),(18,26),(19,26)],fill=shade)
    return image
def register_volume(image,width,height):
    region=image.getbbox();src=image.crop(region)
    shifted=src.resize((src.width+width,src.height+height),Image.Resampling.NEAREST)
    result=Image.new("RGBA",image.size)
    result.alpha_composite(shifted,((region[0]+region[2]-shifted.width)//2,(region[1]+region[3]-shifted.height)//2))
    return result
def sheet(name,poses):
    atlas=Image.new("RGBA",(SIZE*len(poses),SIZE))
    for i,pose in enumerate(poses):atlas.alpha_composite(pose,(SIZE*i,0))
    atlas.save(BASE/f"{name}.png",optimize=True)
if __name__=="__main__":
    h=heart();l=lungs()
    sheet("heart",[h,register_volume(h,-1,-1),register_volume(h,-3,-2)])
    sheet("lungs",[register_volume(l,-3,-2),register_volume(l,-1,-1),l])
    sheet("brain",[brain()])
