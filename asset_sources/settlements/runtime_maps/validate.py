"""Independent native-pitch, collision and accessibility audit of compiled maps.
Run from anywhere; use --castle-dir only for an unmerged source worktree.
"""
import argparse,json,math,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_propagation
ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parents[1]
OUT=REPO/'abbey4/art/settlements'
sys.path.insert(0,str(ROOT/'pixel_town_preview'))
from compose import Atlas
import churchyard
from vermis import style
from combat_scenery import CombatScenery
from village_plan import village

def flood(d,margin,step=4):
    w,h=d['extent'];img=Image.new('1',(w//step+1,h//step+1));draw=ImageDraw.Draw(img)
    x,y,ww,hh=d['walk_bounds'];draw.rectangle((math.ceil((x+margin)/step),math.ceil((y+margin)/step),math.floor((x+ww-margin)/step),math.floor((y+hh-margin)/step)),fill=1)
    for o in d['objects']:
        for x,y,ww,hh in o['collision']:draw.rectangle((math.floor((x-margin)/step),math.floor((y-margin)/step),math.ceil((x+ww+margin)/step),math.ceil((y+hh+margin)/step)),fill=0)
    clear=np.array(img,dtype=bool);seed=np.zeros_like(clear);x,y=[round(n/step) for n in d['entry']]
    assert clear[y,x],('entry blocked',margin,d['entry']);seed[y,x]=1
    return binary_propagation(seed,mask=clear),clear

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--castle-dir',type=Path,default=OUT/'castle');ap.add_argument('--cloister-dir',type=Path,default=OUT/'cloister');a=ap.parse_args()
    atlas=Atlas(ROOT/'bake/packs');combat=CombatScenery();checks=0
    def check(v,msg):
        nonlocal checks;checks+=1
        if not v:raise AssertionError(msg)
    used=set()
    for name in ('town','village'):
        p=OUT/name;d=json.loads((p/'layout.json').read_text());W,H=[n//2 for n in d['extent']];cover=np.zeros((H,W),np.uint8);ids=set();paths={}
        check(len(d['landmarks'])==(13 if name=='town' else 3),name+' landmark count')
        for t in d['ground_tiles']:
            x,y,w,h=[v//2 for v in t['rect']];im=Image.open(p/t['file']);check(im.size==(w,h),t['file']+' native pitch');check(im.mode=='RGB',t['file']+' opaque ground');cover[y:y+h,x:x+w]+=1
        check(np.all(cover==1),name+' exact chunk coverage')
        for o in d['objects']:
            id=o['id'];tex=o['texture'];check(id not in ids,id+' unique');ids.add(id)
            if tex.startswith(('../castle/','../cloister/','../village_church/')):
                source_dir=a.castle_dir if tex.startswith('../castle/') else a.cloister_dir if tex.startswith('../cloister/') else OUT/'village_church'
                fp=source_dir/Path(tex).name;m=json.loads((source_dir/(fp.stem+'.json')).read_text());src=Image.open(fp).convert('RGBA');anchor=m['frames'][0]['anchor']
            else:
                fp=(p/tex).resolve();used.add(fp.name);key,rot=fp.stem.rsplit('_',1)
                if key in churchyard.KEYS:
                    src,anchor,_=churchyard.pose(key,int(rot));source_alpha=np.asarray(src)[:,:,3].copy()
                elif combat.owns(key):
                    src,anchor,_=combat.pose(key,int(rot));source_alpha=np.asarray(src)[:,:,3].copy()
                else:
                    src,anchor=atlas.image(key,int(rot));source_alpha=np.asarray(src)[:,:,3].copy();src=style(src,origin=(-anchor[0],-anchor[1]))
            im=Image.open(fp).convert('RGBA')
            check(np.array_equal(np.asarray(im),np.asarray(src)),id+' exact native source pixels (unrestyled combat art)')
            if tex.startswith('../sprites/'):check(np.array_equal(np.asarray(im)[:,:,3],source_alpha),id+' unchanged native source coverage')
            check(o['anchor']==anchor,id+' exact source anchor')
            x,y,w,h=o['rect'];ax,ay=anchor;at=o['at'];check([x,y,w,h]==[at[0]-2*ax,at[1]-2*ay,2*im.width,2*im.height],id+' exact native rectangle')
            check(all(n%2==0 for n in o['rect']+at),id+' shared native grid')
            check(0<=x and 0<=y and x+w<=2*W and y+h<=2*H,id+' no cropped sprite')
            for bx,by,bw,bh in o['collision']:
                check(bw>0 and bh>0 and bx>=0 and by>=0 and bx+bw<=W*2 and by+bh<=H*2,id+' valid blocker')
        for l in d['landmarks']:
            if 'object_id' in l:check(l['object_id'] in ids,l['destination']+' exists')
        expected=['shop','supplies','tavern','world','weaponsmith','tailor','saddler','jeweler','apothecary','chandler','general_goods','cathedral','hospital'] if name=='town' else ['supplies','world','tavern']
        check([l['destination'] for l in d['landmarks']]==expected,name+' exact previous service ordering')
        for clearance in (10,17,21,30,32):
            reach,clear=flood(d,clearance)
            for l in d['landmarks']:
                x,y=[round(n/4) for n in l['position']];check(reach[y,x],f'{name} {l["destination"]} unreachable at {clearance}')
            if clearance==10:
                for x,y in d['resident_spawns']:check(reach[round(y/4),round(x/4)],name+' spawn accessible')
            print(name,clearance,'world-unit clearance:',int(reach.sum()),'walkable cells',len(d['landmarks']),'reachable landmarks')
        if name=='town':
            castle=[o for o in d['objects'] if 'Castle_North' in o['id']];check(len(castle)==1,'one castle');c=castle[0];check(len(c['collision'])==1,'closed castle gate collision');check('Urban_Paris_Narrow_Shop_017' not in ids and 'Urban_Flint_Rubble_House_016' not in ids,'cleared processional approach')
            cloisters=[o for o in d['objects'] if 'Cloister_Hospital_Orphanage' in o['id']];check(len(cloisters)==1,'one separate cloister');cc=cloisters[0];cat=next(o for o in d['objects'] if o['id']=='Cathedral_Gothic_001');check(cc['bounds'][0]+cc['bounds'][2]<cat['bounds'][0],'cloister detached from cathedral');check('Civic_Almshouse_and_Infirmary_003' not in ids and 'Urban_Row_Annex_036' not in ids,'obsolete charity houses removed');service=d['landmarks'][12];check(service['destination']=='hospital' and service['label']=='Cloister' and service['object_id']==cc['id'],'existing hospital destination now cloister');check(service['position'][1]>cc['bounds'][1]+cc['bounds'][3],'actual southern public entrance')
            # Source plan -> physical runtime: all 44 actual forward house
            # approaches are accessible even at conservative mounted clearance.
            src=json.loads((ROOT/'town_layout/Town Layout.json').read_text());rr,_=flood(d,32)
            byid={o['id']:o for o in d['objects']};world=lambda p:[round((p[0]+56)*24)*2,round((100-p[1])*12)*2]
            for b in [r for r in src['instances'] if r['kind']=='building']:
                x,y=b['frontage_m'];h=math.radians(b['rotation_deg']);f=(math.sin(h),-math.cos(h))
                side=(math.cos(h),math.sin(h))
                coords=[world((x+f[0]*i*.125+side[0]*off,y+f[1]*i*.125+side[1]*off)) for i in range(1,49) for off in (0,-.25,.25,-.5,.5,-.7,.7)]
                check(any(rr[round(py/4),round(px/4)] for px,py in coords),b['id']+' physical mounted frontage access')
                if b.get('diagonal_frontage_reason'):
                    o=byid[b['id']];bx,by,bw,bh=o['bounds'];rects=o['collision'];check(len(rects)>4,b['id']+' sliced diagonal footprint')
                    def covered(px,py):return any(x-2<=px<=x+w+2 and y-2<=py<=y+h+2 for x,y,w,h in rects)
                    check(sum(not covered(px,py) for px,py in [(bx,by),(bx+bw,by),(bx,by+bh),(bx+bw,by+bh)])>=3,b['id']+' empty diagonal corners')
                    poly=b['footprint_m'];minx=min(q[0] for q in poly);maxx=max(q[0] for q in poly);miny=min(q[1] for q in poly);maxy=max(q[1] for q in poly)
                    for mx in np.arange(minx+.12,maxx,.25):
                        for my in np.arange(miny+.12,maxy,.25):
                            cross=[(q[0]-p[0])*(my-p[1])-(q[1]-p[1])*(mx-p[0]) for p,q in zip(poly,poly[1:]+poly[:1])]
                            if min(cross)>=0 or max(cross)<=0:check(covered(*world((mx,my))),b['id']+' true footprint coverage')
            check(len(d['drainage_paths'])==len(src['drainage_paths'])==5,'five selectively placed source drainage runs');check(sum(len(p['bridges']) for p in d['drainage_paths'])==14,'14 retained footbridges')
            check([p['id'] for p in src['drainage_paths']]==['West gate south drain','West gate north drain','South high street west drain','Copper Lane southern drain','Copper Lane northern west drain'],'two West Gate drains, single South/Copper drains, no castle avenue drain')
            check(all(p.get('flow_reverse') for p in src['drainage_paths']),'drainage flows outward')
            check(len(d['drain_flow'])==5,'one animated native water strip per retained drain')
            check(not any(o['id'].startswith('Drain_') for o in d['objects']),'walkable drains and bridges baked into ground, no new blockers')
            wells=[o for o in d['objects'] if 'MasonryWell' in o['id']];check(len(wells)==6,'six public wells')
            r,_=flood(d,10);check(r[round(1238/4),round(1344/4)],'castle approach reachable')
            g=next(o for o in d['objects'] if o['id']=='Civic_Town_Gatehouse_052');check(len(g['collision'])==2,'south physical gate has opening');check(g['collision'][0][0]+g['collision'][0][2]<g['collision'][1][0],'south gate clear interval')
        else:
            r,_=flood(d,10);x,y=d['test_entry'];check(r[round(y/4),round(x/4)],'leper entry reachable');x,y,w,h=d['test_area'];check(r[y//4:(y+h)//4,x//4:(x+w)//4].sum()>8000,'sufficient connected leper test area')
        combat_objects=[o for o in d['objects'] if '/Combat_' in o['texture']]
        trees=[o for o in combat_objects if '/Combat_Tree_' in o['texture']]
        check(not any('/Garden_Apple_Orchard_Tree' in o['texture'] or '/Garden_Kitchen_Croft' in o['texture'] or '/Garden_Grain_Strip' in o['texture'] or '/Garden_Fallow_Furrows' in o['texture'] for o in d['objects']),name+' no miniature ornamental gardens or new orchard trees')
        check(len(trees)>=(1 if name=='town' else 12),name+' uses established combat trees')
        check(sum('/Combat_Wagon' in o['texture'] for o in combat_objects)>=(2 if name=='town' else 5),name+' scattered actual combat carts')
        check(sum('/Combat_Barrel' in o['texture'] for o in combat_objects)>=(2 if name=='town' else 6),name+' scattered actual combat barrels')
        if name=='village':
            check('village_church' in ids,'new stone-built village church')
            check('village_market_well' in ids,'well in loose dirt market')
            check(sum('village_market_stall' in o['id'] for o in d['objects'])>=4,'four modest village stalls')
            check(all(q['surface']=='earth' for q in village()['road_polygons']),'no formal cobble or tiny garden patch in rural layout')
        print(name,len(d['objects']),'native model instances and',len(d['resident_spawns']),'reachable spawn candidates')
    check(set(f.name for f in (OUT/'sprites').glob('*.png'))==used,'no unused extracted frame payloads')
    print(checks,'checks, 0 failures')
if __name__=='__main__':main()
