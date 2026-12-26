"""Small original native botanical props for unmanicured village verges.

Editable geometry in metres: individual stems, folded leaves and fronds are
projected directly at the game's 24px/m, 30-degree orthographic camera.
No intermediate upscaling, anti-aliasing or texture pasted from references.
The same individual polygons cast the grounded solar mask.
"""
from functools import lru_cache
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PITCH_X,PITCH_Y=24.,12.
VERTICAL=24.*math.sqrt(.75)
SOLAR=(.38/(.72*math.sqrt(.75)),-.58*.5/(.72*math.sqrt(.75)))
CATALOG=('Village_Nettles','Village_Broadleaf_Weeds','Village_Dry_Grass',
         'Village_Bramble','Village_Scraggy_Shrub','Village_Fern')
# Muted olive ramps drawn to match the standing combat trees' shaded foliage;
# pale/dry stems remain warm rather than luminous green.
RAMPS={
    'nettle':[(43,49,32),(55,64,39),(68,78,43),(83,91,51),(102,107,63)],
    'weed':[(48,53,33),(61,68,39),(75,81,46),(90,94,53),(110,111,67)],
    'grass':[(58,59,37),(77,77,44),(94,90,52),(116,107,65),(133,120,77)],
    'bramble':[(39,46,30),(51,59,35),(66,73,42),(79,87,49),(97,101,58)],
    'shrub':[(43,47,30),(57,63,38),(72,76,42),(89,92,49),(107,102,62)],
    'fern':[(44,51,31),(57,65,36),(74,80,42),(88,94,50),(103,107,59)]
}
def vec(x,y,z):return np.array((x,y,z),float)
def horiz(a):return vec(math.cos(a),math.sin(a),0)
def project(p):return (p[0]*PITCH_X,-p[1]*PITCH_Y-p[2]*VERTICAL)
def depth(p):return -p[1]*math.sqrt(.75)+p[2]*.5

class Plant:
    def __init__(self,seed,kind):
        self.r=random.Random(seed);self.ramp=RAMPS[kind];self.faces=[];self.roots=[]
    def face(self,points,color):
        ps=np.asarray(points); self.faces.append((depth(ps.mean(axis=0)),ps,color))
    def root(self,p):
        self.roots.append(p)
    def stem(self,a,b,width=.023,shade=(74,68,42)):
        side=vec(width/2,0,0)
        self.face((a-side,a+side,b+side*.50,b-side*.50),shade)
        self.face((a,b,b),shade) # always retain the stem centerline at native pitch
    def leaf(self,base,a,length,width,rise,kind=1):
        # Midrib raised: unequal folded surfaces and toothed edge on nettles.
        d=horiz(a);side=horiz(a+math.pi/2)
        tip=base+d*length+vec(0,0,rise)
        rib=base+d*length*.46+vec(0,0,rise*.55+width*.24)
        l1=base+d*length*.30+side*width*.43+vec(0,0,rise*.30)
        r1=base+d*length*.34-side*width*.50+vec(0,0,rise*.34)
        l2=base+d*length*.73+side*width*.27+vec(0,0,rise*.75)
        r2=base+d*length*.69-side*width*.29+vec(0,0,rise*.70)
        # One directional facet catches sun on the north-west edge.
        light=int(np.dot(side,horiz(2.15))>0)
        base_tone=self.r.choice((1,2,2,3))
        if kind==2:
            inward=base+d*length*.51+side*width*.27+vec(0,0,rise*.51)
            inward2=base+d*length*.54-side*width*.24+vec(0,0,rise*.54)
            lp=(base,l1,inward,l2,tip,rib)
            rp=(base,rib,tip,r2,inward2,r1)
        else:
            lp=(base,l1,l2,tip,rib);rp=(base,rib,tip,r2,r1)
        self.face(lp,self.ramp[min(4,base_tone+light)])
        self.face(rp,self.ramp[max(0,base_tone-(1-light))])
    def herb(self,root,height,spread,angle,leaves,style):
        self.root(root);past=root
        stemdir=horiz(angle)
        for i in range(1,leaves+1):
            t=i/leaves
            node=root+stemdir*spread*t*t+vec(0,0,height*t)
            self.stem(past,node,.029 if style=='nettle' else .023)
            for sign in (-1,1):
                a=angle+sign*(math.pi*.55+self.r.uniform(-.6,.6))+i*.83
                length=(.09+.13*(1-t*.58))*self.r.uniform(.78,1.3)
                width=length*(.70 if style=='nettle' else .84)
                self.leaf(node,a,length,width,self.r.uniform(-.035,.04),2 if style=='nettle' else 1)
            past=node
        self.leaf(past,angle,.115,.065,.037)
    def grass(self,root,n):
        self.root(root)
        for i in range(n):
            angle=self.r.uniform(0,math.tau);d=horiz(angle);side=horiz(angle+math.pi/2)
            h=self.r.uniform(.17,.43);spread=self.r.uniform(.09,.24);w=self.r.uniform(.021,.043)
            a=root+horiz(angle)*self.r.uniform(0,.045)
            b=a+d*spread*.30+vec(0,0,h*.68);c=a+d*spread+vec(0,0,h)
            col=self.ramp[self.r.randrange(1,5)]
            self.face((a-side*w*.5,a+side*w*.5,b+side*w*.40,c,b-side*w*.40),col)
    def bramble(self,root,h,n,spread,woody=False):
        self.root(root)
        for i in range(n):
            a=self.r.uniform(0,math.tau)
            d=horiz(a);tip=root+d*self.r.uniform(spread*.5,spread)+vec(0,0,h*self.r.uniform(.50,1))
            elbow=root+d*spread*.36+vec(0,0,(tip[2]-root[2])*.78)
            self.stem(root,elbow,.048 if woody else .029,(69,64,43))
            self.stem(elbow,tip,.036 if woody else .023,(83,73,44))
            # Leaf clusters, not circular blobs.
            for j in range(2 if woody else 3):
                t=.23+j*(.68/(2 if woody else 3))
                p=elbow*(1-t)+tip*t
                for shift in (-1.24,0.,1.24):
                    ll=self.r.uniform(.12,.22) if woody else self.r.uniform(.10,.18)
                    self.leaf(p,a+shift+self.r.uniform(-.32,.32),ll,ll*self.r.uniform(.52,.83),self.r.uniform(-.05,.05),2)
    def fern(self,root,n):
        self.root(root)
        for i in range(n):
            a=i*math.tau/n+self.r.uniform(-.28,.28);d=horiz(a)
            length=self.r.uniform(.29,.50);height=self.r.uniform(.19,.42);past=root
            for j in range(1,7):
                t=j/6
                node=root+d*(length*t)+vec(0,0,height*math.sin(t*math.pi*.78))
                self.stem(past,node,.022,(83,86,47))
                if j<6:
                    for side in (-1,1):
                        l=.12*(math.sin(t*math.pi)*.63+.34)
                        self.leaf(node,a+side*1.14,l,l*.38,.015,1)
                else:self.leaf(node,a,.064,.035,.01)
                past=node

@lru_cache(maxsize=6)
def plant(key):
    if key=='Village_Nettles':
        p=Plant(612,'nettle')
        for x,y,h,s,a in [(-.12,.05,.50,.10,2.1),(.04,.04,.65,.14,.95),(.17,-.07,.42,.13,-.45),(-.07,-.10,.36,.13,3.8)]:
            p.herb(vec(x,y,0),h,s,a,4,'nettle')
    elif key=='Village_Broadleaf_Weeds':
        p=Plant(123,'weed')
        for x,y,h,s,a in [(-.16,.03,.24,.15,2.5),(.05,.07,.39,.08,1.4),(.16,-.05,.27,.15,-.6),(-.02,-.10,.22,.11,4.7)]:
            p.herb(vec(x,y,0),h,s,a,3,'weed')
    elif key=='Village_Dry_Grass':
        p=Plant(231,'grass')
        for x,y,n in [(-.22,.04,7),(-.03,.01,11),(.14,-.07,8)]:p.grass(vec(x,y,0),n)
    elif key=='Village_Bramble':
        p=Plant(418,'bramble')
        p.bramble(vec(-.13,.02,0),.44,6,.35);p.bramble(vec(.16,-.04,0),.35,5,.25)
    elif key=='Village_Scraggy_Shrub':
        p=Plant(521,'shrub')
        p.bramble(vec(-.08,.04,0),.87,8,.38,True);p.bramble(vec(.12,-.09,0),.64,4,.27,True)
    elif key=='Village_Fern':
        p=Plant(723,'fern');p.fern(vec(0,0,0),7)
    else:raise KeyError(key)
    return p

def _raster(key,shadow_vector=None):
    p=plant(key);faces=[]
    for _,world,col in sorted(p.faces,key=lambda row:row[0]):
        if shadow_vector is None:
            pts=[project(v) for v in world]
        else:
            # First put each real point onto the ground plane along the
            # shared solar ray, then project from the camera's angle.
            pts=[(v[0]*PITCH_X+shadow_vector[0]*v[2]*VERTICAL,
                  -v[1]*PITCH_Y+shadow_vector[1]*v[2]*VERTICAL) for v in world]
        faces.append(([(round(x),round(y)) for x,y in pts],col))
    coords=[p for pts,_ in faces for p in pts]+[(0,0)]
    lo=(min(v[0] for v in coords)-2,min(v[1] for v in coords)-2)
    hi=(max(v[0] for v in coords)+3,max(v[1] for v in coords)+3)
    im=Image.new('RGBA' if shadow_vector is None else 'L',(hi[0]-lo[0],hi[1]-lo[1]))
    draw=ImageDraw.Draw(im)
    for pts,col in faces:
        xy=[(x-lo[0],y-lo[1]) for x,y in pts]
        fill=(*col,255) if shadow_vector is None else 255
        if len(set(xy))<=2:draw.line(xy,fill=fill,width=1)
        else:draw.polygon(xy,fill=fill)
    return im,[-lo[0],-lo[1]]

@lru_cache(maxsize=6)
def bounds_native(key):
    xyz=np.concatenate([points for _,points,_ in plant(key).faces])
    return (math.floor(min(xyz[:,0])*PITCH_X),math.floor(-max(xyz[:,1])*PITCH_Y),
            math.ceil(max(xyz[:,0])*PITCH_X),math.ceil(-min(xyz[:,1])*PITCH_Y))

@lru_cache(maxsize=6)
def pose(key):
    raw,a=_raster(key);box=raw.getbbox();crop=raw.crop(box)
    # Native anchor is fixed to ground (not apparent bottom of overhanging
    # foliage); same geometry is used for shadows and footprint.
    anchor=[a[0]-box[0],a[1]-box[1]]
    b=bounds_native(key);p=plant(key)
    z=max(float(points[:,2].max()) for _,points,_ in p.faces)
    md={'source':'asset_sources/settlements/runtime_maps/village_foliage.py','source_rect':[0,0,crop.width,crop.height],
        'native_anchor':a,'rotation_deg':0,'directions':1,'heading':0,'px_per_m':24,'elevation_deg':30,
        'metric_bounds':[[b[0]/24,-b[3]/12,0],[b[2]/24,-b[1]/12,z]],'sort_y_offset_native':0}
    return crop,anchor,md

@lru_cache(maxsize=64)
def shadow(key,solar=SOLAR,feather=True):
    mask,anchor=_raster(key,solar)
    if feather:mask=mask.filter(ImageFilter.GaussianBlur(.52))
    return mask,anchor
