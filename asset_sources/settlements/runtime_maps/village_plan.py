"""Loose rural market settlement; metre-space plan for the native compiler.

The through road meanders into a worn dirt common instead of rows of plots.
Frontages turn toward the common or an actual branch of the approach road.
No clipped gardens, orchard models or symmetrical fence grids are used.
"""
import math

def row(name,x,y,r=0,kind='building',id=None):
    return {'id':id or f'{name}_{x}_{y}','collection':name,'x':x,'y':y,'rotation_deg':r,'kind':kind}

def path(points,widths):
    """Variable-width compacted-earth track polygon; width is total metres."""
    left=[];right=[]
    for i,((x,y),w) in enumerate(zip(points,widths)):
        a=points[max(0,i-1)];b=points[min(len(points)-1,i+1)]
        dx,dy=b[0]-a[0],b[1]-a[1];m=math.hypot(dx,dy)
        nx,ny=-dy/m,dx/m
        left.append([round(x+nx*w/2,3),round(y+ny*w/2,3)])
        right.append([round(x-nx*w/2,3),round(y-ny*w/2,3)])
    return {'surface':'earth','polygon':left+right[::-1]}

def village():
    buildings=[
        row('Village_Stone_Longhouse',-15.5,11.0,45,id='provisioner'),
        row('Village_Hall_Farmhouse',13.6,11.5,315,id='tavern'),
        row('Village_Stone_Parish_Church',-.8,21.5,0,id='village_church'),
        row('Village_Cot_Daub',-29.2,11.4,90),
        row('Village_Log_Cottage',-29,-10.7,135),
        row('Village_Cot_Daub',-15.8,-13.7,135),
        row('Village_Log_Cottage',-5.7,-13.5,180),
        row('Village_Stone_Longhouse',7.5,-15.8,180),
        row('Village_Cot_Daub',17.8,-10.7,225),
        row('Village_Log_Cottage',30.4,-5.7,225),
        row('Village_Stone_Longhouse',33.4,10.5,270),
        row('Village_Cot_Daub',25,24.5,315),
        row('Village_Threshing_Barn',-15.5,27,0),
        row('Village_Raised_Granary',-28,27.2,45),
        row('Village_Stone_Longhouse',15,32,315),
        row('Village_Threshing_Barn',28,-25,135),
        row('Village_Sheepcote',-25,-28,90),
        row('Village_Log_Cottage',-36,-22,90),
        row('Village_Raised_Granary',35,29.3,270),
    ]
    # A compact rural market: stalls and the ordinary open masonry well
    # occupy the margins, leaving the central common clear of fixed obstacles.
    furniture=[
        row('Prop_01_MasonryWell_Open',-1.6,2.6,0,'prop','village_market_well'),
        row('Prop_05_OakBucket',-2.6,2.05,0,'prop'),
        row('Prop_08_MarketAwning',-7.5,4.9,315,'prop','village_market_stall_west'),
        row('Prop_08_MarketAwning',6.7,5.5,45,'prop','village_market_stall_north'),
        row('Prop_09_MarketProduceTable',9.2,-4.7,135,'prop','village_market_stall_east'),
        row('Prop_09_MarketProduceTable',-7.9,-5.7,90,'prop','village_market_stall_south'),
        row('Prop_18_PlainOakBench',.6,3.6,0,'prop'),
        row('Prop_04_HewnStone_Trough',1.9,5.4,45,'prop'),
        row('Prop_17_WaysideStoneCross',-3.7,14.8,0,'prop'),
        row('Prop_10_CrossroadsSign',-37.3,2.7,45,'prop'),
        row('Prop_16_HorseHitchRail',20.0,7.8,90,'prop'),
        row('Prop_15_StackedFirewood',-26.1,10.0,90,'prop'),
        row('Prop_15_StackedFirewood',-10.0,-11.2,90,'prop'),
    ]
    # Actual combat scenery, at its original native anchor and texel pitch.
    # Natural clusters at the fringes preserve views of the little market.
    trees=[
        ('Birch',-39,7),('Oak_1',-36,15),('Beech',-40,29),('Chestnut',-33,35),
        ('Fir',-15,37),('Oak_2',-6,37),('Linden',5.5,35.8),('Birch',22.4,34),
        ('Willow',39.3,18.5),('Hornbeam',39.5,-8.6),('Oak_1',37.2,-26),
        ('Beech',16.2,-31.6),('Fir',-2,-30),('Dead_Ash',-14.4,-31.7),
        ('Birch',-39,-29.3),('Linden',-39.6,-14.5),
        ('Oak_2',-10.2,19.5),('Chestnut',8.4,19.8),
    ]
    furniture.extend(row('Combat_Tree_'+kind,x,y,0,'prop') for kind,x,y in trees)
    # Working cargo sits beside the roads and houses, never over the
    # central leper-test clearance, approach lanes or shop thresholds.
    freight=[
        ('Wagon',-13.6,2.8,45),('Wagon_Hay',-21.4,21.7,90),
        ('Wagon_Grain',13.5,-2.8,315),('Wagon_Hay',23.2,-19.2,135),
        ('Wagon_Ruined',-31.0,-29.5,45),('Wagon',30.1,18.6,90),
        ('Grain_Sacks',-9.1,7.7,0),('Grain_Sacks',6.9,8.3,135),
        ('Grain_Sacks',-19.9,19.5,45),('Grain_Sacks',29.0,-19.0,0),
        ('Barrel',-9.4,4.4,0),('Barrel',-10.0,4.7,0),
        ('Barrel_Stack',10.8,-5.8,0),('Barrel',-24.0,5.7,0),
        ('Barrel',15.8,-5.0,0),('Barrel_Side',24.8,7.0,0),
        ('Barrel',-22.5,-13.1,0),('Barrel',20.8,-13.95,0),
        ('Crate',-6.3,6.9,0),('Crate',7.0,-5.9,0),
        ('Crate_Stack_Small',-25.0,22.5,0),('Crate',29.6,15.95,0),
        ('Stump_0',-36.5,-13.5,0),('Stump_2',36.2,22,0),
        ('Boulder_0',-35.3,5.2,0),('Boulder_2',37.6,-16.3,0),
    ]
    furniture.extend(row('Combat_'+kind,x,y,r,'prop') for kind,x,y,r in freight)
    # No perfect plazas or skinny parallel pathways. The central worn area
    # follows the activity around the well and the junction of several tracks.
    roads=[
        path([(-44,-1.9),(-36,-.2),(-29,1.3),(-22,.2),(-15,-1.8),(-7,-.6),(0,.1),(10,-.3),(17,1.3),(27,3),(36,2),(44,4)],[4.3,4.7,5.6,5.3,6.0,6.8,6.3,6.4,5.1,4.8,4.4,3.8]),
        {'surface':'earth','polygon':[[-12.8,-1.7],[-12.1,2.4],[-10.8,5.9],[-8.2,7.4],[-4.7,6.9],[-1.2,7.5],[3.2,6.7],[7.8,7.3],[10.6,5.3],[12.5,1.6],[12.3,-2.6],[9.9,-5.7],[5.8,-6.8],[.8,-5.8],[-3.2,-7.1],[-7.7,-6.7],[-10.8,-4.9]]},
        # North parish lane, provisioner & Tavern frontage aprons.
        path([(-2.8,6.3),(-1.9,10.2),(-.1,13.2),(-.8,16.0)],[2.5,2.1,2.3,3.2]),
        path([(-10.8,2.9),(-12.2,5.7),(-13.0,8.5)],[3.0,2.7,3.0]),
        path([(9.1,4.3),(11.3,7.1),(11.4,9.0)],[2.8,2.4,2.7]),
        path([(-27.9,1),(-26.1,5.2),(-26.5,11.4)],[2.2,1.6,2.5]),
        # South scattered homes on worn foot routes, not formal grid streets.
        path([(-26.4,-.7),(-25.8,-4),(-26.2,-8.7)],[2.5,1.5,2.3]),
        path([(-9.8,-4.5),(-11.8,-8.5),(-13.7,-11.8)],[2.7,1.6,2.5]),
        path([(-4.3,-5.6),(-3.9,-8.7),(-5.4,-11.4)],[2.2,1.6,2.6]),
        path([(6.5,-5.4),(8.2,-9.7),(7.7,-12.1)],[2.8,2.0,3.1]),
        path([(10.8,-2.9),(15.0,-5.5),(16.1,-8.6)],[2.5,1.8,2.2]),
        path([(25.5,2.6),(26.2,-.8),(28.2,-3.8)],[2.5,1.5,2.7]),
        path([(28.4,2.8),(29.2,6.9),(30.0,10.7)],[2.6,1.9,2.6]),
        # Unpaved farm lanes branch beyond the main cottages; scattered
        # houses retain separate ground rather than tiny ornamental gardens.
        path([(-25.5,5.0),(-23.3,20.0),(-23.2,22.0),(-15.5,23.4)],[2.4,2.1,2.0,3.2]),
        path([(-23.0,20.7),(-25.4,24.6),(-26.6,25.4)],[2.3,1.9,2.6]),
        path([(7.2,8.8),(7.8,17.4),(9.0,23.9),(12.8,29.4)],[2.3,1.7,2.2,2.8]),
        path([(29.5,8.4),(29.2,16.3),(23.4,22.7)],[2.1,1.6,2.5]),
        path([(29.3,16.3),(32.4,23.0),(32.6,28.8)],[2.7,1.5,2.6]),
        path([(-25.7,-7.3),(-23.1,-14.0),(-22.0,-21.0),(-22.4,-28.0)],[2.6,1.7,2.4,3.0]),
        path([(-30.8,-3.9),(-32.8,-13.8),(-32.8,-21.8)],[2.2,1.8,2.2]),
        path([(20.0,-2.3),(22.0,-12.5),(27.5,-17.5),(30.4,-22.3)],[2.7,2.0,2.2,3.3]),
    ]
    # Traffic on the main through-road and market exposes packed earth.
    # Foot routes near the houses are less worn: grass comes through and
    # their borders peter out rather than all looking like engineered lanes.
    roads[1]['wear']=.93
    for i,r in enumerate(roads[2:]):r['wear']=(.78,.83,.72,.69,.76,.67,.81,.72,.74,.72,.67,.65,.63,.66,.65,.70,.64,.64,.65)[i]
    return {'instances':buildings+furniture,'extent_m':[-44,-38,44,55],'walk_m':[-42,-37,42,38],
            'ground':{'default':'grass','polygons':[]},'road_polygons':roads,'entry_m':[-36,0],
            'test_entry_m':[0,-.8],'test_area_m':[-11.8,-3.8,11.8,1.5],
            'services':{'supplies':'provisioner','tavern':'tavern'},'gate_m':[-38,0]}
