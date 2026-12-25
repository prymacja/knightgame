"""Castle-specific native-pixel prefinish for the common settlement palette.

Large masonry can read as a high-resolution miniature when every mortar seam
and fine photometric material variation has equal emphasis. Here a small
material-constrained neighborhood quiets shallow detail, while the actual
large stone, arch, beam, crenellation and shade edges remain sharp. Large
stain clusters and vertically drawn water weathering carry texture instead of
a new outline, tiny independent noise or lower-resolution sprite upscale.
"""
import numpy as np

LUMA=np.array([.2126,.7152,.0722])

def box_mean(values,radius):
    p=np.pad(values,((radius,radius),(radius,radius)),mode='edge')
    a=np.pad(p,((1,0),(1,0))).cumsum(0).cumsum(1)
    w=2*radius+1
    return (a[w:,w:]-a[:-w,w:]-a[w:,:-w]+a[:-w,:-w])/(w*w)

def value_noise(shape,seed,sx,sy):
    """Continuous multi-texel clusters, not independent per-pixel RNG."""
    h,w=shape
    rng=np.random.default_rng(seed)
    grid=rng.uniform(-1,1,(int(np.ceil(h/sy))+2,int(np.ceil(w/sx))+2))
    x=np.arange(w)/sx;y=np.arange(h)/sy
    xi=np.floor(x).astype(int);yi=np.floor(y).astype(int)
    tx=x-xi;ty=y-yi
    tx=tx*tx*(3-2*tx);ty=ty*ty*(3-2*ty)
    a=grid[yi[:,None],xi[None,:]];b=grid[yi[:,None],xi[None,:]+1]
    c=grid[yi[:,None]+1,xi[None,:]];d=grid[yi[:,None]+1,xi[None,:]+1]
    return (a+(b-a)*tx[None,:])*(1-ty[:,None])+(c+(d-c)*tx[None,:])*ty[:,None]

def prefinish(color,material):
    """Only alter pigment RGB. Material responses and coverage remain exact."""
    orig=color[:,:,:3].astype(float)
    lum=orig@LUMA
    mask=color[:,:,3]!=0
    stone=(material[:,:,0]==12)&mask
    wood=(material[:,:,0]==7)&(material[:,:,1]==37)&mask
    kind=stone|wood
    filtered=lum.copy()
    for mat in (stone,wood):
        # Averaging only the same registered material and emphasizing sharp
        # contrast differences retains defensive stone mouldings and openings.
        med=box_mean(lum*mat,1)/np.maximum(box_mean(mat.astype(float),1),1e-4)
        broad=box_mean(lum*mat,2)/np.maximum(box_mean(mat.astype(float),2),1e-4)
        local=.60*med+.40*broad
        diff=lum-local
        blend=.45*np.clip((36-np.abs(diff))/28,0.12,1)
        filtered[mat]=(lum-blend*diff)[mat]
    shape=lum.shape
    grain=value_noise(shape,4317,19,14)*4.5+value_noise(shape,993,7,5)*2+value_noise(shape,811,4,36)*4.5
    grain+=np.minimum(value_noise(shape,41,32,28)+.1,0)*3.5
    filtered[stone]+=grain[stone]
    filtered[wood]+=((value_noise(shape,581,3,21)*3)+(value_noise(shape,388,26,13)*2.5))[wood]
    filtered[kind]=58+(filtered[kind]-58)*1.04
    # Keep minor physical stone hue variation, but merge isolated pixels of
    # cool/warm pigment into broad coherent slate or limestone color fields.
    chroma=orig-lum[:,:,None];ch=chroma.copy()
    weight=box_mean(stone.astype(float),3)
    for i in range(3):
        local=box_mean(chroma[:,:,i]*stone,3)/np.maximum(weight,1e-4)
        diff=chroma[:,:,i]-local
        blend=.72*np.clip((18-np.abs(diff))/14,0.15,1)
        ch[:,:,i][stone]=(chroma[:,:,i]-blend*diff)[stone]
    result=color.copy()
    result[:,:,:3]=np.clip(ch+filtered[:,:,None],0,255).astype(np.uint8)
    result[~mask]=0
    return result
