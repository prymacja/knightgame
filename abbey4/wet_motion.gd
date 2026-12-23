extends RefCounted
# Small transient ground-contact effects, never serialized as floor stains.
# Physics moves the actors; actual displacement, not input or animation
# rate, advances the step cadence. No extra sprite or material atlas.
const DRY:=0
const WATER:=1
const BLOOD:=2
const MAX_WAVES:=16
const MAX_DROPS:=80
const WAVE_LIFE_WATER:=.68
const WAVE_LIFE_BLOOD:=.46
const STEP_DISTANCE:=12.
const MIN_STEP_INTERVAL:=.11
const TELEPORT_DISTANCE:=72.
var waves:Array[Dictionary]=[]
var drops:Array[Dictionary]=[]
var tracks:Dictionary={}
var seen:Dictionary={}
var serial:=0

func advance(dt:float)->void:
	seen.clear()
	for i in range(waves.size()-1,-1,-1):
		var wave:=waves[i]
		wave.age+=dt
		if wave.age>=wave.life: waves.remove_at(i)
	for i in range(drops.size()-1,-1,-1):
		var drop:=drops[i]
		drop.age+=dt
		drop.p+=drop.velocity*dt
		drop.up-=310.*dt
		drop.height+=drop.up*dt
		if drop.height<=0. or drop.age>=drop.life: drops.remove_at(i)

func finish_tick()->void:
	for id in tracks.keys():
		if not seen.has(id): tracks.erase(id)

func liquid_at(point:Vector2,tiles:Node,blood:Node)->int:
	# A real blood pool takes priority when it covers a water depression.
	if blood.blood_puddle_at(point): return BLOOD
	if tiles.water_at(point): return WATER
	return DRY

func observe(id:int,point:Vector2,grounded:bool,weight:float,tiles:Node,blood:Node,dt:float)->void:
	seen[id]=true
	if not tracks.has(id):
		tracks[id]={"p":point,"ground":grounded,"kind":liquid_at(point,tiles,blood) if grounded else DRY,
			"distance":STEP_DISTANCE,"cooldown":0.,"side":1.}
		return
	var track:Dictionary=tracks[id]
	var offset:Vector2=point-Vector2(track.p)
	var distance:=offset.length()
	var was_grounded:bool=track.ground
	track.p=point
	track.ground=grounded
	track.cooldown=maxf(0.,float(track.cooldown)-dt)
	if distance>TELEPORT_DISTANCE:
		# Save/resume, admin relocation and a spawned actor are not footsteps.
		track.kind=liquid_at(point,tiles,blood) if grounded else DRY
		track.distance=STEP_DISTANCE
		return
	if not grounded:
		track.kind=DRY
		track.distance=0.
		return
	var landing:=not was_grounded
	if distance<.15 and not landing: return
	var axis:=offset.normalized() if distance>.01 else Vector2.DOWN
	# Alternate little heel/toe contacts rather than emit all water directly
	# beneath the center of the sprite. Boundary contacts fall back to the
	# actual occupied wet point instead of splashing a neighboring dry tile.
	var foot:=point+axis.orthogonal()*float(track.side)*minf(4.,2.8*weight)
	var kind:=liquid_at(foot,tiles,blood)
	if kind==DRY:
		foot=point
		kind=liquid_at(foot,tiles,blood)
	var entering:bool=kind!=DRY and track.kind!=kind
	track.kind=kind
	track.distance=minf(STEP_DISTANCE*1.5,float(track.distance)+distance)
	if kind==DRY or (not landing and not entering and track.distance<STEP_DISTANCE) or (track.cooldown>0. and not landing): return
	track.side=-float(track.side)
	track.distance=0.
	track.cooldown=MIN_STEP_INTERVAL
	var speed:=distance/maxf(.001,dt)
	var strength:=clampf((.64+speed*.0036)*weight, .52,1.42)
	if landing: strength=maxf(1.05,strength)
	_stamp(foot,axis,kind,strength)

func _stamp(point:Vector2,axis:Vector2,kind:int,strength:float)->void:
	serial+=1
	var center:Vector2=point.snapped(Vector2(2.,2.))+Vector2.ONE
	var blood:=kind==BLOOD
	waves.append({"p":center,"age":0.,"life":WAVE_LIFE_BLOOD if blood else WAVE_LIFE_WATER,
		"kind":kind,"strength":strength*(.76 if blood else 1.)})
	if waves.size()>MAX_WAVES: waves.pop_front()
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(roundi(center.x),roundi(center.y),serial+kind*211))
	var count:=clampi(roundi((3. if blood else 4.)*strength),2,7)
	for i in count:
		var ray:=Vector2.from_angle(rng.randf()*TAU)
		# A foot displaces fluid outward and slightly back along its step.
		ray=(ray-axis*.35).normalized()
		var speed:=rng.randf_range(24.,54.)*strength*(.8 if blood else 1.)
		var life:=rng.randf_range(.24,.43)*(.83 if blood else 1.)
		var up:=rng.randf_range(30.,65.)*strength*(.80 if blood else 1.)
		drops.append({"p":center+ray*rng.randf_range(2.,4.),"velocity":ray*speed*Vector2(1.,.72),
			"height":2.,"up":up,"age":0.,"life":life,"kind":kind,"shine":i%3==0})
	while drops.size()>MAX_DROPS: drops.pop_front()

func shader_waves()->PackedVector4Array:
	var out:=PackedVector4Array()
	for wave:Dictionary in waves:
		var p:Vector2=wave.p
		out.append(Vector4(p.x,p.y,float(wave.age),float(wave.strength)*(1. if wave.kind==WATER else -1.)))
	while out.size()<MAX_WAVES: out.append(Vector4.ZERO)
	return out

func draw_drops(canvas:Node2D,view:Rect2)->void:
	for drop:Dictionary in drops:
		var p:Vector2=drop.p
		if not view.has_point(p): continue
		var blood:bool=drop.kind==BLOOD
		var ink:=Color("8b302c") if blood else Color("76918d")
		if drop.shine: ink=Color("aa6550") if blood else Color("b3c6b8")
		ink.a=clampf(1.-float(drop.age)/float(drop.life),0.,1.)*.88
		# Native two-unit pixels, lit by the surrounding floor and clipped
		# by the ordinary foreground draw order. Do not write material IDs.
		var top:Vector2=(p-Vector2(1.,float(drop.height)+1.)).snapped(Vector2(2.,2.))
		canvas.draw_rect(Rect2(top,Vector2(2.,2.)),ink)
