extends SceneTree

const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const ID="killer_hare"
const STEM="res://art/killer_hare_turn"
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
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("killer-hare-"+name+".png"))==OK,"Actual rendered "+name)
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
	check(cells.size()==368 and meta.get_meta("directions")==8 and clips=={"Idle":Vector2i(0,6),"Run":Vector2i(6,12),"Strike":Vector2i(18,12),"Recoil":Vector2i(30,6),"Fall":Vector2i(36,10)},"Exact 368 native cells, complete directional Idle Run Strike Recoil Fall clips")
	check(ink.get_size()==mat.get_size() and ink.get_size()==tags.get_size() and ink.get_size()==Vector2i(896,1288) and bits.get_size()==ink.get_size(),"All four full registered atlas planes")
	for i in cells.size():
		var rect:Rect2i=cells[i]
		var p:=ink.get_region(rect)
		var m:=mat.get_region(rect);var t:=tags.get_region(rect)
		var b:=p.get_used_rect()
		var exact:=pivots[i]==Vector2(28,40) and rect.size==Vector2i(56,56) and b.position.x>0 and b.position.y>0 and b.end.x<56 and b.end.y<56 and b==m.get_used_rect() and b==t.get_used_rect()
		for y in 56:
			for x in 56:
				var c:=p.get_pixel(x,y)
				exact=exact and c.a==m.get_pixel(x,y).a and c.a==t.get_pixel(x,y).a and bits.get_bitv(rect.position+Vector2i(x,y))==(c.a>0.)
		check(exact and connected(p),"Every pose connected, no clipping/strays, exact material and hit mask %d"%i)
	var preview:Resource=load(STEM+"_preview.res")
	var pi:Image=preview.get_meta("texture").get_image()
	var pcells:Array=preview.get_meta("cells")
	var pp:PackedVector2Array=preview.get_meta("anchors")
	for i in range(48):
		var src:=ink.get_region(cells[i]);var b:=src.get_used_rect()
		check(src.get_region(b).get_data()==pi.get_region(pcells[i]).get_data() and pp[i]==pivots[i]-Vector2(b.position),"Spawner Idle crop exact native pitch and anchor")
	var normal:Image=(load("res://art/hare_turn.png") as Texture2D).get_image()
	var hare_meta:Resource=load("res://art/hare_turn.tres")
	for h in range(8):
		var p:=ink.get_region(cells[h]);var old:=normal.get_region(hare_meta.get_meta("cells")[h])
		var eyes:=0;var pale:=0;var area:=0
		for y in 56:
			for x in 56:
				var c:=p.get_pixel(x,y)
				if c.a<=0.:continue
				area+=1
				if c.r8==207 and c.g8==34 and c.b8==32:eyes+=1
				elif c.r8>=130 and c.g8>=125 and c.b8>=112 and abs(c.r8-c.b8)<=30:pale+=1
		check((eyes==0 if h==6 else eyes>=1) and pale>=area*.65 and p.get_used_rect()==old.get_used_rect(),"Native hare size, pale fur and anatomically visible red eyes only %d"%h)
		check(ink.get_region(cells[(18+0)*8+h]).get_data()==p.get_data() and ink.get_region(cells[(18+11)*8+h]).get_data()==p.get_data(),"Strike begins and ends at exact ordinary neutral frame %d"%h)
		if h in [0,2,4]:
			var contact:=ink.get_region(cells[(18+6)*8+h]);var oral:=0
			for y in 56:
				for x in 56:
					var c:=contact.get_pixel(x,y)
					if c.a>0. and c.r8>=c.g8*1.6 and c.r8<100:oral+=1
			check(oral>0 and contact.get_data()!=p.get_data(),"Open mouth visible during distinct pounce contact %d"%h)
	var resource:Resource=load("res://art/enemy_shadow_voxels.res")
	var model:Dictionary=resource.get_meta("models")[ID]
	check(model.bounds.size()==46,"Actual registered voxel tiles for every authored physical pose")
	var tex:Image=resource.get_meta("texture").get_image()
	var count:=0
	for f in 46:
		var n:int=model.first+f;var tile:=tex.get_region(Rect2i(n%16*48,n/16*48,48,48))
		if tile.get_data().count(0)<48*48*4:count+=1
	check(count==46,"Every physical caster tile has occupied voxels")
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	native()
	check(ID in Kind.spawn_ids() and ID in Rig.ids() and Kind.family(ID)==ID and not Kind.passive(ID) and not Kind.wildlife(ID),"Independent aggressive identity in spawner and Studio")
	var studio:=Studio.new();root.add_child(studio);await frames()
	studio._set_body_type(ID);await frames()
	check(studio.motion_values==["Idle","Run","Strike","Recoil","Fall"] and studio.enemy_model.action()=="Strike","Actual Studio selector uses distinct native Run and Strike")
	studio.playing=false;studio.turning=false
	studio.direction.select(0);studio.direction.item_selected.emit(0)
	var pick:int=studio.motion_values.find("Idle");studio.motion_picker.select(pick);studio.motion_picker.item_selected.emit(pick);studio.clock=0.;studio._process(0.)
	await capture("studio-idle")
	pick=studio.motion_values.find("Strike");studio.motion_picker.select(pick);studio.motion_picker.item_selected.emit(pick);studio.clock=6.;studio._process(0.);await capture("studio-strike")
	var rig:=Rig.new();rig.select_entity(ID)
	var stage:=Area.new();stage.configure_preview(rig,ID,{});root.add_child(stage);await frames()
	stage.set_physics_process(false)
	var start:Vector2=stage.player
	for i in 12:stage.advance_enemy(1./60.,Vector2.RIGHT,false,false)
	check(stage.pose_clip=="Run" and stage.player.x>start.x,"Actual Test uses hopping Run instead of passive or Walk")
	stage.facing=Vector2.RIGHT;stage.request_enemy_action("Strike")
	for i in 20:stage.advance_enemy(1./60.,Vector2.ZERO,false,false)
	check(stage.pose_clip=="Strike" and stage.pose_frame>=6,"Actual Test hits posed contact in locked attack heading")
	await capture("test-strike")
	for i in 60:stage.advance_enemy(1./60.,Vector2.ZERO,false,false)
	check(stage.pose_clip=="Idle" and stage.enemy_action=="","Actual Test recovers to Idle")
	stage.queue_free();studio.queue_free();await frames()
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("dungeon");await frames()
	var game=current_scene.active
	game.set_process(false);game.set_physics_process(false);game.settings.global_light=.8
	game.player=Vector2(842,328);game.enemies.clear();game.phase=game.Phase.FIGHT
	var d=game.Devil.new();game._configure_enemy(d,ID);d.pos=game.player+Vector2.RIGHT*80.;game.enemies.append(d)
	d.mode="walk";d.tactic_facing=Vector2.RIGHT;d.stride=1.
	check(game.painting.creature_pose(d).clip=="Run"," actual Painting selects native Run for aggressive movement")
	for h in range(8):
		d.mode="recover";d.strike=Vector2.from_angle(h*TAU/8.);d.timer=Kind.profile(ID).recover
		var info:Dictionary=game.painting.enemy_shadow_pose(d)
		check(info.frame==24 and info.heading==h,"Actual contact pigment and physical caster select exact Strike frame six %d"%h)
	d.mode="recover";d.strike=Vector2.LEFT;d.timer=Kind.profile(ID).recover
	game._process(0.);game.painting.queue_redraw();await frames();await capture("game-contact")
	print("Killer hare art audit: ",checks," checks, ",failures," failures")
	quit(failures)
