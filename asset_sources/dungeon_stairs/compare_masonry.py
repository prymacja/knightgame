"""Audit unchanged native masonry pixels in two graphical preview sets.

Usage: python compare_masonry.py before_directory after_directory
Input directories contain the PNGs and gate-region witnesses emitted by
stone_stairways_test.gd with --preview. A two-native-pixel guard includes
both the legacy gate stroke and new stone arch silhouette.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

def main(before, after):
    checked=0
    mismatched=0
    for floor in (1,4,7,10):
        label=f"floor-{floor}"
        witness=f"{label}-gate-regions.txt"
        left=(before/witness).read_bytes()
        right=(after/witness).read_bytes()
        if left!=right:
            raise ValueError(f"{label} gate regions changed")
        regions=[tuple(map(int,line.split())) for line in left.decode().splitlines()]
        for channel in ("pigment","material"):
            name=f"{label}-masonry-{channel}.png"
            old=np.asarray(Image.open(before/name).convert("RGBA"))
            new=np.asarray(Image.open(after/name).convert("RGBA"))
            if old.shape!=new.shape:
                raise ValueError(f"{label} {channel} atlas dimensions changed")
            mask=np.ones(old.shape[:2],dtype=bool)
            for x,y,w,h in regions:
                mask[max(0,y-2):y+h+2,max(0,x-2):x+w+2]=False
            dif=np.any(old!=new,axis=2)
            bad=int(np.count_nonzero(dif & mask))
            count=int(np.count_nonzero(mask))
            print(f"{label} {channel}: {bad}/{count} unrelated differences")
            mismatched+=bad
            checked+=count
    print(f"Compared {checked:,} unchanged-region native texels, {mismatched:,} differences")
    return int(mismatched!=0)

if __name__=="__main__":
    if len(sys.argv)!=3:
        raise SystemExit(__doc__)
    raise SystemExit(main(Path(sys.argv[1]),Path(sys.argv[2])))
