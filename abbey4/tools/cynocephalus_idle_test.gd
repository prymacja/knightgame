extends SceneTree
const Dog=preload("res://cynocephalus_art.gd")
const Rig=preload("res://wardrobe.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
class PoseFixture extends RefCounted:
	var bandit_data:Dictionary={}
	var bandit_rig
	var bandit_body
	var mode:="idle"
	var hp:=100.
	var stride:=0.
	var idle_action_clip:=""
	var idle_action_phase:=0.
	var idle_action_heading:=Vector2.DOWN

func _initialize()->void:run.call_deferred()
func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",description)

func coverage(art:Image,mat:Image)->bool:
	var bounds:=art.get_used_rect().merge(mat.get_used_rect())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if art.get_pixel(x,y).a!=mat.get_pixel(x,y).a:return false
	return bounds.has_area()

func connected(img:Image)->bool:
	var box:=img.get_used_rect()
	var cells:Dictionary={}
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if img.get_pixel(x,y).a>.5:cells[Vector2i(x,y)]=true
	if cells.is_empty():return false
	var queue:Array=[cells.keys()[0]]
	var seen:Dictionary={queue[0]:true}
	var i:=0
	while i<queue.size():
		var p:Vector2i=queue[i];i+=1
		for dx in range(-1,2):
			for dy in range(-1,2):
				var q:=p+Vector2i(dx,dy)
				if cells.has(q) and not seen.has(q):
					seen[q]=true
					queue.append(q)
	return seen.size()==cells.size()

func native_head(heading:int,clip:="",frame:=0)->Array:
	var ink:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var mat:=ink.duplicate()
	Dog.paint(ink,mat,Vector2i(16,16),Vector2.ZERO,Vector2.from_angle(heading*TAU/8.),false,clip,frame)
	return [ink,mat]

func count_color(img:Image,color:Color)->int:
	var count:=0
	var box:=img.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if img.get_pixel(x,y).is_equal_approx(color):count+=1
	return count

func body_identical_outside_head(a:Image,b:Image,center:Vector2i)->bool:
	var box:=a.get_used_rect().merge(b.get_used_rect())
	var head:=Rect2i(center-Vector2i(9,8),Vector2i(19,17))
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var q:=Vector2i(x,y)
			if not head.has_point(q) and a.get_pixelv(q)!=b.get_pixelv(q):return false
	return true

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual rendered "+name)

func run()->void:
	var sheet:=Image.create_empty(8*30,20*26,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("38362b"))
	for h in range(8):
		var base:Array=native_head(h)
		for action:String in Dog.IDLE_CLIPS:
			var frames:Dictionary={}
			for f in Dog.IDLE_CLIPS[action]:
				var pose:Array=native_head(h,action,f)
				var ink:Image=pose[0]
				var mat:Image=pose[1]
				check(coverage(ink,mat) and connected(ink),"Connected material head %s %d/%d"%[action,h,f])
				frames[hash(ink.get_data())]=true
				if f in [0,Dog.IDLE_CLIPS[action]-1]:check(ink.get_data()==base[0].get_data() and mat.get_data()==base[1].get_data(),"Exact ordinary head at finite endpoint %s %d/%d"%[action,h,f])
				var row:int=f+(0 if action=="IdleYawn" else Dog.IDLE_CLIPS.IdleYawn)
				sheet.blit_rect_mask(ink,ink,Rect2i(1,3,30,26),Vector2i(h*30,row*26))
			check(frames.size()>=2,"Distinct animated heads across %s %d"%[action,h])
		for f in Dog.IDLE_CLIPS.IdleShake:
			var shake:Array=native_head(h,"IdleShake",f)
			var shift:int=Dog.SHAKE_TURNS[f]
			var localized:=absi(shift)<=1
			# Rows y>=15 (relative mouth/neck >= -1) do not move;
			# ears, brow and eyes alone follow a one-native-pixel roll.
			for y in range(32):
				for x in range(32):
					var source_x:=x-(shift if y<15 else 0)
					if source_x<0 or source_x>=32:continue
					var a:Color=shake[0].get_pixel(x,y)
					var b:Color=base[0].get_pixel(source_x,y)
					# Fixed screen lighting can change a fur shade, but the
					# native coverage and registered material remain exact.
					localized=localized and a.a==b.a and shake[1].get_pixel(x,y)==base[1].get_pixel(source_x,y)
			check(localized,"Shake is localized upper-skull motion, no compass turn %d/%d"%[h,f])
		var wide:Image=native_head(h,"IdleYawn",5)[0]
		var teeth:=count_color(wide,Dog.FANG)
		if h in [0,1,2,3,4]:check(teeth>count_color(base[0],Dog.FANG) and count_color(wide,Dog.MOUTH)>2 and count_color(wide,Dog.TONGUE)>0,"Open jaw exposes ivory teeth and recessed oral cavity %d"%h)
		elif h==6:check(teeth==0 and count_color(wide,Dog.EYE)==0,"Pure rear skull occludes the mouth and eyes")
	check(sheet.save_png(OS.get_temp_dir().path_join("cynocephalus-idle-heads.png"))==OK,"Native eight-direction head-only atlas")
	check(Dog.idle_pose_key("IdleYawn",4)==Dog.idle_pose_key("IdleYawn",7) and Dog.idle_pose_key("IdleYawn",0).is_empty() and Dog.idle_pose_key("IdleShake",7).is_empty(),"Repeated held and neutral plates reuse bounded head cache identities")
	var body:=Rig.new()
	body.look.merge({"cynocephalus":true,"tunic":true,"hood":"","head":"","coif_layer":"","chest":"","right_arm":"","left_arm":""},true)
	var body_sheet:=Image.create_empty(8*48,20*52,false,Image.FORMAT_RGBA8)
	body_sheet.fill(Color("38362b"))
	for outfit in [{"right_arm":"","left_arm":"","chest":""},{"right_arm":"sword","left_arm":"shield","chest":"chestplate"},{"right_arm":"shield","left_arm":"sword","chest":"chestplate"}]:
		body.look.merge(outfit,true)
		for h in range(8):
			body.render("Idle",0,h)
			var baseline:Image=body.pixels.duplicate()
			var base_mat:Image=body.relief.duplicate()
			var center:=body.origin+Vector2i(Vector2(body.j.neck).round())
			if body.mirror:center.x=body.pixels.get_width()-1-center.x
			var foot:=baseline.get_used_rect().end.y
			for action:String in Dog.IDLE_CLIPS:
				for f in Dog.IDLE_CLIPS[action]:
					body.render(action,f,h)
					check(body.j.clip=="Idle" and body.pixels.get_used_rect().end.y==foot and coverage(body.pixels,body.relief) and body_identical_outside_head(baseline,body.pixels,center) and body_identical_outside_head(base_mat,body.relief,center),"Only solved head changes %s %s %d/%d"%[str(outfit.right_arm),action,h,f])
					if f in [0,Dog.IDLE_CLIPS[action]-1]:check(body.pixels.get_data()==baseline.get_data() and body.relief.get_data()==base_mat.get_data(),"Registered body endpoint remains ordinary Idle")
					if outfit.right_arm=="sword":
						var row:int=f+(0 if action=="IdleYawn" else Dog.IDLE_CLIPS.IdleYawn)
						body_sheet.blit_rect_mask(body.pixels,body.pixels,Rect2i(Rig.ANCHOR-Vector2i(24,46),Vector2i(48,52)),Vector2i(h*48,row*52))
			body.look.merge({"head":"helmet","hood":"hood_up","coif_layer":"coif"},true)
			body.render("IdleYawn",5,h)
			var malformed:=body.pixels.get_data()
			body.look.merge({"head":"","hood":"","coif_layer":""},true)
			body.render("IdleYawn",5,h)
			check(body.pixels.get_data()==malformed,"Incompatible hats still cannot obscure the canine head")
	check(body_sheet.save_png(OS.get_temp_dir().path_join("cynocephalus-idle-armed.png"))==OK,"Native armed yawn and shake turnaround")
	# In near-side western profiles, the left-hand shield (and the
	# reflected right-hand/eastern equivalent) is in front of the jaw.
	# No newly opened canine mouth pixel may erase an already visible
	# shield face, regardless of the native shield material/shape.
	var shield_proof:=Image.create_empty(8*48,12*52,false,Image.FORMAT_RGBA8)
	shield_proof.fill(Color("38362b"))
	for reflected:bool in [false,true]:
		for shield:String in Rig.SHIELDS:
			body.look.right_arm=shield if reflected else "sword"
			body.look.left_arm="sword" if reflected else shield
			body.look.chest=""
			for h:int in ([0,1,2] if reflected else [2,3,4]):
				body.render("Idle",0,h)
				var face:Dictionary=body.shield_face_pixels.duplicate()
				var idle:Image=body.pixels.duplicate()
				var idle_mat:Image=body.relief.duplicate()
				for f in Dog.IDLE_CLIPS.IdleYawn:
					body.render("IdleYawn",f,h)
					var preserved:=not face.is_empty()
					for raw:Vector2i in face:
						var screen:=Vector2i(body.pixels.get_width()-1-raw.x,raw.y) if body.mirror else raw
						preserved=preserved and body.shield_face_pixels.has(raw) and body.pixels.get_pixelv(screen)==idle.get_pixelv(screen) and body.relief.get_pixelv(screen)==idle_mat.get_pixelv(screen)
					check(preserved,"Foreground shield remains above yawn: %s %s %d/%d"%[str(reflected),shield,h,f])
					if shield=="shield":
						shield_proof.blit_rect_mask(body.pixels,body.pixels,Rect2i(Rig.ANCHOR-Vector2i(24,46),Vector2i(48,52)),Vector2i(h*48,f*52))
	check(shield_proof.save_png(OS.get_temp_dir().path_join("cynocephalus-yawn-shield-layer.png"))==OK,"Actual foreground shield native poses")
	body.look.cynocephalus=false
	body.render("Idle",0,2)
	var human:=body.pixels.get_data()
	body.render("IdleYawn",5,2)
	check(body.pixels.get_data()==human,"Human appearance remains ordinary Idle if an unsupported action is requested")
	var dummy:=PoseFixture.new()
	dummy.bandit_data=Bandits.roll(42,1)
	dummy.bandit_data.look.cynocephalus=true
	dummy.bandit_data.look.right_arm=""
	dummy.bandit_data.look.left_arm=""
	dummy.idle_action_clip="IdleYawn"
	dummy.idle_action_phase=.46
	dummy.idle_action_heading=Vector2.DOWN
	var pose:=Bandits.pose(dummy,0.)
	check(pose.clip=="IdleYawn" and pose.frame==5 and pose.heading==2,"Live Bandits pose dispatch samples the exact shared idle action frame and heading")
	var visible=Bandits.render(dummy,0.)
	var mask=Bandits.render(dummy,0.,true)
	check(visible.cyn_idle_clip=="IdleYawn" and visible.cyn_idle_frame==5 and mask.cyn_idle_clip=="IdleYawn" and mask.cyn_idle_frame==5 and visible.pixels.get_data()==mask.pixels.get_data(),"Visible and ordinary body-only bandit rigs share the action")
	dummy.mode="walk"
	check(Bandits.pose(dummy,0.).clip=="Walk","Movement interrupts a stale canine idle action")
	dummy.mode="idle"
	dummy.bandit_data.look.cynocephalus=false
	check(Bandits.pose(dummy,0.).clip=="Idle","Ordinary bandits never use canine motions")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	check(not studio.motion_values.has("IdleYawn") and not studio.motion_values.has("IdleShake"),"Human Studio has no dog-only motions")
	studio._set_body_type("cynocephalus")
	studio.playing=false
	studio.turning=false
	for action:String in Dog.IDLE_CLIPS:
		var index:int=studio.motion_values.find(action)
		check(index>=0 and studio.motion_picker.get_item_text(index)==Dog.idle_label(action),"Actual Studio labelled action "+action)
		studio.motion_picker.select(index);studio.motion_picker.item_selected.emit(index)
		for h in [0,2,4,5,6]:
			studio.heading=h
			studio.direction.select(h)
			studio.clock=5. if action=="IdleYawn" else 2.
			studio._process(0.)
			check(studio.frame_label.text.contains(Dog.idle_label(action)),"Actual Studio frame label uses spaced motion name")
			await capture("cynocephalus-%s-studio-%d.png"%[action,h])
	var actual_look:Dictionary=studio.model.look.duplicate(true)
	studio.model.look.right_arm="shield"
	studio.model.look.left_arm="sword"
	studio._refresh_wardrobe_controls()
	var yawn_index:int=studio.motion_values.find("IdleYawn")
	studio.motion_picker.select(yawn_index)
	studio.motion_picker.item_selected.emit(yawn_index)
	studio.heading=0
	studio.direction.select(0)
	studio.clock=5.
	studio._process(0.)
	await capture("cynocephalus-IdleYawn-mirrored-east.png")
	studio.model.look=actual_look
	studio._refresh_wardrobe_controls()
	var area:=Area.new()
	area.configure_preview(studio.model,"cynocephalus",{})
	root.add_child(area)
	await process_frame
	area.set_physics_process(false)
	for action:String in Dog.IDLE_CLIPS:
		var button:Button=null
		for candidate:Button in area.test_return_buttons:
			if candidate.text==Dog.idle_label(action):button=candidate
		check(button!=null,"Actual Test button "+action)
		if button!=null:button.pressed.emit()
		area.aim_valid=false
		area.facing=Vector2.LEFT if action=="IdleYawn" else Vector2.DOWN
		area.advance_preview(5.1/Dog.idle_fps(action),Vector2.ZERO,false,false)
		check(area.pose_clip==action and area.pose_frame==5,"Finite Test playback reaches authored frame "+action)
		await capture("cynocephalus-%s-test.png"%action)
		area.advance_preview(float(Dog.IDLE_CLIPS[action])/Dog.idle_fps(action),Vector2.ZERO,false,false)
		area.advance_preview(.01,Vector2.ZERO,false,false)
		check(area.pose_clip=="Idle" and area.posed_rest.is_empty(),"Test action naturally returns to Idle "+action)
		if button!=null:button.pressed.emit()
		area.advance_preview(.1,Vector2.RIGHT,false,false)
		check(area.pose_clip=="Walk" and area.posed_rest.is_empty(),"Movement immediately interrupts action "+action)
	area.queue_free()
	await process_frame
	studio._set_body_type("male")
	check(not studio.motion_values.has("IdleYawn") and not studio.motion_values.has("IdleShake"),"Returning to human clears canine actions")
	studio.queue_free()
	await process_frame
	print("Cynocephalus idle audit: ",checks," checks, ",failures," failures")
	quit(failures)
