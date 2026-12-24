"""Lossless native-cell trim/pack for the snake bakes.
Keeps each original two-world-unit texel and its ground anchor unchanged.
Only transparent margins are reduced; material and palette stay registered.
"""
import json,math,re,struct,zlib,pathlib,sys
import numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[2]
ART=ROOT/'abbey4'/'art'
SRC=ROOT/'asset_sources'/'snakes'
KINDS=('giant_snake','two_legged_snake','winged_snake')
S=112;AX=56;AY=63;WIDTH=768;PAD=2

def read_png(path):
    b=path.read_bytes();w,h=struct.unpack_from('>II',b,16);i=8;chunks=[]
    while i<len(b):
        n=struct.unpack_from('>I',b,i)[0];t=b[i+4:i+8]
        if t==b'IDAT':chunks.append(b[i+8:i+8+n])
        i+=n+12
    a=np.frombuffer(zlib.decompress(b''.join(chunks)),np.uint8).reshape(h,1+w*4)
    assert np.all(a[:,0]==0),'Expected unfiltered RGBA rows from native bake'
    return a[:,1:].reshape(h,w,4).copy()
def png(path,im):
    h,w=im.shape[:2]
    def chunk(t,x):return struct.pack('>I',len(x))+t+x+struct.pack('>I',zlib.crc32(t+x)&0xffffffff)
    data=b''.join(b'\0'+row.tobytes() for row in im)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(data,7))+chunk(b'IEND',b''))
def pack(kind):
    path=ART/(kind+'_turn.tres')
    meta=path.read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',meta)]
    assert len(boxes)==400
    if not all(w==S and h==S for _,_,w,h in boxes):
        print(kind,'already packed',flush=True)
        return
    endings=('_turn.png','_turn_spec.png','_turn_palette.png')
    old=[read_png(ART/(kind+suffix)) for suffix in endings]
    items=[]
    for i,(x,y,w,h) in enumerate(boxes):
        a=old[0][y:y+h,x:x+w];yy,xx=np.where(a[:,:,3]>0)
        left,right=int(xx.min()),int(xx.max()+1);top,bottom=int(yy.min()),int(yy.max()+1)
        items.append({'i':i,'old':(x+left,y+top,right-left,bottom-top),'origin':(AX-left+PAD,AY-top+PAD),'w':right-left+2*PAD,'h':bottom-top+2*PAD})
    shelves=[];height=0
    for item in sorted(items,key=lambda q:(-q['h'],-q['w'],q['i'])):
        for shelf in shelves:
            if shelf['used']+item['w']<=WIDTH and shelf['h']>=item['h']:break
        else:
            shelf={'y':height,'h':item['h'],'used':0};shelves.append(shelf);height+=item['h']
        item['x']=shelf['used'];item['y']=shelf['y'];shelf['used']+=item['w']
    new=[np.zeros((height,WIDTH,4),np.uint8) for _ in old]
    rects=[];anchors=[]
    for item in items:
        ox,oy,w,h=item['old'];x,y=item['x'],item['y']
        for before,after in zip(old,new):
            crop=before[oy:oy+h,ox:ox+w]
            after[y+PAD:y+PAD+h,x+PAD:x+PAD+w]=crop
            assert np.array_equal(after[y+PAD:y+PAD+h,x+PAD:x+PAD+w],crop)
            # Restore exact full raster safety cell around the original
            # ground pivot; every RGBA texel must match, even alpha.
            k=item['i'];rx,ry,rw,rh=boxes[k]
            restore=np.zeros((S,S,4),np.uint8)
            lx,ly=AX-PAD-item['origin'][0]+2*PAD,AY-PAD-item['origin'][1]+2*PAD
            assert (lx,ly)==(ox-rx,oy-ry)
            restore[ly:ly+h,lx:lx+w]=after[y+PAD:y+PAD+h,x+PAD:x+PAD+w]
            assert np.array_equal(restore,before[ry:ry+rh,rx:rx+rw]),(kind,k)
        rects.append(f"Rect2i({x}, {y}, {item['w']}, {item['h']})")
        anchors.extend(map(str,item['origin']))
    assert np.array_equal(new[0][:,:,3],new[1][:,:,3]) and np.array_equal(new[0][:,:,3],new[2][:,:,3])
    for suffix,data in zip(endings,new):png(ART/(kind+suffix),data)
    meta=re.sub(r'metadata/cells = [^\n]+','metadata/cells = Array[Rect2i](['+', '.join(rects)+'])',meta)
    meta=re.sub(r'metadata/anchors = [^\n]+','metadata/anchors = PackedVector2Array('+', '.join(anchors)+')',meta)
    path.write_text(meta,encoding='utf-8')
    result={'before':[old[0].shape[1],old[0].shape[0]],'after':[WIDTH,height],'exact_reconstruction_frames':len(items),'registered_pages':3,'padding':PAD,'texel_reduction_pct':round(100*(1-(WIDTH*height)/(old[0].shape[0]*old[0].shape[1])),2)}
    print(kind,result,flush=True)
    (SRC/(kind+'_packing.json')).write_text(json.dumps(result,indent=2)+'\n')
    return result
if __name__=='__main__':
    selected=sys.argv[1:] if len(sys.argv)>1 else KINDS
    for kind in selected:pack(kind)
