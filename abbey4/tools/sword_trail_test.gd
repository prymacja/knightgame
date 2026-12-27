extends SceneTree

# Audit full-blade contact support, true animation endpoints, recovery, both
# zones through the live enemy-mask consumer, and non-sword compatibility.
const Rig=preload("res://wardrobe.gd")
var failures:=0
func check(ok:bool,message:String) -> void:
	if not ok:
		failures+=1
		if failures<25: push_error(message)

func _initialize() -> void:
	run.call_deferred()

func actual_pixel(r:Rig,v:Vector2) -> Vector2i:
	var p:=Vector2i(v.round())
	if r.mirror: p.x=-p.x-1
	return r.ANCHOR+p

func run() -> void:
	var r:=Rig.new()
	var pose_count:=0
	var body_count:=0
	var tip_count:=0
	var endpoint_count:=0
	var claw_cases:=0
	var retired_pixels:=0
	check(r.sword_claw_width(0.)==0. and r.sword_claw_width(.15)<.3 and r.sword_claw_width(.72)==1.,"Claw profile has no pointed tail or flat leading edge")
	# The same local ink pixels can only erode as their motion gets older.
	# Check both the narrow tip and inner wash, including the solid new edge.
	var age_bands:=[0,50,100,150,196,255]
	var retained:=PackedInt32Array([0,0,0,0,0,0])
	var samples:=0
	for y in range(20,84):
		for x in range(26,98):
			for radial in [85,180,244]:
				var earlier:=false
				for k in age_bands.size():
					var kept:=r.sword_tatter_keeps(Vector2i(x,y),age_bands[k],radial)
					check(not earlier or kept,"Ink reappeared on an older grain cell")
					if kept: retained[k]+=1
					earlier=kept
				samples+=1
	check(retained[0]<retained[1] and retained[1]<retained[2] and retained[2]<retained[3] and retained[3]<retained[4] and retained[4]==samples and retained[5]==samples,"Tail erosion is not progressive or leading edge isn't solid")
	check(retained[0]<samples*.34 and retained[2]<samples*.52 and retained[3]<samples*.83,"Tail is not sufficiently heavily tattered")
	print("Ink retention by increasing freshness: ",retained," / ",samples)
	var sheet:=Image.create_empty(8*100,3*100,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("27241f"))
	var recovery:=Image.create_empty(11*100,3*100,false,Image.FORMAT_RGBA8)
	recovery.fill(Color("27241f"))
	for reflected in [false,true]:
		r.look.right_arm="shield" if reflected else "sword"
		r.look.left_arm="sword" if reflected else "shield"
		for heading in 8:
			for clip in r.CLIPS:
				if r.CLIPS[clip]!=14: continue
				var previous:=0
				for frame in 14:
					r.render(clip,frame,heading,.12)
					var mask:Image=r.spark
					var ink:Image=r.sweep_pigments
					if r.j.clip=="Jab":
						check(not r.split_sword_sweep and ink.get_data()==mask.get_data(),"Thrust geometry/appearance changed")
						continue
					check(r.split_sword_sweep,"Sword split unavailable")
					check(mask.get_used_rect()==ink.get_used_rect(),"Visual boundary diverged from contact mask")
					var box:=mask.get_used_rect()
					var body:=0
					var tip:=0
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var hit:=mask.get_pixel(x,y).a>.13
							var c:=ink.get_pixel(x,y)
							var z:=r.sword_zone_at(Vector2i(x,y))
							check((c.a>.13)==hit and (z!=r.SwordZone.NONE)==hit,"Visible/actual contact mismatch")
							if not hit: continue
							check(c.a>.82,"Contact pixel visually too faint")
							if z==r.SwordZone.BODY: body+=1
							elif z==r.SwordZone.TIP: tip+=1
							else: check(false,"Unknown sword zone")
					check((body>0 and tip>0) if frame>=4 else (body+tip==0),"Missing body or tip hurtbox")
					if frame>=4 and frame<=9:
						var t:=float(frame-3)/6.
						var segment:=r.sword_segment(t)
						var root:Vector2=r.strike_grip+r.strike_grip.direction_to(r.strike_tip)*3.
						check(root.distance_to(segment[0])<.001 and r.strike_tip.distance_to(segment[1])<.001,"Trace endpoints detached from actual blade pose")
						for k in 21:
							var u:=float(k)/20.
							var point:=actual_pixel(r,root.lerp(r.strike_tip,u))
							check(r.sword_zone_at(point)!=r.SwordZone.NONE,"Sword steel missing contact")
							if u<.6: check(r.sword_zone_at(point)==r.SwordZone.BODY,"Body steel classified as tip")
							var fresh_color:=ink.get_pixelv(point)
							check(fresh_color.a==1. and fresh_color.to_html(false) in ["f4e8cc","fff5dd"],"The current front edge is not uniformly inked")
							endpoint_count+=1
					if frame==9:
						var motion:=r.sword_motion_regions(3,9)
						var full:=0
						for value:int in motion.get_data():
							if value>0: full+=1
						check(body+tip<full*.85,"Claw did not substantially taper the old blade")
						check(r.sword_zone_at(actual_pixel(r,r.sword_segment(0.)[1]))!=r.SwordZone.NONE,"Pointed beginning tip vanished")
						retired_pixels+=full-body-tip
						claw_cases+=1
					if frame>3 and frame<10:
						check(body+tip>=previous,"Active sweep lost previous contact pixels")
					elif frame>9:
						check(body+tip<=previous,"Recovery generated new contacts")
					previous=body+tip
					body_count+=body
					tip_count+=tip
					pose_count+=1
					if not reflected and heading==0 and clip in ["Across","Rise","FallCut"] and frame>=3:
						var row=["Across","Rise","FallCut"].find(clip)
						var area:=Rect2i(22,18,100,100)
						var at:=Vector2i((frame-3)*100,row*100)
						var fade:=maxf(.24,1.-smoothstep(.705,1.,(float(frame)+.5)/14.))
						var ghost:=ink.duplicate() as Image
						for y in range(box.position.y,box.end.y):
							for x in range(box.position.x,box.end.x):
								var c:=ghost.get_pixel(x,y)
								c.a*=fade
								ghost.set_pixel(x,y,c)
						recovery.blend_rect(ghost,area,at)
						recovery.blit_rect_mask(r.pixels,r.pixels,area,at)
			if not reflected:
				for row in 3:
					r.render(["Across","Rise","FallCut"][row],9,heading,.12)
					var area:=Rect2i(22,18,100,100)
					var at:=Vector2i(heading*100,row*100)
					sheet.blend_rect(r.sweep_pigments,area,at)
					sheet.blit_rect_mask(r.pixels,r.pixels,area,at)
	for item in ["torch","mace"]:
		r.look.right_arm=item
		r.look.left_arm="shield"
		for heading in 8:
			for clip in r.CLIPS:
				if r.CLIPS[clip]!=14: continue
				for f in [4,6,9,12]:
					r.render(clip,f,heading,.12)
					check(not r.split_sword_sweep and r.sweep_pigments.get_data()==r.spark.get_data(),"Other weapon trace changed")
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("sword-full-blade-headings.png"))
	recovery.resize(recovery.get_width()*2,recovery.get_height()*2,Image.INTERPOLATE_NEAREST)
	recovery.save_png(OS.get_temp_dir().path_join("sword-full-blade-motion.png"))
	print("Sword sweep: ",pose_count," poses; ",body_count," body and ",tip_count," tip contact pixels; ",endpoint_count," exact steel points; ",claw_cases," full claw shapes; ",retired_pixels," retired trailing pixels; failures ",failures)
	await game_contacts()
	quit(failures)

# Probe the production enemy-sprite intersection and damage consumer with
# one-pixel enemy silhouettes, two-pixel boundary probes and real game state.
func game_contacts() -> void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.player=Vector2(824,-850)
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.settings.slash_push=1.
	game.cut=0
	game.swing_duration=.495
	game.swing=.1824
	game.attack_pose_hold=true
	game.enemies.clear()
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm="shield"
	var scene=game.painting
	scene.contact_margin_enabled=false # exact original ink/zone retirement audit; separate margin audit tests widened contact
	scene.trace_headless()
	var r:Rig=scene.knight
	check(r.j.frame==9 and scene.tracing,"Actual game did not render held strike")
	var body_point:=Vector2i(-1,-1)
	var tip_point:=Vector2i(-1,-1)
	var outside:=Vector2i(-1,-1)
	var edge_pair:=Vector2i(-1,-1)
	var edge_step:=Vector2i.ZERO
	var box:=r.spark.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var p:=Vector2i(x,y)
			var z:=r.sword_zone_at(p)
			if z==r.SwordZone.BODY: body_point=p
			if z==r.SwordZone.TIP:
				tip_point=p
				for step in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
					if r.sword_zone_at(p+step)==r.SwordZone.NONE: outside=p+step
					if r.sword_zone_at(p+step)==r.SwordZone.BODY:
						edge_pair=p
						edge_step=step
	check(body_point.x>=0 and tip_point.x>=0 and outside.x>=0 and edge_pair.x>=0,"Unable to find test contact zones")
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	var forces:Dictionary={}
	for sample in [[body_point,r.SwordZone.BODY],[tip_point,r.SwordZone.TIP],[outside,r.SwordZone.NONE]]:
		var d=game.Devil.new()
		d.hp=3.
		d.pos=game.player+Vector2(40,0)
		game.enemies.assign([d])
		game.swing_id+=1
		game.inventory.set_condition("sword",1.,false)
		scene.enemy_poses.clear()
		scene.touched.clear()
		scene.inner_touched.clear()
		scene.sword_touched.clear()
		scene.sword_motion_id=game.swing_id
		scene.sword_motion_frame=9
		scene.sword_motion=null
		var corner:Vector2=scene.trace_top+Vector2(sample[0])*2.
		scene.enemy_poses[d]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
		scene._trace_trail()
		var hit:Vector2i=scene.sword_touched.get(d,Vector2i(-1,0))
		check(hit.y==sample[1],"Enemy-mask contact class does not match art")
		game._sweep()
		var expected:float=3.-(game.SWORD_BODY_DAMAGE if sample[1]==r.SwordZone.BODY else (game.SWORD_TIP_DAMAGE if sample[1]==r.SwordZone.TIP else 0.))
		check(is_equal_approx(d.hp,expected),"Wrong damage for sword zone")
		forces[sample[1]]=d.velocity.length()
		game._sweep()
		check(is_equal_approx(d.hp,expected),"A single swing hit twice")
	check(forces[r.SwordZone.TIP]>forces[r.SwordZone.BODY] and forces[r.SwordZone.BODY]>0. and forces[r.SwordZone.NONE]==0.,"Sword knockback zones not differentiated")
	# One target bridges both regions; body takes precedence exactly once.
	var d=game.Devil.new()
	d.pos=game.player+Vector2(40,0)
	game.enemies.assign([d])
	game.swing_id+=1
	game.inventory.set_condition("sword",1.,false)
	scene.enemy_poses.clear()
	scene.touched.clear()
	scene.sword_touched.clear()
	scene.sword_motion_id=game.swing_id
	scene.sword_motion_frame=9
	scene.sword_motion=null
	for point in [edge_pair,edge_pair+edge_step]:
		var corner:Vector2=scene.trace_top+Vector2(point)*2.
		scene.enemy_poses[d]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
		scene._trace_trail()
	check(scene.sword_touched.get(d,Vector2i(-1,0)).y==r.SwordZone.BODY,"Body did not win simultaneous pending tip contact")
	game._sweep()
	check(d.hp==2.,"Dual-zone overlapping hit did not produce one body wound")
	# A full-blade overlap behind a real wall still cannot apply damage.
	var blocked=game.Devil.new()
	blocked.pos=game.player+Vector2(40,0)
	game.enemies.assign([blocked])
	game.swing_id+=1
	game.inventory.set_condition("sword",1.,false)
	scene.touched.clear()
	scene.sword_touched.clear()
	scene.enemy_poses.clear()
	scene.sword_motion_id=game.swing_id
	scene.sword_motion_frame=9
	scene.sword_motion=null
	var corner:Vector2=scene.trace_top+Vector2(body_point)*2.
	scene.enemy_poses[blocked]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	scene._trace_trail()
	var saved_walls:Array=game.walls
	game.walls=[Rect2(game.player+Vector2(15,-10),Vector2(5,20))]
	game._sweep()
	check(blocked.hp==3. and blocked.velocity==Vector2.ZERO,"Full-blade contact leaked through wall")
	game.walls=saved_walls
	# The old base of the blade is no longer a lingering fan. When a
	# fast strike skips from frame 3 to 9, that newly travelled steel
	# still physically hits once, then cannot hurt a late entrant.
	var full_motion:=r.sword_motion_regions(3,9)
	var skipped:=Vector2i(-1,-1)
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var point:=Vector2i(x,y)
			if r.sword_zone_at(point)==r.SwordZone.NONE and roundi(full_motion.get_pixelv(point).r*3.)==r.SwordZone.BODY:
				skipped=point
	check(skipped.x>=0,"No tapered body pixel available for skipped-frame test")
	var moving=game.Devil.new()
	moving.pos=game.player+Vector2(40,0)
	game.enemies.assign([moving])
	game.swing_id+=1
	game.inventory.set_condition("sword",1.,false)
	scene.touched.clear()
	scene.sword_touched.clear()
	scene.enemy_poses.clear()
	var skipped_corner:Vector2=scene.trace_top+Vector2(skipped)*2.
	scene.enemy_poses[moving]=[Rect2(skipped_corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-skipped_corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	scene._trace_trail()
	game._sweep()
	check(moving.hp==2.,"Skipped-animation interval missed the full moving blade")
	var late=game.Devil.new()
	late.pos=moving.pos
	game.enemies.assign([late])
	scene.touched.clear()
	scene.sword_touched.clear()
	scene.sword_motion=null # exactly as the production physics tick consumes it
	scene.enemy_poses.clear()
	scene.enemy_poses[late]=[Rect2(skipped_corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-skipped_corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	scene._trace_trail()
	game._sweep()
	check(late.hp==3.,"Tapered-away blade remained an invisible hurtbox")
	game.enemies.clear()
	game.attack_pose_hold=false
	game.swing=.001
	scene.trace_headless()
	check(scene.tracing and float(game.light.get_shader_parameter("trail_alpha"))>=.24-.001,"Damaging sword trail disappeared during recovery")
	check(game.light.get_shader_parameter("trail_sheet")==scene.knight.sweep_texture,"Renderer not bound to native sword trail")
	game.inventory.body.right_arm="mace"
	scene.trace_headless()
	check(not scene.knight.split_sword_sweep and float(game.light.get_shader_parameter("trail_alpha"))<.24,"Mace trace changed")
	game.inventory.body.right_arm="torch"
	scene.trace_headless()
	check(not scene.knight.split_sword_sweep and float(game.light.get_shader_parameter("trail_alpha"))==0.,"Torch white slash returned")
	print("Live body/tip/outside knockback: ",forces,"; failures ",failures)
