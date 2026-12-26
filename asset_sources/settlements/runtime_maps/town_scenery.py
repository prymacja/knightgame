"""Small overlays using existing in-game combat scenery.
The canonical linked architectural source remains unchanged. At runtime,
replace obsolete ornamental garden/tree crops with actual combat art;
cargo is confined to selected yards and market fringes, not road centers.
"""
from village_plan import row
from churchyard import sites

def enrich_town(instances):
    output=[]
    for r in instances:
        key=r['collection']
        if key.startswith('Garden_Apple_Orchard_Tree'):
            output.append(row('Combat_Tree_Linden',r['x'],r['y'],0,'prop','town_close_linden'))
        elif key.startswith(('Garden_Kitchen_Croft','Garden_Grain_Strip','Garden_Fallow_Furrows')):
            continue
        else:output.append(r)
    freight=[
        ('Wagon_Grain',15.8,-46.0,0,'town_store_cart'),
        ('Wagon',-10.5,7.1,0,'town_artisan_cart'),
        ('Barrel',-13.3,-13.4,0,'town_tavern_barrel'),
        ('Barrel',-14.3,-13.25,0,'town_tavern_barrel_2'),
        ('Barrel_Stack',19.0,-46.3,0,'town_store_barrels'),
        ('Grain_Sacks',31.7,-38.5,90,'town_grain_delivery'),
        ('Crate',-32.2,-26.1,0,'town_workshop_crate'),
        ('Crate_Stack_Small',-17.5,2.4,0,'town_market_crates'),
        ('Grain_Sacks',5.5,-8.4,45,'town_market_grain'),
    ]
    output.extend(row('Combat_'+kind,x,y,r,'prop',id) for kind,x,y,r,id in freight)
    output.extend(sites())
    return output
