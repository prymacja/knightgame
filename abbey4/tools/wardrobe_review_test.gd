extends SceneTree
# Opt-in review only: the production rig is never swapped outside this
# isolated test scene. Compare identical native pose, history and lighting.
const Current=preload("res://wardrobe.gd")
const Candidate=preload("res://wardrobe_review.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void: run.call_deferred()
func alpha_bytes(im:Image)->PackedByteArray:
	var src:=im.get_data()
	var dst:=PackedByteArray()
	dst.resize(src.size()/4)
	for i in dst.size(): dst[i]=src[i*4+3]
	return dst

func helmet_bias(rig)->float:
	var page=rig.sheets["bucket@ffffffff"]
	var cell:Array=page.frames[rig.key]
	var box:Rect2i=cell[0]
	var sums:=Vector2.ZERO
	var counts:=Vector2.ZERO
	for y in range(mini(3,box.size.y)):
		for x in box.size.x:
			var c:Color=page.ink.get_pixelv(box.position+Vector2i(x,y))
			if c.a<=0.:continue
			var screen:=box.size.x-1-x if rig.mirror else x
			if screen*2+1==box.size.x:continue
			var side:=int(screen*2>=box.size.x)
			sums[side]+=c.get_luminance()
			counts[side]+=1.
	return sums.x/maxf(1.,counts.x)-sums.y/maxf(1.,counts.y)

func render_sheet()->void:
	var old:=Current.new()
	var old_repeat:=Current.new()
	var alt:=Candidate.new()
	var samples:=[["Idle",0,false],["Idle",0,true],["Walk",3,false],["Guard",0,false],["Guard",2,true],["Across",7,false]]
	var crop:=Rect2i(36,38,72,68)
	var sheet:=Image.create_empty(crop.size.x*8,crop.size.y*samples.size()*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("373632"))
	var changed:=0
	var old_left:=0
	var candidate_left:=0
	var reflected_count:=0
	for row in samples.size():
		var entry:Array=samples[row]
		var clip:String=entry[0]
		var frame:int=entry[1]
		var swapped:bool=entry[2]
		var outfit:=Current.DEFAULT.duplicate(true)
		outfit.merge({"right_arm":"shield" if swapped else "sword","left_arm":"sword" if swapped else "shield","head":"helmet","chest":"chestplate","tunic":true,"surcoat":false},true)
		for rig in [old,old_repeat,alt]: rig.look=outfit.duplicate(true)
		for heading in 8:
			old.render(clip,frame,heading,0.)
			alt.render(clip,frame,heading,0.)
			old_repeat.render(clip,frame,heading,0.)
			var label:="%s %d hand %s heading %d" % [clip,frame,swapped,heading]
			check(old.pixels.get_data()==old_repeat.pixels.get_data() and old.relief.get_data()==old_repeat.relief.get_data(),"Production default unchanged: "+label)
			check(alpha_bytes(old.pixels)==alpha_bytes(alt.pixels),"Native silhouette preserved: "+label)
			check(old.detail.get_data()==alt.detail.get_data(),"Crest untouched: "+label)
			check(old.primary_arm_pose==alt.primary_arm_pose and old.shield_face_pixels==alt.shield_face_pixels,"Arm contact and shield precise placement unchanged: "+label)
			if old.j.cut: check(old.spark.get_data()==alt.spark.get_data() and old.sword_regions.get_data()==alt.sword_regions.get_data(),"Exact sword contact masks unchanged: "+label)
			if old.pixels.get_data()!=alt.pixels.get_data(): changed+=1
			if row<2:
				reflected_count+=1
				if helmet_bias(old)>0.: old_left+=1
				if helmet_bias(alt)>0.: candidate_left+=1
			for i in 2:
				var src:Image=old.pixels if i==0 else alt.pixels
				sheet.blit_rect_mask(src,src,crop,Vector2i(heading*crop.size.x,(row*2+i)*crop.size.y))
	check(changed==samples.size()*8,"Each selected ordinary pose receives a native authored comparison")
	print("Upper helmet left-highlight direction: current ",old_left,"/",reflected_count," candidate ",candidate_left,"/",reflected_count)
	check(candidate_left>old_left,"Author-selected upper-left highlights become more direction-coherent")
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("wardrobe-current-candidate-headings.png"))
	print("Paired contact sheet: ",OS.get_temp_dir().path_join("wardrobe-current-candidate-headings.png"))

func capture_pose(game,rig,heading:int,path:String)->void:
	game.painting.knight=rig
	game.direction=Vector2.from_angle(heading*TAU/8.)
	game.aimed=true
	game.mouse_in_window=false
	game.clock=2.2
	game._process(0.)
	game.painting.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))
	check(rig.last.size()>0 and rig.last[0]=="Idle","Actual dungeon renderer draws requested comparison in Idle")

func capture_town(town,rig,heading:int,path:String)->void:
	town.knight=rig
	town.facing=Vector2.from_angle(heading*TAU/8.)
	town.elapsed=.1
	town.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))
	check(rig.last.size()>0 and rig.last[0]=="Idle","Actual Town renderer draws requested comparison in Idle")

func run()->void:
	render_sheet()
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://game_flow.tscn")
		await process_frame
		await process_frame
		var flow=current_scene
		flow.open_destination("expedition")
		await process_frame
		var demo=flow.active
		demo.store.directory="user://wardrobe-comparison-"+str(Time.get_ticks_usec())
		demo.seed_text="42"
		demo._start_run()
		var town=demo.stage
		town.set_process(false)
		demo.set_process(false)
		demo.inventory.body.head="helmet"
		demo.inventory.body.chest="chestplate"
		demo.inventory.body.right_arm="sword"
		demo.inventory.body.left_arm="shield"
		demo.inventory.body.under="tunic"
		demo.inventory.body.outer=""
		var current_town:=Current.new()
		var candidate_town:=Candidate.new()
		var town_position:Vector2=town.player
		var town_camera:Vector2=town.camera_offset
		for heading in [6,5,4,2]:
			await capture_town(town,current_town,heading,"wardrobe-current-town-"+str(heading)+".png")
			await capture_town(town,candidate_town,heading,"wardrobe-candidate-town-"+str(heading)+".png")
			check(town.player==town_position and town.camera_offset==town_camera,"Identical Town camera and ground position")
		demo._enter_floor(0)
		await process_frame
		demo.set_process(false)
		var game=demo.stage
		game.set_physics_process(false)
		game.set_process(false)
		game.enemies.clear()
		game.inventory.body.head="helmet"
		game.inventory.body.chest="chestplate"
		game.inventory.body.right_arm="sword"
		game.inventory.body.left_arm="shield"
		game.inventory.body.under="tunic"
		game.inventory.body.outer=""
		if not game.inventory.lantern_mounted(): game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.inventory.lantern_enabled=true
		game.phase=game.Phase.READY
		game.velocity=Vector2.ZERO
		game.impulse=Vector2.ZERO
		game.player=game._resolve_player(game.plan.camp+Vector2(62,24))
		game.settings.global_light=0.15
		game.ease.reset()
		game._process(0.)
		var before:Vector2=game.player
		var camera:Vector2=game.camera
		var old:=Current.new()
		var alt:=Candidate.new()
		for h in [1,5,7]:
			await capture_pose(game,old,h,"wardrobe-current-dungeon-"+str(h)+".png")
			await capture_pose(game,alt,h,"wardrobe-candidate-dungeon-"+str(h)+".png")
			check(game.player==before and game.camera==camera,"Identical actual scene position/camera")
	print("Native wardrobe review audit ",checks," checks; failures ",failures)
	quit(failures)
