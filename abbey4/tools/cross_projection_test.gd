extends SceneTree
# A native Latin cross is only three texels wide. Regress the complete
# transverse bar in the final assembled, reflected/animated Wardrobe,
# not merely the unoccluded pendant part.
const Rig=preload("res://wardrobe.gd")
const Jewel=preload("res://jewelry_art.gd")
const Garment=preload("res://garment_art.gd")
const GARMENTS=["","tunic","fine_tunic","cassock","habit_black","habit_brown","habit_white","tattered_robes","bishop_vestments"]
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func crossbar(r,builtin:bool)->Vector2i:
	var j:Dictionary=r.j
	var fore:Vector2=j.fore
	var bias:=2 if r.look.garment=="tattered_robes" and r.look.tunic and not builtin else 1
	var x:=roundi(fore.x*(2. if builtin else 1.5))-bias*int(fore.x<-.5 and fore.y>.3)
	var center:=Vector2i(Rig.ANCHOR)+Vector2i(Vector2(j.torso).round())+Vector2i(x,2 if builtin else 1)
	if r.mirror:center.x=r.pixels.get_width()-1-center.x
	return center
func correct_bar(r,builtin:bool)->bool:
	var p:=crossbar(r,builtin)
	var expected:=Jewel.MAT.to_rgba32()
	for x:int in [-1,0,1]:
		if r.relief.get_pixelv(p+Vector2i(x,0)).to_rgba32()!=expected or r.pixels.get_pixelv(p+Vector2i(x,0)).a<.99:return false
	return r.relief.get_pixelv(p+Vector2i.DOWN).to_rgba32()==expected
func close_setup(r)->void:
	r.look.merge({"tunic":true,"garment":"tunic","head":"","hood":"","coif_layer":"","chest":"","padding_layer":"","mail_layer":"","surcoat":false,"right_arm":"","left_arm":"","hair":false,"beard":false},true)
func frames()->void:
	await process_frame
	await process_frame
func capture(name:String)->void:
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual visible "+name)
func run()->void:
	var r:=Rig.new();close_setup(r)
	for garment:String in GARMENTS:
		r.look.garment=garment;r.look.tunic=garment!=""
		for metal:String in (Jewel.METALS+[""] if garment=="cassock" else Jewel.METALS):
			r.look.cross_pendant=metal
			for reflected:bool in [false,true]:
				r.look.left_arm="sword" if reflected else ""
				for h:int in [1,2,3]:
					var all:=true
					for clip:String in ["Idle","Walk"]:
						for f:int in (4 if clip=="Idle" else 8):
							r.render(clip,f,h)
							all=all and r.mirror==reflected and correct_bar(r,metal=="")
							if not all:
								print("Missing actual bar: ",garment," ",metal," ",clip," frame ",f," heading ",h," mirrored ",reflected)
								break
					check(all,"%s %s heading %d mirror %s: complete three-texel crossbar through every Idle/Walk frame"%[garment,"built-in" if metal=="" else metal,h,reflected])
	# Other directions still follow the accepted physical visibility rule.
	close_setup(r)
	for h:int in [0,4,5,6,7]:
		for metal:String in Jewel.METALS:
			r.look.cross_pendant=metal
			r.render("Idle",0,h)
			var columns:Dictionary={}
			var box:=r.pixels.get_used_rect()
			for y:int in range(box.position.y,box.end.y):
				for x:int in range(box.position.x,box.end.x):
					if r.relief.get_pixel(x,y).to_rgba32()==Jewel.MAT.to_rgba32():columns[x]=true
			check(columns.size()<=2 if h in [0,4] else columns.is_empty(),metal+" profile/rear keeps existing foreshortening and occlusion")
	# Actual equipped dungeon counterpart and the ordinary built-in
	# cassock pendant. Render the normal world rig, not a mockup.
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://game_flow.tscn");await frames()
		var flow=current_scene
		flow.open_destination("expedition");await frames()
		var demo=flow.active;demo.store.directory="user://cross-projection-"+str(Time.get_ticks_usec())
		demo.seed_text="42";demo._start_run();demo._enter_floor(0);await frames()
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		stage.enemies.clear()
		stage.player=stage._resolve_player(stage.plan.camp+Vector2(62,24))
		stage.settings.global_light=.6;stage.settings.brightness=1.
		stage.aimed=true;stage.mouse_in_window=false;stage.clock=2.2;stage.ease.reset()
		for slot in stage.inventory.body:stage.inventory.body[slot]=""
		stage.inventory.body.under="cassock"
		stage.inventory.set_condition("lantern",1.,false)
		for metal:String in ["","bronze","silver","gold"]:
			stage.inventory.accessories.assign(["lantern"])
			if metal!="":stage.inventory.accessories.append("cross_"+metal)
			for h:int in [1,3]:
				stage.direction=Vector2.from_angle(h*TAU/8.)
				stage._process(0.);stage.painting.queue_redraw();await frames()
				var actual=stage.painting.knight
				check(actual.look.garment=="cassock" and correct_bar(actual,metal==""),"Real dungeon assembled "+("built-in cassock" if metal=="" else metal)+" heading "+str(h))
				await capture("cross-projection-%s-%d.png"%["cassock" if metal=="" else metal,h])
	print("Cross projection audit: %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
