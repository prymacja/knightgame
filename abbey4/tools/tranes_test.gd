extends SceneTree
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Pool=preload("res://expedition/wildlife_pool.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const ID="tranes"
const STEM="res://art/tranes_turn"
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func frames()->void:
	await process_frame;await process_frame
func capture(name:String)->void:
	if not graphical:return
	await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("tranes-"+name+".png"))==OK,"Actual rendered "+name)
func connected(im:Image)->bool:
	var pts:Dictionary={}
	var b:=im.get_used_rect()
	for y in range(b.position.y,b.end.y):
		for x in range(b.position.x,b.end.x):
			if im.get_pixel(x,y).a>0.:pts[Vector2i(x,y)]=true
	if pts.is_empty():return false
	var queue:Array=[pts.keys()[0]];pts.erase(queue[0])
	while not queue.is_empty():
		var p:Vector2i=queue.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if pts.erase(q):queue.append(q)
	return pts.is_empty()
func native()->void:
	var meta:Resource=load(STEM+".tres")
	var ink:Image=(load(STEM+".png") as Texture2D).get_image()
	var mat:Image=(load(STEM+"_spec.png") as Texture2D).get_image()
	var tags:Image=(load(STEM+"_palette.png") as Texture2D).get_image()
	var bits:BitMap=load(STEM+"_hit_mask.res")
	var cells:Array=meta.get_meta("cells")
	var clips:Dictionary=meta.get_meta("clips")
	var pivots:PackedVector2Array=meta.get_meta("anchors")
	check(cells.size()==368 and meta.get_meta("directions")==8 and clips=={"Idle":Vector2i(0,6),"Run":Vector2i(6,12),"Strike":Vector2i(18,12),"Recoil":Vector2i(30,6),"Fall":Vector2i(36,10)},"Exact 368 native cells: all five phases in eight headings")
	check(ink.get_size()==mat.get_size() and ink.get_size()==tags.get_size() and ink.get_size()==Vector2i(1024,1472) and bits.get_size()==ink.get_size(),"All four full registered atlas planes")
	for i in cells.size():
		var rect:Rect2i=cells[i]
		var p:=ink.get_region(rect);var m:=mat.get_region(rect);var t:=tags.get_region(rect);var b:=p.get_used_rect()
		var exact:=pivots[i]==Vector2(32,46) and rect.size==Vector2i(64,64) and b.position.x>0 and b.position.y>0 and b.end.x<64 and b.end.y<64 and b==m.get_used_rect() and b==t.get_used_rect()
		var helmet:=0;var fur:=0;var red:=0
		for y in 64:
			for x in 64:
				var c:=p.get_pixel(x,y);var material:=m.get_pixel(x,y);var tag:=t.get_pixel(x,y)
				exact=exact and c.a==material.a and c.a==tag.a and bits.get_bitv(rect.position+Vector2i(x,y))==(c.a>0.)
				if c.a<=0.:continue
				if tag.r8==4:helmet+=1
				elif tag.r8==1:
					fur+=1
					if c.r8>c.g8*1.35 and c.r8>c.b8*1.5:red+=1
		check(exact and connected(p) and helmet>=8 and red>=fur*.85,"Every pose connected, native red fur and visible separate helmet/mask: %d"%i)
	var preview:Resource=load(STEM+"_preview.res")
	var pi:Image=preview.get_meta("texture").get_image()
	var pcells:Array=preview.get_meta("cells");var pp:PackedVector2Array=preview.get_meta("anchors")
	for i in range(48):
		var src:=ink.get_region(cells[i]);var b:=src.get_used_rect()
		check(src.get_region(b).get_data()==pi.get_region(pcells[i]).get_data() and pp[i]==pivots[i]-Vector2(b.position),"Spawner Idle crop exact native pitch and anchor")
	var normal:Image=(load("res://art/hare_turn.png") as Texture2D).get_image()
	var hare_meta:Resource=load("res://art/hare_turn.tres")
	for h in 8:
		var p:=ink.get_region(cells[h]);var old:=normal.get_region(hare_meta.get_meta("cells")[h])
		var a:=0;var b:=0;var pd:=p.get_data();var od:=old.get_data()
		for n in range(3,pd.size(),4):
			if pd[n]>0:a+=1
		for n in range(3,od.size(),4):
			if od[n]>0:b+=1
		check(a>b*1.40,"Larger geometry raster, not an ordinary Hare resample: heading %d"%h)
		check(ink.get_region(cells[18*8+h]).get_data()==p.get_data() and ink.get_region(cells[29*8+h]).get_data()==p.get_data(),"Exact neutral strike endpoints %d"%h)
		check(ink.get_region(cells[24*8+h]).get_data()!=p.get_data(),"Visible full pounce contact %d"%h)
	var resource:Resource=load("res://art/enemy_shadow_voxels.res")
	var model:Dictionary=resource.get_meta("models")[ID]
	check(model.bounds.size()==46,"46 independently authored physical caster frames")
	var tex:Image=resource.get_meta("texture").get_image();var count:=0
	for f in 46:
		var n:int=model.first+f;var tile:=tex.get_region(Rect2i(n%16*48,n/16*48,48,48))
		if tile.get_data().count(0)<48*48*4:count+=1
	check(count==46,"Every native physical caster frame has occupied voxels")
	var rig:=Rig.new();rig.select_entity(ID);rig.render("Idle",0,2)
	var before:Image=rig.native_pixels.duplicate();var source:=tags.get_region(rig.region)
	rig.look.palette.Helmet="af702e";rig.render("Idle",0,2)
	var changed:=0;var correct:=true
	for y in 64:
		for x in 64:
			if before.get_pixel(x,y)!=rig.native_pixels.get_pixel(x,y):
				changed+=1;correct=correct and source.get_pixel(x,y).r8==4
	check(correct and changed>6,"Studio palette changes helmet only, never red fur or registered silhouette")
func roster()->void:
	var rare:=0;var legacy:=true;var new_ok:=true
	for seed_value in 4096:
		var old:=Pool.regional_theme(seed_value,"forest")
		var current:=Pool.regional_theme(seed_value,"forest","",true)
		if current==ID:
			rare+=1;var rolled:=Pool.generate_regional(seed_value,"forest","",true,true,true)
			new_ok=new_ok and rolled.foes.size() in [2,3] and rolled.foes.all(func(foe):return foe.sprite==ID and not foe.has("incidental_wildlife"))
		else:legacy=legacy and current==old
		legacy=legacy and old!=ID and Pool.regional_theme(seed_value,"road","",true)==Pool.regional_theme(seed_value,"road") and Pool.regional_theme(seed_value,"plains","",true)==Pool.regional_theme(seed_value,"plains")
	check(rare in range(125,215) and legacy and new_ok,"Independent rare forest draw only; 4096 seeds preserve historical and other terrain choices")
	var legacy_plan:=Land.generate({"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"regional_encounter_v5":true,"regional_theme":"wolves","wide_arena_v7":true})
	var new_plan:=Land.generate({"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"regional_encounter_v5":true,"regional_theme":ID,"wide_arena_v7":true,"tranes_v11":true})
	check(new_plan.enemies.size() in [2,3] and new_plan.enemies.all(func(foe):return foe.sprite==ID and foe.kind=="wild beast") and legacy_plan.enemies.all(func(foe):return foe.sprite!=ID),"Actual generated forest plan spawns hostile Tranes; old plan unchanged")
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	native();roster()
	check(ID in Kind.spawn_ids() and ID in Rig.ids() and Kind.family(ID)==ID and Kind.assault_hare(ID) and not Kind.passive(ID) and not Kind.wildlife(ID) and not Kind.natural_animal(ID),"Independent brave mythical identity, never ordinary one-hit passive hare")
	check(Kind.profile(ID).hp>Kind.profile("hare").hp and Kind.weapon_strike_damage(ID,3.6,1.)==1.,"Durable helmeted beast does not inherit one-strike hunting rule")
	var studio:=Studio.new();root.add_child(studio);await frames()
	studio._set_body_type(ID);await frames()
	check(studio.motion_values==["Idle","Run","Strike","Recoil","Fall"] and studio.enemy_model.action()=="Strike","Actual Studio selector uses distinct native Run and Strike")
	studio.playing=false;studio.turning=false
	for h in [0,2,6]:
		studio.direction.select(h);studio.direction.item_selected.emit(h)
		var pick:int=studio.motion_values.find("Idle");studio.motion_picker.select(pick);studio.motion_picker.item_selected.emit(pick);studio.clock=0.;studio._process(0.)
		await capture("studio-idle-"+str(h))
	var pick:int=studio.motion_values.find("Strike");studio.motion_picker.select(pick);studio.motion_picker.item_selected.emit(pick);studio.clock=6.;studio._process(0.);await capture("studio-pounce")
	var rig:=Rig.new();rig.select_entity(ID)
	var stage:=Area.new();stage.configure_preview(rig,ID,{});root.add_child(stage);await frames()
	stage.set_physics_process(false);var start:Vector2=stage.player
	for i in 12:stage.advance_enemy(1./60.,Vector2.RIGHT,false,false)
	check(stage.pose_clip=="Run" and stage.player.x>start.x,"Actual Test uses hopping Run instead of passive or Walk")
	stage.facing=Vector2.RIGHT;stage.request_enemy_action("Strike")
	for i in 30:stage.advance_enemy(1./60.,Vector2.ZERO,false,false)
	check(stage.pose_clip=="Strike" and stage.pose_frame>=6,"Actual Test hits posed contact in locked attack heading")
	await capture("test-strike")
	for i in 60:stage.advance_enemy(1./60.,Vector2.ZERO,false,false)
	check(stage.pose_clip=="Idle" and stage.enemy_action=="","Actual Test recovers to Idle")
	stage.queue_free();studio.queue_free();await frames()
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("dungeon");await frames()
	var game=current_scene.active
	game.set_process(false);game.set_physics_process(false);game.settings.global_light=.8
	game.player=Vector2(842,328);game.enemies.clear();game.phase=game.Phase.FIGHT
	game.settings.godmode=false;game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	var d=game.Devil.new();game._configure_enemy(d,ID);d.pos=game.player+Vector2.RIGHT*66.;game.enemies.append(d)
	d.mode="walk";d.tactic_facing=Vector2.RIGHT;d.stride=1.
	check(game.painting.creature_pose(d).clip=="Run","Actual Painting selects native Run for aggressive movement")
	for h in range(8):
		d.mode="recover";d.strike=Vector2.from_angle(h*TAU/8.);d.timer=Kind.profile(ID).recover
		var info:Dictionary=game.painting.enemy_shadow_pose(d)
		check(info.frame==24 and info.heading==h,"Actual contact pigment and physical caster select exact Strike six %d"%h)
	d.mode="recover";d.strike=Vector2.LEFT;d.timer=Kind.profile(ID).recover
	game._process(0.);game.painting.queue_redraw();await frames();await capture("game-contact")
	print("Tranes audit: ",checks," checks, ",failures," failures")
	quit(failures)
