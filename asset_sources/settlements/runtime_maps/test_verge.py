"""Weathered verge: deterministic native road ownership and unchanged cores."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pixel_town_preview'))
from paving import paving
from compose import draw_texture_period
from verge import road_verge

size=(317,229);origin=(107,93);earth=draw_texture_period('packed_earth',6.,origin,size);grass=draw_texture_period('village_grass',6.,origin,size)
cob=Image.new('L',size);sett=Image.new('L',size);ImageDraw.Draw(cob).polygon([(13,55),(235,55),(260,110),(235,150),(13,160)],fill=255);ImageDraw.Draw(sett).rectangle((130,8,189,205),fill=255)
a=np.array(road_verge(earth,grass,origin,cob,sett,strip_height=37));b=np.array(road_verge(earth,grass,origin,cob,sett,strip_height=91));assert np.array_equal(a,b),'strip seam / phase shift'
c=np.asarray(cob)>0;s=np.asarray(sett)>0;u=c|s;d=distance_transform_edt(u)-distance_transform_edt(~u)
raw=np.array(Image.composite(paving('setts',origin,size),paving('cobbles',origin,size),sett));base=np.array(earth)
assert np.array_equal(a[d>=12],raw[d>=12]),'intact road cores or inner material seam changed'
assert np.array_equal(a[d<=-12],base[d<=-12]),'weathering exceeds narrow verge'
inside=(d>0)&(d<9);outside=(d<0)&(d>-8)
removed=np.any(a!=raw,axis=2)&inside;loose=np.any(a!=base,axis=2)&outside
assert removed.sum()>inside.sum()*.18 and loose.sum()>outside.sum()*.07,'verge not visibly weathered'
protected=Image.new('L',size);ImageDraw.Draw(protected).rectangle((13,80,30,110),fill=255)
p=np.asarray(protected)>0;finished=np.array(road_verge(earth,grass,origin,cob,sett,protected=protected))
assert np.array_equal(finished[p&u],raw[p&u]),'protected doorstep paving lost native stones'
print('Protected frontage threshold exact; weathered native paving: no strip seam, exact intact paving cores, exact untouched outside, ragged changes inside/outside contour:',int(removed.sum()),int(loose.sum()),'texels.')
