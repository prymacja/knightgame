extends SceneTree
## Paired exact legacy rectangle scan and production native trace. This is
## intentionally independent of the optimized bounds/byte-array implementation.
const Rig=preload("res://wardrobe.gd")
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var g
var scene
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()
func clear_contacts()->void:
	scene.touched.clear()
	scene.sword_touched.clear()
	scene.inner_touched.clear()
	scene.head_touched.clear()
	scene.contact_points.clear()
func result()->Array:
	return [scene.touched.duplicate(),scene.sword_touched.duplicate(),scene.inner_touched.duplicate(),scene.head_touched.duplicate(),scene.contact_points.duplicate()]
func legacy_trace()->Array:
	var touched:Dictionary={}
	var inner:Dictionary={}
	var sword:Dictionary={}
	var rank:Dictionary={}
	var contacts:Dictionary={}
	var top:Vector2=scene.trace_top
	var blade:Image=scene.knight.spark
	var box:=Rect2(top,Vector2(blade.get_size())*2.)
	var center:=top+Vector2(scene.knight.ANCHOR)*2.-Vector2(0,36)
	var full_sword:bool=scene.knight.split_sword_sweep
	var torch_jab:bool=g._strike_weapon()=="torch"
	for d in scene.enemy_poses:
		if d.last_hit==g.swing_id or d.hp<=0.:continue
		var data:Array=scene.enemy_poses[d]
		var overlap:=box.intersection(data[0])
		if not overlap.has_area():continue
		var body:BitMap=scene._mask(data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var found_outer:=false
		var found_inner:=false
		var zone:=Rig.SwordZone.NONE
		var point_best:=Vector2.ZERO
		var gap_best:=INF
		for y in range(floori(overlap.position.y/2.),ceili(overlap.end.y/2.)):
			for x in range(floori(overlap.position.x/2.),ceili(overlap.end.x/2.)):
				var pixel:=Vector2(x*2+1,y*2+1)
				if not box.has_point(pixel):continue
				var local:=Vector2i((pixel-top)*.5)
				var hit:=Rig.SwordZone.NONE
				if full_sword:
					var lingering:int=scene.knight.sword_zone_at(local)
					var motion:int=scene._sword_motion_zone(local)
					hit=Rig.SwordZone.BODY if lingering==Rig.SwordZone.BODY or motion==Rig.SwordZone.BODY else maxi(lingering,motion)
					if hit==Rig.SwordZone.NONE:continue
				elif blade.get_pixelv(local).a<=.13:continue
				var point:Vector2=inv*pixel-data[4]+region.position
				if not region.has_point(point) or not body.get_bitv(Vector2i(point)):continue
				found_outer=true
				if torch_jab:
					var gap:=center.distance_squared_to(pixel)
					if gap<gap_best:gap_best=gap;point_best=pixel
				if full_sword:
					if hit==Rig.SwordZone.BODY:zone=hit;break
					if hit==Rig.SwordZone.TIP:zone=hit
				else:
					var inside:Vector2=center+(pixel-center)/float(scene.INNER_SCALE)
					if box.has_point(inside) and blade.get_pixelv(Vector2i((inside-top)*.5)).a>.13:
						found_inner=true
						if not torch_jab:break
			if not torch_jab and (found_inner or zone==Rig.SwordZone.BODY):break
		if found_outer:
			touched[d]=g.swing_id
			if full_sword:sword[d]=Vector2i(g.swing_id,zone)
			if torch_jab:contacts[d]=point_best;rank[d]=Vector2i(g.swing_id,roundi(gap_best))
		if found_inner:inner[d]=g.swing_id
	return [touched,sword,inner,rank,contacts]
func prepare(weapon:String,left:bool,heading:int,frame:int,wear:float)->void:
	g.inventory.body.right_arm="shield" if left else weapon
	g.inventory.body.left_arm=weapon if left else "shield"
	g.inventory.set_condition(weapon,1.-wear,false)
	g.inventory.set_condition("shield",1.,false)
	g.player=Vector2(806,328)
	g.direction=Vector2.from_angle(heading*TAU/8.+(.07 if weapon!="sword" else 0.))
	g.hold_direction=g.direction
	g.swing_id+=1
	g.strike_condition_id=g.swing_id
	g.strike_condition_weapon=weapon
	g.strike_condition_factor=1.-wear
	g.swing_alt=weapon!="sword"
	g.cut=0 if weapon=="sword" else Cut.THRUST
	g.swing_duration=Cut.attack_duration(weapon,g.swing_alt)
	g.attack_pose_hold=false
	g.attack_linger_frames_left=0
	var release:=Cut.release_time(weapon)
	var phase:float=(float(frame)+.31)/14.
	if g.cut==Cut.THRUST:
		g.swing=release*(1.-(phase-.285)/.715)
	elif phase<.705:
		# Invert the smoothstep in the earlier release portion by bisection.
		var low:=0.;var high:=.36
		for i in 20:
			var mid:=(low+high)*.5
			if lerpf(.286,.705,smoothstep(0.,.36,mid))<phase:low=mid
			else:high=mid
		g.swing=release*(1.-(low+high)*.5)
	else:
		var low:=.36;var high:=1.
		for i in 20:
			var mid:=(low+high)*.5
			if lerpf(.705,.999,smoothstep(.36,1.,mid))<phase:low=mid
			else:high=mid
		g.swing=release*(1.-(low+high)*.5)
	g.enemies.clear()
	# Mixed native enemy atlases, both overlapping and entirely outside the
	# physically registered ribbon. Vary placement to exercise edge pixels.
	for i in 12:
		var d=g.Devil.new()
		g._configure_enemy(d,["penitent","small_demon","drake","skeleton"][i%4])
		d.hp=10.;d.max_hp=10.;d.mode="idle";d.last_hit=-1
		d.pos=g.player+Vector2.from_angle((float(i)/12.)*TAU+heading*TAU/8.)*(32.+float(i%3)*26.)
		g.enemies.append(d)
	scene.sword_motion_id=-1
	scene.sword_motion=null
	clear_contacts()
	scene.trace_headless()
func stats(values:Array[float])->Dictionary:
	var sorted:=values.duplicate();sorted.sort()
	var total:=0.
	for n in sorted:total+=n
	return {"mean_ms":total/sorted.size(),"p50_ms":sorted[sorted.size()/2],"p95_ms":sorted[floori(sorted.size()*.95)],"max_ms":sorted[-1]}
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	await process_frame
	g=current_scene.active
	g.set_process(false);g.set_physics_process(false)
	g.exploration=true;g.phase=g.Phase.FIGHT;g.mouse_in_window=false
	g.hp=100;g.dodge=0.;g.settings.godmode=false
	scene=g.painting
	scene.contact_margin_enabled=false
	var legacy:Array[float]=[]
	var production:Array[float]=[]
	var contact_count:=0
	for weapon in ["sword","spear","halberd","torch"]:
		for heading in 8:
			for left in [false,true]:
				for frame in [4,7,9,12]:
					prepare(weapon,left,heading,frame,.65 if frame%2 else 0.)
					# Warm the mask and compare alternating order under identical
					# enemy pose, direction, motion interval and attack state.
					var expected:=legacy_trace()
					contact_count+=expected[0].size()
					for rep in 2:
						var actual:Array
						if rep==0:
							var legacy_start:=Time.get_ticks_usec()
							expected=legacy_trace()
							legacy.append(float(Time.get_ticks_usec()-legacy_start)/1000.)
						clear_contacts()
						var t:=Time.get_ticks_usec()
						scene._trace_trail()
						production.append(float(Time.get_ticks_usec()-t)/1000.)
						actual=result()
						if rep==1:
							var legacy_after_start:=Time.get_ticks_usec()
							expected=legacy_trace()
							legacy.append(float(Time.get_ticks_usec()-legacy_after_start)/1000.)
						check(actual==expected,"Exact legacy contact/zone/inner/torch-rank/point parity: %s %d %s %d"%[weapon,heading,left,frame])
	check(contact_count>100,"Parity profile contains many actual registered hits")
	print("Legacy rectangle ms: ",stats(legacy),"; production ms: ",stats(production),"; contacts=",contact_count)
	print("Player trace profile: %d checks, failures %d"%[checks,failures])
	quit(failures)