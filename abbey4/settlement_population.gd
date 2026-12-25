extends RefCounted

# Ephemeral settlement inhabitants have a projected foot-level collision.
# They have no saved state, inventory or combat ownership.
# Disease is the one persistent consequence of physical leper contact,
# signalled to the owning travel stage rather than storing player state here.
signal leper_contacted
const Leper=preload("res://leper_art.gd")
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Arms=preload("res://heraldry.gd")
const Garments=preload("res://garment_art.gd")
const Ease=preload("res://at_ease.gd")
const COUNT:=20
const LEPER_COUNT:=1
const LEPER_VARIANTS:=9
const TOWN_KNIGHTS:=3
const NATIVE_PITCH:=2.
const CACHE_LIMIT:=48
const FRAME_BUDGET:=2
const BUILD_BUDGET_USEC:=4000
const FOOT_RADIUS:=17.
# Same ground-plane convention as the actor art: depth foreshortens.
const COLLISION_ASPECT:=Vector2(1.,.58)
const PLAYER_RADIUS:=13.
var player_contact_radius:=PLAYER_RADIUS
var player_contact_axis:=Vector2.ZERO
const RESIDENT_RADIUS:=11.
const ELDER_RADIUS:=9.
const KNIGHT_RADIUS:=13.
# Native anatomical ground geometry of the crawl rig, directly from
# asset_sources/lepers/bake.py: hip to shoulder, both bandaged knees,
# and each hand's planted stroke over the eight walking frames. Keep
# the low torso narrow and preserve the separate off-axis hand lobes.
# Coordinates are local native (lateral, forward), then radius; each
# is projected onto the game's ground plane at the rig's .51 depth.
const CRAWLER_GROUND_FORESHORTEN:=.51
const CRAWLER_CONTACT_PARTS:=[
	[Vector2(0.,-6.1),Vector2(0.,6.2),4.4],
	[Vector2(-2.45,-9.6),Vector2(2.45,-9.6),2.2],
	[Vector2(-5.5,6.6),Vector2(-5.5,12.),1.3],
	[Vector2(5.5,6.6),Vector2(5.5,12.),1.3],
]
const CONTACT_MARGIN:=.12
const MAX_MOVE_SAMPLE:=3.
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
		"leper":
			return {"skin":0,"variant":rng.randi_range(0,LEPER_VARIANTS-1),"missing_side":-1 if rng.randf()<.5 else 1}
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
	if role=="leper":return "leper"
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
	for i in LEPER_COUNT:roles.append("leper")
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
			"speed":_resident_speed(role,look),"phase":rng.randf_range(0.,8.),"cache":{},"pose":{},"at_ease":false,"until_ease":rng.randf_range(8.,18.) if role=="knight" else 0.}
		if not offer.is_empty():
			actor.offer_id=offer.id
			actor.name=offer.name
			actor.cognomen=offer.cognomen
		actors.append(actor)
		# Everyone has a stable first frame before the settlement is shown.
		# Subsequent misses are serviced by the per-frame budget.
		_prepare_pose(actor,_pose_key(actor))
	initial_ms=float(Time.get_ticks_usec()-initial_started)/1000.

# Single-leg hobbling and crawling cover much less ground than ordinary
# steps. The missing-arm resident walks at the existing adult speed.
func _resident_speed(role:String,look:Dictionary)->float:
	if role=="leper":
		var variant:int=look.get("variant",0)
		if variant<3:return rng.randf_range(14.,21.)
		if variant>=6:return rng.randf_range(10.,15.)
	return rng.randf_range(26.,38.) if role=="elder" else rng.randf_range(48.,78.)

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

# Collision uses an ellipse at the person’s feet, not the rectangular
# sprite bounds (which may contain a spear, dress or cape). Converting
# screen displacement back to ground coordinates gives a circle test.
func _crawler(actor:Dictionary)->bool:
	return actor.role=="leper" and int(actor.look.variant)>=6

func _radius(actor:Dictionary)->float:
	if _crawler(actor):return 14.
	return KNIGHT_RADIUS if actor.role=="knight" else ELDER_RADIUS if actor.role=="elder" else RESIDENT_RADIUS

func _player_resident_radius(actor:Dictionary)->float:
	# The prone witness already subtracts each anatomical part's radius.
	return 0. if _crawler(actor) else _radius(actor)

func _gap(a:Vector2,b:Vector2)->float:
	return ((a-b)/COLLISION_ASPECT).length()

func _player_anchor(at:Vector2,center:Vector2)->Vector2:
	if player_contact_axis.length_squared()<.001:return center
	var axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()
	var relative:Vector2=(at-center)/COLLISION_ASPECT
	return center+axis*clampf(relative.dot(axis),-26.,26.)*COLLISION_ASPECT

func _player_gap(at:Vector2,center:Vector2)->float:
	return _gap(at,_player_anchor(at,center))

# Prone lepers occupy an elongated ground footprint. Transform the
# actual art's ground-plane direction into the same isotropic contact
# space already used by standing residents and the horse's long axis.
# Retain the old exact point contact path for every other resident.
func _crawler_witness(actor:Dictionary,at:Vector2,center:Vector2,heading:=-1)->Dictionary:
	var h:int=actor.heading if heading<0 else heading
	var forward:=Vector2.from_angle(h*TAU/8.)
	var projection:=Vector2(NATIVE_PITCH,NATIVE_PITCH*CRAWLER_GROUND_FORESHORTEN)/COLLISION_ASPECT
	var origin:=at/COLLISION_ASPECT
	var c:=center/COLLISION_ASPECT
	var mounted:=player_contact_axis.length_squared()>=.001
	var horse_axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()*26. if mounted else Vector2.ZERO
	var best_gap:=INF
	var result:Dictionary={}
	for part:Array in CRAWLER_CONTACT_PARTS:
		# Source raster uses anatomical lateral = forward rotated +90,
		# and local y = forward. This is a true rotated/reflected basis.
		var a:=origin+(forward*float(part[0].y)+forward.rotated(PI*.5)*float(part[0].x))*projection
		var b:=origin+(forward*float(part[1].y)+forward.rotated(PI*.5)*float(part[1].x))*projection
		var radius:float=part[2]*NATIVE_PITCH
		var one:=Geometry2D.get_closest_point_to_segment(c,a,b)
		var two:=c
		if mounted:
			var nearest:=Geometry2D.get_closest_points_between_segments(a,b,c-horse_axis,c+horse_axis)
			one=nearest[0]
			two=nearest[1]
		var gap:=one.distance_to(two)-radius
		if gap<best_gap:
			best_gap=gap
			result={"resident":one*COLLISION_ASPECT,"player":two*COLLISION_ASPECT,"radius":radius,"gap":gap}
	return result

func _resident_player_gap(actor:Dictionary,at:Vector2,center:Vector2,heading:=-1)->float:
	if not _crawler(actor):return _player_gap(at,center)
	return _crawler_witness(actor,at,center,heading).gap

# Translate the entire resting body until every ground part is clear.
# A shift can contact two lobes in one sample, so use the worst actual
# penetration and re-evaluate after each bounded correction. The existing
# transactional shift still enforces the original displacement budget.
func _crawler_shove(actor:Dictionary,at:Vector2,center:Vector2,step:Vector2,turn:float)->Vector2:
	var dest:=at
	for i in 5:
		var witness:=_crawler_witness(actor,dest,center)
		if float(witness.gap)>=player_contact_radius+CONTACT_MARGIN:return dest
		var away:=_normal(witness.resident,witness.player,step).rotated(turn)
		var desired:Vector2=witness.player+away*(player_contact_radius+float(witness.radius)+CONTACT_MARGIN)*COLLISION_ASPECT
		dest+=desired-Vector2(witness.resident)
	return dest

func _normal(a:Vector2,b:Vector2,fallback:Vector2)->Vector2:
	var offset:=(a-b)/COLLISION_ASPECT
	if offset.length_squared()<.0001:offset=fallback/COLLISION_ASPECT
	return offset.normalized() if offset.length_squared()>.0001 else Vector2.RIGHT

# Transactionally displace one person and, if necessary, the nearby person
# they bump. A failed chain is discarded, not partly applied. Raised scenery
# and settlement bounds remain solid for residents, and every displacement
# is limited to a small multiple of the knight's own walking step.
func _shift(index:int,desired:Vector2,positions:Array[Vector2],original:Array[Vector2],player_at:Vector2,limit:float,visited:Array[int])->bool:
	if visited.has(index) or desired.distance_to(original[index])>limit or not _clear_segment(positions[index],desired):return false
	if _resident_player_gap(actors[index],desired,player_at)<_player_resident_radius(actors[index])+player_contact_radius:return false
	var trial:Array[Vector2]=positions.duplicate()
	var chain:Array[int]=visited.duplicate()
	chain.append(index)
	trial[index]=desired
	for other in actors.size():
		if other==index:continue
		var radius:=_radius(actors[index])+_radius(actors[other])
		if _gap(trial[other],desired)>=radius:continue
		var away:=_normal(trial[other],desired,desired-original[index])
		var dest:=desired+away*(radius+CONTACT_MARGIN)*COLLISION_ASPECT
		if not _shift(other,dest,trial,original,player_at,limit,chain):return false
	positions.assign(trial)
	return true

func _push_step(from:Vector2,to:Vector2)->bool:
	if from.is_equal_approx(to):return true
	var needs_push:=false
	for actor:Dictionary in actors:
		if _resident_player_gap(actor,actor.position,to)<player_contact_radius+_player_resident_radius(actor):
			needs_push=true
			if actor.role=="leper":leper_contacted.emit()
	if not needs_push:return true
	var original:Array[Vector2]=[]
	for actor:Dictionary in actors:original.append(actor.position)
	var positions:Array[Vector2]=original.duplicate()
	var step:=to-from
	var limit:=step.length()*2.+CONTACT_MARGIN
	for index in actors.size():
		var actor:Dictionary=actors[index]
		var combined:=player_contact_radius+_player_resident_radius(actor)
		var gap:=_resident_player_gap(actor,positions[index],to)
		if gap>=combined:continue
		# An existing overlap (e.g. debug teleport or a new view) must be
		# escapable; never force the knight to walk deeper into the person.
		var old_gap:=_resident_player_gap(actor,original[index],from)
		if old_gap<combined and gap>old_gap:continue
		var base:=_player_anchor(positions[index],to)
		var prone:=_crawler(actor)
		var away:=_normal(positions[index],base,step)
		var moved:=false
		# Prefer straightforward pushing, then small lateral slips around
		# the knight when a resident reaches another person or a wall.
		for turn in [0.,.16,-.16,.32,-.32,.48,-.48,.65,-.65]:
			var dest:=base+away.rotated(float(turn))*(combined+CONTACT_MARGIN)*COLLISION_ASPECT
			# A prone person's contact is a union of several low anatomical
			# parts, rather than a circle centred on their pivot.
			if prone:dest=_crawler_shove(actor,positions[index],to,step,float(turn))
			var visited:Array[int]=[]
			if _shift(index,dest,positions,original,to,limit,visited):
				moved=true
				break
		if not moved:return false
	# Only the accepted candidate changes live positions. They take a
	# brief walking step in the shove direction, then resume idle/wandering.
	for index in actors.size():
		var displacement:=positions[index]-original[index]
		if displacement.length_squared()<.0001:continue
		var actor:Dictionary=actors[index]
		actor.position=positions[index]
		actor.target=positions[index]
		actor.walking=false
		actor.at_ease=false
		actor.pushed_for=.18
		actor.wait=.35
		# A prone person does not magically rotate their long footprint
		# during a lateral shove. Their own next target drives reorientation.
		if not _crawler(actor):actor.heading=posmod(roundi(displacement.angle()*8./TAU),8)
	return true

# Sample the player path at native-footprint scale even on a long frame.
# Contact is solid, but the knight can push a person or slide around them.
# Only town/village hosts call this method; the world map is unaffected.
func move_player(from:Vector2,requested:Vector2)->Vector2:
	if actors.is_empty():return requested
	var steps:=maxi(1,ceili(from.distance_to(requested)/MAX_MOVE_SAMPLE))
	var step:=(requested-from)/float(steps)
	var current:=from
	for i in steps:
		var target:=current+step
		if _push_step(current,target):current=target
		else:
			# Resolve axes independently so a diagonal move naturally slides
			# past a pinned resident rather than sticking at their shoulder.
			var x:=current+Vector2(step.x,0.)
			if _push_step(current,x):current=x
			var y:=current+Vector2(0.,step.y)
			if _push_step(current,y):current=y
	return current

func _choose_target(actor:Dictionary,player:Vector2)->void:
	for i in 16:
		var direction:=Vector2.from_angle(rng.randf_range(0.,TAU))
		var point:Vector2=actor.position+direction*rng.randf_range(46.,190.)
		# Most people linger in their own part of the settlement.
		var heading:=posmod(roundi(direction.angle()*8./TAU),8)
		var contact_radius:=player_contact_radius+_player_resident_radius(actor)
		if point.distance_to(actor.home)>300. or _blocked(point) or _resident_player_gap(actor,point,player,heading)<contact_radius+8.: continue
		if _crawler(actor):
			# Reject a turn that would swing the planted limbs inside the
			# player, even before the resident has moved their pivot.
			var turned:=_resident_player_gap(actor,actor.position,player,heading)
			if turned<contact_radius and turned<_resident_player_gap(actor,actor.position,player):continue
		if not _clear_segment(actor.position,point): continue
		var crowded:=false
		for other:Dictionary in actors:
			if not is_same(actor,other) and _gap(other.position,point)<_radius(other)+_radius(actor)+7.:
				crowded=true
				break
		if crowded: continue
		actor.at_ease=false
		actor.target=point
		actor.walking=true
		actor.heading=heading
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
	actor.pushed_for=maxf(0.,float(actor.get("pushed_for",0.))-dt)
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
		# Residents also obey the same physical contact while wandering;
		# they stop instead of walking through the knight or other people.
		var heading:int=actor.heading
		if step.length_squared()>.01:heading=posmod(roundi(step.angle()*8./TAU),8)
		var player_gap:=_resident_player_gap(actor,actor.position,player)
		var next_gap:=_resident_player_gap(actor,next,player,heading)
		if next_gap<player_contact_radius+_player_resident_radius(actor) and next_gap<player_gap:
			blocked=true
			if actor.role=="leper":leper_contacted.emit()
		if not blocked:
			var radius:=_radius(actor)
			for other:Dictionary in actors:
				if is_same(actor,other): continue
				var combined:=radius+_radius(other)
				# Reject only definitely distant pairs; close contacts retain
				# the exact original projected elliptical distance and order.
				var relative:Vector2=next-Vector2(other.position)
				if absf(relative.x)>combined+.001 or absf(relative.y)>combined*COLLISION_ASPECT.y+.001:continue
				var gap:=_gap(next,other.position)
				if gap<combined and gap<_gap(actor.position,other.position):
					blocked=true
					break
		if blocked: _stop(actor,rng.randf_range(.25,.9))
		else:
			actor.position=next
			actor.heading=heading
			if delta.length_squared()<1.: _stop(actor,rng.randf_range(.7,3.5))
	var wanted:=_pose_key(actor)
	# A missing gait frame stays requested until serviced.
	if actor.cache.has(wanted) or actor.pose.get("key") == wanted:
		var cadence:=6.
		if actor.role=="leper" and not int(actor.look.variant) in [3,4,5]:cadence=4.5
		actor.phase+=dt*(cadence if actor.walking or actor.pushed_for>0. else 1.7)

func _pose_key(actor:Dictionary)->Vector3i:
	if actor.get("at_ease",false): return Vector3i(actor.heading,0,2)
	var stride:=2 if actor.body=="male" else 1
	var in_motion:bool=actor.walking or float(actor.get("pushed_for",0.))>0.
	var frames:=4 if in_motion else 2
	if stride==1: frames*=2
	var frame:=posmod(int(actor.phase),frames)*stride
	return Vector3i(actor.heading,frame,int(in_motion))

func _renderer(body:String):
	if not renderers.has(body):
		match body:
			"female": renderers[body]=Female.new()
			"elder": renderers[body]=Elder.new()
			"leper": renderers[body]=Leper.new()
			_: renderers[body]=Male.new()
	return renderers[body]

func _prepare_pose(actor:Dictionary,key:Vector3i)->void:
	var pose_started:=Time.get_ticks_usec()
	var rig=_renderer(actor.body)
	rig.look=actor.look.duplicate(true)
	rig.render("Walk" if key.z==1 else ("AtEase" if key.z==2 else "Idle"),key.y,key.x,0.)
	# Crest pigment is native too. Storing doubled nearest-neighbor cells
	# wastes three texels per real pixel without changing the displayed art.
	var pixels:Image=rig.pixels
	var used:=pixels.get_used_rect()
	if not used.has_area(): return
	var pitch:=NATIVE_PITCH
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
		# True ground contact also catches a stationary overlap or a player
		# placed at the edge of a resident by a surface return. No sprite
		# rectangle/proximity contagion and no infectious healthy contact.
		if actor.role=="leper" and _resident_player_gap(actor,actor.position,player)<=player_contact_radius+_player_resident_radius(actor)+CONTACT_MARGIN+.001:
			leper_contacted.emit()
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

	canvas.draw_texture_rect(actor.pose.texture,Rect2(foot+Vector2(actor.pose.offset),actor.pose.size),false)