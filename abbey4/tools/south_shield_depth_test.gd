extends SceneTree
# Durable regression on the exact final composited shield face, not the
# nominal sprite rectangle or its cached art alone. Optional --preview
# compares production GL lighting pass with and without foreground ribbon.
const Rig=preload("res://wardrobe.gd")
const Blade=preload("res://blade.gd")
var checks:=0
var failures:=0
var candidates:Dictionary={}
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=35: push_error(what)
func _initialize()->void:
	run.call_deferred()

func screen(r:Rig,p:Vector2i)->Vector2i:
	return Vector2i(r.pixels.get_width()-1-p.x,p.y) if r.mirror else p

func loadout(r:Rig,left:bool,shield:String,weapon:String,armor:String)->void:
	r.look=Rig.DEFAULT.duplicate()
	r.look.right_arm=shield if left else weapon
	r.look.left_arm=weapon if left else shield
	r.look.chest=armor
	r.look.tunic=true
	r.look.surcoat=true
	r.look.plain_surcoat=false
	r.look.crest="cross"
	r.look.cloth=Color("445667")
	r.look.padding=Color("b8a37e")

func audit_rim(r:Rig,left:bool,shield:String,armor:String)->void:
	loadout(r,left,shield,"sword",armor)
	var heading:=3 if left else 1
	for clip in ["Idle","Walk","Guard","Jump","AirGuard","Across","Rise","Jab"]:
		for f in r.CLIPS[clip]:
			r.render(clip,f,heading,.12)
			var center:=Rig.ANCHOR+Vector2i(r.j.shield.round())
			if shield=="buckler":
				var count:=r.shield_face_pixels.size()
				check(count>14,"Buckler body layering loses shield face %s %s %d"%( [left,clip,f]))
				continue
			# Canonical left edge is the torso-side lip in both mirrored
			# approaches. Its actual final pigment must match the rim, not
			# the underlying garment or half-texel crest. During a strike
			# the authored local weapon crossing may naturally cover it.
			var visible:=0
			var intact:=0
			var allowable:=0
			for y in [2,3,6,9,13,16]:
				var half:=roundi(float((r.SHIELD[y].length()-1-r.SHIELD[y].count("."))/2)*5./6.)
				var at:=center+Vector2i(-half,y-9)
				if r.j.cut and not r.shield_face_pixels.has(at):
					if r.strike_ink.has(at) or (r.pixels.get_pixelv(screen(r,at)).a>0.): allowable+=1
					continue
				visible+=int(r.shield_face_pixels.has(at))
				var p:=screen(r,at)
				var c:=r.pixels.get_pixelv(p)
				if r.shield_face_pixels.has(at) and not r.visible_stamps.has(at) and c.v>=.55: intact+=1
			check(visible+allowable>=5 and intact+allowable>=5 and intact>=2,"%s %s %s %s frame %d: visible/intact/strike %d/%d/%d"%[left,shield,armor,clip,f,visible,intact,allowable])

func run()->void:
	var r:=Rig.new()
	if "--carry-only" in OS.get_cmdline_user_args():
		await live()
		print("Weapon carry GPU audit: ",checks," checks, failures ",failures)
		quit(failures)
		return
	if "--render-only" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			push_error("Render-only shield audit requires a real Compatibility renderer")
			quit(1)
			return
		# The exhaustive native audit runs headlessly. The same candidate
		# choice needs only the held endpoint when making real GPU captures.
		for left in [false,true]:
			loadout(r,left,"shield","sword","chestplate")
			for heading in [1,2,3]:
				for cut in Blade.CLIPS:
					r.render(cut,9,heading,.12)
					var overlap:=0
					for raw:Vector2i in r.shield_face_pixels:
						if r.sweep_pigments.get_pixelv(screen(r,raw)).a>.13: overlap+=1
					if overlap>int(candidates.get([left,heading],["",0])[1]): candidates[[left,heading]]=[cut,overlap]
		await live()
		print("South shield GPU audit: ",checks," checks, failures ",failures)
		quit(failures)
		return
	# Multiple garments and steel/wood/heraldic/plain shields. Reuse the
	# same cache across handedness alternations, so incorrect keyed layouts
	# cannot hide behind creating a fresh model.
	for armor in ["chestplate","gambeson","mail"]:
		for shield in ["shield","wooden_shield","plain_shield","plain_wooden_shield","buckler"]:
			for left in [false,true]:
				audit_rim(r,left,shield,armor)
	for left in [false,true]:
		for weapon in ["sword","spear"]:
			loadout(r,left,"shield",weapon,"chestplate")
			for h in ([6] if weapon=="sword" else [0,4]):
				for clip in ["Idle","Walk","Guard","Jump","AirGuard","Jab","AirJab"]:
					for f in ([0,13] if clip.ends_with("Jab") else range(r.CLIPS[clip])):
						r.render(clip,f,h)
						var a:Vector2=r.primary_arm_pose.axis
						if left:a.x=-a.x
						var correct:=absf(a.normalized().y)<.2 and a.x*(1 if h==0 else -1)>0. if weapon=="spear" else a.normalized().y<-.99 and a.x*(1 if not left else -1)>0.
						var length:float=r.SPEAR_STAB_LENGTH if weapon=="spear" else r.SWORD_STAB_LENGTH
						check(correct and absf(a.length()-length)<.01,"Weapon carry axis/length changed %s %s %d %s %d"%[weapon,left,h,clip,f])
	# Confirm all southern slash styles register the same exact, mirrored
	# shield face mask and retain real overlaps for all three directions.
	for left in [false,true]:
		loadout(r,left,"shield","sword","chestplate")
		for heading in range(8):
			var max_overlap:=0
			for cut in Blade.CLIPS:
				for f in [4,6,9,11]:
					r.render(cut,f,heading,.12)
					var south:=heading in [1,2,3]
					check(r.trail_front_shield==south,"Foreground ribbon must be south-only sword slash")
					if not south:continue
					var exact:=true
					var overlap:=0
					var counted:=0
					var box:=r.pixels.get_used_rect()
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var p:=Vector2i(x,y)
							var on:=r.shield_cover_mask.get_pixelv(p).r>.5
							if on!=r.shield_face_pixels.has(screen(r,p)): exact=false
							if on:
								counted+=1
								if r.sweep_pigments.get_pixelv(p).a>.13: overlap+=1
					check(exact and counted==r.shield_face_pixels.size(),"Foreground mask diverges from final visible shield face")
					if overlap>max_overlap: max_overlap=overlap
					if f==9 and overlap>int(candidates.get([left,heading],["",0])[1]):
						candidates[[left,heading]]=[cut,overlap]
			if heading in [1,2,3]:
				check(max_overlap>0 and candidates.has([left,heading]),"No real native ribbon overlap with shield %s %d"%[left,heading])
			r.render("Jab",6,heading)
			check(not r.trail_front_shield,"Jab ribbon inherited foreground slash mask")
			r.render("Idle",0,heading)
			check(not r.trail_front_shield,"Idle retained foreground ribbon")
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await live()
	print("South shield and weapon depth audit: ",checks," checks, failures ",failures)
	quit(failures)

func settle()->void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

func live()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.paused=false
	game.settings.global_light=.38
	game.settings.distance=16.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.brightness=1.
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.mouse_in_window=false
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.player=Vector2(842,328)
	game.inventory.body.head="helmet"
	game.inventory.body.under="tunic"
	game.inventory.body.chest="chestplate"
	game.inventory.body.padding=""
	game.inventory.body.mail_layer=""
	game.inventory.body.outer="surcoat"
	game.inventory.appearance={"cloth":Color("445667"),"padding":Color("b8a37e"),"crest":"cross"}
	game.inventory.set_condition("sword",1.)
	game.inventory.set_condition("shield",1.)
	game.inventory.accessories.clear()
	game.inventory.accessories.append("lantern")
	game.inventory.set_condition("lantern",1.)
	var out:=OS.get_environment("TEMP").path_join("knightgame-weapon-depth")
	DirAccess.make_dir_recursive_absolute(out)
	var carry_only:bool="--carry-only" in OS.get_cmdline_user_args()
	var negative_control:bool="--negative-control" in OS.get_cmdline_user_args()
	var rendered_cases:=0
	for left in [false,true]:
		game.inventory.body.right_arm="shield" if left else "sword"
		game.inventory.body.left_arm="sword" if left else "shield"
		for heading in [1,2,3]:
			var key=[left,heading]
			if not carry_only:
				check(candidates.has(key),"Missing actual rendered shield candidate %s %d"%[left,heading])
			if not candidates.has(key): continue
			rendered_cases+=1
			game.direction=Vector2.from_angle(heading*TAU/8.)
			game.hold_direction=game.direction
			game.cut=Blade.CLIPS.find(candidates[key][0])
			game.swing=.13
			game.attack_pose_hold=true
			game._process(0.)
			await settle()
			var model:Rig=game.painting.knight
			check(model.trail_front_shield and game.light.get_shader_parameter("trail_shield_front"),"Production shader not bound to foreground shield")
			# Test-only negative control: deliberately suppress the production
			# foreground binding after observing it, so the two actual GPU
			# frames must fail the pixel comparator. No game code is altered.
			if negative_control:
				game.light.set_shader_parameter("trail_shield_front",false)
				game.zoom.set_shader_parameter("crest_sweep_alpha",0.)
				await settle()
			var yes:Image=game.lit.get_texture().get_image()
			var tags:Image=game.surface_buffer.get_texture().get_image()
			var top:=Vector2i(((game.player+game.painting.position)*.5).round())-Rig.ANCHOR
			root.get_texture().get_image().save_png(out.path_join("slash-%s-%d-front.png"%[left,heading]))
			game.light.set_shader_parameter("trail_shield_front",false)
			game.zoom.set_shader_parameter("crest_sweep_alpha",0.)
			await settle()
			var no:Image=game.lit.get_texture().get_image()
			var changed:=0
			var unrelated:=0
			var overlap:=0
			var box:=model.pixels.get_used_rect()
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var p:=Vector2i(x,y)
					var at:=top+p
					if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(at):continue
					var tag:=tags.get_pixelv(at).b
					if tag<=.375 or tag>=.475:continue
					var mask:=model.shield_cover_mask.get_pixelv(p).r>.5
					if mask and model.sweep_pigments.get_pixelv(p).a>.13: overlap+=1
					if yes.get_pixelv(at)!=no.get_pixelv(at):
						if mask: changed+=1
						else: unrelated+=1
			check(overlap>0 and changed>0,"Real GL output failed to paint sword trail on actual shield %s %d"%[left,heading])
			check(unrelated==0,"Real GL output modified non-shield actor pixels")
			root.get_texture().get_image().save_png(out.path_join("slash-%s-%d-behind.png"%[left,heading]))
			game.light.set_shader_parameter("trail_shield_front",true)
	if not carry_only:
		check(rendered_cases==6,"All six southern hand/direction combinations rendered")
		print("Southern foreground shield cases rendered: ",rendered_cases," / 6")
	game.attack_pose_hold=false
	game.swing=0.
	for left in [false,true]:
		game.inventory.body.right_arm="shield" if left else "sword"
		game.inventory.body.left_arm="sword" if left else "shield"
		game.direction=Vector2.from_angle((3 if left else 1)*TAU/8.)
		game._process(0.)
		await settle()
		root.get_texture().get_image().save_png(out.path_join("shield-rim-%s.png"%left))
	# Four actual gameplay crops in native lit-buffer coordinates, with
	# no authored image or illustration. Nearest-neighbor magnification.
	var crop_size:=Vector2i(128,96)
	var sheet:=Image.create_empty(crop_size.x*2,crop_size.y*2,false,Image.FORMAT_RGBA8)
	var carries:=[[false,"sword",6],[true,"sword",6],[false,"spear",0],[true,"spear",4]]
	for i in carries.size():
		var row:Array=carries[i]
		game.inventory.body.right_arm="shield" if row[0] else row[1]
		game.inventory.body.left_arm=row[1] if row[0] else "shield"
		game.inventory.set_condition(row[1],1.)
		game.direction=Vector2.from_angle(row[2]*TAU/8.)
		game._process(0.)
		await settle()
		var rig:Rig=game.painting.knight
		var axis:Vector2=rig.primary_arm_pose.axis
		if row[0]: axis.x=-axis.x
		check(rig.primary==row[1] and (axis.normalized().y<-.99 if row[1]=="sword" else absf(axis.normalized().y)<.2),"Actual game carry heading and weapon axis")
		root.get_texture().get_image().save_png(out.path_join("carry-%s-%s-%d.png"%row))
		var foot:=Vector2i(((game.player+game.painting.position)*.5).round())
		var rect:=Rect2i(foot-Vector2i(64,78),crop_size)
		var actual:Image=game.lit.get_texture().get_image()
		check(Rect2i(Vector2i.ZERO,actual.get_size()).encloses(rect),"Actual native carry crop fits renderer")
		if Rect2i(Vector2i.ZERO,actual.get_size()).encloses(rect):
			sheet.blit_rect(actual,rect,Vector2i(i%2*crop_size.x,i/2*crop_size.y))
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("actual-carry-comparison.png"))
