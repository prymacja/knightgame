extends RefCounted

# Ephemeral decorative inhabitants. No saved state, inventory, combat or
# pathfinding ownership is attached to these actors.
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Arms=preload("res://heraldry.gd")
const Garments=preload("res://garment_art.gd")
const Ease=preload("res://at_ease.gd")
const COUNT:=20
const TOWN_KNIGHTS:=3
const NATIVE_PITCH:=2.
const CACHE_LIMIT:=48
const FRAME_BUDGET:=2
const BUILD_BUDGET_USEC:=4000
const FOOT_RADIUS:=17.
const NaturalCloth=preload("res://natural_cloth.gd")
const NATURAL_DYES:=NaturalCloth.SWATCHES
const HABITS:=["habit_black","habit_brown","habit_white"]
const WHITE_COWL:=Color("d4c8ae")

var actors:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var area:=Rect2()
var obstacles:Array[Rect2]=[]
var renderers:Dictionary={}
var render_cursor:=0
var last_build_count:=0
var last_build_usec:=0
var total_builds:=0
var entry_seed:=0
var pose_costs:Dictionary={}
var initial_ms:=0.
var frame_serial:=0
var next_knight_build:=0

func _one(list:Array)->Variant:
	return list[rng.randi_range(0,list.size()-1)]

func _dye()->Color: return NaturalCloth.random_dye(rng)

func _male_base()->Dictionary:
	var look:Dictionary=Male.DEFAULT.duplicate(true)
	look.merge({"skin":0,"tunic":true,"garment":"","cloth":_dye(),"hood":"","coif_layer":"","padding_layer":"","mail_layer":"","chest":"","head":"","surcoat":false,"right_arm":"","left_arm":"","beard":rng.randf()<.5,"hair":rng.randf()<.9,"crest":""},true)
	look.hair_color=Color(_one(Male.BASIC_SWATCHES.hair_color))
	look.beard_color=look.hair_color
	return look

func _female_base()->Dictionary:
	return {"skin":0,"hair":true,"hairstyle":_one(Hair.STYLES.keys()),"hair_color":Color(_one(Hair.SWATCHES)),"garment":"medieval_dress","cloth":_dye(),"apron":rng.randf()<.5,"hood":"","hood_color":_dye(),"veil":false,"veil_color":_dye()}

func _look_for(role:String,crest:="")->Dictionary:
	var look:Dictionary
	match role:
		"woman","nun":
			look=_female_base()
			if role=="nun":
				var habit:String=_one(HABITS)
				look.garment="nun_"+habit
				look.cloth=Garments.shade(habit,2)
				look.apron=true
				look.hood="hood_up"
				look.hood_color=WHITE_COWL
				look.veil=true
				look.veil_color=Garments.shade(habit,2)
			else:
				var roll:=rng.randf()
				if roll<.25: look.hood="hood_down"
				elif roll<.5:
					look.hood="hood_up"
					look.hood_color=WHITE_COWL
					look.veil=true
			return look
		"elder":
			var female_hair:=rng.randf()<.5
			return {"skin":0,"cloth":Color(_one(Elder.CLOTH_SWATCHES)),"hairstyle":_one(Hair.STYLES.keys() if female_hair else Elder.MALE_HAIRSTYLES.keys()),"hair_color":Color(_one(["74716a","a7a196","c3b9a2","aaa59a"]))}
		"knight":
			look=Male.random_look(rng)
			look.skin=0
			look.tunic=true
			look.garment=""
			look.surcoat=true
			look.plain_surcoat=false
			look.crest=crest
			# Every knight has a weapon, a heraldic shield and some armor.
			var weapon:String=_one(["sword","spear","mace"])
			var shield:String=_one(["shield","wooden_shield","round_wooden_shield"])
			var left:=rng.randf()<.5
			look.right_arm=shield if left else weapon
			look.left_arm=weapon if left else shield
			if look.chest=="" and look.padding_layer=="" and look.mail_layer=="": look.chest="chestplate"
			return look
		_:
			look=_male_base()
			if role=="priest":
				look.garment="cassock"
			elif role=="monk":
				# Use the separate native hood layer, in the same habit dye.

				look.garment=str(_one(HABITS))
				look.hood="hood_up" if rng.randf()<.5 else "hood_down"
				look.hood_color=Garments.shade(look.garment,2)
			else:
				var roll:=rng.randf()
				if roll<.25: look.hood="hood_up"
				elif roll<.5: look.hood="hood_down"
				elif roll<.75: look.hood="cap"
				look.hood_color=_dye()
			return look

func _body(role:String)->String:
	return "female" if role in ["woman","nun"] else ("elder" if role=="elder" else "male")

func _blocked(p:Vector2)->bool:
	if not area.has_point(p): return true
	for box:Rect2 in obstacles:
		if box.has_point(p): return true
	return false

func _spot(player:Vector2)->Vector2:
	# Best-of-candidates fills the open map rather than clustering all
	# inhabitants in the middle or the first accessible corner.
	var best:=Vector2.INF
	var best_gap:=-1.
	for i in 64:
		var p:=Vector2(rng.randf_range(area.position.x,area.end.x),rng.randf_range(area.position.y,area.end.y)).snapped(Vector2(2,2))
		if _blocked(p): continue
		var gap:=p.distance_squared_to(player)
		for actor:Dictionary in actors: gap=minf(gap,p.distance_squared_to(actor.position))
		if gap>best_gap:
			best=p
			best_gap=gap
	return best

func populate(town:bool,bounds:Rect2,solid:Array[Rect2],player:Vector2,seed_value:=-1,offers:Array[Dictionary]=[])->void:
	var initial_started:=Time.get_ticks_usec()
	actors.clear()
	renderers.clear()
	pose_costs.clear()
	render_cursor=0
	last_build_count=0
	total_builds=0
	if seed_value<0: rng.randomize()
	else: rng.seed=seed_value
	entry_seed=rng.seed
	area=bounds
	obstacles.clear()
	for box:Rect2 in solid: obstacles.append(box.grow(FOOT_RADIUS))
	var roles:Array[String]=["priest","monk","nun","elder","elder","man","woman"]
	while roles.size()<COUNT: roles.append("man" if rng.randf()<.5 else "woman")
	if town:
		for i in TOWN_KNIGHTS: roles.append("knight")
	# Randomize spawn order without using global RNG (game loot/layout streams
	# must remain independent); guaranteed groups stay present on every entry.
	for i in range(roles.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var role:=roles[i]
		roles[i]=roles[j]
		roles[j]=role
	var crests:Array=Arms.HOUSES.keys()
	var knight_slot:=0
	var recruitable_knights:=offers.filter(func(offer):return offer.role=="knight")
	for role:String in roles:
		var at:=_spot(player)
		if not at.is_finite(): continue
		var crest:=""
		var offer:Dictionary={}
		if role=="knight":
			if knight_slot<recruitable_knights.size():
				offer=recruitable_knights[knight_slot]
			else:
				if crests.is_empty(): crests=Arms.HOUSES.keys()
				var shape:=String(crests.pop_at(rng.randi_range(0,crests.size()-1)))
				crest=Arms.town_crest(knight_slot,rng,shape)
			knight_slot+=1
		var look:Dictionary=_look_for(role,crest) if offer.is_empty() else offer.look.duplicate(true)
		var actor:Dictionary={"role":role,"body":_body(role),"look":look,"position":at,"home":at,
			"target":at,"heading":rng.randi_range(0,7),"wait":rng.randf_range(.15,3.8),"walking":false,
			"speed":rng.randf_range(26.,38.) if role=="elder" else rng.randf_range(48.,78.),"phase":rng.randf_range(0.,8.),"cache":{},"pose":{},"at_ease":false,"until_ease":rng.randf_range(8.,18.) if role=="knight" else 0.}
		if not offer.is_empty():
			actor.offer_id=offer.id
			actor.name=offer.name
			actor.cognomen=offer.cognomen
		actors.append(actor)
		# Everyone has a stable first frame before the settlement is shown.
		# Subsequent misses are serviced by the per-frame budget.
		_prepare_pose(actor,_pose_key(actor))
	initial_ms=float(Time.get_ticks_usec()-initial_started)/1000.

func remove_recruited_knight(id:String)->void:
	var index:=actors.find_custom(func(actor):return actor.get("offer_id","")==id)
	if index<0:return
	actors.remove_at(index)
	render_cursor=posmod(render_cursor,maxi(1,actors.size()))

func _clear_segment(a:Vector2,b:Vector2)->bool:
	var samples:=maxi(1,ceili(a.distance_to(b)/9.))
	for i in range(1,samples+1):
		if _blocked(a.lerp(b,float(i)/float(samples))): return false
	return true

func _choose_target(actor:Dictionary,player:Vector2)->void:
	for i in 16:
		var direction:=Vector2.from_angle(rng.randf_range(0.,TAU))
		var point:Vector2=actor.position+direction*rng.randf_range(46.,190.)
		# Most people linger in their own part of the settlement.
		if point.distance_to(actor.home)>300. or _blocked(point) or point.distance_to(player)<44.: continue
		if not _clear_segment(actor.position,point): continue
		var crowded:=false
		for other:Dictionary in actors:
			if not is_same(actor,other) and other.position.distance_squared_to(point)<1000.:
				crowded=true
				break
		if crowded: continue
		actor.at_ease=false
		actor.target=point
		actor.walking=true
		actor.heading=posmod(roundi(direction.angle()*8./TAU),8)
		return
	actor.wait=rng.randf_range(.4,1.3)

func _stop(actor:Dictionary,wait:float)->void:
	actor.target=actor.position
	actor.walking=false
	actor.wait=wait
	actor.at_ease=false
	if actor.role=="knight" and actor.until_ease<=0. and Ease.supported(actor.look):
		actor.at_ease=true
		actor.wait=rng.randf_range(5.,18.)
		actor.until_ease=rng.randf_range(12.,30.)

func _update_actor(actor:Dictionary,dt:float,player:Vector2)->void:
	if actor.role=="knight" and not actor.at_ease:
		actor.until_ease-=dt
	if not actor.walking:
		actor.wait-=dt
		if actor.wait<=0.:
			actor.at_ease=false
			_choose_target(actor,player)
	if actor.walking:
		var delta:Vector2=actor.target-actor.position
		var step:Vector2=delta.limit_length(float(actor.speed)*dt)
		var next:Vector2=actor.position+step
		var blocked:=_blocked(next)
		# NPCs never become solid actors. They avoid the player's feet and
		# one another, stepping away if the player walks into their space.
		var player_gap:float=actor.position.distance_squared_to(player)
		if next.distance_squared_to(player)<28.*28. and next.distance_squared_to(player)<player_gap: blocked=true
		if not blocked:
			for other:Dictionary in actors:
				if is_same(actor,other): continue
				var gap:float=next.distance_squared_to(other.position)
				if gap<30.*30. and gap<actor.position.distance_squared_to(other.position):
					blocked=true
					break
		if blocked: _stop(actor,rng.randf_range(.25,.9))
		else:
			actor.position=next
			if step.length_squared()>.01: actor.heading=posmod(roundi(step.angle()*8./TAU),8)
			if delta.length_squared()<1.: _stop(actor,rng.randf_range(.7,3.5))
	var wanted:=_pose_key(actor)
	# A missing gait frame stays requested until serviced.
	if actor.cache.has(wanted) or actor.pose.get("key") == wanted:
		actor.phase+=dt*(6. if actor.walking else 1.7)

func _pose_key(actor:Dictionary)->Vector3i:
	if actor.get("at_ease",false): return Vector3i(actor.heading,0,2)
	var stride:=2 if actor.body=="male" else 1
	var frames:=4 if actor.walking else 2
	if stride==1: frames*=2
	var frame:=posmod(int(actor.phase),frames)*stride
	return Vector3i(actor.heading,frame,int(actor.walking))

func _renderer(body:String):
	if not renderers.has(body):
		match body:
			"female": renderers[body]=Female.new()
			"elder": renderers[body]=Elder.new()
			_: renderers[body]=Male.new()
	return renderers[body]

func _prepare_pose(actor:Dictionary,key:Vector3i)->void:
	var pose_started:=Time.get_ticks_usec()
	var rig=_renderer(actor.body)
	rig.look=actor.look.duplicate(true)
	rig.render("Walk" if key.z==1 else ("AtEase" if key.z==2 else "Idle"),key.y,key.x,0.)
	# Only knights have half-texel heraldry; all other figures use the
	# exact original native canvas and integer 2x nearest screen pitch.
	var detailed:bool=actor.role=="knight"
	var pixels:Image=rig.fine_pixels() if detailed else rig.pixels
	var used:=pixels.get_used_rect()
	if not used.has_area(): return
	var pitch:=1. if detailed else NATIVE_PITCH
	var crop:=pixels.get_region(used)
	var pose:Dictionary={"texture":ImageTexture.create_from_image(crop),"offset":Vector2(used.position)*pitch-Vector2(rig.ANCHOR)*NATIVE_PITCH,"size":Vector2(used.size)*pitch,"key":key,"pitch":pitch}
	var cache:Dictionary=actor.cache
	if cache.size()>=CACHE_LIMIT: cache.erase(cache.keys()[0])
	cache[key]=pose
	actor.pose=pose
	total_builds+=1
	var samples:Array=pose_costs.get_or_add(actor.role,[])
	if samples.size()>=128: samples.pop_front()
	samples.append(float(Time.get_ticks_usec()-pose_started)/1000.)

func advance(dt:float,player:Vector2)->void:
	if actors.is_empty(): return
	for actor:Dictionary in actors:
		_update_actor(actor,dt,player)
		var key:=_pose_key(actor)
		if actor.cache.has(key): actor.pose=actor.cache[key]
	# Never build all figures on the same display frame. The previous
	# authored pose remains visible until its next cached pose is ready.
	var start:=Time.get_ticks_usec()
	frame_serial+=1
	last_build_count=0
	for i in actors.size():
		var actor:Dictionary=actors[render_cursor]
		var key:=_pose_key(actor)
		if actor.cache.has(key) or (actor.role=="knight" and frame_serial<next_knight_build):
			render_cursor=(render_cursor+1)%actors.size()
			continue
		# One expensive Wardrobe raster per frame. Cheap female/elder
		# frames may share the same budget, but not precede a male build.
		if actor.body=="male" and last_build_count>0: break
		render_cursor=(render_cursor+1)%actors.size()
		_prepare_pose(actor,key)
		last_build_count+=1
		if actor.role=="knight": next_knight_build=frame_serial+4
		if actor.body=="male" or last_build_count>=FRAME_BUDGET or Time.get_ticks_usec()-start>=BUILD_BUDGET_USEC: break
	last_build_usec=Time.get_ticks_usec()-start

func draw_actor(canvas:Control,actor:Dictionary)->void:
	if actor.pose.is_empty(): return
	var foot:Vector2=Vector2(actor.position).snapped(Vector2.ONE*NATIVE_PITCH)
	canvas.draw_rect(Rect2(foot-Vector2(13,2),Vector2(26,5)),Color(0,0,0,.24))
	canvas.draw_texture_rect(actor.pose.texture,Rect2(foot+Vector2(actor.pose.offset),actor.pose.size),false)