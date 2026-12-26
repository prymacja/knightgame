extends RefCounted
## Short flame tongues follow the actual animated alpha silhouette. Spark births
## are keyed by time slots, but their world positions are detached.
const Burn=preload("res://burn_status.gd")
const Torch=preload("res://torch_flame.gd")
var states:Dictionary={}
var sparks:Array[Dictionary]=[]

func advance(dt:float,game)->void:
	for actor in states.keys():
		if not is_instance_valid(actor) or actor.hp<=0. or not Burn.active(actor) or (actor!=game and not game.enemies.has(actor)):
			states.erase(actor)
	for i in range(sparks.size()-1,-1,-1):
		var spark:=sparks[i]
		spark.age+=dt
		if spark.age>=spark.life:
			sparks.remove_at(i)
		else:
			spark.position+=spark.velocity*dt

func _site(painter,actor,foot:Vector2,relative:Vector2,hero:bool,used:Array[Vector2]=[])->Vector2:
	var nominal:Vector2
	var image:Image
	var top:Vector2
	var shape:Array=[]
	var bitmap:BitMap
	if hero:
		nominal=foot+Vector2(relative.x*10.,-76.*relative.y)
		if not painter.directional:return nominal.snapped(Vector2(2,2))
		image=painter.knight.pixels
		top=foot.snapped(Vector2(2,2))-Vector2(painter.knight.ANCHOR)*2.
	else:
		shape=painter.enemy_poses.get(actor,[])
		if shape.is_empty():return Vector2.INF
		var height:float=76. if actor.creature=="bandit" else clampf(Rect2(shape[0]).size.y,34.,180.)
		nominal=foot+Vector2(relative.x*actor.radius*.74,-height*relative.y)
		# Human poses stream into a reused texture each frame. Its texture
		# identity cannot identify the current silhouette; sample the live
		# native visible image (not the separate combat body-only mask).
		if actor.creature=="bandit" and actor.bandit_rig!=null:image=actor.bandit_rig.pixels
		else:bitmap=painter._mask(shape[1])
	# Search from the intended anatomy site over a tiny native-pixel box,
	# never spawning the flame in the open between a wing/arm and body.
	var base:=nominal.snapped(Vector2(2,2))
	for offset in _nearest_offsets():
		var candidate:=base+Vector2(offset)*2.
		var available:=true
		for earlier in used:
			if candidate.distance_squared_to(earlier)<64.:
				available=false
				break
		if not available:continue
		if hero:
			var pixel:=Vector2i(((candidate-top)*.5).floor())
			if Rect2i(Vector2i.ZERO,image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a>.5:return candidate
		else:
			var inv:Transform2D=shape[2]
			var region:Rect2=shape[3]
			var pixel:=inv*candidate-Vector2(shape[4])+region.position
			if not region.has_point(pixel):continue
			var index:=Vector2i(pixel.floor())
			if image!=null:
				if Rect2i(Vector2i.ZERO,image.get_size()).has_point(index) and image.get_pixelv(index).a>.5:return candidate
			elif bitmap.get_bitv(index):return candidate
	return Vector2.INF

var nearest:Array[Vector2i]=[]
func _nearest_offsets()->Array[Vector2i]:
	if nearest.is_empty():
		for y in range(-7,8):
			for x in range(-7,8):nearest.append(Vector2i(x,y))
		nearest.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	return nearest

func _stamp(painter,texture:Texture2D,source:Rect2,destination:Rect2,lift:float)->void:
	painter.draw_texture_rect_region(texture,destination,source,painter.view_clip_tint(Color(1.,1.,0.)))
	RenderingServer.canvas_item_add_texture_rect_region(painter.surface_canvas,destination,texture.get_rid(),source,painter.view_clip_tint(Color(clampf(lift/100.,0.,1.),0.,Burn.MATERIAL_TAG)))

func draw_actor(painter,actor,foot:Vector2,hero:=false)->void:
	if actor.hp<=0. or not Burn.active(actor):return
	if not states.has(actor):
		states[actor]={"seed":hash([Vector2i(foot),painter.game.clock]),"slots":{}}
	var state:Dictionary=states[actor]
	state.presented_foot=foot
	var small:bool=not hero and actor.creature=="small_demon"
	var cell:=Burn.SMALL_CELL if small else Burn.CELL
	var channels:=Burn.channel_count(small,not hero and (actor.dragon or actor.creature=="drake"))
	var texture:=Burn.texture(small)
	var ground:Vector2=painter.game.player if hero else actor.pos
	var used:Array[Vector2]=[]
	for channel in channels:
		var burst:=Burn.burst_at(painter.game.clock,state.seed,channel)
		if burst.is_empty():continue
		var site:=_site(painter,actor,foot,burst.site,hero,used)
		if not site.is_finite():continue
		used.append(site)
		var region:=Rect2(Vector2(burst.frame*cell.x,0),Vector2(cell))
		var corner:Vector2=(site-Vector2(cell.x,cell.y*2-2)).snapped(Vector2(2,2))
		_stamp(painter,texture,region,Rect2(corner,Vector2(cell)*2.),ground.y-site.y)
		if state.slots.get(channel,-2147483648)==burst.slot:continue
		state.slots[channel]=burst.slot
		var rng:=RandomNumberGenerator.new()
		rng.seed=burst.seed
		for i in (2 if small else 3):
			if sparks.size()>=Burn.SPARK_BUDGET:break
			sparks.append({"position":site+Vector2(rng.randf_range(-4.,4.),-4.),"velocity":Vector2(rng.randf_range(-13.,13.),rng.randf_range(-37.,-18.)),"age":0.,"life":rng.randf_range(.45,Burn.SPARK_LIFETIME),"ground_y":ground.y})

	state.presented_sites=used

func draw_spark(painter,spark:Dictionary)->void:
	var at:Vector2=Vector2(spark.position).snapped(Vector2(2,2))
	var tone:=clampi(floori(4.*spark.age/spark.life),0,3)
	_stamp(painter,Torch.SPARKS,Rect2(Vector2(tone,0),Vector2.ONE),Rect2(at,Vector2(2,2)),float(spark.ground_y)-at.y)
