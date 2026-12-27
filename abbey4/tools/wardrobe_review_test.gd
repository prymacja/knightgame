extends SceneTree
# Legacy A is opt-in review only: the production B rig is never swapped outside this
# isolated test scene. Compare identical native pose, history and lighting.
const Current=preload("res://wardrobe_review.gd")
const Candidate=preload("res://wardrobe.gd")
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

func digest(im:Image)->String:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(im.get_data())
	return ctx.finish().hex_encode()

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
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/wardrobe_approved_b.json"))
	check(fixture.samples.size()==samples.size()*8,"Frozen approved comparison covers all sample poses")
	# The original A/B fixture remains frozen. The later user-approved
	# south pauldron/axilla correction changed both shading treatments.
	# Keep its narrowly scoped supplemental hashes under explicit provenance.
	var south:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/wardrobe_approved_south.json"))
	check(south.provenance=="21eeab28f7ddb5fa0bf0f810da3f9ea7cf066b84" and south.samples.size()==samples.size(),"Approved south geometry correction fixture covers exactly six poses")
	# The later explicitly approved shield-rim edits affect both treatments.
	# Retain the original and south fixtures above; this additive fixture
	# was captured at the exact historical approved commit, never from HEAD.
	var rim:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/wardrobe_approved_rim.json"))
	check(rim.base=="e473ae95fa4b80efb81e8e998f702ed7e137b382" and rim.provenance==["9b349b67b0d33141c80a80ddee3e4640cffcea4b","3143750d8379c92582451d9b8f3f0c5194fe37be"] and rim.samples.size()==samples.size()*8,"Shield-rim fixture preserves exact historical provenance")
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
			check(old.pixels.get_data()==old_repeat.pixels.get_data() and old.relief.get_data()==old_repeat.relief.get_data(),"Legacy A is stable: "+label)
			var frozen:Dictionary=fixture.samples[row*8+heading]
			if heading==2:
				var patch:Dictionary=south.samples[row]
				check(int(patch.row)==row and patch.clip==clip and int(patch.frame)==frame and bool(patch.swapped)==swapped and int(patch.heading)==2 and patch.a[2]==frozen.a[2] and patch.b[2]==frozen.b[2],"Accepted south-only geometry fixture has exact pose identity and unchanged crest: "+label)
				frozen=patch
			var rim_patch:Dictionary=rim.samples[row*8+heading]
			check(int(rim_patch.row)==row and rim_patch.clip==clip and int(rim_patch.frame)==frame and bool(rim_patch.swapped)==swapped and int(rim_patch.heading)==heading and rim_patch.before_a==frozen.a and rim_patch.before_b==frozen.b and rim_patch.a[2]==frozen.a[2] and rim_patch.b[2]==frozen.b[2],"Approved common rim changes preserve exact older pose hashes and crest: "+label)
			frozen=rim_patch
			check([digest(old.pixels),digest(old.relief),digest(old.detail)]==frozen.a,"Legacy A exactly reproduces approved native pose: "+label)
			check([digest(alt.pixels),digest(alt.relief),digest(alt.detail)]==frozen.b,"Production Wardrobe exactly matches approved native pose B: "+label)
			check(alt.sheets.size()+alt.alternate_sheets.size()<=48,"Combined handedness cache stays bounded")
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

func audit_warm_handedness()->void:
	var r:=Candidate.new()
	var looks:Array[Dictionary]=[]
	var expected:Array[Array]=[]
	var buckets:Array=[]
	for left in [false,true]:
		var outfit:=Candidate.DEFAULT.duplicate(true)
		outfit.merge({"right_arm":"shield" if left else "sword","left_arm":"sword" if left else "shield","head":"helmet","chest":"chestplate","tunic":true,"surcoat":false},true)
		looks.append(outfit)
		r.look=outfit.duplicate(true)
		r.render("Idle",0,2,0.)
		buckets.append(r.sheets["bucket@ffffffff"])
		expected.append([digest(r.pixels),digest(r.relief),digest(r.detail)])
	var elapsed:Array[float]=[]
	for i in 48:
		var hand:=i%2
		r.look=looks[hand].duplicate(true)
		var before:=Time.get_ticks_usec()
		r.render("Idle",0,2,0.)
		elapsed.append(float(Time.get_ticks_usec()-before)/1000.)
		check(is_same(r.sheets["bucket@ffffffff"],buckets[hand]),"Warm handedness swap reuses original part atlas")
		check([digest(r.pixels),digest(r.relief),digest(r.detail)]==expected[hand],"Alternating handedness remains bit-exact")
		check(r.sheets.size()+r.alternate_sheets.size()<=48,"Warm alternating banks retain combined page cap")
	elapsed.sort()
	print("Warm alternating-handedness native render ms p50 ",elapsed[elapsed.size()/2]," p95 ",elapsed[floori(elapsed.size()*.95)])

func run()->void:
	audit_warm_handedness()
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
		check(not town.knight.legacy_normal_shading,"Local Town begins with approved B without opting in")
		await capture_town(town,town.knight,5,"wardrobe-production-town.png")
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
		check(not game.painting.knight.legacy_normal_shading,"Actual dungeon begins with approved B without opting in")
		await capture_pose(game,game.painting.knight,1,"wardrobe-production-dungeon.png")
		var old:=Current.new()
		var alt:=Candidate.new()
		for h in [1,5,7]:
			await capture_pose(game,old,h,"wardrobe-current-dungeon-"+str(h)+".png")
			await capture_pose(game,alt,h,"wardrobe-candidate-dungeon-"+str(h)+".png")
			check(game.player==before and game.camera==camera,"Identical actual scene position/camera")
	print("Native wardrobe review audit ",checks," checks; failures ",failures)
	quit(failures)
