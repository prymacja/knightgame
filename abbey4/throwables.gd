extends RefCounted
## Native flask projectiles and clipped ground patches. Runtime textures
## are recreated from small numeric records; only those records are saved.
const Burn=preload("res://burn_status.gd")
const Weather=preload("res://weathering.gd")
const IDs=["water_bottle","flame_flask","poison_flask","holy_hand_grenade","bomb"]
const LIQUID_IDS=["water_bottle","poison_flask","holy_hand_grenade"]
const MIN_RANGE:=72.
const AIM_HALF_CYCLE:=.95
const HOLY_RADIUS:=76.
const BOMB_RADIUS:=30.
const BOMB_DAMAGE:=3.4 # abstract combat HP (ordinary sword body strike = 1)
const DURATION:=.52
const RELEASE:=.25
const RANGE:=174.
const AIR_TIME:=.47
const RADIUS:=46.
const FIRE_TIME:=12.
const FIRE_FADE:=4.5
# 95/255 is reserved for dynamic puddles in the live material buffer.
const WATER_TAG:=95./255.
const FADE_DITHER:=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
static var faded_flame_textures:Dictionary={}
const MAX_FIRE:=8
const MAX_WATER:=24
const MAX_POISON:=8
const CELL:=2.
var game
var projectiles:Array=[]
var zones:Array=[]
var images:Dictionary={}
var flight_art:Dictionary={}
var impacts:Array=[]
var fixture_checks:Dictionary={}
var timer:=0.
var item:=""
var hand:="right_arm"
var axis:=Vector2.RIGHT
var released:=false
var aiming:=false
var aim_elapsed:=0.
var aim_bindings:Dictionary={}
var target_locked:=false
var cast_target:=Vector2.ZERO

func equipped()->Array[String]:
	var result:Array[String]=[]
	for id:String in game.inventory.accessories:
		if id in IDs and game.inventory.material_count(id)>0 and id not in result:result.append(id)
	return result

static func throwing_hand(body:Dictionary)->String:
	var right:String=body.get("right_arm","")
	var left:String=body.get("left_arm","")
	return "left_arm" if right in preload("res://equipment_data.gd").SHIELDS or (not right.is_empty() and left.is_empty()) else "right_arm"

func begin()->bool:
	# Immediate programmatic cast retains the original full-range contract.
	if aiming:return false
	if timer>0. or game.hp<=0 or game.paused or game.phase in [game.Phase.WON,game.Phase.DEAD] or game._loadout_busy():return false
	var choices:=equipped()
	if choices.is_empty():return false
	item=choices[0];hand=throwing_hand(game.inventory.body);axis=aim_axis()
	target_locked=false
	_commit()
	return true

func aim_axis()->Vector2:
	var aimed:Vector2=game._aim_offset()
	var direction:Vector2=aimed.normalized() if game.mouse_in_window and aimed.length()>9. else game.direction
	return direction.normalized() if direction.length_squared()>.01 else Vector2.RIGHT

func _commit()->void:
	timer=DURATION;released=false
	game._cancel_quick_loadout();game.ease.reset()
	game.attack_queue=0.;game.dodge_queue=0.;game.bash_queued=false
	if game.phase==game.Phase.READY:game.phase=game.Phase.FIGHT

# Physical alternates form one held gesture; echoes never restart the range.
func route(event:InputEvent)->bool:
	var bindings=preload("res://input_bindings.gd")
	if not bindings.matches(event,"throw"):return false
	if event.is_echo():return true
	var token:=str(bindings.token(event))
	if event.is_pressed():
		if aim_bindings.has(token):return true
		if aiming:
			aim_bindings[token]=true
			return true
		if game.paused or game.hp<=0 or game.phase in [game.Phase.DEAD,game.Phase.WON] or game._loadout_busy():return true
		var choices:=equipped()
		if choices.is_empty():return true
		item=choices[0];hand=throwing_hand(game.inventory.body);axis=aim_axis()
		aiming=true;aim_elapsed=0.;aim_bindings[token]=true
		game._cancel_quick_loadout();game.ease.reset()
	else:
		if not aim_bindings.has(token):return true
		aim_bindings.erase(token)
		if aiming and aim_bindings.is_empty():
			axis=aim_axis()
			cast_target=game.player+axis*aim_range()
			var valid:bool=not game.paused and game.hp>0 and item in equipped()
			clear_aim()
			if valid:
				target_locked=true
				_commit()
	return true

func clear_aim()->void:
	aiming=false;aim_bindings.clear();aim_elapsed=0.

func aim_range()->float:
	var phase:=fposmod(aim_elapsed,2.*AIM_HALF_CYCLE)/AIM_HALF_CYCLE
	return lerpf(MIN_RANGE,RANGE,1.-absf(phase-1.))

static func radius_for(id:String)->float:
	return HOLY_RADIUS if id=="holy_hand_grenade" else (BOMB_RADIUS if id=="bomb" else RADIUS)

func preview_center()->Vector2:
	var direction:=aim_axis()
	var target:Vector2=game.player+direction*aim_range()
	var hit:=first_wall(game.player,target)
	return target if hit==Vector2.INF else hit-direction*.75

func preview_dots()->PackedVector2Array:
	var result:=PackedVector2Array()
	if not aiming:return result
	var center:=preview_center()
	var radius:=radius_for(item)
	var nearby:=_nearby_walls(Rect2(center-Vector2.ONE*(radius+CELL),Vector2.ONE*(radius+CELL)*2.))
	var count:=maxi(12,roundi(TAU*radius/7.))
	for i in count:
		var p:=center+Vector2.from_angle(float(i)*TAU/count)*radius
		if _reachable(center,p,nearby,radius+.01):result.append(p)
	return result

func active()->bool:return timer>0.
func pose()->String:return "ThrowLeft" if hand=="left_arm" else "ThrowRight"
func progress()->float:return clampf(1.-timer/DURATION,0.,.999)

func _release()->void:
	if game.inventory.material_count(item)<1 or item not in equipped():return
	var ground:Vector2=game.player
	var range_value:=RANGE
	if target_locked:
		var offset:=cast_target-ground
		if offset.length_squared()>.01:axis=offset.normalized()
		range_value=maxf(0.,offset.length())
	var release_height:=38.
	if game.has_method("mount_rider_offset"):release_height-=Vector2(game.mount_rider_offset()).y
	var projectile:Dictionary={"id":item,"origin":ground,"position":ground,"direction":axis,"range":range_value,"elapsed":0.,"lift":release_height,"release_height":release_height,"near_release":axis.x*(1. if hand=="right_arm" else -1.)>=0.}
	var before:int=game.inventory.material_count(item)
	var old_slots:Array[String]=game.inventory.accessories.duplicate()
	game.inventory.materials[item]=before-1
	game.inventory.sync_materials()
	projectiles.append(projectile)
	game._sfx("effort",-18.,1.12)
	# Persist the released flask and its spent quantity together.
	if game.has_method("snapshot") and game.flow!=null and game.flow.has_method("checkpoint"):
		var prior:Dictionary=game.flow.run.get("inventory",{}).duplicate(true)
		if not game.flow.checkpoint():
			projectiles.pop_back()
			game.inventory.materials[item]=before
			game.inventory.accessories.assign(old_slots)
			game.inventory.sync_materials()
			game.flow.run.inventory=prior
			game.snapshot()
	game.inventory.changed.emit()

func advance(dt:float)->void:
	if aiming:
		if game.paused or game.hp<=0 or item not in equipped() or game.phase in [game.Phase.DEAD,game.Phase.WON]:clear_aim()
		else:aim_elapsed=fposmod(aim_elapsed+dt,2.*AIM_HALF_CYCLE)
	for impact in impacts.duplicate():
		impact.age+=dt
		if impact.age>(.52 if impact.id=="bomb" else .32):impacts.erase(impact)
	if timer>0.:
		timer=maxf(0.,timer-dt)
		if not released and DURATION-timer>=RELEASE:
			released=true
			if game.hp>0:_release()
	for shot in projectiles.duplicate():
		var old:Vector2=shot.position
		shot.elapsed=minf(AIR_TIME,float(shot.elapsed)+dt)
		var t:=float(shot.elapsed)/AIR_TIME
		var range_value:=float(shot.get("range",RANGE))
		var hand_offset:=minf(11.,range_value)
		var point:Vector2=Vector2(shot.origin)+Vector2(shot.direction)*lerpf(hand_offset,range_value,t)
		# Swept motion: even the first physics tick must check the
		# space from the thrower's position to the release hand.
		var impact:=first_wall(old,point)
		if impact!=Vector2.INF:
			projectiles.erase(shot)
			_shatter(str(shot.id),impact-Vector2(shot.direction)*.75)
			continue
		shot.position=point
		shot.lift=float(shot.get("release_height",38.))*(1.-t)+40.*4.*t*(1.-t)
		if t>=1.:
			projectiles.erase(shot)
			_shatter(str(shot.id),point)
	for patch in zones.duplicate():
		if patch.id=="flame_flask":
			patch.remaining=maxf(0.,float(patch.remaining)-dt)
			if patch.remaining<=0.:
				images.erase(patch.seed);fixture_checks.erase(patch.seed);zones.erase(patch);continue
			_ignite_fixtures_once(patch)
			if contains(patch,game.player) and game.jump_height()<5.:game.ignite_player()
			for foe in game.enemies:
				if foe.hp>0. and contains(patch,foe.pos):Burn.ignite(foe)
			if game.follower_party!=null:
				for a in game.follower_party.actors:
					if a.alive() and contains(patch,a.pos):game.follower_party.ignite(a)
		elif patch.id=="poison_flask":
			# Same visible, clipped native liquid mask; do not poison the hero
			# or companions from their own flask. Re-entry refreshes one status.
			for foe in game.enemies:
				if foe.hp>0. and contains(patch,foe.pos):game.poison_enemy(foe)


static func entry_fraction(a:Vector2,b:Vector2,box:Rect2)->float:
	var low:=0.;var high:=1.;var d:=b-a
	for i in 2:
		if absf(d[i])<.00001:
			if a[i]<box.position[i] or a[i]>box.end[i]:return INF
		else:
			var p:float=(box.position[i]-a[i])/d[i]
			var q:float=(box.end[i]-a[i])/d[i]
			low=maxf(low,minf(p,q));high=minf(high,maxf(p,q))
			if low>high:return INF
	return low if high>=0. and low<=1. else INF

func first_wall(a:Vector2,b:Vector2)->Vector2:
	var best:=INF
	var blockers:Array=game.walls+game.voids
	for i in blockers.size():
		var wall:Rect2=blockers[i]
		if not wall.grow(.01).intersects(Rect2(a,b-a).abs().grow(.02)):continue
		best=minf(best,preload("res://diagonal_masonry.gd").segment_fraction(a,b,wall,game.diagonal_walls[i]) if i<game.walls.size() and game.diagonal_walls.has(i) else entry_fraction(a,b,wall))
	return a.lerp(b,best) if best!=INF else Vector2.INF

func _shatter(id:String,center:Vector2,broken_fixture:=false)->void:
	if id=="bomb":
		_explode(center)
		return
	if not broken_fixture:game._sfx("glass")
	game._sfx("ember" if id=="flame_flask" else ("fizz" if id=="poison_flask" else "drip"))
	var patch:Dictionary={"id":id,"position":center,"remaining":FIRE_TIME if id=="flame_flask" else 0.,"seed":hash([center,game.clock,id,zones.size()])}
	var limit:=MAX_FIRE if id=="flame_flask" else (MAX_POISON if id=="poison_flask" else MAX_WATER)
	var same:=zones.filter(func(z):return z.id==id or (id in ["water_bottle","holy_hand_grenade"] and z.id in ["water_bottle","holy_hand_grenade"]))
	if same.size()>=limit:
		images.erase(same[0].seed);fixture_checks.erase(same[0].seed);zones.erase(same[0])
	zones.append(patch)
	impacts.append({"id":id,"position":center,"age":0.,"seed":patch.seed})
	_build_patch(patch)
	# A broken fixture is part of the surrounding prop-destruction
	# transaction, whose commit also includes weapon wear/collision.
	_ignite_fixtures_once(patch,not broken_fixture)
	if is_instance_valid(game.painting):game.painting.queue_redraw()

# Instantaneous game damage, clipped by the very same physical wall test as
# the preview. No lasting hazard, repeat damage or persisted active explosion.
func _explode(center:Vector2)->void:
	game._sfx("quake",-9.,1.22)
	var nearby:=_nearby_walls(Rect2(center-Vector2.ONE*BOMB_RADIUS,Vector2.ONE*BOMB_RADIUS*2.))
	var cells:=PackedVector2Array()
	for y in range(-ceili(BOMB_RADIUS/CELL),ceili(BOMB_RADIUS/CELL)+1):
		for x in range(-ceili(BOMB_RADIUS/CELL),ceili(BOMB_RADIUS/CELL)+1):
			var offset:=Vector2(x,y)*CELL
			if _reachable(center,center+offset,nearby,BOMB_RADIUS):cells.append(offset)
	impacts.append({"id":"bomb","position":center,"age":0.,"seed":hash([center,game.clock,"bomb"]),"cells":cells})
	for foe in game.enemies:
		if foe.hp<=0. or foe.mode=="dead" or foe.creature=="bee_swarm" or not _reachable(center,foe.pos,nearby,BOMB_RADIUS):continue
		var direction:Vector2=center.direction_to(foe.pos)
		foe.hp=maxf(0.,foe.hp-BOMB_DAMAGE)
		if foe.hp<=0.:game._finish_enemy_death(foe,direction)
		else:
			foe.hurt=.12;foe.hit_stun=maxf(foe.hit_stun,.32)
			if game.EnemyKind.bleeds(foe):
				game.painting.bleed(foe.pos,1.,true)
				game.painting.burst(foe.pos-Vector2(0,22),direction,false)
	# Like spilled fire, the caster and companions are not immune to an
	# accidentally close impact. Honor debug protection and jump i-frames.
	if game.hp>0 and game.dodge<=0. and not game.god_mode() and _reachable(center,game.player,nearby,BOMB_RADIUS):
		game._cancel_quick_loadout();game._cancel_bash()
		game.hp=maxi(0,game.hp-game._mounted_hp_damage(32.))
		game.injury=1.
		if game.hp<=0:
			Burn.clear(game);preload("res://poison_status.gd").clear(game)
			game.phase=game.Phase.DEAD;game.phase_time=0.
	if game.follower_party!=null:
		for ally in game.follower_party.actors:
			if ally.alive() and _reachable(center,ally.pos,nearby,BOMB_RADIUS):
				ally.record.hp=maxf(0.,ally.hp-32.);ally.hit_stun=.28
	# The projectile has already been removed. Commit its damage/deaths and
	# spent stack together, so re-entry cannot trigger the same blast again.
	if game.flow!=null and game.flow.has_method("checkpoint") and game.has_method("snapshot"):game.flow.checkpoint()
	if is_instance_valid(game.painting):game.painting.queue_redraw()

func _ignite_fixtures_once(patch:Dictionary,checkpoint_now:=true)->void:
	if patch.id!="flame_flask" or fixture_checks.has(patch.seed):return
	fixture_checks[patch.seed]=true
	if game.has_method("ignite_flask_fixtures"):game.ignite_flask_fixtures(patch,checkpoint_now)

func _mask_allows(center:Vector2,p:Vector2)->bool:
	return first_wall(center,p)==Vector2.INF

# Stable coarse variation makes natural splats/ash islands, not a circle
# with white noise on its rim. Every impact's seed selects a new pattern.
static func _grain(at:Vector2,seed_value:int)->float:
	var cell:=Vector2i(at.floor())
	var part:=at-Vector2(cell)
	var u:=smoothstep(0.,1.,part.x)
	var v:=smoothstep(0.,1.,part.y)
	var a:=float(posmod(hash(Vector3i(cell.x,cell.y,seed_value)),1024))/1023.
	var b:=float(posmod(hash(Vector3i(cell.x+1,cell.y,seed_value)),1024))/1023.
	var c:=float(posmod(hash(Vector3i(cell.x,cell.y+1,seed_value)),1024))/1023.
	var d:=float(posmod(hash(Vector3i(cell.x+1,cell.y+1,seed_value)),1024))/1023.
	return lerpf(lerpf(a,b,u),lerpf(c,d,u),v)

static func _reachable(center:Vector2,p:Vector2,nearby:Array,radius:=RADIUS)->bool:
	if p.distance_squared_to(center)>radius*radius:return false
	for wall in nearby:
		if wall is Rect2:
			if entry_fraction(center,p,wall)!=INF:return false
		elif preload("res://diagonal_masonry.gd").segment_fraction(center,p,wall[0],wall[1])!=INF:return false
	return true

static func water_pools(center:Vector2,seed_value:int)->Array[Rect2]:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var pools:Array[Rect2]=[]
	var extent:=Vector2(rng.randi_range(19,23)*2.,rng.randi_range(12,16)*2.)
	pools.append(Rect2(center-extent*.5,extent))
	var count:=rng.randi_range(3,5)
	var phase:=rng.randf()*TAU
	for i in count:
		var angle:=phase+float(i)*TAU/count+rng.randf_range(-.24,.24)
		var offset:=Vector2.from_angle(angle)*rng.randf_range(26.,35.)
		extent=Vector2(rng.randi_range(9,15)*2.,rng.randi_range(6,11)*2.)
		pools.append(Rect2(center+offset-extent*.5,extent))
	return pools

func _paint_water(patch:Dictionary,pigment:Image,material:Image,top:Vector2,nearby:Array)->Array[Rect2]:
	var center:Vector2=patch.position
	var pools:=water_pools(center,int(patch.seed))
	var radius:=radius_for(patch.id)
	if patch.id=="holy_hand_grenade":
		var scale:=radius/RADIUS
		for i in pools.size():
			var pool:=pools[i]
			pools[i]=Rect2(center+(pool.position-center)*scale,(pool.size*scale).snapped(Vector2.ONE*CELL))
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([patch.seed,"puddle rows"])
	var bounds:=Rect2i(Vector2i.ZERO,pigment.get_size())
	for pool:Rect2 in pools:
		for row:Dictionary in Weather.puddle_rows(pool,rng):
			var line:Rect2=row.line
			var shine:Rect2=row.shine
			var from:=Vector2i(((line.position-top)/CELL).floor())
			for x in roundi(line.size.x/CELL):
				var at:=from+Vector2i(x,0)
				if not bounds.has_point(at):continue
				var p:=top+Vector2(at)*CELL+Vector2.ONE
				if not _reachable(center,p,nearby,radius):continue
				var reflection:Color=row.material
				var ink:=Color("657069") if x==0 else Color("232e2e")
				if shine.has_point(p):
					ink=Color("4c6059")
					reflection=Color(.02,.72,1.)
				if patch.id=="poison_flask":
					# Preserve wet depth/tilt and every water row; only liquid pigment changes.
					ink=Color("76935a") if x==0 else Color("344d26")
					if shine.has_point(p):ink=Color("658344")
				pigment.set_pixelv(at,ink)
				# The exact same depth and ripple tilt encoded by ordinary
				# paving puddles; the live buffer stores depth in red and a
				# reserved category in blue rather than a static slab ID.
				material.set_pixelv(at,Color(reflection.b,reflection.g,WATER_TAG))
	return pools

func _paint_fire(patch:Dictionary,pigment:Image,top:Vector2,nearby:Array)->Array[Vector2]:
	var center:Vector2=patch.position
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(patch.seed)
	var lobes:Array[Vector4]=[Vector4(0.,0.,rng.randf_range(16.,21.),rng.randf_range(11.,16.))]
	var angles:Array[float]=[rng.randf()*PI]
	var count:=rng.randi_range(5,7)
	var phase:=rng.randf()*TAU
	for i in count:
		var angle:=phase+float(i)*TAU/count+rng.randf_range(-.38,.38)
		var offset:=Vector2.from_angle(angle)*rng.randf_range(14.,34.)
		lobes.append(Vector4(offset.x,offset.y,rng.randf_range(8.,18.),rng.randf_range(5.,13.)))
		angles.append(angle+rng.randf_range(-.9,.9))
	var candidates:Array[Vector2]=[]
	var sites:Array[Vector2]=[]
	var seed_value:=int(patch.seed)
	for y in pigment.get_height():
		for x in pigment.get_width():
			var p:=top+Vector2(x*CELL+1.,y*CELL+1.)
			var delta:=p-center
			if delta.length_squared()>RADIUS*RADIUS:continue
			var depth:=-10.
			for i in lobes.size():
				var lobe:=lobes[i]
				var local:=(delta-Vector2(lobe.x,lobe.y)).rotated(-angles[i])
				depth=maxf(depth,1.-(local/Vector2(lobe.z,lobe.w)).length())
			if depth<=-.245:continue # Maximum possible edge perturbation is .245.
			var rough:=_grain(delta/9.,seed_value)
			var edge:=depth+(rough-.5)*.49
			if edge<=0. or (depth<.28 and rough<.20):continue
			if not _reachable(center,p,nearby):continue
			var scorch:=_grain(delta/12.,seed_value+113)
			var heat:=_grain(delta/6.,seed_value+571)
			var grain:=float(posmod(hash(Vector3i(x,y,seed_value)),101))/100.
			var color:=Color("29231f").lerp(Color("673623"),clampf(scorch*.62+grain*.20,0.,1.))
			var ember:=smoothstep(.48,.90,heat)*smoothstep(.03,.34,edge)
			color=color.lerp(Color("ab5228"),ember*.89)
			if ember>.40 and grain>.84:color=color.lerp(Color("d98939"),.66)
			if edge<.14:color=color.darkened(.22)
			pigment.set_pixel(x,y,color)
			if edge>.26 and heat>.51 and grain>.92:candidates.append(p)
	# Sparse, separated burning pockets and embers, never a carpet of identical
	# flames. Seeded selection and analytic particle trajectories survive reload.
	while not candidates.is_empty() and sites.size()<9:
		var index:=rng.randi_range(0,candidates.size()-1)
		var p:Vector2=candidates[index]
		candidates.remove_at(index)
		if sites.any(func(other):return p.distance_squared_to(other)<9.*9.):continue
		sites.append(p)
	if sites.is_empty():
		var bounds:=pigment.get_used_rect()
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				if pigment.get_pixel(x,y).a>.5:
					sites.append(top+Vector2(x*CELL+1.,y*CELL+1.))
					return sites
	return sites

func _nearby_walls(bounds:Rect2)->Array:
	var nearby:Array=[]
	var blockers:Array=game.walls+game.voids
	for i in blockers.size():
		var wall:Rect2=blockers[i]
		if wall.intersects(bounds):nearby.append([wall,game.diagonal_walls[i]] if i<game.walls.size() and game.diagonal_walls.has(i) else wall)
	return nearby

func _build_patch(patch:Dictionary)->void:
	var size:=int(radius_for(patch.id)/CELL)*2+2
	var pigment:=Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	var material:=Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	var center:Vector2=patch.position
	var top:Vector2=(center-Vector2.ONE*size).snapped(Vector2.ONE*CELL)
	var nearby:=_nearby_walls(Rect2(top,Vector2.ONE*size*CELL))
	var fire:bool=patch.id=="flame_flask"
	var sites:Array[Vector2]=[]
	var pools:Array[Rect2]=[]
	if fire:sites=_paint_fire(patch,pigment,top,nearby)
	else:pools=_paint_water(patch,pigment,material,top,nearby)
	images[patch.seed]={"pigment":ImageTexture.create_from_image(pigment),"material":ImageTexture.create_from_image(material),"material_image":material,"alpha":pigment,"top":top,"sites":sites,"pools":pools}

static func fire_opacity(patch:Dictionary)->float:
	return smoothstep(0.,FIRE_FADE,float(patch.remaining))
func contains(patch:Dictionary,p:Vector2)->bool:
	# A covered texel has its centre within RADIUS, so an extra full
	# native pixel conservatively contains every accepted sample.
	var delta:=p-Vector2(patch.position)
	var radius:=radius_for(patch.id)
	if absf(delta.x)>radius+CELL or absf(delta.y)>radius+CELL:return false
	if not images.has(patch.seed):_build_patch(patch)
	var tex:Dictionary=images[patch.seed]
	var at:=Vector2i(((p-Vector2(tex.top))/CELL).floor())
	var pixels:Image=tex.alpha
	return Rect2i(Vector2i.ZERO,pixels.get_size()).has_point(at) and pixels.get_pixelv(at).a>.5

func water_at(p:Vector2)->bool:
	for patch:Dictionary in zones:
		if patch.id in LIQUID_IDS and contains(patch,p):return true
	return false

func draw_ground(canvas,view:Rect2)->void:
	for patch:Dictionary in zones:
		if not view.grow(radius_for(patch.id)).has_point(patch.position):continue
		if not images.has(patch.seed):_build_patch(patch)
		var tex:Dictionary=images[patch.seed]
		var rect:=Rect2(tex.top,tex.pigment.get_size()*CELL)
		if patch.id=="flame_flask":
			var opacity:=fire_opacity(patch)
			if opacity>.002:canvas.draw_texture_rect(tex.pigment,rect,false,Color(1.,1.,1.,opacity))
		else:
			canvas.draw_texture_rect(tex.pigment,rect,false)
			RenderingServer.canvas_item_add_texture_rect(canvas.surface_canvas,rect,tex.material.get_rid(),false,Color.WHITE)

# Bounded analytic particles use lifetime/seed rather than a global random
# per-frame choice. They never accumulate, affect collision, or write a new
# material category; the actual floor light naturally illuminates their ink.
func _fire_particles(canvas,patch:Dictionary,sites:Array,opacity:float)->void:
	if sites.is_empty() or opacity<=.002:return
	var elapsed:=FIRE_TIME-float(patch.remaining)
	for i in 12:
		var smoke:=i>=8
		var period:float=(1.25 if smoke else .64)+float(i%3)*.10
		var shift:=float(posmod(hash(Vector2i(int(patch.seed),i)),1000))/1000.*period
		var age:=fposmod(elapsed+shift,period)
		var life:=period*(.86 if smoke else .60)
		if age>=life:continue
		var cycle:=floori((elapsed+shift)/period)
		var roll:=posmod(hash(Vector3i(int(patch.seed),i,cycle)),65536)
		var origin:Vector2=sites[posmod(roll,sites.size())]
		var t:=age/life
		var drift:=(float((roll>>8)&255)/127.5-1.)*(11. if smoke else 7.)*t
		var foot:=origin+Vector2(drift,0.)
		if not contains(patch,foot):foot=origin
		var height:float=(28. if smoke else 23.)*t+4.
		var pos:Vector2=(foot-Vector2(0.,height)).snapped(Vector2.ONE*CELL)
		var fade:=sin(t*PI)*opacity
		if smoke:
			var ink:=Color("514b43")
			ink.a=.33*fade
			canvas.draw_rect(Rect2(pos,Vector2(4,2)),ink)
			ink.a*=.65
			canvas.draw_rect(Rect2(pos+Vector2(-2,2),Vector2(6,2)),ink)
			canvas.draw_rect(Rect2(pos+Vector2(2,-2),Vector2(2,2)),ink)
		else:
			var ink:=Color("f1a342").lerp(Color("80361e"),t)
			ink.a=fade
			canvas.draw_rect(Rect2(pos,Vector2.ONE*CELL),ink)

# Native ordered mask coverage retires the exact same texels from both
# pigment and material as the flame disperses. Only sixteen tiny shared
# immutable atlases exist; no per-frame texture upload or GPU readback.
static func fade_flame_image(level:int)->Image:
	var image:=Image.create_empty(Burn.CELL.x*Burn.BURSTS.size(),Burn.CELL.y,false,Image.FORMAT_RGBA8)
	for frame in Burn.BURSTS.size():
		for y in Burn.CELL.y:
			for x in Burn.CELL.x:
				var k:String=Burn.BURSTS[frame][y][x]
				if Burn.PALETTE.has(k) and FADE_DITHER[(y%4)*4+x%4]<level:
					image.set_pixel(x+frame*Burn.CELL.x,y,Burn.PALETTE[k])
	return image

static func _fade_flame_texture(opacity:float)->Texture2D:
	var level:=clampi(roundi(opacity*16.),0,16)
	if level==0:return null
	if level==16:return Burn.texture()
	if not faded_flame_textures.has(level):faded_flame_textures[level]=ImageTexture.create_from_image(fade_flame_image(level))
	return faded_flame_textures[level]

func draw_fire(canvas,view:Rect2)->void:
	for patch:Dictionary in zones:
		if patch.id!="flame_flask" or not view.grow(RADIUS+44.).has_point(patch.position):continue
		var data:Dictionary=images.get(patch.seed,{})
		if data.is_empty():continue
		var opacity:=fire_opacity(patch)
		if opacity<=.002:continue
		var tex:=_fade_flame_texture(opacity)
		for i in (data.sites.size() if tex!=null else 0):
			var p:Vector2=data.sites[i]
			var frame:=posmod(floori(game.clock*12.+float(i)*1.7),6)
			var rect:=Rect2((p-Vector2(7,16)).snapped(Vector2.ONE*CELL),Vector2(Burn.CELL)*CELL)
			var region:=Rect2(Vector2(frame*Burn.CELL.x,0),Vector2(Burn.CELL))
			# The existing burn category carries a nonzero green fade only
			# for flask flames, so even self-luminous pigment fades smoothly.
			canvas.draw_texture_rect_region(tex,rect,region,Color(1.,1.,.12,opacity))
			RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,rect,tex.get_rid(),region,Color(.12,maxf(1./255.,opacity),Burn.MATERIAL_TAG))
		_fire_particles(canvas,patch,data.sites,opacity)
static func flask_pixels(fire:bool,lit:bool,poison:=false)->Image:
	var art:=Image.create_empty(7,9,false,Image.FORMAT_RGBA8)
	var rows:=["...s...","..lms..","..lms..",".lMMms.","lMMmdms","lMmmdds","lMmmdds",".lmmms.","..sss.."]
	var colors={"s":Color("45403b"),"l":Color("d4c7a6"),"M":Color("858b87") if not fire else Color("b08541"),"m":Color("446d79") if not fire else Color("965226"),"d":Color("293f4f") if not fire else Color("613424")}
	if poison:
		colors.M=Color("91a66c");colors.m=Color("507539");colors.d=Color("294724")
	for y in rows.size():
		for x in rows[y].length():
			var k:String=rows[y][x]
			if colors.has(k):art.set_pixel(x,y,colors[k])
	if fire and lit and not poison:
		art.set_pixel(3,0,Color("f7c96b"));art.set_pixel(4,1,Color("d47729"));art.set_pixel(3,1,Color("fff0ba"))
	return art

static func item_pixels(id:String,lit:=true)->Image:
	if id in ["bomb","holy_hand_grenade"]:return preload("res://throwable_art.gd").held_image(id,lit)
	return flask_pixels(id=="flame_flask",lit,id=="poison_flask")

func _draw_blast(canvas,impact:Dictionary)->void:
	var t:=float(impact.age)/.52
	var center:Vector2=impact.position
	# Coarse native lobes and sparse sparks grow outwards then dissipate.
	# Bounds are the same game radius; only cosmetic airborne lift varies.
	var reach:=BOMB_RADIUS*minf(1.,.22+t*3.8)
	for offset:Vector2 in impact.cells:
		var d:=offset.length()
		if d>reach:continue
		var grain:=float(posmod(hash(Vector3i(roundi(offset.x/CELL),roundi(offset.y/CELL),int(impact.seed))),100))/100.
		var edge:=d/maxf(CELL,reach)
		if grain<.23+edge*.25+t*.5:continue
		var ink:=Color("f1d39b") if t<.24 and edge<.60 else (Color("be7443") if t<.48 and grain>.55 else Color("615348"))
		ink.a=1.-t
		canvas.draw_rect(Rect2((center+offset+Vector2.UP*(t*12.)).snapped(Vector2.ONE*CELL),Vector2.ONE*CELL),ink)

func draw_impacts(canvas,view:Rect2)->void:
	# Short native glass/water spray (or hot sparks) at actual collision.
	for impact:Dictionary in impacts:
		if not view.grow(HOLY_RADIUS).has_point(impact.position):continue
		if impact.id=="bomb":
			_draw_blast(canvas,impact);continue
		var t:=float(impact.age)/.32
		for i in 12:
			var angle:=float(i)*TAU/12.+float(posmod(int(impact.seed),16))*.1
			var p:Vector2=impact.position+Vector2.from_angle(angle)*(4.+24.*t)
			if not _mask_allows(impact.position,p):continue
			var air:=Vector2.UP*(16.*4.*t*(1.-t))
			var shade:=Color("e39845") if impact.id=="flame_flask" else (Color("82a85c") if impact.id=="poison_flask" else Color("8ba3ad"))
			shade.a=1.-t
			canvas.draw_rect(Rect2((p+air).snapped(Vector2.ONE*CELL),Vector2.ONE*CELL),shade)
# Airborne glass participates in the same scene-depth order as actors.
# Sort at ground projection, not at the elevated screen coordinate.
# East/west ties use the actual release hand's anatomical near/far side.
static func flight_depth(shot:Dictionary)->Vector2:
	var ground:Vector2=shot.position
	if absf(Vector2(shot.direction).y)<.0001:
		ground.y+=.01 if shot.get("near_release",true) else -.01
	return ground

func draw_flight(canvas,shot:Dictionary)->void:
	var id:String=shot.id
	if not flight_art.has(id):
		var image:=item_pixels(id)
		flight_art[id]=ImageTexture.create_from_image(image)
	var p:Vector2=(Vector2(shot.position)-Vector2(0,float(shot.lift))).snapped(Vector2.ONE*CELL)
	var texture:Texture2D=flight_art[id]
	var dest:=Rect2(p-texture.get_size()*CELL*.5,texture.get_size()*CELL)
	canvas.draw_texture_rect(texture,dest,false)
	RenderingServer.canvas_item_add_texture_rect(canvas.surface_canvas,dest,texture.get_rid(),false,Color(.45,.4,.4))

func snapshot()->Dictionary:
	return {"projectiles":projectiles.duplicate(true),"zones":zones.duplicate(true)}
func restore(raw:Dictionary)->void:
	projectiles.clear();zones.clear();images.clear();impacts.clear();fixture_checks.clear();timer=0.;clear_aim();target_locked=false
	for shot in raw.get("projectiles",[]):
		if shot is Dictionary and shot.get("id","") in IDs and shot.get("position") is Vector2 and shot.get("origin") is Vector2 and shot.get("direction") is Vector2 and float(shot.get("elapsed",AIR_TIME))<AIR_TIME:
			projectiles.append(shot.duplicate(true))
	for patch in raw.get("zones",[]):
		if patch is Dictionary and patch.get("id","") in IDs and patch.get("id","")!="bomb" and patch.get("position") is Vector2 and patch.has("seed") and (patch.id!="flame_flask" or float(patch.get("remaining",0.))>0.):
			zones.append(patch.duplicate(true));_build_patch(zones.back())
