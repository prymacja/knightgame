extends SceneTree
# Native cowl/steel and rear mount depth audit. Actual part pixels are
# compared, not merely nominal coordinates or empty preview boxes.
const Rig=preload("res://wardrobe.gd")
const Garment=preload("res://garment_art.gd")
var checks:=0
var failures:=0
var rear_overlap:=0
var front_overlap:=0
var out:=""
var probe:=Rig.new()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24: push_error(msg)
func _initialize()->void:
	run.call_deferred()
func screen(r:Rig,p:Vector2i)->Vector2i:
	return Vector2i(r.pixels.get_width()-1-p.x,p.y) if r.mirror else p
func mount_page(r:Rig)->Dictionary:
	# A complete independent fixture draw is immune to eviction from the
	# production rig's bounded part cache; compare it to final composition.
	probe.j=r.j
	probe.mirror=r.mirror
	probe.key=r.key
	probe.lantern_lit=r.lantern_lit
	probe.pixels.fill(Color.TRANSPARENT)
	probe.relief.fill(Color.TRANSPARENT)
	probe.draw_mounted_lantern()
	var box:=probe.pixels.get_used_rect()
	return {"pigment":probe.pixels,"material":probe.relief,"rect":box,"position":box.position}
func audit_mount(r:Rig,bare:Rig,heading:int,clip:String,frame:int)->void:
	var info:=mount_page(r)
	check(not info.is_empty(),"Mounted rig presents real native post part")
	if info.is_empty(): return
	var box:Rect2i=info.rect
	var anchor:Vector2i=info.position
	var n:=Rig.ANCHOR+Vector2i(r.j.neck.round())
	var rear:bool=r.j.fore.y<-.3
	var pix:Image=info.pigment
	var mat:Image=info.material
	var match_count:=0
	var count:=0
	for y in range(box.size.y):
		for x in range(box.size.x):
			var src:=box.position+Vector2i(x,y)
			var point:=anchor+Vector2i(x,y)
			var color:=pix.get_pixelv(src)
			if color.a<.5: continue
			# Only the head-height section of the real shaft. Body and
			# near hands are intentionally independent foreground layers.
			if absi(point.x-n.x)>4 or point.y<n.y-4 or point.y>n.y+1: continue
			var p:=screen(r,point)
			var q:Color=bare.pixels.get_pixelv(p)
			if q.a<.5: continue
			count+=1
			if rear:
				var final_ink:Color=r.pixels.get_pixelv(p)
				var final_mat:Color=r.relief.get_pixelv(p)
				if final_ink==color and final_mat==mat.get_pixelv(src): match_count+=1
			else:
				if r.pixels.get_pixelv(p)==q and r.relief.get_pixelv(p)==bare.relief.get_pixelv(p): match_count+=1
	if rear: rear_overlap+=count
	else: front_overlap+=count
	# Only idle/walk/guard and prayer/rest standing poses have explicit
	# head-vs-shaft invariants; committed active weapon crossings may cover.
	if count>0 and clip in ["Idle","Walk","Guard","Jump","AirGuard","Sit","Pray","SitDown","StandUp"]:
		check(match_count==count,"%s heading %d frame %d head overlap %d/%d (%s)"%[clip,heading,frame,match_count,count,"rear post in front" if rear else "front head in front"])
func audit_native()->void:
	var r:=Rig.new()
	var bare:=Rig.new()
	var sample:Array=[]
	for clip:String in Rig.CLIPS: sample.append([clip,mini(Rig.CLIPS[clip]-1,6 if Rig.CLIPS[clip]==14 else 3)])
	for clip:String in Rig.REST_CLIPS: sample.append([clip,mini(Rig.REST_CLIPS[clip]-1,4)])
	# Using one rig cache repeatedly detects stale cloth/armor combinations.
	for shield_right in [false,true]:
		for hood in ["hood_up","hood_down"]:
			for head in ["","helmet"]:
				r.look=Rig.DEFAULT.duplicate()
				r.look.hood=hood
				r.look.hood_color=Color("4e617b")
				r.look.head=head if head!="coif" else ""
				r.look.coif_layer="coif" if head=="coif" else ""
				r.look.tunic=true
				r.look.surcoat=true
				r.look.chest="chestplate"
				r.look.right_arm="shield" if shield_right else "sword"
				r.look.left_arm="sword" if shield_right else "shield"
				r.lantern_mounted=true
				r.lantern_lit=true
				bare.look=r.look.duplicate()
				bare.lantern_mounted=false
				for pair in sample:
					for heading in 8:
						r.render(pair[0],pair[1],heading)
						bare.render(pair[0],pair[1],heading)
						audit_mount(r,bare,heading,pair[0],pair[1])
						var box:=r.pixels.get_used_rect()
						check(box.position.x>0 and box.position.y>0 and box.end.x<144 and box.end.y<162,"Native cowl and lantern remain unclipped")
						check(r.self_light_cores.has(0),"Mounted light anchor preserved even if fallen wick is physically occluded")
	check(rear_overlap>50 and front_overlap>50,"Actual head/pole overlap cases exercised rear=%d front=%d"%[rear_overlap,front_overlap])
	# Armor alone changes cowl flare; old unarmored cowl geometry stays
	# aligned and the more generous cape still tapers to mid-chest.
	r.look=Rig.DEFAULT.duplicate()
	r.look.hood="hood_up"
	r.look.head=""
	r.look.right_arm=""
	r.look.left_arm=""
	r.look.chest="chestplate"
	r.lantern_mounted=false
	for heading in 8:
		for pose in [["Idle",0],["Walk",4],["Guard",2],["Across",7],["Sit",0]]:
			r.render(pose[0],pose[1],heading)
			var regular:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
			var tailored:Image=regular.duplicate()
			Garment.hood_cape(regular,null,Rig.ANCHOR,r.j,r.look.hood_color,false)
			Garment.hood_cape(tailored,null,Rig.ANCHOR,r.j,r.look.hood_color,false,true)
			check(tailored.get_used_rect().size.x>regular.get_used_rect().size.x and tailored.get_used_rect().position.y==regular.get_used_rect().position.y and tailored.get_used_rect().end.y==regular.get_used_rect().end.y,"Armored cape flares over shoulders without lowering hem or moving hood")
			var same:=r.hood_overlap.get_used_rect()==tailored.get_used_rect()
			var bounds:Rect2i=tailored.get_used_rect()
			for my in range(bounds.position.y,bounds.end.y):
				for mx in range(bounds.position.x,bounds.end.x):
					var a:Color=r.hood_overlap.get_pixel(mx,my)
					var b:Color=tailored.get_pixel(mx,my)
					if a.a!=b.a or (b.a>0. and a!=b): same=false
			check(same,"Exact native tailored cape mask is used for upper arm clipping")
			var total:=0
			var visible:=0
			var region:Rect2i=tailored.get_used_rect()
			for y in range(region.position.y,region.end.y):
				for x in range(region.position.x,region.end.x):
					var p:=Vector2i(x,y)
					var c:Color=tailored.get_pixelv(p)
					if c.a<.5 or regular.get_pixelv(p).a>.5: continue
					total+=1
					if r.pixels.get_pixelv(screen(r,p))==c: visible+=1
			check(total>0 and visible>=int(total*.65),"Most shoulder flare cells remain cloth, not steel (%d/%d)"%[visible,total])
func frames()->void:
	await process_frame
	await process_frame
func snap(name:String)->void:
	if out.is_empty(): return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func run()->void:
	if not "--visual-only" in OS.get_cmdline_user_args(): audit_native()
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		out=OS.get_environment("TEMP").path_join("knightgame-cowl-lantern")
		DirAccess.make_dir_recursive_absolute(out)
		# Use actual Sprite Studio group controls and full live texture.
		var studio=load("res://sprite_studio.gd").new()
		root.add_child(studio)
		studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await frames()
		studio.playing=false
		studio.clip="Idle"
		studio.motion_picker.select(studio.motion_values.find("Idle"))
		studio.clock=0.
		var head=studio.layer_selectors["male_head"]
		var body=studio.layer_selectors["male_body"]
		head.select_layer("head","")
		head.select_layer("hood","hood_up")
		body.select_layer("chest","chestplate")
		studio.model.look.hood_color=Color("4e617b")
		studio.model.lantern_mounted=true
		studio.model.lantern_lit=true
		for heading in [1,2,5,6,7]:
			studio.heading=heading
			studio.direction.select(heading)
			studio._process(0.)
			check(studio.model.mounted_wick.is_finite() and studio.model.look.hood=="hood_up" and studio.model.look.chest=="chestplate","Live Studio actual cowl and lantern rendered")
			await snap("studio-"+str(heading))
		studio.queue_free()
		await frames()
		# Actual Dungeon Demo runtime: same character, eight headings and
		# guard, no mockup nor isolated source artwork.
		change_scene_to_file("res://game_flow.tscn")
		await frames()
		var flow=current_scene
		flow.open_destination("dungeon")
		await frames()
		var g=flow.active
		g.set_process(false)
		g.set_physics_process(false)
		g.resume_game()
		g.enemies.clear()
		g.exploration=true
		g.phase=g.Phase.FIGHT
		g.inventory.body.hood="hood_up"
		g.inventory.body.head=""
		g.inventory.body.chest="chestplate"
		g.inventory.appearance.hood_color=Color("4e617b")
		g.inventory.accessories.assign(["lantern"])
		g.inventory.set_condition("lantern",1.,false)
		g.inventory.lantern_enabled=true
		g.settings.global_light=.38
		g.settings.brightness=1.
		g.settings.distance=16.
		g.player=Vector2(824,328)
		g.zoom_distance=-1.
		g._set_distance(1.)
		g.mouse_in_window=false
		for heading in 8:
			g.direction=Vector2.from_angle(heading*TAU/8.)
			g._process(.01)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await snap("dungeon-"+str(heading))
			check(g.painting.knight.mounted_wick.is_finite() and g.painting.knight.look.hood=="hood_up","Live Dungeon Demo cowl and lantern rendered")
		g.guard=true
		g.direction=Vector2.UP
		g._process(.01)
		g.hud._process(.25)
		await snap("dungeon-north-guard")
	print("Cowl lantern depth audit: ",checks," checks, failures ",failures)
	quit(failures)
