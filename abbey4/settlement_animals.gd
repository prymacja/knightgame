extends RefCounted

## Incidental, non-hireable settlement animals. Separate RNG/clock and
## collection from the human residents, actual party and saved horse.
const HorseArt=preload("res://horse_art.gd")
const HorseDrive=preload("res://horse_drive.gd")
const HorseIdle=preload("res://horse_idle.gd")
const Shadow=preload("res://actor_contact_shadow.gd")
const DOGS:=["dog","dog_brown","dog_black","dog_white","dog_blond"]
const ASPECT:=HorseDrive.SETTLEMENT_ASPECT
const DOG_RADIUS:=10.
const PASTURE:=[Vector2(350,740),Vector2(1240,2060),Vector2(2400,2060),Vector2(3970,1830)]
var actors:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var dog_atlas:Resource
var dog_textures:Dictionary={}
var hover_images:Dictionary={}
var scenery:Array=[]

func _dog_pose(actor:Dictionary)->Dictionary:
	if dog_atlas==null:dog_atlas=load("res://art/dog_turn.tres")
	if not dog_textures.has(actor.coat):dog_textures[actor.coat]=load("res://art/%s_turn.png"%actor.coat)
	var clip:String="Walk" if actor.walking else "Idle Yawn" if actor.yawn>0. else "Idle"
	var span:Vector2i=dog_atlas.get_meta("clips")[clip]
	var phase:float=fposmod(actor.gait,1.) if actor.walking else 1.-actor.yawn/1.6 if actor.yawn>0. else fposmod(actor.clock*.75,1.)
	var index:int=(span.x+clampi(floori(phase*span.y),0,span.y-1))*8+int(actor.heading)
	var rect:Rect2=Rect2(dog_atlas.get_meta("cells")[index])
	var anchor:Vector2=dog_atlas.get_meta("anchors")[index]
	return {"texture":dog_textures[actor.coat],"region":rect,"anchor":anchor}

static func horse(actor:Dictionary)->bool:return actor.kind=="horse"
static func radius(actor:Dictionary)->float:return HorseDrive.SETTLEMENT_BODY_RADIUS if horse(actor) else DOG_RADIUS
static func long_axis(actor:Dictionary)->Vector2:
	return (Vector2.from_angle(float(actor.heading)*TAU/8.)/ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH if horse(actor) else Vector2.ZERO

# All calculations use the same isotropic ground space as the owned horse.
static func gap(a:Vector2,axis_a:Vector2,b:Vector2,axis_b:Vector2)->float:
	var aa:=a/ASPECT
	var bb:=b/ASPECT
	if axis_a.is_zero_approx() and axis_b.is_zero_approx():return aa.distance_to(bb)
	if axis_a.is_zero_approx():return aa.distance_to(Geometry2D.get_closest_point_to_segment(aa,bb-axis_b,bb+axis_b))
	if axis_b.is_zero_approx():return bb.distance_to(Geometry2D.get_closest_point_to_segment(bb,aa-axis_a,aa+axis_a))
	var points:=Geometry2D.get_closest_points_between_segments(aa-axis_a,aa+axis_a,bb-axis_b,bb+axis_b)
	return Vector2(points[0]).distance_to(points[1])

func clear_step(from:Vector2,to:Vector2,body_radius:float,axis:Vector2=Vector2.ZERO,ignore:Dictionary={})->bool:
	for actor:Dictionary in actors:
		if is_same(actor,ignore):continue
		var other_axis:=long_axis(actor)
		var d:=gap(to,axis,actor.position,other_axis)
		if d<body_radius+radius(actor) and (from==to or d<=gap(from,axis,actor.position,other_axis)):return false
	return true

func clear_path(a:Vector2,b:Vector2,body_radius:float)->bool:
	# Conservative broadphase only. Final witnesses exactly match the
	# resident's existing nine-world-unit samples and monotonic escape
	# rule, avoiding both false corner rejection and tunnelling.
	var segment:=Rect2(a,b-a).abs().grow(.02)
	var samples:=maxi(1,ceili(a.distance_to(b)/9.))
	for actor:Dictionary in actors:
		var axis:=long_axis(actor)
		var total:=body_radius+radius(actor)
		var reach:Vector2=(axis.abs()+Vector2.ONE*total)*ASPECT
		var bounds:=Rect2(Vector2(actor.position)-reach,reach*2.)
		if not segment.intersects(bounds,true):continue
		var initial:=gap(a,Vector2.ZERO,actor.position,axis)
		for i in range(1,samples+1):
			var distance:=gap(a.lerp(b,float(i)/float(samples)),Vector2.ZERO,actor.position,axis)
			if distance<total and (a==b or distance<=initial):return false
	return true

func _clear(actor:Dictionary,p:Vector2,population,player:Vector2,from:=Vector2.INF)->bool:
	var axis:=long_axis(actor)
	if not population.area.grow(-6.).has_point(p):return false
	if horse(actor):
		if not population.mounted_path_clear.is_valid() or not population.mounted_path_clear.call(p if not from.is_finite() else from,p,true,Vector2.from_angle(float(actor.heading)*TAU/8.)):return false
	elif population._blocked(p):return false
	if population.parked_mount.is_finite():
		var parked_axis:Vector2=(population.parked_mount_heading/ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
		if gap(p,axis,population.parked_mount,parked_axis)<radius(actor)+HorseDrive.SETTLEMENT_BODY_RADIUS:return false
	var player_axis:Vector2=(population.player_contact_axis/ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
	var player_gap:=gap(p,axis,player,player_axis)
	if player_gap<radius(actor)+population.player_contact_radius+4. and (not from.is_finite() or player_gap<=gap(from,axis,player,player_axis)):return false
	if not clear_step(p,p,radius(actor),axis,actor):return false
	for human:Dictionary in population.actors:
		var human_axis:Vector2=population._resident_axis(human)
		var human_radius:float=population._radius(human) if population._crawler(human) else population._player_resident_radius(human)
		if gap(p,axis,human.position,human_axis)<radius(actor)+human_radius+3.:return false
	return true

# Prefer open visible ground rather than hiding behind a foreground
# house facade or tree canopy. Broad bounds are a soft penalty only:
# actual body clearance/connected witnesses remain authoritative.
func visible_score(actor:Dictionary,p:Vector2)->float:
	var height:=34. if horse(actor) else 18.
	var count:=0.
	for object:Dictionary in scenery:
		if float(object.sort_y)<p.y:continue
		if Rect2(object.rect).has_point(p-Vector2(0,height)):count+=1.
	return count

func _anchor(actor:Dictionary,preferred:Vector2,population,player:Vector2,range_limit:float,points:Array)->Vector2:
	var best:=Vector2.INF
	var score:=INF
	for p:Vector2 in points:
		var distance:=p.distance_to(preferred)
		if distance>range_limit or distance>=score:continue
		if not _clear(actor,p,population,player):continue
		var candidate_score:=distance+visible_score(actor,p)*1000.
		if candidate_score<score:score=candidate_score;best=p
	return best

func _new(kind:String,at:Vector2)->Dictionary:
	var coat:String=DOGS[rng.randi_range(0,DOGS.size()-1)] if kind=="dog" else HorseArt.COATS[rng.randi_range(0,HorseArt.COATS.size()-1)]
	var record:Dictionary={"kind":kind,"coat":coat,"position":at,"home":at,"target":at,"heading":rng.randi_range(0,7),"walking":false,"gait":rng.randf(),"clock":rng.randf_range(0.,8.),"wait":rng.randf_range(2.,7.),"yawn":0.,"until_yawn":rng.randf_range(4.,12.)}
	if kind=="horse":
		var idle:=HorseIdle.new()
		idle.rng.seed=rng.randi();idle.reset()
		record.gesture=idle
	return record

func populate(town:bool,layout:Dictionary,population,player:Vector2,seed_value:int)->void:
	actors.clear()
	scenery=layout.objects
	rng.seed=hash([seed_value,town,0x444f4748])
	var destinations:Array=["world","tavern","general_goods","cathedral"] if town else ["world","supplies","tavern"]
	for id:String in destinations:
		var site:Dictionary={}
		for landmark:Dictionary in layout.landmarks:
			if landmark.destination==id:site=landmark;break
		if site.is_empty():continue
		# Use open, connected authored pedestrian witnesses, preferably in
		# the immediate neighborhood of a real street or market.
		# The gate wall's foreground facade can hide a dog immediately
		# behind it. Prefer the interior side of the road opening.
		var preferred:Vector2=site.approach
		if id=="world":preferred+=preferred.direction_to(population.area.get_center())*220.
		var record:=_new("dog",preferred)
		var at:=_anchor(record,preferred,population,player,440.,population.resident_spawns)
		if not at.is_finite():at=_anchor(record,preferred,population,player,900.,population.resident_spawns)
		if not at.is_finite():continue
		record.position=at;record.home=at;record.target=at;actors.append(record)
	if not town:
		for preferred:Vector2 in PASTURE:
			var record:=_new("horse",preferred)
			var points:Array[Vector2]=[]
			for r in [0.,36.,72.,108.,144.,180.]:
				for h in 12:points.append((preferred+Vector2.from_angle(float(h)*TAU/12.)*r).snapped(Vector2(2,2)))
			var at:=_anchor(record,preferred,population,player,180.,points)
			if not at.is_finite():continue
			record.position=at;record.home=at;record.target=at;actors.append(record)

# Existing animals/coat identities survive live layout replacement, but
# recover any position invalidated by new solid objects, not through walls.
func recover(population,player:Vector2,layout:Dictionary)->void:
	scenery=layout.objects
	for actor:Dictionary in actors.duplicate():
		if _clear(actor,actor.position,population,player):continue
		var points:Array=population.resident_spawns.duplicate()
		if horse(actor):
			for r in [24.,48.,72.,108.,144.,180.,216.]:
				for h in 12:points.append((Vector2(actor.home)+Vector2.from_angle(float(h)*TAU/12.)*r).snapped(Vector2(2,2)))
		var at:=_anchor(actor,actor.home,population,player,840.,points)
		if not at.is_finite():actors.erase(actor);continue
		actor.position=at;actor.target=at;actor.home=at;actor.walking=false

func advance(dt:float,population,player:Vector2)->void:
	for actor:Dictionary in actors:
		actor.clock+=dt
		var grazing:=horse(actor)
		# Friendly dogs make room for a nearby walker rather than pinning
		# a narrow street. Monotonic outward movement is legal even when
		# the player has reached the edge of their physical margin.
		if not grazing:
			var player_axis:Vector2=(population.player_contact_axis/ASPECT).normalized()*HorseDrive.SETTLEMENT_HALF_LENGTH
			if gap(actor.position,Vector2.ZERO,player,player_axis)<radius(actor)+population.player_contact_radius+26.:
				var at:Vector2=actor.position
				var away:=player.direction_to(at)
				if away.is_zero_approx():away=Vector2.from_angle(float(actor.heading)*TAU/8.)
				for angle in [0.,.42,-.42,.84,-.84]:
					var axis:=away.rotated(float(angle))
					var next:=at+axis*minf(4.,62.*dt)
					if not _clear(actor,next,population,player,at):continue
					actor.heading=posmod(roundi(axis.angle()*8./TAU),8)
					actor.position=next;actor.target=next;actor.walking=true;actor.yawn=0.
					actor.gait=fposmod(actor.gait+at.distance_to(next)/40.,1.)
					break
				continue
		# Leisurely short strolls; a horse spends most of its time actually
		# lowering its muzzle to graze between independent natural gestures.
		if grazing:actor.gesture.advance(dt,actor.walking,true)
		else:
			if actor.yawn>0.:actor.yawn=maxf(0.,float(actor.yawn)-dt)
			elif not actor.walking:
				actor.until_yawn-=dt
				if actor.until_yawn<=0.:actor.yawn=1.6;actor.until_yawn=rng.randf_range(8.,20.)
		if not actor.walking:
			if (grazing and actor.gesture.active()) or actor.yawn>0.:continue
			actor.wait-=dt
			if actor.wait>0.:continue
			for i in 12:
				var axis:=Vector2.from_angle(rng.randf_range(0.,TAU))
				var p:Vector2=actor.position+axis*rng.randf_range(22.,65. if grazing else 100.)
				if p.distance_to(actor.home)>(115. if grazing else 200.):continue
				var heading:int=actor.heading
				actor.heading=posmod(roundi(axis.angle()*8./TAU),8)
				if _clear(actor,actor.position,population,player) and _clear(actor,p,population,player):
					# Reject a direction that would cross an intervening solid.
					var ok:=true
					for j in range(1,ceili(p.distance_to(actor.position)/4.)+1):
						var q:Vector2=Vector2(actor.position).move_toward(p,j*4.)
						if not _clear(actor,q,population,player):ok=false;break
					if ok:actor.target=p;actor.walking=true;break
				actor.heading=heading
			if not actor.walking:actor.wait=rng.randf_range(.8,2.4)
		if actor.walking:
			var at:Vector2=actor.position
			var next:Vector2=at.move_toward(actor.target,dt*(26. if grazing else 49.))
			if not _clear(actor,next,population,player,at) or next.distance_to(actor.target)<.5:
				actor.walking=false;actor.target=at;actor.wait=rng.randf_range(6.,14.) if grazing else rng.randf_range(1.8,5.)
			else:
				actor.position=next
				actor.gait=fposmod(actor.gait+at.distance_to(next)/(58. if grazing else 40.),1.)

func visual(actor:Dictionary)->Dictionary:
	var foot:Vector2=Vector2(actor.position).snapped(Vector2(2,2))
	if horse(actor):
		var axis:=Vector2.from_angle(float(actor.heading)*TAU/8.)
		var pose:Dictionary=actor.gesture.pose(axis,actor.coat) if actor.gesture.active() else HorseArt.unmounted_pose(axis,actor.walking,actor.gait,actor.clock,actor.coat)
		return {"texture":pose.texture,"region":pose.region,"rect":HorseArt.rect(foot)}
	var pose:=_dog_pose(actor)
	return {"texture":pose.texture,"region":pose.region,"rect":Rect2(foot-Vector2(pose.anchor)*2.,Vector2(pose.region.size)*2.)}

func opaque_at(actor:Dictionary,point:Vector2)->bool:
	var pose:=visual(actor)
	if not Rect2(pose.rect).has_point(point):return false
	var texture:Texture2D=pose.texture
	if not hover_images.has(texture):
		if hover_images.size()>=2:hover_images.erase(hover_images.keys()[0])
		hover_images[texture]=texture.get_image()
	var pixel:=Vector2i(Vector2(pose.region.position)+((point-Vector2(pose.rect.position))*.5).floor())
	return hover_images[texture].get_pixelv(pixel).a>.5

func draw_actor(canvas:CanvasItem,actor:Dictionary)->void:
	var pose:=visual(actor)
	canvas.draw_texture_rect_region(pose.texture,pose.rect,pose.region)

func draw_shadow(canvas:CanvasItem,actor:Dictionary)->void:
	if horse(actor):HorseArt.draw_surface_shadow(canvas,actor.position,Vector2.from_angle(float(actor.heading)*TAU/8.))
	else:Shadow.draw(canvas,actor.position,10.)
