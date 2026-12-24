"""Preserve approved native pigment/material outside the revised wing geometry.

Render BOTH the old baseline and the new morph on one GPU. Compare each
frame on its original integer ground pivot, not the differently packed
atlas page. Copy approved reference pixels only where the two same-GPU
renders agree, with matching coverage; fully flared keyframes preserve
all approved source pigment/material because the open geometry is unchanged.
This prevents renderer-rounding differences from recoloring the dragon's
heads, carapace, legs or unchanged attack. Requires NumPy and Pillow.

Usage: python preserve_amphisbaena_pixels.py APPROVED_STEM BASELINE_STEM REVISED_STEM
Each stem has .png, _spec.png and .tres files. Only revised PNGs are updated.
"""
from pathlib import Path
import re,sys
import numpy as np
from PIL import Image

CELL=128
PIVOT=(64,78)
DIRECTIONS=16

def load(stem):
    p=Path(stem);s=p.with_suffix('.tres').read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',s)]
    anchors=np.array(list(map(float,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',s)[1].split(', '))),int).reshape(-1,2)
    pages=[np.array(Image.open(str(p)+suffix+'.png').convert('RGBA')) for suffix in ['', '_spec']]
    assert len(boxes)==len(anchors)==92*DIRECTIONS
    return pages,boxes,anchors

def align(data,i):
    pages,boxes,anchors=data
    x,y,w,h=boxes[i];ax,ay=anchors[i];gx=PIVOT[0]-ax;gy=PIVOT[1]-ay
    assert 0<=gx<=CELL-w and 0<=gy<=CELL-h
    layers=np.zeros((2,CELL,CELL,4),np.uint8)
    for layer,page in zip(layers,pages):layer[gy:gy+h,gx:gx+w]=page[y:y+h,x:x+w]
    assert np.array_equal(layers[0,:,:,3],layers[1,:,:,3])
    return layers

approved,baseline,revised=map(load,sys.argv[1:4])
kept=changed=fully_open=0
for k,(x,y,w,h) in enumerate(revised[1]):
    old,before,after=[align(set_,k) for set_ in [approved,baseline,revised]]
    same=((before==after).all(axis=(0,3)) & (old[:,:, :,3]==after[:,:,:,3]).all(axis=0))
    # Full flare is exactly the original mesh/pose. No change other than
    # GPU rounding is permitted in those frames. Assert shape identity.
    attack=k//DIRECTIONS-60
    if 11<=attack<=15:
        assert np.array_equal(before[0,:,:,3],after[0,:,:,3]),('open geometry changed',k)
        same=(old[:,:,:,3]==after[:,:,:,3]).all(axis=0)
        fully_open+=1
    same &= after[0,:,:,3]>0
    kept+=int(same.sum());changed+=int(np.count_nonzero(after[0,:,:,3])-same.sum())
    after[:,same]=old[:,same]
    ax,ay=revised[2][k];gx=PIVOT[0]-ax;gy=PIVOT[1]-ay
    for layer,page in zip(after,revised[0]):page[y:y+h,x:x+w]=layer[gy:gy+h,gx:gx+w]
for suffix,page in zip(['','_spec'],revised[0]):Image.fromarray(page,'RGBA').save(sys.argv[3]+suffix+'.png')
print(f'Preserved {kept:,} approved opaque texels; {changed:,} revised texels; {fully_open} fully flared directional cells.')
