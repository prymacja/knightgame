extends "res://tools/projected_actor_occlusion_test.gd"
# Exercise the exact dungeon pigment/material passes and their wall clipping.
const Spectral=preload("res://aetherial_art.gd")
func tags(frame:Image,code:int)->int:
	var count:=0
	var bytes:=frame.get_data()
	var stride:=4 if frame.get_format()==Image.FORMAT_RGBA8 else 3
	for i in range(2,bytes.size(),stride):
		if bytes[i]==code:count+=1
	return count
func pixel_changes(a:Image,b:Image)->int:
	var first:=a.get_data()
	var second:=b.get_data()
	var stride:=4 if a.get_format()==Image.FORMAT_RGBA8 else 3
	var count:=0
	for i in range(0,first.size(),stride):
		if first[i]!=second[i] or first[i+1]!=second[i+1] or first[i+2]!=second[i+2]:count+=1
	return count
func contour_audit(material:Image,lit:Image,code:int,white:bool)->bool:
	var n:=0
	for y in material.get_height():
		for x in material.get_width():
			if roundi(material.get_pixel(x,y).b*255.)!=code:continue
			n+=1
			var c:=lit.get_pixel(x,y)
			if white and minf(c.r,minf(c.g,c.b))<.99: return false
			if not white and maxf(c.r,maxf(c.g,c.b))>.01:return false
	return n>20
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://aetherial-renderer-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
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
	var witness:=enemy_witness(stage,d,opaque_offsets(p.PENITENT,source,anchor))
	check(not witness.is_empty(),"Selected actual wall-overlapping Leaping Demon witness")
	if witness.is_empty():quit(failures+1);return
	stage.player=witness.player;d.pos=witness.foot
	await settle(stage)
	var initial_pose:Array=p.enemy_poses[d].duplicate()
	if DisplayServer.get_name()!="headless":
		var baseline:=native_buffers(stage)
		var lit_baseline:Image=stage.lit.get_texture().get_image()
		stage.enemies.clear();await settle(stage)
		var background:=native_buffers(stage)
		stage.enemies.append(d)
		for state:int in [Spectral.State.LIGHT,Spectral.State.DARK]:
			d.aetherial=state;await settle(stage)
			var spectral:=native_buffers(stage)
			var code:=roundi(Spectral.material_tag(state)*255.)
			var light:=state==Spectral.State.LIGHT
			var clipped:=pixel_changes(spectral[0],background[0]) if light else tags(spectral[1],code)
			depth(stage,false);await frames(3)
			var exposed:=native_buffers(stage)
			var all:=pixel_changes(exposed[0],background[0]) if light else tags(exposed[1],code)
			depth(stage,true);await frames(3)
			check(clipped>20 and all>clipped,"Spectral pigment respects actual wall clipping (%d visible, %d hidden)"%[clipped,all-clipped])
			if light:
				check(spectral[1].get_data()==background[1].get_data() and tags(spectral[1],87)==0 and not p.aetherial_bound,"Light has visible translucent pigment but no opaque rim or replacement material")
			else:
				var lit:Image=stage.lit.get_texture().get_image()
				check(contour_audit(spectral[1],lit,code,false),"Dark retains literal pre-CRT black native contour")
			check(p.enemy_poses[d]==initial_pose,"Physical atlas pose and attack silhouette unchanged")
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("aetherial-demon-%d.png"%state))
		d.aetherial=Spectral.State.NORMAL;await settle(stage)
		var restored:=native_buffers(stage)
		check(baseline[0].get_data()==restored[0].get_data() and baseline[1].get_data()==restored[1].get_data(),"Restore normal atlas actor native pigment and material byte-for-byte")
		check(lit_baseline.get_data()==stage.lit.get_texture().get_image().get_data(),"Restore normal atlas actor lit buffer byte-for-byte")
		# Modular body uses the actual assembled Wardrobe pixels.
		stage.enemies.clear();await settle(stage)
		var bandit_ground:=native_buffers(stage)
		stage._configure_enemy(d,"bandit",11,1)
		d.pos=witness.player+Vector2(40,0);d.mode="idle"
		stage.enemies.append(d);await settle(stage)
		var bandit_before:=native_buffers(stage)
		d.aetherial=Spectral.State.LIGHT;await settle(stage)
		var bandit_light:=native_buffers(stage)
		check(pixel_changes(bandit_light[0],bandit_ground[0])>20 and bandit_light[1].get_data()==bandit_ground[1].get_data() and tags(bandit_light[1],87)==0,"Actual modular bandit retains translucent native pigment, no opaque rim")
		d.aetherial=Spectral.State.DARK;await settle(stage)
		check(tags(native_buffers(stage)[1],94)>20,"Actual modular bandit emits native black outline")
		d.aetherial=Spectral.State.NORMAL;await settle(stage)
		var bandit_after:=native_buffers(stage)
		check(bandit_before[0].get_data()==bandit_after[0].get_data() and bandit_before[1].get_data()==bandit_after[1].get_data(),"Restore normal assembled bandit exactly")
	else:
		d.aetherial=Spectral.State.LIGHT;await settle(stage)
		check(p.enemy_poses[d]==initial_pose,"Atlas state preserves physical pose")
	print("Aetherial renderer audit: ",checks," checks, ",failures," failures")
	quit(failures)
