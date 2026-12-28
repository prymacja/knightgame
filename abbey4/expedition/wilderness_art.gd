extends RefCounted

const SolarCalendar=preload("res://expedition/run_calendar.gd")

const PropShadowData=preload("res://prop_shadow_data.gd")
const TREE_PATHS:=[
	"res://art/trees/pack_01/tree_birch.png","res://art/trees/pack_01/tree_dead_ash.png",
	"res://art/trees/pack_01/tree_fir.png","res://art/trees/pack_01/tree_oak.png","res://art/trees/pack_01/tree_willow.png",
	"res://art/trees/pack_02/tree_beech.png","res://art/trees/pack_02/tree_chestnut.png",
	"res://art/trees/pack_02/tree_hornbeam.png","res://art/trees/pack_02/tree_linden.png","res://art/trees/pack_02/tree_oak.png"]
const TERRAIN_PATH:="res://art/world_map/repeat_tiles/"
const TREE_SHAPE_BASE:=31 # Immediately after the three special-room shapes.
const TREE_RADII:=[7.,10.,7.,13.,10.,10.,12.,8.,9.,12.,12.]
# Measured native root-flare row counts, in TREE_PATHS order + cut stump.
# Stop before the trunk becomes regular-width or low canopy enters a row.
const ROOT_FLARE_ROWS:=[11,15,12,19,13,9,10,8,7,10,9]
const STUMP:=10
const STUMP_HEIGHT:=30.
const TREE_HEIGHT:=127.
static var _images:Dictionary={}
static var _trees:Dictionary={}
static var _shadow_data:ImageTexture
static var _sun_shadows:Dictionary={}
static var solar_tree_bakes:=0
static var solar_tree_usec:=0
static var solar_tree_peak_usec:=0
static var _volumes:Dictionary={}
static var _ground_cache:Dictionary={}

static func _image(path:String)->Image:
	if not _images.has(path):
		var texture:Texture2D=load(path)
		var img:=texture.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_images[path]=img
	return _images[path]

static func tree_height(species:int)->float:
	return STUMP_HEIGHT if species==STUMP else float(_image(TREE_PATHS[species]).get_used_rect().size.y*2)

# Author a native 30x24 stump using the original oak trunk bark pigment
# and a separately drawn open cut surface. No world-map icon is scaled.
static func _stump_image()->Image:
	if _images.has("cut_stump"): return _images.cut_stump
	var oak:=_image(TREE_PATHS[9])
	var art:=Image.create_empty(30,24,false,Image.FORMAT_RGBA8)
	for y in range(8,22):
		var flare:=maxf(0.,float(y-16)*.65)
		for x in range(1,29):
			var half:=9.+flare+float(posmod(hash(Vector2i(x/3,y/2)),3)-1)*.65
			if absf(float(x)-14.)>half: continue
			if y>=20 and absf(float(x)-14.)>7. and posmod(x+y,4)>1: continue
			var sample:=oak.get_pixel(clampi(44+x-14,0,oak.get_width()-1),clampi(80+(y-8),0,oak.get_height()-1))
			var bark:=sample if sample.a>.5 else Color("534535")
			bark=bark.darkened(.16+.25*float(x>15))
			if absf(float(x)-14.)>half-1.25 or y==21: bark=bark.darkened(.30)
			if posmod(x*3+y*5,13)<2: bark=bark.darkened(.24)
			bark.a=1.
			art.set_pixel(x,y,bark)
	# Broken rings and a darker bark lip make the silhouette obviously a
	# cut stump rather than a brown boulder or a miniature standing tree.
	for y in range(3,14):
		for x in range(3,27):
			var point:=Vector2((x-14.5)/11.,(y-8.)/5.)
			var radial:=point.length()
			if radial>1.: continue
			var color:=Color("5b4935")
			if radial<.88:
				var ring:=posmod(floori(radial*8.+sin(point.angle()*3.)*.28),3)
				color=[Color("897450"),Color("66543d"),Color("a08a5f")][ring]
				if posmod(x*5+y*3,11)<2: color=color.darkened(.17)
			if y<=5: color=color.lightened(.09)
			if y>=11: color=color.darkened(.13)
			art.set_pixel(x,y,color)
	# Irregular roots run into the ground from both sides.
	for p in [Vector2i(1,20),Vector2i(2,20),Vector2i(3,19),Vector2i(28,20),Vector2i(27,20),Vector2i(26,19)]:
		art.set_pixelv(p,Color("3c3328"))
	_images.cut_stump=art
	return art

static func tree(species:int)->Dictionary:
	var key:=species
	if _trees.has(key): return _trees[key]
	var source:=_stump_image() if species==STUMP else _image(TREE_PATHS[species])
	var box:=source.get_used_rect()
	# The actual root line, not the rectangular image centre, anchors
	# increasingly asymmetric canopies in the native scene.
	var xsum:=0.
	var count:=0
	var bottom:=box.end.y-1
	for y in range(maxi(box.position.y,bottom-5),bottom+1):
		for x in range(box.position.x,box.end.x):
			if source.get_pixel(x,y).a>.5:
				xsum+=x
				count+=1
	var anchor:=Vector2(roundf(xsum/maxi(1,count)),float(bottom))
	var physical_height:=tree_height(species)
	var pigment:=source.duplicate() as Image
	var material:=Image.create_empty(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var ink:=source.get_pixel(x,y)
			if ink.a<=.5:
				pigment.set_pixel(x,y,Color.TRANSPARENT)
				continue
			ink.a=1.
			pigment.set_pixel(x,y,ink)
			var dx:float=(source.get_pixel(clampi(x+1,0,source.get_width()-1),y).get_luminance()-source.get_pixel(maxi(0,x-1),y).get_luminance())*.6
			var dy:float=(source.get_pixel(x,clampi(y+1,0,source.get_height()-1)).get_luminance()-source.get_pixel(x,maxi(0,y-1)).get_luminance())*.6
			material.set_pixel(x,y,Color(.5+clampf(dx,-.35,.35),.5+clampf(dy,-.35,.35),minf(127.,minf(physical_height,(bottom-y)*2.))/128.,1.))
	var info:Dictionary={"texture":ImageTexture.create_from_image(pigment),"material":ImageTexture.create_from_image(material),
		"anchor":anchor,"size":Vector2(source.get_size())*2.,"image":pigment}
	var roots:=root_footprint(pigment,anchor,ROOT_FLARE_ROWS[species])
	info.root_basal=roots
	_trees[key]=info
	return info

static func tree_rect(tree_record:Dictionary)->Rect2:
	var info:=tree(int(tree_record.species))
	return Rect2((Vector2(tree_record.position)-Vector2(info.anchor)*2.).snapped(Vector2(2,2)),info.size)

# Detect coverage of the actual silhouette, including roots and stump. The
# continuous fade itself is eased per tree by the floor, not by deleting
# texture pixels or blending its categorical material with the knight.
static func tree_fade(tree_record:Dictionary,player:Vector2)->float:
	var depth:=float(tree_record.position.y)-player.y
	if depth<=0.: return 0.
	var rect:=tree_rect(tree_record)
	var hero:=Rect2(player-Vector2(12.,72.),Vector2(24.,72.))
	if not rect.intersects(hero): return 0.
	var area:=rect.intersection(hero)
	var image:Image=tree(int(tree_record.species)).image
	var hits:=0
	for y in range(floori(area.position.y),ceili(area.end.y),6):
		for x in range(floori(area.position.x),ceili(area.end.x),6):
			var cell:=Vector2i((Vector2(x,y)-rect.position)*.5)
			if image.get_pixel(clampi(cell.x,0,image.get_width()-1),clampi(cell.y,0,image.get_height()-1)).a>.5:
				hits+=1
	return smoothstep(0.,6.,float(hits))*smoothstep(0.,14.,depth)

# Seasonal daylight maps to the 15-minute authored solar projection slots.
# A dark scene uses noon as its unused fallback projection, never an
# unbounded horizon-length shadow.
static func sun_slot(minutes:float)->int:
	var m:=SolarCalendar.solar_minute(minutes)
	return clampi(roundi(m/15.),27,69) if m>=330. and m<=1140. else 48

# The prewarm horizon must advance one *solar slot*, not 15 civil
# clock minutes, which could jump past a slot on short winter days.
static func next_solar_sample(minutes:float)->float:
	return SolarCalendar.at_solar_minute(minutes,SolarCalendar.solar_minute(minutes)+15.)

static func sun_vector(slot:int)->Vector2:
	var day:=clampf((float(slot)*15.-360.)/720.,.06,.94)
	var elevation:=sin(day*PI)
	var angle:=lerpf(2.82,.32,day)
	var reach:=lerpf(2.15,.58,elevation)
	return Vector2.from_angle(angle)*reach

# The connected lowest source rows model the irregular ground contact
# of the roots; keep the individual grains, never their convex hull.
static func root_footprint(img:Image,anchor:Vector2,rows:int)->PackedVector2Array:
	var occupied:Dictionary={}
	for y in range(maxi(0,int(anchor.y)-rows+1),int(anchor.y)+1):
		for x in img.get_width():
			if img.get_pixel(x,y).a>.5:occupied[Vector2i(x,y)]=true
	var remaining:=occupied.duplicate()
	var largest:Array[Vector2i]=[]
	while not remaining.is_empty():
		var first:Vector2i=remaining.keys()[0]
		remaining.erase(first)
		var component:Array[Vector2i]=[first]
		var cursor:=0
		while cursor<component.size():
			var p:=component[cursor]
			cursor+=1
			for dx in range(-1,2):
				for dy in range(-1,2):
					var near:=p+Vector2i(dx,dy)
					if not remaining.has(near):continue
					remaining.erase(near)
					component.append(near)
		if component.size()>largest.size():largest=component
	var footprint:=PackedVector2Array()
	var main:Dictionary={}
	for p:Vector2i in largest:main[p]=true
	for p:Vector2i in occupied:
		var close:=main.has(p)
		if not close:
			for dx in range(-2,3):
				for dy in range(-2,3):
					close=close or main.has(p+Vector2i(dx,dy))
		if close:footprint.append(Vector2(p)-anchor)
	return footprint
# All sun shadows use the same orthographic transform: height is projected
# along the solar vector, cross-section width across it. Exactly one
# source/presentation texel equals two world units before and after projection.
static func project_cells(cells:PackedVector2Array,solar:Vector2,root_support:=PackedVector2Array(),close_rows:=0,root_edges:=PackedVector2Array())->Dictionary:
	if cells.is_empty():return {}
	var across:=Vector2(solar.y,-solar.x).normalized()
	var centers:=PackedVector2Array()
	centers.resize(cells.size())
	var low:=Vector2.ZERO
	var high:=Vector2.ZERO
	for i:int in cells.size():
		var point:=cells[i]
		var h:=maxf(0.,-point.y)
		var cross:=Vector2.RIGHT.lerp(across,smoothstep(0.,10.,h))
		var projected:=cross*point.x+solar*h+Vector2(0.,maxf(0.,point.y)*.65)
		centers[i]=projected
		low=low.min(projected)
		high=high.max(projected)
	# Include the exact root support cells before sizing the mask.
	for p:Vector2 in root_support:
		low=low.min(p)
		high=high.max(p)
	# Allocate the compact native page once. Avoid a hash table per
	# projected pixel (many cells share marks, especially at noon).
	var pad:=ceili(solar.length())+2
	var origin:=Vector2i(low.floor())-Vector2i.ONE*pad
	var finish:=Vector2i(high.ceil())+Vector2i.ONE*pad
	var dims:=finish-origin+Vector2i.ONE
	var shadow:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var offsets:=PackedVector2Array()
	for dx:float in [-.42,.42]:
		for dy:float in [-.42,0.,.42]:offsets.append(across*dx+solar*dy)
	for projected:Vector2 in centers:
		# Supersample the projected cell footprint in native-grid units.
		# At grazing light the stretched vertical cell fills contiguous
		# native texels rather than leaving a dotted or scaled sprite.
		for offset:Vector2 in offsets:
			var cell:=Vector2i((projected+offset).round())-origin
			shadow.set_pixelv(cell,Color.WHITE)
	# Connect the actual lowest opaque source pixel in each root column
	# to the first *unmodified* projected shadow pixel below it. Use
	# vertical, native-grid strips rather than an enclosing convex shape.
	# Do not connect unrelated canopy silhouettes beyond the basal flare.
	if not root_edges.is_empty():
		var links:Dictionary={}
		for edge:Vector2 in root_edges:
			var base:=Vector2i(edge)-origin
			var limit:=mini(base.y+close_rows-3,mini(dims.y-1,ceili(float(close_rows)*.5)-origin.y))
			for y in range(base.y+1,limit+1):
				if shadow.get_pixel(base.x,y).a<=.5:continue
				for bridge_y in range(base.y+1,y):links[Vector2i(base.x,bridge_y)]=true
				break
		# Stitch a single missing column only where real root-to-cast
		# strips enclose it on both sides. Retain wider open notches.
		var stitches:Array[Vector2i]=[]
		for cell:Vector2i in links:
			var middle:=cell+Vector2i.RIGHT
			if not links.has(middle) and links.has(middle+Vector2i.RIGHT):stitches.append(middle)
		for cell:Vector2i in stitches:links[cell]=true
		for cell:Vector2i in links:shadow.set_pixelv(cell,Color.WHITE)
	for p:Vector2 in root_support:shadow.set_pixelv(Vector2i(p)-origin,Color.WHITE)
	# Sparse subpixel splats can leave pinholes in the shadow where the
	# lower trunk changes projection basis. Close only tiny fully
	# surrounded holes, not open space between individual roots.
	if close_rows>0:
		var holes:Array[Vector2i]=[]
		for y in range(maxi(2,-close_rows-origin.y),mini(dims.y-2,close_rows-origin.y+1)):
			for x in range(2,dims.x-2):
				if shadow.get_pixel(x,y).a>.5:continue
				var enclosed:=true
				for direction:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var at:=Vector2i(x,y)
					enclosed=enclosed and (shadow.get_pixelv(at+direction).a>.5 or shadow.get_pixelv(at+direction*2).a>.5)
				if enclosed:holes.append(Vector2i(x,y))
		for at:Vector2i in holes:shadow.set_pixelv(at,Color.WHITE)
	return {"texture":ImageTexture.create_from_image(shadow),"offset":Vector2(origin)*2.,"size":Vector2(shadow.get_size())*2.,"solar":solar}

static func image_shadow(img:Image,anchor:Vector2,solar:Vector2,air_height:=0.,root_support:=PackedVector2Array(),close_rows:=0,root_edges:=PackedVector2Array())->Dictionary:
	var cells:=PackedVector2Array()
	var box:=img.get_used_rect()
	# Rigs and tree sources are RGBA8 native pages. Read their CPU
	# bytes directly, never download the updated dynamic texture.
	var bytes:=img.get_data()
	var width:=img.get_width()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if bytes[(y*width+x)*4+3]>33:cells.append(Vector2(float(x),float(y))-anchor-Vector2(0.,air_height*.5))
	return project_cells(cells,solar,root_support,close_rows,root_edges)

static func atlas_shadow(mask:BitMap,region:Rect2,pose:Transform2D,dest:Vector2,foot:Vector2,solar:Vector2)->Dictionary:
	var cells:=PackedVector2Array()
	var bounds:=Rect2i(region)
	var step_x:=maxi(1,floori(2./maxf(.001,pose.x.length())))
	var step_y:=maxi(1,floori(2./maxf(.001,pose.y.length())))
	for y in range(step_y/2,bounds.size.y,step_y):
		for x in range(step_x/2,bounds.size.x,step_x):
			if not mask.get_bitv(bounds.position+Vector2i(x,y)):continue
			cells.append((pose*(dest+Vector2(x,y))-foot)*.5)
	return project_cells(cells,solar)

# Tight contact: translate the old projected silhouette three native
# texels toward the trunk. Short sweeps of the real root silhouette
# preserve asymmetrical contact without a separate dark footprint.
const TREE_CAST_SHIFT:=Vector2(0.,-3.)
static func tree_cast(img:Image,anchor:Vector2,solar:Vector2,basal:PackedVector2Array,flare_rows:int)->Dictionary:
	var support:=PackedVector2Array()
	var lowest:Dictionary={}
	var sweep:=solar.normalized()*1.5
	for p:Vector2 in basal:
		support.append(p-TREE_CAST_SHIFT)
		support.append((p+sweep).round()-TREE_CAST_SHIFT)
		var x:=int(p.x)
		lowest[x]=maxf(lowest.get(x,-INF),p.y)
	var edges:=PackedVector2Array()
	for x:int in lowest:edges.append(Vector2(x,lowest[x])-TREE_CAST_SHIFT)
	var result:=image_shadow(img,anchor,solar,0.,support,flare_rows+3,edges)
	result.offset+=TREE_CAST_SHIFT*2.
	return result

static func sun_shadow(species:int,slot:int=48)->Dictionary:
	var key:=Vector2i(species,slot)
	if _sun_shadows.has(key):
		var cast:Dictionary=_sun_shadows[key]
		_sun_shadows.erase(key)
		_sun_shadows[key]=cast
		return cast
	var info:=tree(species)
	var img:Image=info.image
	var started:=Time.get_ticks_usec()
	var solar:=sun_vector(slot)
	var result:=tree_cast(img,info.anchor,solar,info.root_basal,ROOT_FLARE_ROWS[species])
	var elapsed:=Time.get_ticks_usec()-started
	solar_tree_bakes+=1
	solar_tree_usec+=elapsed
	solar_tree_peak_usec=maxi(solar_tree_peak_usec,elapsed)
	if _sun_shadows.size()>=88:_sun_shadows.erase(_sun_shadows.keys()[0])
	_sun_shadows[key]=result
	return result

# A discontinuous chalk stripe at the actual center clamp boundary.
# Thin inner streaks, chips, and missing pixels are stable per encounter.
static func boundary_marks(bounds:Rect2,seed_value:int)->Array[Rect2]:
	var result:Array[Rect2]=[]
	for side in 4:
		var horizontal:=side%2==0
		var length:=int(bounds.size.x if horizontal else bounds.size.y)
		var start:=bounds.position if side<2 else bounds.end
		var along:=Vector2.RIGHT if side<2 else Vector2.LEFT
		if not horizontal:along=Vector2.DOWN if side<2 else Vector2.UP
		var inward:=Vector2.DOWN if side==0 else (Vector2.LEFT if side==1 else (Vector2.UP if side==2 else Vector2.RIGHT))
		if side==1:start=Vector2(bounds.end.x,bounds.position.y)
		if side==3:start=Vector2(bounds.position.x,bounds.end.y)
		for index in range(0,length,2):
			var dice:=posmod(hash(Vector3i(index/2,side,seed_value)),19)
			if dice in [0,1,2]:continue
			var at:=start+along*float(index)
			var origin:=at.min(at+along*2.)
			# Keep the central 2-unit line on the exact boundary; one
			# additional grain is feathered inward, never a fake barrier.
			result.append(Rect2(origin,Vector2(2,2)))
			if dice in [4,5,6,7]:
				result.append(Rect2(origin+inward*2.,Vector2(2,2)))
	return result

static func boundary_texture(bounds:Rect2,marks:Array[Rect2])->Dictionary:
	var rect:=bounds.grow(4.)
	var img:=Image.create_empty(roundi(rect.size.x*.5),roundi(rect.size.y*.5),false,Image.FORMAT_RGBA8)
	for mark:Rect2 in marks:
		var cell:=Vector2i(((mark.position-rect.position)*.5).round())
		if Rect2i(Vector2i.ZERO,img.get_size()).has_point(cell):img.set_pixelv(cell,Color(.827,.816,.741,.94))
	return {"texture":ImageTexture.create_from_image(img),"rect":rect}

static func sun_shadow_ready(species:int,slot:int)->bool:
	return _sun_shadows.has(Vector2i(species,slot))

# Height slices derive from the source alpha rather than a single
# full-height trunk cylinder. Disjoint major branches remain separate
# where possible. Circular volumes are an approximation in depth (the
# source is only 2D); sunlight additionally uses the precise silhouette.
static func volume(species:int)->Dictionary:
	if _volumes.has(species): return _volumes[species]
	var info:=tree(species)
	var img:Image=info.image
	var box:=img.get_used_rect()
	var anchor:Vector2=info.anchor
	var radius:float=TREE_RADII[species]
	var h:=tree_height(species)
	var row:Array=[1.,0.,0.,0.,3.,1.,0.,0.,0.,0.,0.,0.,0.,minf(h,20.),radius,radius*.7,0.,0.,0.,0.,0.,0.,0.,0.]
	var min_x:float=-radius
	var max_x:float=radius
	var max_depth:=radius
	var slice:=maxi(5,ceili(float(box.size.y)/12.))
	for lower in range(0,box.size.y,slice):
		var upper:=mini(lower+slice,box.size.y)
		var occupied:=PackedByteArray()
		occupied.resize(img.get_width())
		for yy in range(maxi(box.position.y,roundi(anchor.y)-upper+1),roundi(anchor.y)-lower+1):
			for x in range(box.position.x,box.end.x):
				if img.get_pixel(x,yy).a>.5: occupied[x]=1
		var left:=-1
		var right:=-1
		for x in range(box.position.x,box.end.x+5):
			if x<occupied.size() and occupied[x]>0:
				if left<0:left=x
				right=x
			elif left>=0 and x-right>4:
				var a:float=(float(left)-anchor.x)*2.
				var b:float=(float(right)-anchor.x+1.)*2.
				var center:float=(a+b)*.5
				var r:float=maxf(2.,(b-a)*.5)
				var z0:=float(lower)*h/float(box.size.y)
				var z1:=float(upper)*h/float(box.size.y)
				if row[0]<50.:
					row.append_array([3.,1.,0.,0.,center,0.,0.,0.,z0,z1,r,r,0.,0.,0.,0.,0.,0.,0.,0.])
					row[0]+=1.
					min_x=minf(min_x,center-r)
					max_x=maxf(max_x,center+r)
					max_depth=maxf(max_depth,r*.70)
				left=-1
				right=-1
	var result:Dictionary={"row":row,"bounds":Rect2(min_x,-max_depth,max_x-min_x,max_depth*2.)}
	_volumes[species]=result
	return result

static func shadow_texture()->ImageTexture:
	if _shadow_data!=null: return _shadow_data
	var count:=PropShadowData.ROWS.size()+TREE_RADII.size()
	var width:=PropShadowData.WIDTH
	var data:=PackedFloat32Array()
	data.resize(width*count*4)
	for y in PropShadowData.ROWS.size():
		var row:Array=PropShadowData.ROWS[y]
		for x in row.size(): data[y*width*4+x]=float(row[x])
	for i in TREE_RADII.size():
		var row:Array=volume(i).row
		for x in row.size(): data[(PropShadowData.ROWS.size()+i)*width*4+x]=float(row[x])
	_shadow_data=ImageTexture.create_from_image(Image.create_from_data(width,count,false,Image.FORMAT_RGBAF,data.to_byte_array()))
	return _shadow_data

# Seeded, domain-warped coherent ground cover, not circular binary
# masks with individual full-brightness grass pixels scattered inside.
static func forest_field(seed_value:int)->FastNoiseLite:
	var field:=FastNoiseLite.new()
	field.seed=int(seed_value%2147483647)
	field.frequency=.007
	field.fractal_octaves=2
	field.fractal_gain=.48
	field.domain_warp_enabled=true
	field.domain_warp_frequency=.004
	field.domain_warp_amplitude=22.
	field.domain_warp_fractal_octaves=1
	return field

static func forest_grass_mix(field:FastNoiseLite,local:Vector2)->float:
	# A broad transition and restrained maximum keep the forest floor
	# readable as one continuous surface, even where growth is denser.
	return .04+.40*smoothstep(-.40,.48,field.get_noise_2d(local.x,local.y))
# Preparation only reads independent CPU Images. No texture, static cache or
# renderer state is accessed by the worker.
static func ground_sources()->Array[Image]:
	return [_image(TERRAIN_PATH+"forest_floor.png"),_image(TERRAIN_PATH+"grass.png"),_image(TERRAIN_PATH+"dirt_path.png")]

static func ground_key(plan:Dictionary,extent:Rect2)->String:
	return str([plan.seed,plan.terrain,plan.axis,extent])

static func ground_cached(plan:Dictionary,extent:Rect2)->bool:
	return _ground_cache.has(ground_key(plan,extent))

static func ground_image(plan:Dictionary,extent:Rect2,source:Array[Image],cancelled:=Callable())->Image:
	var dims:=Vector2i(extent.size*.5)
	var forest:=source[0]
	var grass:=source[1]
	var dirt:=source[2]
	var out:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var axis:Vector2=plan.axis
	var center:Vector2=plan.bounds.get_center()
	var seed_value:int=plan.seed
	var terrain:String=plan.terrain
	var is_forest:=terrain=="forest"
	var is_road:=terrain=="road"
	var forest_cover:=forest_field(seed_value) if is_forest else null
	var base:Image=forest if is_forest else grass
	var base_width:=base.get_width()
	var base_height:=base.get_height()
	var grass_width:=grass.get_width()
	var grass_height:=grass.get_height()
	var dirt_width:=dirt.get_width()
	var dirt_height:=dirt.get_height()
	# The unmodified plains/road base is an exact repeated native tile.
	# Blit it in C++ once per tile instead of one get/set Color conversion
	# per texel. The rare original dither edits still use the same math.
	if not is_forest:
		for tile_y in range(0,dims.y,base_height):
			if cancelled.is_valid() and cancelled.call():return null
			for tile_x in range(0,dims.x,base_width):
				out.blit_rect(base,Rect2i(0,0,mini(base_width,dims.x-tile_x),mini(base_height,dims.y-tile_y)),Vector2i(tile_x,tile_y))
	var meadow_cells:=PackedColorArray()
	if is_forest:
		meadow_cells.resize(grass_width*grass_height)
		for y in grass_height:
			for x in grass_width:meadow_cells[y*grass_width+x]=grass.get_pixel(x,y).darkened(.07)
	for y in dims.y:
		if y%8==0 and cancelled.is_valid() and cancelled.call():return null
		var base_y:=y%base_height
		var grass_y:=y%grass_height
		var dirt_y:=y%dirt_height
		var vein_y:=sin(float(y)*.028)*2.
		var vein_cos:=cos(float(y)*.049)
		for x in dims.x:
			var noise:=posmod(hash(Vector3i(x,y,seed_value)),256)/255.
			# Vein math cannot affect the other 97% of texels.
			var lighter:=noise>.97 and sin(float(x)*.037+vein_y)*vein_cos>.38
			var darker:=noise<.014
			var pixel:Color
			if is_forest:
				var local:=extent.position+Vector2(x,y)*2.-center
				pixel=base.get_pixel(x%base_width,base_y).lerp(meadow_cells[grass_y*grass_width+x%grass_width],forest_grass_mix(forest_cover,local))
			else:
				var road_dirt:=false
				var road_edge:=false
				if is_road:
					var local:=extent.position+Vector2(x,y)*2.-center
					var cross:=local.cross(axis)
					# The meander is at most 7 and both effects terminate
					# by 46. Preserve the exact old equations near either
					# edge; distant texels cannot possibly be affected.
					if absf(cross)<53.01:
						var along:=local.dot(axis)
						var across:=absf(cross-7.*sin(along*.025))
						road_dirt=across<30.+8.*sin(along*.037)+noise*8.
						road_edge=not road_dirt and across<46. and noise>.78
				if not road_dirt and not road_edge and not lighter and not darker:continue
				pixel=dirt.get_pixel(x%dirt_width,dirt_y).darkened(.05) if road_dirt else base.get_pixel(x%base_width,base_y)
				if road_edge:pixel=pixel.darkened(.15)
			if lighter:pixel=pixel.lightened(.045)
			elif darker:pixel=pixel.darkened(.055)
			out.set_pixel(x,y,pixel)
	return out

static func cache_ground(plan:Dictionary,extent:Rect2,image:Image)->ImageTexture:
	var key:=ground_key(plan,extent)
	if _ground_cache.has(key):return _ground_cache[key]
	var texture:=ImageTexture.create_from_image(image)
	# Retain the most recently prepared arena without clearing unrelated
	# cached resumes when a fourth encounter is visited.
	if _ground_cache.size()>=3:_ground_cache.erase(_ground_cache.keys()[0])
	_ground_cache[key]=texture
	return texture

static func ground(plan:Dictionary,extent:Rect2)->ImageTexture:
	var key:=ground_key(plan,extent)
	if _ground_cache.has(key):return _ground_cache[key]
	return cache_ground(plan,extent,ground_image(plan,extent,ground_sources()))
