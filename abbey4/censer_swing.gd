extends RefCounted
## Independent physical censer swing. It never arms a blade trail or
## changes the primary weapon's condition, attack ID or double-tap queue.
const Art=preload("res://censer_swing_art.gd")
const Binding=preload("res://input_bindings.gd")
const Gear=preload("res://equipment_data.gd")
const Kind=preload("res://enemy_kind.gd")
const Bee=preload("res://bee_swarm.gd")
const Bandit=preload("res://bandit_enemy.gd")
const Skeleton=preload("res://skeleton_enemy.gd")
const Tactics=preload("res://enemy_tactics.gd")
const DAMAGE:=.42
const PUSH:=75.
const STAMINA:=8.
const MARGIN:=11.
const FRAME_TIME:=Art.FRAME_TIME
var game
var time:=0.
var hand:=""
var item:=""
var axis:=Vector2.RIGHT
var effort:=1.
var emitted:=false
var last_frame:=-1
var hits:Dictionary={}
var bindings_down:Dictionary={}
var held_action:=""
var held_slot:=""
var held_item:=""

func _init(owner):game=owner

func held_hand()->String:
	for slot in ["right_arm","left_arm"]:
		if game.inventory.catalog_id(str(game.inventory.body.get(slot,"")))=="censer":return slot
	return ""

func input_action()->String:
	var held:=held_hand()
	if held.is_empty():return ""
	var other:String=game.inventory.body.left_arm if held=="right_arm" else game.inventory.body.right_arm
	# Weapon + censer uses the ordinary secondary action. Shield and
	# otherwise empty hands retain LMB for the censer and RMB for guard.
	return "guard" if Gear.catalog_id(other) in Gear.WEAPON_HANDS+["torch"] else "attack"

# Physical tokens are coalesced just like normal attack bindings.
# The contextual action, hand and item belong to this particular hold.
func cancel_hold()->void:
	bindings_down.clear()
	held_action="";held_slot="";held_item=""

func _hold_matches()->bool:
	return not held_slot.is_empty() and held_hand()==held_slot and input_action()==held_action and str(game.inventory.body.get(held_slot,""))==held_item

func route(event:InputEvent)->bool:
	if event.is_echo():return false
	var action:=input_action()
	var token:=str(Binding.token(event))
	if not event.is_pressed() and bindings_down.has(token):
		bindings_down.erase(token)
		if bindings_down.is_empty():cancel_hold()
		return true
	if game.paused or action.is_empty() or not Binding.matches(event,action):return false
	if event.is_pressed():
		if not bindings_down.is_empty() and not _hold_matches():cancel_hold()
		if bindings_down.is_empty():
			held_action=action
			held_slot=held_hand()
			held_item=str(game.inventory.body.get(held_slot,""))
			begin()
		bindings_down[token]=true
	else:
		bindings_down.erase(token)
		if bindings_down.is_empty():cancel_hold()
	return true

# Run before ordinary action arbitration in the next physics tick after
# full recovery. Each cycle begins anew (aim, hit ledger, stamina, smoke
# release). A released input never cuts short a committed swing.
func repeat_if_held()->void:
	if bindings_down.is_empty():return
	if not _hold_matches() or game.paused or game.hp<=0. or game.phase in [game.Phase.WON,game.Phase.DEAD]:
		cancel_hold()
		return
	if active() or (held_action=="guard" and game.attack_held):return
	begin()

func begin()->bool:
	var slot:=held_hand()
	if slot.is_empty() or active() or game.paused or game.hp<=0. or game.phase in [game.Phase.WON,game.Phase.DEAD] or game.swing>0. or game.attack_pose_hold or game.attack_queue>0. or game.dodge>0. or game.jump_grounded_busy() or game.broken>0. or game.throwables.active() or game.throwables.aiming or game.bash_remaining>0. or game.mounted_charge_active():return false
	hand=slot
	item=str(game.inventory.body[hand])
	axis=game.direction
	var aimed:Vector2=game._aim_offset()
	if game.mouse_in_window and aimed.length()>9.:axis=aimed.normalized()
	if axis.length_squared()<.01:axis=Vector2.RIGHT
	# Quantize the same way as Wardrobe so physical contact and native
	# bowl align. A committed swing never follows later mouse movement.
	axis=Art.native_axis(axis)
	effort=game.effort_rate()
	time=.000001;last_frame=-1;emitted=false;hits.clear()
	game._spend_stamina(STAMINA)
	game._sfx("censer")
	game._cancel_quick_loadout();game.ease.reset()
	game.attack_queue=0.;game.queued_stab=false;game.dodge_queue=0.;game.bash_queued=false
	game.guard=false;game.shieldless_aim=false
	if game.phase==game.Phase.READY:game.phase=game.Phase.FIGHT
	return true

func active()->bool:return time>0.
func pose()->String:return Art.clip(hand)
func progress()->float:return clampf(time/(Art.FRAMES*FRAME_TIME),0.,.999)
func clear(cancel_repeat:=true)->void:
	time=0.;last_frame=-1;hits.clear()
	if cancel_repeat:cancel_hold()
func _point(frame:int)->Vector2:
	return game.player+Art.ground_world(axis,hand,frame)

# Clamp the emission to the reachable side of an intervening wall.
# The same LOS gate prevents a physical hit through solid scenery.
func _reachable(point:Vector2)->Vector2:
	if game._clear_path(game.player,point):return point
	var a:Vector2=game.player;var b:=point
	for i in 12:
		var mid:=a.lerp(b,.5)
		if game._clear_path(game.player,mid):a=mid
		else:b=mid
	return a

func _release(frame:int)->void:
	if emitted:return
	emitted=true
	if str(game.inventory.body.get(hand,""))!=item or not game.inventory.censer_lit(item):return
	var fuel:String=game.inventory.censer_fuel(item)
	if fuel.is_empty():return
	game.censer_swing_emitted.emit(_reachable(_point(frame)),fuel)

func _contacts(a:Vector2,b:Vector2)->void:
	for d in game.enemies:
		if d.hp<=0. or d.mode=="dead" or Bee.untouchable(d) or hits.has(d):continue
		var point:=Geometry2D.get_closest_point_to_segment(d.pos,a,b)
		if point.distance_squared_to(d.pos)>pow(d.radius+MARGIN,2.):continue
		if not game._clear_path(game.player,d.pos) or not game._clear_path(game.player,point):continue
		hits[d]=true
		var damage:=DAMAGE
		var blocked:=false
		if d.creature=="bandit" and d.mode!="helpless":
			var protection:Dictionary=Bandit.incoming(game,d,damage,game.player)
			damage=protection.damage;blocked=protection.blocked
		if game._skeleton_blocks(d,game.player):
			game._guard_sound(Skeleton.shield(d))
			blocked=true;damage=0.
			if Skeleton.modular(d):Skeleton.wear_shield(d)
		elif Skeleton.modular(d):damage=Skeleton.armor_damage(d,damage)
		var away:Vector2=game.player.direction_to(d.pos)
		if blocked:
			game.painting.impact_sparks(point-Vector2(0,20),away,4)
			continue
		damage=d.hp if d.mode=="helpless" else Kind.weapon_strike_damage(d.creature,d.hp,damage)
		if damage>0.:game._sfx("blunt",-15.,1.16)
		d.hp-=damage
		d.hurt=maxf(d.hurt,.075)
		if d.hp<=0.:
			game._finish_enemy_death(d,away)
			continue
		d.hit_stun=maxf(d.hit_stun,.14)
		var committed:bool=d.mode in ["wind","lunge","chant"] or (Skeleton.modular(d) and d.mode in ["dormant","reanimate"])
		if not committed and not Tactics.wounded_toad_in_air(d) and d.landing_time<=0.:
			game._capture_creature_recoil(d)
			d.mode="stagger";d.timer=.12;d.stagger_time=.12;d.landing_phase=-1.
			d.velocity=away*PUSH*(.55 if d.elite else 1.)
		game.painting.impact_sparks(point-Vector2(0,20),away,3)

func advance(dt:float)->void:
	if not active():return
	if game.hp<=0. or str(game.inventory.body.get(hand,""))!=item or game.throwables.active():
		clear();return
	if game.broken>0.:
		# Temporary hit interruption retires this swing; a still held
		# contextual input may start again after ordinary recovery.
		clear(false);return
	# Fixed active arc, fatigue lengthens only startup and recovery.
	var rate:float=game._active_effort(effort)
	var speed:float=maxf(.01,float(game.settings.attack_speed))
	var left:=dt*speed
	while left>.000001 and time<Art.FRAMES*FRAME_TIME:
		var boundary:float
		var multiplier:float
		if time<Art.ACTIVE_FIRST*FRAME_TIME:boundary=Art.ACTIVE_FIRST*FRAME_TIME;multiplier=rate
		elif time<(Art.ACTIVE_LAST+1)*FRAME_TIME:boundary=(Art.ACTIVE_LAST+1)*FRAME_TIME;multiplier=1.
		else:boundary=Art.FRAMES*FRAME_TIME;multiplier=rate
		var step:=minf(left,(boundary-time)/maxf(.001,multiplier))
		time+=step*multiplier;left-=step
		if boundary-time<.000001:time=boundary
	var reached:=mini(Art.FRAMES-1,floori(time/FRAME_TIME))
	for frame in range(maxi(last_frame+1,Art.ACTIVE_FIRST),mini(reached,Art.ACTIVE_LAST)+1):
		_contacts(_point(maxi(Art.ACTIVE_FIRST,frame-1)),_point(frame))
		if frame==Art.RELEASE_FRAME:_release(frame)
	last_frame=maxi(last_frame,reached)
	if time>=Art.FRAMES*FRAME_TIME-.000001:clear(false)
