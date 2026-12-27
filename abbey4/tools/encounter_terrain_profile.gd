extends SceneTree
const Art=preload("res://expedition/wilderness_art.gd")
const Bounds=preload("res://expedition/wilderness_bounds.gd")
func _initialize()->void:run.call_deferred()
# Historical pre-optimization native recipe, deliberately direct and independent.
func reference_ground(plan:Dictionary,extent:Rect2,source:Array[Image],cancelled:=Callable())->Image:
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
	var forest_cover:=Art.forest_field(seed_value) if is_forest else null
	var base:Image=forest if is_forest else grass
	var base_width:=base.get_width()
	var base_height:=base.get_height()
	var grass_width:=grass.get_width()
	var grass_height:=grass.get_height()
	var dirt_width:=dirt.get_width()
	var dirt_height:=dirt.get_height()
	for y in dims.y:
		if y%8==0 and cancelled.is_valid() and cancelled.call():return null
		var base_y:=y%base_height
		var grass_y:=y%grass_height
		var dirt_y:=y%dirt_height
		var vein_y:=sin(float(y)*.028)*2.
		var vein_cos:=cos(float(y)*.049)
		for x in dims.x:
			var world:=extent.position+Vector2(x,y)*2.
			var local:=world-center
			var noise:=posmod(hash(Vector3i(x,y,seed_value)),256)/255.
			var pixel:=base.get_pixel(x%base_width,base_y)
			if is_forest:
				var meadow:=grass.get_pixel(x%grass_width,grass_y).darkened(.07)
				pixel=pixel.lerp(meadow,Art.forest_grass_mix(forest_cover,local))
			if is_road:
				var along:=local.dot(axis)
				var across:=absf(local.cross(axis)-7.*sin(along*.025))
				if across<30.+8.*sin(along*.037)+noise*8.:
					pixel=dirt.get_pixel(x%dirt_width,dirt_y)
					pixel=pixel.darkened(.05)
				elif across<46. and noise>.78: pixel=pixel.darkened(.15)
			# Sparse clusters and short grass blades at true native pitch,
			# with restrained value changes rather than map-scale details.
			var vein:=sin(float(x)*.037+vein_y)*vein_cos
			if vein>.38 and noise>.97:
				pixel=pixel.lightened(.045)
			elif noise<.014: pixel=pixel.darkened(.055)
			out.set_pixel(x,y,pixel)
	return out

func run()->void:
	var source:=Art.ground_sources()
	var bounds:=Bounds.WIDE
	var extent:=bounds.grow(Bounds.TERRAIN_MARGIN)
	var bad:=0
	for terrain:String in ["road","plains","forest"]:
		var before:Array[float]=[];var after:Array[float]=[]
		for i in 4:
			var plan:Dictionary={"seed":hash(i*96846),"terrain":terrain,"axis":Vector2.from_angle(i*TAU/8.),"bounds":bounds}
			var time:=Time.get_ticks_usec();var original:Image=reference_ground(plan,extent,source);before.append((Time.get_ticks_usec()-time)/1000.)
			time=Time.get_ticks_usec();var candidate:Image=Art.ground_image(plan,extent,source);after.append((Time.get_ticks_usec()-time)/1000.)
			if original.get_data()!=candidate.get_data():bad+=1;print("DIFF ",terrain," ",i)
		before.sort();after.sort();print("TERRAIN ",terrain," old ",before," new ",after)
	for terrain:String in ["road","plains","forest"]:
		var legacy_plan:Dictionary={"seed":-4987,"terrain":terrain,"axis":Vector2(-1.,1.).normalized(),"bounds":Bounds.LEGACY}
		var legacy_extent:=Bounds.LEGACY.grow(Bounds.TERRAIN_MARGIN)
		if Art.ground_image(legacy_plan,legacy_extent,source).get_data()!=reference_ground(legacy_plan,legacy_extent,source).get_data():bad+=1
	var cancel:=func():return true
	var sample:Dictionary={"seed":1,"terrain":"road","axis":Vector2.RIGHT,"bounds":bounds}
	if Art.ground_image(sample,extent,source,cancel)!=null:bad+=1
	print("Encounter terrain audit: 16 checks, ",bad," failures");quit(bad)
