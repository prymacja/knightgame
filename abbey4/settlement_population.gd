extends RefCounted

# Ephemeral settlement inhabitants have a projected foot-level collision.
# They have no saved state, inventory or combat ownership.
# Disease is the one persistent consequence of physical leper contact,
# signalled to the owning travel stage rather than storing player state here.
signal leper_contacted
const Leper=preload("res://leper_art.gd")
const Stinky=preload("res://stinky_status.gd")
const HorseDrive=preload("res://horse_drive.gd")
const HorseArt=preload("res://horse_art.gd")
const SettlementAnimals=preload("res://settlement_animals.gd")
const MountedArt=preload("res://settlement_mounted_art.gd")
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Names=preload("res://settlement_names.gd")
const Arms=preload("res://heraldry.gd")
const Garments=preload("res://garment_art.gd")
const Ease=preload("res://at_ease.gd")
const COUNT:=20
const TOWN_KNIGHTS:=5
const TOWN_PEASANTS:=10
const TOWN_BURGHERS:=10
const TOWN_CLERGY:=10
const TOWN_COUNT:=TOWN_PEASANTS+TOWN_BURGHERS+TOWN_CLERGY+TOWN_KNIGHTS
const WardrobeSets=preload("res://settlement_wardrobes.gd")
const LEPER_COUNT:=1
const LEPER_VARIANTS:=9
const APPROACHING:="Approaching"
const APPROACH_CONTACTED:="Contacted"
const APPROACH_SPEED_LIMIT:=32.
const APPROACH_NAV_CELL:=16.
const APPROACH_REPLAN:=.60

const NATIVE_PITCH:=2.
const CACHE_LIMIT:=48
const FRAME_BUDGET:=2
const BUILD_BUDGET_USEC:=4000
const FOOT_RADIUS:=17.
# Same ground-plane convention as the actor art: depth foreshortens.
const COLLISION_ASPECT:=HorseDrive.SETTLEMENT_ASPECT
const PLAYER_RADIUS:=13.
var player_contact_radius:=PLAYER_RADIUS
var player_contact_axis:=Vector2.ZERO
var player_path_clear:Callable
var mounted_path_clear:Callable
var ambient:=SettlementAnimals.new()
var mounted_art:=MountedArt.new()
var mount_rng:=RandomNumberGenerator.new()
var parked_mount:=Vector2.INF
var parked_mount_heading:=Vector2.DOWN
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
# Optional authored open street/croft witnesses. Only real settlements
# supply them; isolated tests and the Leper arena preserve uniform sampling.
var resident_spawns:Array[Vector2]=[]
# Fixed geometry and parked/ambient bodies do not change during the
# initial roster roll. Keep the exact sampled point verdict locally.
var _spawn_clearance:Dictionary={}
var _spawn_gaps:Dictionary={}
var _cache_spawn_clearance:=false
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
var approach_grid:AStarGrid2D

func _one(list:Array)->Variant:
	return list[rng.randi_range(0,list.size()-1)]

func _dye()->Color: return NaturalCloth.random_dye(rng)

func _look_for(role:String,crest:="",town:=false)->Dictionary:
	match role:
		"leper":
			return {"skin":0,"variant":rng.randi_range(0,LEPER_VARIANTS-1),"missing_side":-1 if rng.randf()<.5 else 1}
		"knight":
			var look:=Male.random_look(rng)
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
			if look.chest=="" and look.padding_layer=="" and look.mail_layer=="":look.chest="chestplate"
			return look
		_:return WardrobeSets.roll(role,town,rng)

func _body(role:String)->String:
	if role=="leper":return "leper"
	return "female" if role in ["woman","nun"] else ("elder" if role in ["elder","bishop"] else "male")

func bind_parked_mount(center:Vector2,heading:Vector2)->void:
	if center!=parked_mount:
		approach_grid=null
	parked_mount=center
	parked_mount_heading=heading

func _parked_gap(p:Vector2)->float:
	return HorseDrive.settlement_gap(p,parked_mount,parked_mount_heading)

func _blocked(p:Vector2,ignore_parked:=false)->bool:
	if not area.has_point(p): return true
	# A parked horse is a noninfectious physical obstacle for residents,
	# not another player. Leper proximity therefore remains unchanged.
	if not ignore_parked and parked_mount.is_finite() and _parked_gap(p)<HorseDrive.SETTLEMENT_BODY_RADIUS+FOOT_RADIUS:return true
	for box:Rect2 in obstacles:
		if box.has_point(p): return true
	return false

# An actor already within the conservative parked margin can leave
# monotonically, but cannot move deeper into the occupied footprint.
func _blocked_step(at:Vector2,next:Vector2)->bool:
	return not ambient.clear_step(at,next,FOOT_RADIUS) or _blocked(next,true) or (parked_mount.is_finite() and _parked_gap(next)<HorseDrive.SETTLEMENT_BODY_RADIUS+FOOT_RADIUS and _parked_gap(next)<=_parked_gap(at))

func _spawn_clear(p:Vector2)->bool:
	if not _cache_spawn_clearance:return not _blocked(p) and ambient.clear_step(p,p,FOOT_RADIUS)
	if _spawn_clearance.has(p):return _spawn_clearance[p]
	var clear:=not _blocked(p) and ambient.clear_step(p,p,FOOT_RADIUS)
	if _spawn_clearance.size()<resident_spawns.size()+64:_spawn_clearance[p]=clear
	return clear

func _spawn_gap(p:Vector2,player:Vector2)->float:
	var gap:=p.distance_squared_to(player)
	var begin:=0
	# During populate, the actor list only grows and the player never
	# moves. Continue the exact previous minimum with just the appended
	# residents; a fresh query performs the original full scan.
	if _cache_spawn_clearance and _spawn_gaps.has(p):
		var saved:Array=_spawn_gaps[p]
		begin=int(saved[0]);gap=float(saved[1])
	for i in range(begin,actors.size()):gap=minf(gap,p.distance_squared_to(actors[i].position))
	if _cache_spawn_clearance and (_spawn_gaps.has(p) or _spawn_gaps.size()<resident_spawns.size()+64):_spawn_gaps[p]=[actors.size(),gap]
	return gap

func _spot(player:Vector2)->Vector2:
	# Best-of-candidates fills the open map rather than clustering all
	# inhabitants in the middle or the first accessible corner.
	var best:=Vector2.INF
	var best_gap:=-1.
	for i in 64:
		var p:=Vector2(rng.randf_range(area.position.x,area.end.x),rng.randf_range(area.position.y,area.end.y)).snapped(Vector2(2,2)) if resident_spawns.is_empty() else resident_spawns[rng.randi_range(0,resident_spawns.size()-1)]
		if not _spawn_clear(p): continue
		var gap:=_spawn_gap(p,player)
		if gap>best_gap:
			best=p
			best_gap=gap
	# A very unlucky sample should never silently omit an inhabitant
	# from a valid map. Only on that rare miss scan the same legal area.
	if not best.is_finite() or best_gap<64.*64.:
		for p:Vector2 in resident_spawns:
			if not _spawn_clear(p):continue
			var gap:=_spawn_gap(p,player)
			if gap>best_gap:best=p;best_gap=gap
	if not best.is_finite():
		for y:int in range(ceili(area.position.y),floori(area.end.y),12):
			for x:int in range(ceili(area.position.x),floori(area.end.x),12):
				var p:=Vector2(x,y).snapped(Vector2(2,2))
				if not _spawn_clear(p):continue
				var gap:=_spawn_gap(p,player)
				if gap>best_gap:best=p;best_gap=gap
	return best

static func ordinary_roles(town:bool,dice:RandomNumberGenerator)->Array[String]:
	if town:
		# Ten common peasants (including two elders and the ordinary leper),
		# ten burghers and ten clergy, plus five knights, of whom only one is offered by the Tavern.
		var peasants:Array[String]=["elder","elder","leper","peasant_man","peasant_woman"]
		while peasants.size()<TOWN_PEASANTS:peasants.append("peasant_man" if dice.randf()<.5 else "peasant_woman")
		var burghers:Array[String]=["burgher_man","burgher_woman","bard"]
		while burghers.size()<TOWN_BURGHERS:burghers.append("burgher_man" if dice.randf()<.5 else "burgher_woman")
		var clergy:Array[String]=["bishop","priest","monk","nun"]
		while clergy.size()<TOWN_CLERGY:clergy.append(["priest","monk","nun"][dice.randi_range(0,2)])
		var town_roles:Array[String]=peasants+burghers+clergy
		for i in TOWN_KNIGHTS:town_roles.append("knight")
		return town_roles
	var roles:Array[String]=["priest","monk","nun","elder","elder","man","woman"]
	for i in LEPER_COUNT:roles.append("leper")
	var visitors:=dice.randf()
	var knight_count:=2 if visitors<.10 else 1
	for i in knight_count:roles.append("knight")
	while roles.size()<COUNT:roles.append("man" if dice.randf()<.5 else "woman")
	return roles

func populate(town:bool,bounds:Rect2,solid:Array[Rect2],player:Vector2,seed_value:=-1,offers:Array[Dictionary]=[],leper_test:=false,wandering_lepers:=0)->void:
	var initial_started:=Time.get_ticks_usec()
	actors.clear()
	renderers.clear()
	approach_grid=null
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
	var roles:Array[String]=[]
	var leper_looks:Array[Dictionary]=[]
	if leper_test:
		# All fifteen genuinely distinct rig combinations (six unilateral
		# variants x both sides and three crawlers) appear on every entry;
		# five extra rolls give natural variety without omitting a type.
		for variant in LEPER_VARIANTS:
			if variant<6:
				for side:int in [-1,1]:leper_looks.append({"skin":0,"variant":variant,"missing_side":side})
			else:leper_looks.append({"skin":0,"variant":variant,"missing_side":-1})
		while leper_looks.size()<COUNT:leper_looks.append(_look_for("leper"))
		for i in range(leper_looks.size()-1,0,-1):
			var j:=rng.randi_range(0,i)
			var look:=leper_looks[i];leper_looks[i]=leper_looks[j];leper_looks[j]=look
		roles.resize(COUNT);roles.fill("leper")
	elif wandering_lepers>0:
		roles.resize(wandering_lepers);roles.fill("leper")
	else:roles=ordinary_roles(town,rng)
	# Randomize spawn order without using global RNG (game loot/layout streams
	# must remain independent); guaranteed groups stay present on every entry.
	for i in range(roles.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var role:=roles[i]
		roles[i]=roles[j]
		roles[j]=role
	var crests:Array=Arms.HOUSES.keys()
	var knight_slot:=0
	# Reserve the offered identities before generating any incidental names.
	# Every offered role is represented exactly once, preserving caste quotas
	# by matching a hireable woman's actual wardrobe set to her resident slot.
	var pending:=offers.duplicate()
	var used_names:Dictionary={}
	for candidate:Dictionary in offers:used_names[candidate.name]=true
	var name_rng:=RandomNumberGenerator.new()
	name_rng.seed=entry_seed ^ 0x4e50434e
	var titles:=Names.knight_titles()
	_spawn_clearance.clear();_spawn_gaps.clear()
	_cache_spawn_clearance=not resident_spawns.is_empty()
	for wardrobe_role:String in roles:
		var role:=wardrobe_role.get_slice("_",1) if wardrobe_role.begins_with("burgher_") or wardrobe_role.begins_with("peasant_") else wardrobe_role
		var at:=_spot(player)
		if not at.is_finite(): continue
		var crest:=""
		var offer:Dictionary={}
		var candidate_index:=pending.find_custom(func(candidate:Dictionary):
			return candidate.role==role and (role!="knight" or town) and (not town or role!="woman" or candidate.look.get("wardrobe_set",wardrobe_role)==wardrobe_role))
		if candidate_index>=0:offer=pending.pop_at(candidate_index)
		if role=="knight":
			if offer.is_empty():
				if crests.is_empty(): crests=Arms.HOUSES.keys()
				var shape:=String(crests.pop_at(rng.randi_range(0,crests.size()-1)))
				crest=Arms.town_crest(knight_slot,rng,shape,"" if town else "village-knight-%d"%knight_slot)
			knight_slot+=1
		var look:Dictionary=leper_looks.pop_back() if leper_test else (_look_for(wardrobe_role,crest,town) if offer.is_empty() else offer.look.duplicate(true))
		var actor:Dictionary={"role":role,"body":_body(role),"look":look,"position":at,"home":at,
			"target":at,"heading":rng.randi_range(0,7),"wait":rng.randf_range(.15,3.8),"walking":false,
			"speed":_resident_speed(role,look),"phase":rng.randf_range(0.,8.),"cache":{},"pose":{},"at_ease":false,"until_ease":rng.randf_range(8.,18.) if role=="knight" else 0.}
		if not offer.is_empty():
			actor.offer_id=offer.id
			actor.name=offer.name
			actor.cognomen=offer.cognomen
		else:
			actor.name=Names.pick_name(role,look,used_names,name_rng)
			used_names[actor.name]=true
			actor.cognomen=""
			if role=="knight":
				actor.cognomen=str(titles[name_rng.randi_range(0,titles.size()-1)])
			elif role=="bard":
				actor.cognomen=str(Names.BARD_TITLES[name_rng.randi_range(0,Names.BARD_TITLES.size()-1)])
		actor.display_name=Names.label(actor)
		if role=="leper":
			# The cosmetic seed never advances the resident RNG.
			Stinky.apply(actor,hash([entry_seed,actors.size(),look.variant,look.missing_side]))
		if leper_test:begin_approach(actor,player)
		actors.append(actor)
		# Everyone has a stable first frame before the settlement is shown.
		# Subsequent misses are serviced by the per-frame budget.
		_prepare_pose(actor,_pose_key(actor))
	_cache_spawn_clearance=false
	_spawn_clearance.clear();_spawn_gaps.clear()
	initial_ms=float(Time.get_ticks_usec()-initial_started)/1000.

# Mount ordinary male civilians only after completing the original
# resident/offer identity stream. Additional dice do not consume its RNG.
func configure_ambient(town:bool,layout:Dictionary,player:Vector2)->void:
	mount_rng.seed=hash([entry_seed,0x4d4f554e])
	if town:
		var knights:Array[Dictionary]=[]
		var burghers:Array[Dictionary]=[]
		var common:Array[Dictionary]=[]
		for actor:Dictionary in actors:
			if actor.body!="male":continue
			if actor.role=="knight":knights.append(actor)
			elif actor.role=="man":
				if actor.look.get("wardrobe_set","")=="burgher_man":burghers.append(actor)
				else:common.append(actor)
		for group:Array in [knights,burghers,common]:
			for i in range(group.size()-1,0,-1):
				var j:=mount_rng.randi_range(0,i)
				var swap=group[i];group[i]=group[j];group[j]=swap
		_mount_group(knights,mount_rng.randi_range(3,4),player)
		_mount_group(burghers,2,player)
		if mount_rng.randf()<.20:_mount_group(common,1,player)
	ambient.populate(town,layout,self,player,entry_seed)

func _mount_group(group:Array[Dictionary],count:int,player:Vector2)->void:
	for actor:Dictionary in group:
		if count<=0:break
		actor.mounted=true
		var point:=_mount_site(actor,player)
		if not point.is_finite():actor.erase("mounted");continue
		actor.position=point;actor.home=point;actor.target=point
		actor.horse_coat=HorseArt.COATS[mount_rng.randi_range(0,HorseArt.COATS.size()-1)]
		actor.mount_gait=mount_rng.randf()
		actor.mount_speed=mount_rng.randf_range(70.,90.)
		actor.walking=false;actor.at_ease=false;actor.wait=mount_rng.randf_range(.8,2.4)
		actor.cache.clear()
		_prepare_pose(actor,_pose_key(actor))
		count-=1

func _mounted(actor:Dictionary)->bool:return bool(actor.get("mounted",false))
func _resident_axis(actor:Dictionary,heading:=-1)->Vector2:
	if not _mounted(actor):return Vector2.ZERO
	var h:int=actor.heading if heading<0 else heading
	return (Vector2.from_angle(h*TAU/8.)/COLLISION_ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH

func _mount_site(actor:Dictionary,player:Vector2)->Vector2:
	var previous:Vector2=actor.position
	var best:=Vector2.INF
	var score:=INF
	var points:Array=resident_spawns.duplicate()
	points.push_front(previous)
	for p:Vector2 in points:
		var distance:=p.distance_squared_to(previous)
		if distance>=score:continue
		if _resident_player_gap(actor,p,player)<HorseDrive.SETTLEMENT_BODY_RADIUS+player_contact_radius+16.:continue
		if not _resident_clear(actor,p,p,actor.heading):continue
		if not _crowd_clear(actor,p,actor.heading):continue
		best=p;score=distance
		if score<.1:break
	return best

func _resident_clear(actor:Dictionary,from:Vector2,to:Vector2,heading:int)->bool:
	if not _mounted(actor):return not _blocked_step(from,to)
	if not area.has_point(to) or not mounted_path_clear.is_valid():return false
	var direction:=Vector2.from_angle(float(heading)*TAU/8.)
	if not mounted_path_clear.call(from,to,true,direction):return false
	var axis:=_resident_axis(actor,heading)
	if parked_mount.is_finite():
		var parked_axis:Vector2=(parked_mount_heading/COLLISION_ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
		if SettlementAnimals.gap(to,axis,parked_mount,parked_axis)<HorseDrive.SETTLEMENT_BODY_RADIUS*2.:return false
	return ambient.clear_step(from,to,HorseDrive.SETTLEMENT_BODY_RADIUS,axis)

func _crowd_clear(actor:Dictionary,to:Vector2,heading:int)->bool:
	var axis:=_resident_axis(actor,heading)
	for other:Dictionary in actors:
		if is_same(actor,other):continue
		var gap:=SettlementAnimals.gap(to,axis,other.position,_resident_axis(other))
		var radius:=_radius(other) if _crawler(other) else _player_resident_radius(other)
		if gap<_player_resident_radius(actor)+radius+3.:return false
	return true

func recover_ambient(player:Vector2,layout:Dictionary)->void:
	for actor:Dictionary in actors:
		if not _mounted(actor):continue
		if _resident_clear(actor,actor.position,actor.position,actor.heading):continue
		var at:=_mount_site(actor,player)
		if at.is_finite():
			actor.position=at;actor.target=at;actor.home=at;actor.walking=false
		else:
			# Editor's legal foot-only layout may offer no safe horse area.
			# Preserve the human identity rather than wedge or erase them.
			actor.mounted=false;actor.cache.clear();actor.pose={}
			_prepare_pose(actor,_pose_key(actor))
	ambient.recover(self,player,layout)

# This action is independent of animation and illness. It can be started
# on any leper, including ordinary towns if a later gameplay event asks
# for it. Village D starts with this action active for all 20 residents.
func begin_approach(actor:Dictionary,player:Vector2)->bool:
	if actor.get("role","")!="leper":return false
	actor.approach_state=APPROACHING
	actor.approach_replan=0.
	actor.approach_goal=Vector2.INF
	actor.approach_path=PackedVector2Array()
	actor.approach_turn=-1. if rng.randf()<.5 else 1.
	actor.target=player
	actor.walking=true
	actor.at_ease=false
	actor.wait=0.
	var direction:Vector2=player-Vector2(actor.position)
	if direction.length_squared()>.01:actor.heading=posmod(roundi(direction.angle()*8./TAU),8)
	return true

func _touch_leper(actor:Dictionary)->void:
	if actor.role!="leper":return
	if actor.get("approach_state","")==APPROACHING:
		actor.approach_state=APPROACH_CONTACTED
		actor.approach_path=PackedVector2Array()
		actor.walking=false
		actor.target=actor.position
		actor.home=actor.position
		actor.wait=.25
	leper_contacted.emit()

# Single-leg hobbling and crawling cover much less ground than ordinary
# steps. The missing-arm resident walks at the existing adult speed.
func _resident_speed(role:String,look:Dictionary)->float:
	if role=="leper":
		var variant:int=look.get("variant",0)
		if variant<3:return rng.randf_range(14.,21.)
		if variant>=6:return rng.randf_range(10.,15.)
	return rng.randf_range(26.,38.) if role in ["elder","bishop"] else rng.randf_range(48.,78.)

func remove_recruited_actor(id:String)->void:
	var index:=actors.find_custom(func(actor):return actor.get("offer_id","")==id)
	if index<0:return
	actors.remove_at(index)
	render_cursor=posmod(render_cursor,maxi(1,actors.size()))

func _clear_segment(a:Vector2,b:Vector2)->bool:
	var samples:=maxi(1,ceili(a.distance_to(b)/9.))
	# A long ray between points inside the convex settlement area cannot
	# leave that area. Keep the original discrete sample positions, but no
	# need to inspect buildings outside its conservative finite bounds.
	# Parked horses use the existing monotonic escape rule for every sample.
	var inside:=area.grow(-.02)
	if samples>3 and not parked_mount.is_finite() and inside.has_point(a) and inside.has_point(b):
		if not ambient.clear_path(a,b,FOOT_RADIUS):return false
		var broad:=Rect2(a,b-a).abs().grow(.02)
		var candidates:Array[Rect2]=[]
		for box:Rect2 in obstacles:
			if broad.intersects(box):candidates.append(box)
		if candidates.is_empty():return true
		for i in range(1,samples+1):
			var point:=a.lerp(b,float(i)/float(samples))
			for box:Rect2 in candidates:
				if box.has_point(point):return false
		return true
	for i in range(1,samples+1):
		if _blocked_step(a,a.lerp(b,float(i)/float(samples))): return false
	return true

# Collision uses an ellipse at the person’s feet, not the rectangular
# sprite bounds (which may contain a spear, dress or cape). Converting
# screen displacement back to ground coordinates gives a circle test.
func _crawler(actor:Dictionary)->bool:
	return actor.role=="leper" and int(actor.look.variant)>=6

func _radius(actor:Dictionary)->float:
	if _mounted(actor):return HorseDrive.SETTLEMENT_BODY_RADIUS+HorseDrive.SETTLEMENT_HALF_LENGTH
	if _crawler(actor):return 14.
	return KNIGHT_RADIUS if actor.role=="knight" else ELDER_RADIUS if actor.role in ["elder","bishop"] else RESIDENT_RADIUS

func _player_resident_radius(actor:Dictionary)->float:
	# The prone witness already subtracts each anatomical part's radius.
	return HorseDrive.SETTLEMENT_BODY_RADIUS if _mounted(actor) else 0. if _crawler(actor) else _radius(actor)

func _gap(a:Vector2,b:Vector2)->float:
	return ((a-b)/COLLISION_ASPECT).length()

func _player_anchor(at:Vector2,center:Vector2)->Vector2:
	if player_contact_axis.length_squared()<.001:return center
	var axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()
	var relative:Vector2=(at-center)/COLLISION_ASPECT
	return center+axis*clampf(relative.dot(axis),-HorseDrive.SETTLEMENT_HALF_LENGTH,HorseDrive.SETTLEMENT_HALF_LENGTH)*COLLISION_ASPECT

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
	var horse_axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH if mounted else Vector2.ZERO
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
	if _mounted(actor):
		var player_axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
		return SettlementAnimals.gap(at,_resident_axis(actor,heading),center,player_axis)
	if not _crawler(actor):return _player_gap(at,center)
	return _crawler_witness(actor,at,center,heading).gap

# Dismount checks the intended new foot footprint, including the actual
# limbs of a crawling resident, without displacing anyone or emitting
# contact events. Restore the mounted witness axes immediately.
func foot_position_clear(at:Vector2)->bool:
	var prior_axis:=player_contact_axis
	player_contact_axis=Vector2.ZERO
	var clear:=ambient.clear_step(at,at,PLAYER_RADIUS)
	for actor:Dictionary in actors:
		if _resident_player_gap(actor,actor.position,at)<PLAYER_RADIUS+_player_resident_radius(actor)+CONTACT_MARGIN:
			clear=false
			break
	player_contact_axis=prior_axis
	return clear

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
	if _mounted(actors[index]) or visited.has(index) or desired.distance_to(original[index])>limit or not _clear_segment(positions[index],desired):return false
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
	if player_path_clear.is_valid() and not player_path_clear.call(from,to):return false
	var player_axis:Vector2=(player_contact_axis/COLLISION_ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
	if not ambient.clear_step(from,to,player_contact_radius,player_axis):return false
	var parked_gap:=_parked_gap(to)
	if parked_gap<HorseDrive.SETTLEMENT_BODY_RADIUS+player_contact_radius and parked_gap<=_parked_gap(from):return false
	var needs_push:=false
	for actor:Dictionary in actors:
		if _resident_player_gap(actor,actor.position,to)<player_contact_radius+_player_resident_radius(actor):
			needs_push=true
			if actor.role=="leper":_touch_leper(actor)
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
	if actors.is_empty() and not parked_mount.is_finite() and not player_path_clear.is_valid():return requested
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

# Only an actively approaching leper asks for a route grid. Static
# buildings/markers use the same grown collision footprints as wandering
# residents. Grid routes refresh at bounded intervals; ordinary traffic
# still resolves actual step collisions every frame.
func _approach_navigation()->AStarGrid2D:
	if approach_grid!=null:return approach_grid
	approach_grid=AStarGrid2D.new()
	approach_grid.region=Rect2i(Vector2i.ZERO,Vector2i((area.size/APPROACH_NAV_CELL).ceil()))
	approach_grid.cell_size=Vector2.ONE*APPROACH_NAV_CELL
	approach_grid.offset=area.position+Vector2.ONE*APPROACH_NAV_CELL*.5
	approach_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	approach_grid.update()
	for y in approach_grid.region.size.y:
		for x in approach_grid.region.size.x:
			var cell:=Vector2i(x,y)
			if _blocked(approach_grid.get_point_position(cell)):approach_grid.set_point_solid(cell,true)
	return approach_grid

func _approach_cell(routes:AStarGrid2D,at:Vector2,visible:=false)->Vector2i:
	var center:=Vector2i(((at-routes.offset)/APPROACH_NAV_CELL).round()).clamp(Vector2i.ZERO,routes.region.size-Vector2i.ONE)
	# The knight may stand inside a placeholder building (surface rules).
	# Pick a real reachable free cell adjacent to it, never teleport a
	# resident through the scenery merely to reach the player's position.
	for ring in 11:
		var best:=Vector2i(-1,-1)
		var score:=INF
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(y))!=ring:continue
				var cell:=center+Vector2i(x,y)
				if not routes.region.has_point(cell) or routes.is_point_solid(cell):continue
				var at_cell:=routes.get_point_position(cell)
				if visible and not _clear_segment(at,at_cell):continue
				var distance:=at.distance_squared_to(at_cell)
				if distance<score:score=distance;best=cell
		if best.x>=0:return best
	return Vector2i(-1,-1)

func _approach_waypoint(actor:Dictionary,dt:float,player:Vector2)->Vector2:
	actor.approach_replan=float(actor.approach_replan)-dt
	if actor.approach_replan<=0.:
		actor.approach_replan=APPROACH_REPLAN+rng.randf_range(0.,.20)
		actor.approach_goal=player
		var route:=PackedVector2Array()
		if not _clear_segment(actor.position,player):
			var routes:=_approach_navigation()
			var first:=_approach_cell(routes,actor.position,true)
			var last:=_approach_cell(routes,player)
			if first.x>=0 and last.x>=0:
				route=routes.get_point_path(first,last)
		actor.approach_path=route
	var path:PackedVector2Array=actor.approach_path
	while path.size()>1 and Vector2(actor.position).distance_to(path[0])<APPROACH_NAV_CELL*.58:path.remove_at(0)
	# Smooth the next couple of grid corners when the actual segment
	# is clear; obstacles themselves always remain solid to each step.
	var skip:=0
	for i in range(1,mini(path.size(),4)):
		if _clear_segment(actor.position,path[i]):skip=i
		else:break
	for i in skip:path.remove_at(0)
	actor.approach_path=path
	if not path.is_empty() and Vector2(actor.position).distance_to(path[0])>=2.:return path[0]
	return player

func _approach_crowd_clear(actor:Dictionary,next:Vector2)->bool:
	var radius:=_radius(actor)
	for other:Dictionary in actors:
		if is_same(actor,other):continue
		var combined:=radius+_radius(other)
		var relative:Vector2=next-Vector2(other.position)
		if absf(relative.x)>combined+.001 or absf(relative.y)>combined*COLLISION_ASPECT.y+.001:continue
		var gap:=_gap(next,other.position)
		if gap<combined and gap<_gap(actor.position,other.position):return false
	return true

func _update_approach(actor:Dictionary,dt:float,player:Vector2)->void:
	var at:Vector2=actor.position
	var contact_radius:=player_contact_radius+_player_resident_radius(actor)
	if _resident_player_gap(actor,at,player)<=contact_radius+CONTACT_MARGIN+.001:
		_touch_leper(actor)
		return
	if dt<=0.:return
	actor.target=player
	var target:=_approach_waypoint(actor,dt,player)
	var direction:=at.direction_to(target)
	if direction.length_squared()<.001:direction=at.direction_to(player)
	var stride:=minf(MAX_MOVE_SAMPLE,minf(float(actor.speed),APPROACH_SPEED_LIMIT)*dt)
	# Try direct advancement then progressively wider lateral angles.
	# A consistent per-resident side preference lets an outside ring
	# thread around nearer residents instead of all choosing one side.
	var turn_sign:float=actor.approach_turn
	for turn in [0.,.28,-.28,.56,-.56,.86,-.86,1.15,-1.15,1.48,-1.48,1.81,-1.81]:
		var axis:=direction.rotated(float(turn)*turn_sign)
		var next:=at+axis*stride
		if _blocked_step(at,next) or not _approach_crowd_clear(actor,next):continue
		var heading:=posmod(roundi(axis.angle()*8./TAU),8)
		# Turning a prone body must not swing a hand through the hero.
		var start_gap:=_resident_player_gap(actor,at,player,heading)
		if start_gap<contact_radius:continue
		var end_gap:=_resident_player_gap(actor,next,player,heading)
		if end_gap<=contact_radius+CONTACT_MARGIN:
			# Advance to the exact physical contact plane, not a proximity
			# radius. Solve the final small step so bodies never overlap.
			if end_gap<contact_radius:
				var low:=0.;var high:=1.
				for i in 12:
					var mid:float=(low+high)*.5
					if _resident_player_gap(actor,at.lerp(next,mid),player,heading)>=contact_radius:low=mid
					else:high=mid
				next=at.lerp(next,low)
			actor.position=next
			actor.heading=heading
			_touch_leper(actor)
			return
		actor.position=next
		actor.heading=heading
		actor.walking=true
		return
	# A packed lane or scenery may block the current direction. Keep the
	# Approach action pending rather than switching into ordinary wandering.
	actor.walking=false

func _update_mounted(actor:Dictionary,dt:float,player:Vector2)->void:
	actor.pushed_for=0.
	if not actor.walking:
		actor.wait-=dt
		if actor.wait<=0.:
			for i in 12:
				var axis:=Vector2.from_angle(mount_rng.randf_range(0.,TAU))
				var point:Vector2=actor.position+axis*mount_rng.randf_range(64.,220.)
				if point.distance_to(actor.home)>420.:continue
				var heading:=posmod(roundi(axis.angle()*8./TAU),8)
				if not _resident_clear(actor,actor.position,actor.position,heading):continue
				if not _crowd_clear(actor,actor.position,heading):continue
				if _resident_player_gap(actor,actor.position,player,heading)<HorseDrive.SETTLEMENT_BODY_RADIUS+player_contact_radius+2.:continue
				var path_clear:=true
				var checks:=ceili(actor.position.distance_to(point)/8.)
				for step in range(1,checks+1):
					var q:Vector2=Vector2(actor.position).lerp(point,float(step)/float(checks))
					if not _resident_clear(actor,q,q,heading):path_clear=false;break
				if not path_clear:continue
				actor.target=point;actor.heading=heading;actor.walking=true
				break
			if not actor.walking:actor.wait=mount_rng.randf_range(.5,1.8)
	if actor.walking:
		# Do not move down a new heading while the previous native mounted
		# silhouette is still displayed by the shared pose-build budget.
		if actor.pose.get("key",Vector3i(-1,0,0)).x!=actor.heading:return
		var at:Vector2=actor.position
		var next:=at.move_toward(actor.target,float(actor.mount_speed)*dt)
		var heading:int=actor.heading
		if not _resident_clear(actor,at,next,heading) or not _crowd_clear(actor,next,heading) or _resident_player_gap(actor,next,player,heading)<HorseDrive.SETTLEMENT_BODY_RADIUS+player_contact_radius or next.distance_to(actor.target)<.5:
			actor.walking=false;actor.target=at;actor.wait=mount_rng.randf_range(1.6,4.)
		else:
			actor.position=next
			actor.mount_gait=fposmod(float(actor.mount_gait)+at.distance_to(next)/HorseDrive.STRIDE_DISTANCE,1.)
	actor.phase+=dt*2.

func _update_actor(actor:Dictionary,dt:float,player:Vector2)->void:
	if _mounted(actor):
		_update_mounted(actor,dt,player)
		return
	actor.pushed_for=maxf(0.,float(actor.get("pushed_for",0.))-dt)
	if actor.get("approach_state","")==APPROACHING:
		_update_approach(actor,dt,player)
		_advance_actor_phase(actor,dt)
		return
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
		var blocked:=_blocked_step(actor.position,next)
		# Residents also obey the same physical contact while wandering;
		# they stop instead of walking through the knight or other people.
		var heading:int=actor.heading
		if step.length_squared()>.01:heading=posmod(roundi(step.angle()*8./TAU),8)
		var player_gap:=_resident_player_gap(actor,actor.position,player)
		var next_gap:=_resident_player_gap(actor,next,player,heading)
		if next_gap<player_contact_radius+_player_resident_radius(actor) and next_gap<player_gap:
			blocked=true
			if actor.role=="leper":_touch_leper(actor)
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
	_advance_actor_phase(actor,dt)

func _advance_actor_phase(actor:Dictionary,dt:float)->void:
	var wanted:=_pose_key(actor)
	# A missing gait frame stays requested until serviced.
	if actor.cache.has(wanted) or actor.pose.get("key") == wanted:
		var cadence:=6.
		if actor.role=="leper" and not int(actor.look.variant) in [3,4,5]:cadence=4.5
		actor.phase+=dt*(cadence if actor.walking or actor.pushed_for>0. else 1.7)

func _pose_key(actor:Dictionary)->Vector3i:
	if _mounted(actor):
		var frame:=clampi(floori(fposmod(float(actor.mount_gait),1.)*HorseArt.RUN_FRAMES),0,HorseArt.RUN_FRAMES-1)+HorseArt.IDLE_FRAMES if actor.walking else posmod(floori(actor.phase),HorseArt.IDLE_FRAMES)
		return Vector3i(actor.heading,frame,3)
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
	var pitch:=NATIVE_PITCH
	var crop:Image
	var offset:Vector2
	if _mounted(actor):
		var combined:=mounted_art.build(rig,actor,key)
		if combined.is_empty():return
		crop=combined.pixels;offset=combined.offset
	else:
		if actor.body=="male":
			rig.mounted_heading=-1;rig.mount_cape_frame=-1;rig.mount_stirrups=PackedVector2Array()
		rig.render("Walk" if key.z==1 else ("AtEase" if key.z==2 else "Idle"),key.y,key.x,0.)
		# Crest pigment is native too. Storing doubled nearest-neighbor cells
		# wastes three texels per real pixel without changing the displayed art.
		var pixels:Image=rig.pixels
		var used:=pixels.get_used_rect()
		if not used.has_area():return
		crop=pixels.get_region(used)
		offset=Vector2(used.position)*pitch-Vector2(rig.ANCHOR)*pitch
	# Compact CPU-only alpha mask made from the same crop, once per cached
	# pose; hover needs no texture readback or raster generation.
	var mask:=BitMap.new()
	mask.create_from_image_alpha(crop,.5)
	var pose:Dictionary={"texture":ImageTexture.create_from_image(crop),"hover_mask":mask,"offset":offset,"size":Vector2(crop.get_size())*pitch,"key":key,"pitch":pitch}
	var cache:Dictionary=actor.cache
	if cache.size()>=CACHE_LIMIT: cache.erase(cache.keys()[0])
	cache[key]=pose
	actor.pose=pose
	total_builds+=1
	var samples:Array=pose_costs.get_or_add(actor.role,[])
	if samples.size()>=128: samples.pop_front()
	samples.append(float(Time.get_ticks_usec()-pose_started)/1000.)

func advance(dt:float,player:Vector2)->void:
	if not ambient.actors.is_empty():ambient.advance(dt,self,player)
	if actors.is_empty(): return
	for actor:Dictionary in actors:
		# True ground contact also catches a stationary overlap or a player
		# placed at the edge of a resident by a surface return. No sprite
		# rectangle/proximity contagion and no infectious healthy contact.
		if actor.role=="leper" and _resident_player_gap(actor,actor.position,player)<=player_contact_radius+_player_resident_radius(actor)+CONTACT_MARGIN+.001:
			_touch_leper(actor)
		_update_actor(actor,dt,player)
		if actor.has(Stinky.KEY):Stinky.advance(actor,dt)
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

# Return the frontmost resident whose actual displayed native alpha
# contains the pointer, not a coarse collider or the next animation frame.
func actor_at(point:Vector2)->Dictionary:
	var front:Dictionary={}
	var depth:=-INF
	for actor:Dictionary in actors:
		var pose:Dictionary=actor.pose
		if pose.is_empty() or actor.position.y<depth:continue
		var foot:Vector2=Vector2(actor.position).snapped(Vector2.ONE*NATIVE_PITCH)
		var rect:=Rect2(foot+Vector2(pose.offset),pose.size)
		if not rect.has_point(point):continue
		var cell:=Vector2i(((point-rect.position)/NATIVE_PITCH).floor())
		if not pose.hover_mask.get_bitv(cell):continue
		front=actor
		depth=actor.position.y
	return front

func draw_actor(canvas:Control,actor:Dictionary)->void:
	if actor.pose.is_empty(): return
	var foot:Vector2=Vector2(actor.position).snapped(Vector2.ONE*NATIVE_PITCH)

	var body:=Rect2(foot+Vector2(actor.pose.offset),actor.pose.size)
	canvas.draw_texture_rect(actor.pose.texture,body,false)
	if actor.has(Stinky.KEY):Stinky.draw(canvas,actor,body)