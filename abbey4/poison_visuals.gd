extends RefCounted
## Decorative small native bubbles. Births use a private seeded stream and
## occur only while simulation advances, never in the render pass. No light,
## material writes, hitboxes or saved particle state.
const Poison=preload("res://poison_status.gd")
const BUDGET:=88
var bubbles:Array[Dictionary]=[]
var actor_wait:Dictionary={}
var pool_wait:Dictionary={}
var rng:=RandomNumberGenerator.new()

func _init()->void:rng.seed=0x70b0bb1e

func clear_actor(actor)->void:
	actor_wait.erase(actor)
	for i in range(bubbles.size()-1,-1,-1):
		if typeof(bubbles[i].source)==TYPE_OBJECT and bubbles[i].source==actor:bubbles.remove_at(i)

func _emit(at:Vector2,ground_y:float,source)->void:
	if bubbles.size()>=BUDGET or not at.is_finite():return
	bubbles.append({"position":at,"ground_y":ground_y,"source":source,"velocity":Vector2(rng.randf_range(-4.,4.),rng.randf_range(-20.,-13.)),"age":0.,"life":rng.randf_range(.85,1.35),"large":rng.randf()<.35})

func _actor(painter,actor,foot:Vector2,hero:bool,dt:float)->void:
	var wait:float=float(actor_wait.get(actor,0.))-dt
	actor_wait[actor]=wait
	if wait>0.:return
	actor_wait[actor]=rng.randf_range(.26,.48)
	# Reuse the same native animated silhouette search as flame sparks;
	# headless/not-yet-presented actors have a conservative torso fallback.
	var rel:=Vector2(rng.randf_range(-.65,.65),rng.randf_range(.14,.46))
	var at:Vector2=Vector2.INF
	if (hero and (not painter.directional or painter.knight.pixels!=null)) or (not hero and painter.enemy_poses.has(actor)):
		at=painter.burn_visuals._site(painter,actor,foot,rel,hero)
	if not at.is_finite():at=foot+Vector2(rel.x*(10. if hero else float(actor.radius)*.65),-32.*rel.y)
	_emit(at,foot.y,actor)

func advance(dt:float,painter)->void:
	var game=painter.game
	for i in range(bubbles.size()-1,-1,-1):
		var b:=bubbles[i]
		b.age+=dt
		if b.age>=b.life:bubbles.remove_at(i)
		else:b.position+=Vector2(b.velocity)*dt
	for actor in actor_wait.keys():
		if not is_instance_valid(actor) or actor.hp<=0. or not Poison.active(actor) or (actor!=game and not actor in game.enemies):actor_wait.erase(actor)
	if game.hp>0. and Poison.active(game):_actor(painter,game,game.player_combat_foot(),true,dt)
	for foe in game.enemies:
		if foe.hp>0. and Poison.active(foe):_actor(painter,foe,foe.pos,false,dt)
	var live_pools:Dictionary={}
	for patch:Dictionary in game.throwables.zones:
		if patch.id!="poison_flask":continue
		live_pools[patch.seed]=true
		var wait:float=float(pool_wait.get(patch.seed,0.))-dt
		pool_wait[patch.seed]=wait
		if wait>0.:continue
		pool_wait[patch.seed]=rng.randf_range(.16,.33)
		# Every origin must be an actual green native texel, including
		# walls/clipped splash edges. Bounded attempts avoid scanning pools
		# on every tick; narrow slivers simply bubble less often.
		for attempt in 14:
			var at:Vector2=Vector2(patch.position)+Vector2(rng.randf_range(-44.,44.),rng.randf_range(-44.,44.))
			at=at.snapped(Vector2(2,2))+Vector2.ONE
			if game.throwables.contains(patch,at):
				_emit(at,at.y,patch.seed)
				break
	for seed in pool_wait.keys():
		if not live_pools.has(seed):pool_wait.erase(seed)

func draw_bubble(painter,b:Dictionary)->void:
	var at:Vector2=Vector2(b.position).snapped(Vector2(2,2))
	var alpha:=smoothstep(0.,.12,float(b.age))*(1.-smoothstep(.65,1.,float(b.age)/float(b.life)))
	if alpha<=.02:return
	var dark:=Color(.24,.43,.15,.65*alpha)
	var pale:=Color(.60,.74,.34,.82*alpha)
	# One native texel for smaller bubbles; an economical four-point ring
	# for occasional larger ones. The transparent center never repaints
	# another actor, and the irregular highlights fade before popping.
	if not b.large:
		painter.draw_rect(Rect2(at,Vector2(2,2)),pale)
		return
	for offset:Vector2 in [Vector2(0,-2),Vector2(-2,0),Vector2(2,0),Vector2(0,2)]:
		painter.draw_rect(Rect2(at+offset,Vector2(2,2)),pale if offset.y<0. or offset.x<0. else dark)
