extends SceneTree
# Real Dungeon Demo entry, production atlas/material/mask and voxel frame binding.
var checks:=0
var failures:=0
var game
var graphical:=false
var output:String
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
func _initialize()->void:
	run.call_deferred()
func settle()->void:
	game._process(0.)
	if graphical:
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
func width(b:Array)->float:return float(b[4])-float(b[1])
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	output=OS.get_temp_dir().path_join("knightgame-dragon-wings")
	if graphical:DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	await process_frame
	game=current_scene.active
	game.set_process(false)
	game.set_physics_process(false)
	game.settings.global_light=0.
	game.settings.distance=16.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.brightness=1.
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.settings.style="Default"
	game.mouse_in_window=false
	game.paused=false
	game.phase=game.Phase.FIGHT
	game.inventory.add_to_backpack("torch")
	game.inventory.set_condition("torch",1.)
	game.inventory.body.left_arm="torch"
	game.enemies.clear()
	var models:Dictionary=game.SHADOW_VOXELS.get_meta("models")
	var tile:=Vector2i(128,128)
	for kind:String in ["dragon","drake"]:
		var stem:="amphisbaena" if kind=="dragon" else "drake_turn"
		var atlas:Resource=load("res://art/"+stem+".tres")
		var color:Texture2D=load("res://art/"+stem+".png")
		var normal:Texture2D=load("res://art/"+stem+"_spec.png")
		var mask:BitMap=load("res://art/"+stem+"_hit_mask.res")
		var cells:Array=atlas.get_meta("cells")
		var anchors:PackedVector2Array=atlas.get_meta("anchors")
		var n:=16 if kind=="dragon" else 8
		var count:=104 if kind=="dragon" else 78
		var attack_start:=60 if kind=="dragon" else 28
		check(cells.size()==count*n and anchors.size()==count*n,"%s complete original pivots and headings"%kind)
		check(color.get_size()==normal.get_size() and mask.get_size()==Vector2i(color.get_size()),"%s paired native material and hit mask size"%kind)
		var aabb:=Rect2i(Vector2i.ZERO,Vector2i(color.get_size()))
		check(cells.all(func(r):return r.has_area() and aabb.encloses(r)),"%s all native poses fit atlas"%kind)
		var source:Image=color.get_image()
		var material:Image=normal.get_image()
		if kind=="drake":
			var palette:Image=(load("res://art/drake_turn_palette.png") as Texture2D).get_image()
			var resting_pixels:=0
			var open_pixels:=0
			for k in cells.size():
				var pose:=k/8
				var folded:=pose<28 or (pose>=58 and pose<=66) or pose>=75 or pose in [28,57]
				var rect:Rect2i=cells[k]
				for y in rect.size.y:
					for x in rect.size.x:
						var p:=palette.get_pixelv(rect.position+Vector2i(x,y))
						if p.a>.5 and roundi(p.r*255.)==3:
							if folded:resting_pixels+=1
							else:open_pixels+=1
			check(resting_pixels==0 and open_pixels>1000,"Drake no visible membrane in any resting pose or closed endpoints; distinct flared membranes on attack and reflexive death flare")
		var bounds:Array=models[kind].bounds
		var quiet_max:=0.
		var open_max:=0.
		for i in attack_start:quiet_max=maxf(quiet_max,width(bounds[i]))
		for i in range(attack_start,int(bounds.size())):open_max=maxf(open_max,width(bounds[i]))
		check(open_max>=quiet_max*1.6 and width(bounds[-1])<=quiet_max,"%s physical wing span folds in rest/walk/recovery, flares in strike %s -> %s"%[kind,quiet_max,open_max])
		var poses:Array=[0,44,68,74,85,91] if kind=="dragon" else [0,16,36,44,53,60]
		for i:int in poses:
			for h in n:
				var rect:Rect2i=cells[i*n+h]
				var equal:=true
				for y in rect.size.y:
					for x in rect.size.x:
						var at:=rect.position+Vector2i(x,y)
						var a:=source.get_pixelv(at).a
						if a!=material.get_pixelv(at).a or mask.get_bitv(at)!=(a>.13):equal=false
				check(equal,"%s pose %d heading %d identical color/material/mask coverage"%[kind,i,h])
		game.enemies.clear()
		var d=game.Devil.new()
		game._configure_enemy(d,kind)
		d.pos=Vector2(842,328)
		game.enemies.append(d)
		var page:=Image.create_empty(tile.x*8,tile.y*6,false,Image.FORMAT_RGBA8) if graphical else null
		for h in 8:
			var aim:=Vector2.from_angle(h*TAU/8.)
			game.player=d.pos+aim*96.
			game.direction=-aim
			d.strike=aim
			d.facing=1. if aim.x>=0. else -1.
			for row in 6:
				d.mode=["idle","walk","wind","wind","recover","recover"][row]
				if kind=="drake" and row==5:d.mode="stagger"
				if kind=="dragon" and row==3:d.mode="lunge"
				d.hp=d.max_hp
				d.hurt=0.
				d.stride=1.5
				d.recoil_facing=aim
				game.clock=.6
				var wind:float=game.BITE_WIND if kind=="dragon" else game.EnemyKind.profile(kind).wind
				var recover:float=.47 if kind=="dragon" else game.EnemyKind.profile(kind).recover
				d.timer=[0.,0.,wind*.55,wind*.01,recover*.42,0.][row]
				if d.mode=="stagger":d.timer=d.stagger_time*.5
				if d.mode=="lunge":d.timer=.135
				await settle()
				var info:Dictionary=game.painting.enemy_shadow_pose(d)
				var frames:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
				check(int(info.heading)==h and frames[0]==int(models[kind].first)+int(info.frame)+1,"%s actual phase %s heading %d matching silhouette and shadow pose %s"%[kind,d.mode,h,info])
				if graphical:
					var foot:=Vector2i(((d.pos+game.painting.position)*.5).round())
					var rect:=Rect2i(foot-Vector2i(64,94),tile)
					var tags:Image=game.surface_buffer.get_texture().get_image()
					var lit:Image=game.lit.get_texture().get_image()
					var pixels:=0
					var lit_pixels:=0
					for y in rect.size.y:
						for x in rect.size.x:
							var at:=rect.position+Vector2i(x,y)
							if absf(tags.get_pixelv(at).b-.59)>.008:continue
							pixels+=1
							if lit.get_pixelv(at).get_luminance()>.025:lit_pixels+=1
					check(pixels>100 and lit_pixels>20,"%s actual registered lit silhouette %d/%d"%[kind,pixels,lit_pixels])
					page.blit_rect(lit,rect,Vector2i(h*tile.x,row*tile.y))
					if h in [0,4] and row in [0,3,5]:root.get_texture().get_image().save_png(output.path_join("%s-%d-%d.png"%[kind,h,row]))
		if graphical:page.save_png(output.path_join(kind+"-actual-render.png"))
	print("Dragon wings test: ",checks," checks, failures ",failures)
	quit(failures)
