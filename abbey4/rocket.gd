extends RefCounted
## Single-use fantasy gameplay projectile. It only uses the current level's
## existing two-dimensional collision and actor HP APIs.
const Art=preload("res://rocket_art.gd")
const Store=preload("res://expedition/run_store.gd")
const Bees=preload("res://bee_swarm.gd")
const Damage:=3.0
const TRAVEL_PER_SECOND:=360.
const MAX_SHOTS:=8
var game
var shots:Array=[]

func fire()->bool:
	if game.paused or game.hp<=0 or game.inventory.weapon_item()!="rocket" or shots.size()>=MAX_SHOTS:return false
	var hand:="right_arm" if game.inventory.body.right_arm=="rocket" else "left_arm"
	var before:Dictionary=Store.export_inventory(game.inventory)
	var axis:Vector2=game.direction.normalized()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	var at:Vector2=game.player
	var stage_span:float=game.dungeon_bounds.size.length()+4.
	var lift:float=22.-game.mount_rider_offset().y
	if game.inventory.take_for_ground("rocket",hand).is_empty():return false
	shots.append({"position":at,"direction":axis,"remaining":stage_span,"lift":lift})
	# One physical item and the corresponding flight are checkpointed
	# together; a failed write restores the exact previous equipment.
	if game.has_method("snapshot") and game.flow!=null and game.flow.has_method("checkpoint"):
		var prior:Dictionary=game.flow.run.get("inventory",{}).duplicate(true)
		if not game.flow.checkpoint():
			shots.pop_back()
			Store.restore_inventory(game.inventory,before)
			game.flow.run.inventory=prior
			game.snapshot()
			game.inventory.changed.emit()
			return false
	game._sfx("effort",-16.)
	game.inventory.changed.emit()
	return true

func advance(dt:float)->void:
	if shots.is_empty():return
	var previous_count:=shots.size()
	for shot:Dictionary in shots.duplicate():
		var start:Vector2=shot.position
		var length:=minf(float(shot.remaining),maxf(0.,dt)*TRAVEL_PER_SECOND)
		if length<=0.:continue
		var axis:Vector2=shot.direction
		# Sample at the existing native game pixel pitch. Check barriers
		# before each contact, so nearby enemies cannot be hit through walls.
		var steps:=maxi(1,ceili(length/2.))
		var previous:=start
		for i in range(1,steps+1):
			var point:=start+axis*(length*float(i)/steps)
			if not game.dungeon_bounds.has_point(point) or not game._clear_path(previous,point):
				shots.erase(shot)
				game.painting.impact_sparks(previous-Vector2(0,shot.lift),axis,5)
				break
			var target=null
			var nearest:=INF
			for foe in game.enemies:
				if foe.hp<=0. or foe.mode=="dead" or Bees.untouchable(foe):continue
				var distance:float=point.distance_squared_to(foe.pos)
				if distance<=foe.radius*foe.radius and distance<nearest and game._clear_path(point,foe.pos):
					target=foe;nearest=distance
			if target!=null:
				shots.erase(shot)
				game.apply_rocket_hit(target,previous,axis,point)
				break
			previous=point
		if shot not in shots:continue
		shot.position=previous
		shot.remaining=maxf(0.,float(shot.remaining)-length)
		if shot.remaining<=0.:shots.erase(shot)
	# A completed shot is checkpointed once after all its contact effects.
	# This prevents a previously saved airborne token from replaying.
	if shots.size()!=previous_count and game.flow!=null and game.flow.has_method("checkpoint") and game.has_method("snapshot"):game.flow.checkpoint()

func draw_flight(canvas,shot:Dictionary)->void:
	var direction:Vector2=shot.direction
	var texture:=Art.flight(posmod(roundi(direction.angle()*8./TAU),8))
	var p:Vector2=(Vector2(shot.position)-Vector2(0.,shot.lift)).snapped(Vector2(2,2))
	var dest:=Rect2(p-texture.get_size(),texture.get_size()*2.)
	canvas.draw_texture_rect(texture,dest,false)
	RenderingServer.canvas_item_add_texture_rect(canvas.surface_canvas,dest,texture.get_rid(),false,Color(.45,.4,.4))

func snapshot()->Array:return shots.duplicate(true)
func restore(raw:Variant)->void:
	shots.clear()
	if not raw is Array:return
	for shot in raw:
		if shots.size()>=MAX_SHOTS:break
		if not shot is Dictionary or not shot.get("position") is Vector2 or not shot.get("direction") is Vector2:continue
		var pos:Vector2=shot.position;var axis:Vector2=shot.direction
		var left:=float(shot.get("remaining",0.));var lift:=float(shot.get("lift",22.))
		if not pos.is_finite() or not axis.is_finite() or axis.length_squared()<.01 or not is_finite(left) or left<=0. or not is_finite(lift):continue
		shots.append({"position":pos,"direction":axis.normalized(),"remaining":minf(left,game.dungeon_bounds.size.length()+4.),"lift":clampf(lift,0.,80.)})
