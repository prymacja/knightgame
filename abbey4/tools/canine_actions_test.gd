extends SceneTree
# Test the installed pose bank through the detached, playable Studio entry
# point. Compare every authored new pose's native masks and real rig crop,
# including the fixed old pivot and the corresponding canonical 3D tiles.
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const DATA=preload("res://art/enemy_shadow_voxels.res")
const ACTIONS=["Bow","Play","StalkLeft","StalkRight","Leap"]
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
	else:print("PASS ",what)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var models:Dictionary=DATA.get_meta("models")
	var tex:Image=DATA.get_meta("texture").get_image()
	for family:String in ["wolf","dog"]:
		var rig:=Rig.new()
		rig.select_entity(family)
		var spans:Dictionary=rig.atlas.get_meta("clips")
		var base:Dictionary=models[family]
		var extension:Dictionary=models[family+"_actions"]
		check(base.bounds.size()==44 and extension.bounds.size()==56,"Original "+family+" shadow indices and 56 new body poses retained")
		var unique_tiles:Dictionary={}
		for f in extension.bounds.size():
			var index:int=extension.first+f
			var rect:=Rect2i(Vector2i(index%16,index/16)*48,Vector2i(48,48))
			unique_tiles[hash(tex.get_region(rect).get_data())]=true
		check(unique_tiles.size()>=30,"Distinct 3D fur/neck/tail/flight geometry, not an idle shadow reused")
		var all_clips:=true
		for clip:String in ACTIONS:
			var span:Vector2i=spans[clip]
			var family_keys:Dictionary={}
			for h:int in 8:
				var animated:Dictionary={}
				for f:int in span.y:
					rig.render(clip,f,h)
					var native:Image=rig.fine_pixels()
					var k:=hash(native.get_data())
					animated[k]=true
					family_keys[k]=true
					var region:Rect2i=rig.atlas.get_meta("cells")[(span.x+f)*8+h]
					# Default palette is a no-op, Studio and live art are
					# therefore identical if all frames share one pivot.
					all_clips=all_clips and native.get_data()==rig.sheet.get_region(region).get_data() and rig.anchor==Vector2(32,40)
				if clip!="Bow":all_clips=all_clips and animated.size()>=3
			all_clips=all_clips and family_keys.size()>=8
		check(all_clips,family+" all 448 additional native frames, real Studio crop and 2D ground pivot; movement not repeated stills")
		var exact_landing:=true
		for h:int in 8:
			rig.render("Idle",0,h)
			var standing:PackedByteArray=rig.fine_pixels().get_data()
			for f:int in [0,11]:
				rig.render("Leap",f,h)
				exact_landing=exact_landing and rig.fine_pixels().get_data()==standing
		check(exact_landing,family+" Leap starts/lands at exact planted idle pose in all eight headings")
		# Bow's upward tail and lowered chest; Leap's feet genuinely lift
		# above the floor height. Orthographic appearance is independent
		# from the separate ground shadow of the actor.
		var bow_box:Array=extension.bounds[0]
		var jump_peak:Array=extension.bounds[44+6]
		var jump_start:Array=extension.bounds[44]
		check(float(bow_box[5])>float(base.bounds[0][5]) and float(jump_peak[2])>=float(jump_start[2])+8.,family+" standing tail, airborne body height")
		var area:=Area.new()
		area.configure_preview(rig,family,{})
		root.add_child(area)
		await process_frame
		area.size=Vector2(1280,720)
		area.set_physics_process(false)
		var labels:Array=[]
		for button:Button in area.test_return_buttons:labels.append(button.text)
		check(["Bow","Play","Stalk L","Stalk R","Leap"].all(func(label):return labels.has(label)),family+" actual action buttons available")
		for clip:String in ACTIONS:
			area.request_enemy_action(clip)
			for tick:int in 12:
				area.advance_preview(1./60.,Vector2.RIGHT,false,false)
			check(area.pose_clip==clip and area.pose_frame>0,family+" "+clip+" playable action advances")
			for tick:int in 100:area.advance_preview(1./60.,Vector2.ZERO,false,false)
			check(area.enemy_action.is_empty(),family+" "+clip+" returns to ordinary controls")
		if graphical:
			root.warp_mouse(Vector2(40,100))
			await process_frame
			for clip:String in ACTIONS:
				for h:int in 8:
					area.player=area.TEST_EXTENT*Vector2(.5,.60)
					area.pose_clip=clip
					area.pose_frame=3 if clip=="Play" else int(spans[clip].y)/2
					area.facing=Vector2.from_angle(h*TAU/8.)
					area.queue_redraw()
					await process_frame
					await RenderingServer.frame_post_draw
					var capture:Image=root.get_texture().get_image()
					var foot:Vector2=area.player*area.size/area.TEST_EXTENT
					var pos:=Vector2i(foot)-Vector2i(128,176)
					check(capture.get_region(Rect2i(pos,Vector2i(256,256))).save_png(OS.get_temp_dir().path_join("canid-%s-%s-%d.png"%[family,clip,h]))==OK,"Actual detached Studio frame "+family+" "+clip+" "+str(h))
		area.queue_free()
		await process_frame
	print("Canine action audit: ",checks," checks, ",failures," failures")
	quit(failures)
