extends SceneTree
# Actual loaded dungeon, compared paired native pigment and material buffers.
const Art=preload("res://dungeon_prop_art.gd")
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

# Independent physical plane intersection and finite wall prism.
# The generated test avoids caps and archways for unequivocal witnesses.
func occluded(stage,foot:Vector2,point:Vector2)->bool:
	var eye:Vector2=stage.wall_eye()
	var delta:=point-eye
	var anchor:=foot-eye
	var denom:=anchor.dot(delta)
	if denom<=.00001:return false
	var limit:=minf(1.,anchor.length_squared()/denom)
	var inv:=Vector2(1./(delta.x if absf(delta.x)>.00001 else .00001),1./(delta.y if absf(delta.y)>.00001 else .00001))
	for wall:Rect2 in stage.walls:
		var a:Vector2=(wall.position-eye)*inv
		var b:Vector2=(wall.end-eye)*inv
		var lo:=a.min(b)
		var hi:=a.max(b)
		var t:=maxf(.125,maxf(lo.x,lo.y))
		# Conservatively include the fixed wall cap; a doorway dither cut
		# may reveal extra pixels but never hides the clear oracle pixels.
		if t<=minf(limit,minf(hi.x,hi.y)):return true
	return false

func valid_position(stage,pos:Vector2,radius:float)->bool:
	return Layout.inside_floor(stage.plan,pos) and stage._resolve(pos,radius).distance_to(pos)<1.
func opaque_offsets(texture:Texture2D,source:Rect2i,anchor:Vector2)->PackedVector2Array:
	var image:=texture.get_image()
	var result:=PackedVector2Array()
	for y in range(0,source.size.y,2):
		for x in range(0,source.size.x,2):
			if image.get_pixelv(source.position+Vector2i(x,y)).a>.9:
				result.append((Vector2(x,y)-anchor)*2.+Vector2.ONE)
	return result

func lintel_overlap(stage,point:Vector2)->bool:
	var eye:Vector2=stage.wall_eye()
	var delta:=point-eye
	var inv:=Vector2(1./(delta.x if absf(delta.x)>.00001 else .00001),1./(delta.y if absf(delta.y)>.00001 else .00001))
	for gap:Rect2 in stage.plan.arches:
		var a:Vector2=(gap.position-eye)*inv
		var b:Vector2=(gap.end-eye)*inv
		var lo:=a.min(b)
		var hi:=a.max(b)
		var t:=maxf(.125,maxf(lo.x,lo.y))
		if t<=minf(.5,minf(hi.x,hi.y)):return true
	return false

func counts(stage,foot:Vector2,offsets:PackedVector2Array)->Vector2i:
	var result:=Vector2i.ZERO
	if foot.distance_to(stage.player)>245. or foot.distance_to(stage.player)<50.:return result
	for offset:Vector2 in offsets:
		if lintel_overlap(stage,foot+offset):continue
		if occluded(stage,foot,foot+offset):result.x+=1
		else:result.y+=1
	return result

func enemy_witness(stage,d,offsets:PackedVector2Array)->Dictionary:
	# Find the exact kind of failure the playtest describes: the enemy's
	# feet are in an uninterrupted line, but projected head/wing pixels
	# overlap a nearer wall face at the camera.
	for wall:Rect2 in stage.walls:
		for corner:Vector2 in [wall.position,wall.end,Vector2(wall.position.x,wall.end.y),Vector2(wall.end.x,wall.position.y)]:
			var enemy_points:PackedVector2Array=[]
			var player_points:PackedVector2Array=[]
			for heading in 12:
				var axis:=Vector2.from_angle(heading*TAU/12.)
				for distance:float in [26.,42.,58.,78.]:
					var at:Vector2=(corner+axis*distance).snapped(Vector2(2,2))
					if valid_position(stage,at,d.radius):enemy_points.append(at)
				for distance:float in [54.,90.,130.,176.]:
					var at:Vector2=(corner+axis*distance).snapped(Vector2(2,2))
					if valid_position(stage,at,11.):player_points.append(at)
			for foot:Vector2 in enemy_points:
				for player:Vector2 in player_points:
					if foot.distance_to(player)<70. or foot.distance_to(player)>200.:continue
					stage.player=player
					if not stage.in_sight(foot):continue
					var c:=counts(stage,foot,offsets)
					if c.x>12 and c.y>20:return {"player":player,"foot":foot,"count":c}
	return {}

func brazier_witness(stage,prop:Dictionary,offsets:PackedVector2Array)->Dictionary:
	var foot:Vector2=prop.position
	# Look around the nearby wall ends from real reachable positions.
	for wall:Rect2 in stage.walls:
		for corner:Vector2 in [wall.position,wall.end,Vector2(wall.position.x,wall.end.y),Vector2(wall.end.x,wall.position.y)]:
			if foot.distance_to(corner)>260.:continue
			for angle in 48:
				var axis:=Vector2.from_angle(angle*TAU/48.)
				for distance:float in [36.,56.,76.,96.,116.,146.,176.]:
					var at:Vector2=(corner+axis*distance).snapped(Vector2(2,2))
					if not valid_position(stage,at,11.) or foot.distance_to(at)<50. or foot.distance_to(at)>245.:continue
					stage.player=at
					if stage.in_sight(foot):continue
					var c:=counts(stage,foot,offsets)
					if c.x>4 and c.y>6 and at.y<foot.y:return {"player":at,"foot":foot,"count":c}
	return {}

# Some seeds place every natural brazier far from corners. Move the
# actual registered solid/fixture, only in this isolated test floor, to
# a legal generated corner where this exact model meets the sightline.
func controlled_brazier_witness(stage,prop:Dictionary,offsets:PackedVector2Array)->Dictionary:
	for wall:Rect2 in stage.walls:
		for corner:Vector2 in [wall.position,wall.end,Vector2(wall.position.x,wall.end.y),Vector2(wall.end.x,wall.position.y)]:
			var feet:PackedVector2Array=[]
			var players:PackedVector2Array=[]
			for heading in 24:
				var axis:=Vector2.from_angle(heading*TAU/24.)
				for distance:float in [20.,28.,38.,48.,58.]:
					var at:Vector2=(corner+axis*distance).snapped(Vector2(2,2))
					if not valid_position(stage,at,15.):continue
					var candidate:=prop.duplicate()
					candidate.position=at
					var box:=Layout.prop_bounds(candidate)
					if stage.walls.any(func(w):return w.intersects(box)):continue
					if stage.plan.props.any(func(other):return other.id!=prop.id and Layout.prop_bounds(other).intersects(box)):continue
					feet.append(at)
				for distance:float in [34.,54.,74.,94.,124.,154.]:
					var at:Vector2=(corner+axis*distance).snapped(Vector2(2,2))
					if valid_position(stage,at,11.):players.append(at)
			for foot:Vector2 in feet:
				for player:Vector2 in players:
					if foot.distance_to(player)<50. or foot.distance_to(player)>230. or player.y>=foot.y:continue
					stage.player=player
					if stage.in_sight(foot):continue
					var c:=counts(stage,foot,offsets)
					if c.x>5 and c.y>8:return {"player":player,"foot":foot,"count":c}
	return {}

func native_buffers(stage)->Array[Image]:
	return [stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
func settle(stage)->void:
	stage._process(0.)
	stage.painting.queue_redraw()
	await frames(5)
func depth(stage,enabled:bool)->void:
	for shader:ShaderMaterial in [stage.painting.material,stage.painting.surfaces.material]:
		shader.set_shader_parameter("view_depth_test",enabled)
func capture(name:String)->void:
	if "--preview" in OS.get_cmdline_user_args():root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("wall-occlusion-"+name+".png"))

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://wall-occlusion-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	# The original fixture/topology oracle intentionally exercises a visited legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo._enter_floor(0)
	var due:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<due:await process_frame
	await frames()
	var stage=demo.stage
	stage.set_physics_process(false);stage.set_process(false)
	stage.settings.global_light=1.
	stage.inventory.body.left_arm="lantern"
	stage.inventory.set_condition("lantern",1.,false)
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage.clock=2.
	stage.enemies.clear()
	var d=stage.Devil.new()
	stage._configure_enemy(d,"penitent")
	d.mode="recover";d.timer=.28;d.strike=Vector2.UP
	stage.enemies.append(d)
	var p=stage.painting
	var info:Dictionary=p.turning_enemy_pose(d)
	var bank:Resource=p.TURNS[p.PENITENT]
	var span:Vector2i=bank.get_meta("clips")[info.clip]
	var stride:int=bank.get_meta("directions",8)
	var idx:=(span.x+clampi(floori(info.phase*span.y),0,span.y-1))*stride+posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)*stride/8
	var source:Rect2i=bank.get_meta("cells")[idx]
	var anchor:Vector2=bank.get_meta("anchors")[idx]
	var offsets:=opaque_offsets(p.PENITENT,source,anchor)
	var witness:=enemy_witness(stage,d,offsets)
	check(not witness.is_empty(),"Generated real floor contains a visible-foot, wall-overlapping Leaping Demon witness")
	if witness.is_empty():quit(failures+1);return
	print("Enemy witness ",witness)
	stage.player=witness.player
	d.pos=witness.foot
	await settle(stage)
	check(stage.in_sight(d.pos) and p.view_clip_enabled,"Normal sightline remains open; both native draw buffers use per-pixel depth")
	if DisplayServer.get_name()!="headless":
		# Disable only the depth test, keeping real old actor tint and
		# the very same clocks, native positions and render geometry.
		depth(stage,false);await frames(3)
		var before:=native_buffers(stage)
		if "--preview" in OS.get_cmdline_user_args():before[1].save_png(OS.get_temp_dir().path_join("wall-mat-before.png"))
		capture("enemy-before")
		depth(stage,true);await frames(3)
		var after:=native_buffers(stage)
		if "--preview" in OS.get_cmdline_user_args():after[1].save_png(OS.get_temp_dir().path_join("wall-mat-after.png"))
		capture("enemy-after")
		var erased:=0
		var retained:=0
		var restored:=0
		var outside_changes:=0
		var brazier_codes:Array[int]=[]
		for prop:Dictionary in stage.plan.props:
			if prop.kind=="brazier":brazier_codes.append(20+int(stage.prop_slots[prop.id])%24)
		for y in before[1].get_height():
			for x in before[1].get_width():
				var cell:=Vector2i(x,y)
				var a:Color=before[1].get_pixelv(cell)
				var b:Color=after[1].get_pixelv(cell)
				var actor:=a.b>=.59 and a.b<=.61
				if actor:
					if b.b>=.59 and b.b<=.61:retained+=1
					else:
						erased+=1
						if b.b>.93 or absf(b.b-.18)<.01:restored+=1
				elif a!=b and roundi(a.b*255.) not in brazier_codes:outside_changes+=1
		check(erased>=12 and retained>=20 and restored==erased,"Actual GPU restores masonry over only the occluded actor pixels, preserving the visible remainder (%d clipped, %d retained)"%[erased,retained])
		print("Restored ",restored," outside changes ",outside_changes)
		check(outside_changes==0,"Unrelated native material texels remain byte-exact")
		var unrelated_pigment:=0
		for y in before[0].get_height():
			for x in before[0].get_width():
				var at:=Vector2i(x,y)
				if before[1].get_pixelv(at)==after[1].get_pixelv(at) and before[0].get_pixelv(at)!=after[0].get_pixelv(at):unrelated_pigment+=1
		check(unrelated_pigment<16,"Native pigment clipping remains paired to material ownership (%d edge-only residuals)"%unrelated_pigment)
	stage.enemies.clear()
	var brazier:Dictionary={}
	for prop:Dictionary in stage.plan.props:
		if prop.kind=="brazier":brazier=prop;break
	check(not brazier.is_empty(),"Generated floor has a physical brazier")
	if not brazier.is_empty():
		var entry:Dictionary=stage.prop_visual(brazier)
		var region:=Rect2i(Art.cell(entry))
		var rect:=Art.dest(entry)
		var b_offsets:=opaque_offsets(Art.atlas_texture(entry),region,(Vector2(brazier.position)-rect.position)*.5)
		var bw:=brazier_witness(stage,brazier,b_offsets)
		if bw.is_empty():
			bw=controlled_brazier_witness(stage,brazier,b_offsets)
			if not bw.is_empty():
				var delta:Vector2=Vector2(bw.foot)-Vector2(brazier.position)
				brazier.position=bw.foot
				for fixture:Dictionary in stage.plan.fixtures:
					if fixture.id==brazier.fixture_id:
						fixture.sill=Vector2(fixture.sill)+delta
						fixture.position=Vector2(fixture.position)+delta
						stage.floor_state.lit_fixtures[fixture.id]=true
				stage._register_obstacles()
				stage._sync_prop_shadows()
				stage._sync_fixtures()
		check(not bw.is_empty(),"Real generated floor admits the actual brazier in a legal partially visible corner")
		if not bw.is_empty():
			print("Brazier witness ",bw," prop slot ",stage.prop_slots[brazier.id])
			stage.player=bw.player
			await settle(stage)
			check(not stage.in_sight(brazier.position),"Brazier's centre is hidden, the ironwork and flame are submitted for individual depth")
			if DisplayServer.get_name()!="headless":
				var slot:int=stage.prop_slots[brazier.id]
				var code:=20+slot%24
				depth(stage,false);await frames(3)
				var whole:=native_buffers(stage)
				if "--preview" in OS.get_cmdline_user_args():whole[1].save_png(OS.get_temp_dir().path_join("brazier-mat-before.png"))
				capture("brazier-unclipped")
				depth(stage,true);await frames(3)
				var visible:=native_buffers(stage)
				if "--preview" in OS.get_cmdline_user_args():visible[1].save_png(OS.get_temp_dir().path_join("brazier-mat-after.png"))
				capture("brazier-partial")
				var count:=0
				var full:=0
				for y in visible[1].get_height():
					for x in visible[1].get_width():
						if roundi(whole[1].get_pixel(x,y).b*255.)==code:full+=1
						if roundi(visible[1].get_pixel(x,y).b*255.)==code:count+=1
				check(count>4 and count<full,"Actual GPU shows partial brazier instead of disappearing or showing through wall (%d/%d texels)"%[count,full])
	print("Projected actor occlusion audit: ",checks," checks, failures ",failures)
	quit(failures)
