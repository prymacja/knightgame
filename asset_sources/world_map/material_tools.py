"""Asset-production prototype: deterministic native-pixel compositing of editable terrain.
Requires Python 3, numpy, Pillow. No Godot integration or static-map dependency.
"""
from pathlib import Path
import argparse, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parent
MATERIALS=['cobble_road','dirt_path','grass','forest_floor','barren_soil','wheatfield','rocky_terrain','river','lake']
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],dtype=np.float32)/16
PITCH=32

def h2(x,y,seed):
    # World-coordinate hash, independent of chunk order and pan/zoom.
    x=np.asarray(x,dtype=np.int64);y=np.asarray(y,dtype=np.int64)
    n=((x*374761393)^(y*668265263)^(seed*1442695041)) & 0xFFFFFFFF
    n=((n^(n>>13))*1274126177)&0xFFFFFFFF
    return (n^(n>>16))&0xFFFFFFFF

def smooth(a):
    t=np.clip(a,0,1);return t*t*(3-2*t)

def noise(X,Y,spacing,seed):
    x=X/spacing;y=Y/spacing
    i=np.floor(x).astype('int64');j=np.floor(y).astype('int64')
    u=smooth(x-i);v=smooth(y-j)
    z=[h2(i+dx,j+dy,seed).astype(np.float32)/4294967295.0 for dx,dy in [(0,0),(1,0),(0,1),(1,1)]]
    return (z[0]*(1-u)+z[1]*u)*(1-v)+(z[2]*(1-u)+z[3]*u)*v

def field(tex,X,Y,seed):
    # Stochastic overlap of four world-anchored patch samples. No repeated
    # per-cell border. Inspired by texture synthesis, not a Wang solver.
    size=tex.shape[0];assert size>=2*PITCH+2
    i=np.floor_divide(X,PITCH);j=np.floor_divide(Y,PITCH)
    u=smooth(np.mod(X,PITCH)/PITCH);v=smooth(np.mod(Y,PITCH)/PITCH)
    out=np.zeros((*X.shape,3),dtype=np.float32); total=np.zeros(X.shape,dtype=np.float32)
    for dx,dy,w in [(0,0,(1-u)*(1-v)),(1,0,u*(1-v)),(0,1,(1-u)*v),(1,1,u*v)]:
        ix=i+dx;iy=j+dy
        r=h2(ix,iy,seed)
        span=size-2*PITCH
        cx=PITCH+(r%span).astype(np.int64)
        cy=PITCH+((r>>11)%span).astype(np.int64)
        sx=cx+X-ix*PITCH;sy=cy+Y-iy*PITCH
        w=np.asarray(w**3,dtype=np.float32)
        out+=tex[sy,sx]*w[...,None];total+=w
    out/=total[...,None]
    # Gentle macro variation, world-anchored; 4-value RGB steps avoid smooth gradients.
    modulation=(noise(X,Y,83,seed+941)-.5)*7.0
    return np.clip(np.round((out+modulation[...,None])/3)*3,0,255).astype('uint8')

def spline(points,closed=False,steps=12):
    p=np.asarray(points,dtype=np.float32);n=len(p)
    if n<2:raise ValueError('At least two control points required')
    sample=[]
    for i in range(n if closed else n-1):
        get=lambda k:p[k%n] if closed else p[min(n-1,max(0,k))]
        a,b,c,d=get(i-1),get(i),get(i+1),get(i+2)
        for t in np.arange(steps,dtype=np.float32)/steps:
            sample.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t))
    sample.append(sample[0] if closed else p[-1])
    return np.asarray(sample)

def distance(X,Y,points,closed=False):
    poly=spline(points,closed)
    d2=np.full(X.shape,np.inf,dtype=np.float32)
    inside=np.zeros(X.shape,dtype=bool)
    # Exact distance to the sampled curve, not a cell mask. Global
    # sample coordinates give identical results in overlapping chunks.
    for a,b in zip(poly[:-1],poly[1:]):
        dx,dy=b-a;den=max(float(dx*dx+dy*dy),1e-9)
        t=np.clip(((X-a[0])*dx+(Y-a[1])*dy)/den,0,1)
        np.minimum(d2,(X-a[0]-t*dx)**2+(Y-a[1]-t*dy)**2,out=d2)
        if closed and abs(dy)>1e-8:
            crosses=((a[1]>Y)!=(b[1]>Y)) & (X < a[0]+(Y-a[1])*dx/dy)
            inside^=crosses
    d=np.sqrt(d2)
    return np.where(inside,d,-d) if closed else d

def band_alpha(signed,halfwidth,X,Y):
    # 5 discrete alpha steps, sparse ordered dither in the boundary.
    # This preserves hard native texels, not a blurred antialiased edge.
    alpha=smooth((signed+halfwidth)/(2*halfwidth))
    v=alpha*4
    q=np.floor(v)
    return np.clip((q+((v-q)>BAYER[Y%4,X%4]))/4,0,1)

def blend(a,b,weight):
    return np.clip(np.round(a*(1-weight[...,None])+b*weight[...,None]),0,255).astype('uint8')

