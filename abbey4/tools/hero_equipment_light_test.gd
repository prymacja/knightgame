extends SceneTree

# Actual stage and shader parameters, across both anatomical hands, every
# direction and clip. Optional proof dumps native pigment/material and
# exact GLES uniform coordinates; no export on Windows CI by default.
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func _initialize()->void:
	run.call_deferred()

func source_at(game,slot:int)->Vector4:
	return game.light.get_shader_parameter("hero_lamps")[slot]

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://hero-equipment-light-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	var r:Rig=game.painting.knight
	game.inventory.set_condition("torch",1.,false)
	game.inventory.set_condition("lantern",1.,false)
	game.player=game.plan.entry+Vector2(.6,1.3)
	game.direction=Vector2.RIGHT
	var foot:Vector2=(game.player-Vector2(0,12.)).snapped(Vector2(2,2))
	var known_extra:Vector2=game.player+Vector2(40,70)
	game.placed_lights=PackedVector2Array([known_extra])
	var preview:Dictionary={}
	var count:=0
	for loadout:Array in [["torch","shield",false],["shield","torch",false],["lantern","sword",false],["sword","lantern",false],["sword","shield",true],["torch","lantern",false],["torch","shield",true],["sword","shield",false]]:
		game.inventory.body.right_arm=loadout[0]
		game.inventory.body.left_arm=loadout[1]
		game.inventory.accessories.assign(["lantern"] if loadout[2] else [])
		r.lantern_lit=game.inventory.is_lit("lantern")
		r.equip(game.inventory.body,game.inventory.accessories)
		var hand_ids:Array[int]=[]
		if game.inventory.is_lit(loadout[0]): hand_ids.append(1)
		if game.inventory.is_lit(loadout[1]): hand_ids.append(-1)
		if loadout[2]: hand_ids.append(0)
		var centers:Dictionary={}
		for heading in range(8):
			for clip:Array in [["Idle",0],["Walk",2],["Guard",1],["Jab",7],["Across",5]]:
				r.render(clip[0],clip[1],heading,2.1)
				game.painting._bind_lamps(foot)
				check(game.light.get_shader_parameter("hero_lamp_count")==hand_ids.size(),"virtual source count wrong")
				check(game.light.get_shader_parameter("hero_sprite_foot")==foot,"virtual receiver not projected with the actor")
				var expected_world:=Vector4(foot.x,foot.y-39.,game.player.x,game.player.y) if not hand_ids.is_empty() else Vector4.ZERO
				check(game.light.get_shader_parameter("hand_lamp")==expected_world,"world light follows a virtual source")
				check(game.light.get_shader_parameter("hero_carried_extra")== (1 if hand_ids.size()>1 else -1),"wrong carried-extra exclusion")
				var extras:PackedVector2Array=game.light.get_shader_parameter("extra_lamps")
				check(extras[0]==known_extra,"independent fixture moved")
				if hand_ids.size()>1: check(extras[1]==game.player,"second carried world light moved")
				for k in hand_ids.size():
					var id:=hand_ids[k]
					check(r.self_light_cores.has(id),"actual virtual core lost when art occluded")
					var point:Vector2=foot+Vector2(r.self_light_cores.get(id,Vector2.ZERO))*2.
					var lamp:=source_at(game,k)
					check(Vector2(lamp.x,lamp.y)==point,"virtual source does not follow native wick")
					var item:String=loadout[0] if id==1 else loadout[1] if id==-1 else "lantern"
					check(lamp.w==(1. if item=="torch" else 0.),"torch pulse used for lantern")
					if id==0 and clip[0]!="Jab" and clip[0]!="Across":
						check(point.y<foot.y-60.,"mounted virtual light isn't above the head")
					centers[point]=true
				count+=1
				if "--preview" in OS.get_cmdline_user_args() and clip[0]=="Idle" and hand_ids.size()==1:
					var name:="%s_%d"%[count,heading]
					var mat:=r.relief.duplicate() as Image
					# Match ink.gdshader's hero material encoding, including flame.
					for y in mat.get_height():
						for x in mat.get_width():
							var c:=mat.get_pixel(x,y)
							if c.a>.42: mat.set_pixel(x,y,Color(c.r,c.g,.4+c.b*.045,1.))
					r.pixels.save_png("user://hero-"+name+"-art.png")
					mat.save_png("user://hero-"+name+"-mat.png")
					var lamp:=source_at(game,0)
					preview[name]={"label":str(loadout),"heading":heading,"anchor":[r.ANCHOR.x,r.ANCHOR.y],"source":[lamp.x-foot.x,lamp.y-foot.y,lamp.z,lamp.w]}
		if not hand_ids.is_empty(): check(centers.size()>3,"self light remains stationary across poses")
	# Explicitly extinguish both sources; the surrounding no-light baseline
	# and a separately placed light still retain their previous semantics.
	game.inventory.body.right_arm="torch"
	game.inventory.body.left_arm="lantern"
	game.inventory.set_condition("torch",0.,false)
	game.inventory.set_condition("lantern",0.,false)
	game.painting._bind_lamps(foot)
	check(game.light.get_shader_parameter("hero_lamp_count")==0,"empty lights still self-light")
	check(game.light.get_shader_parameter("extra_count")==1,"placed light lost after extinguishing")
	check(game.light.get_shader_parameter("hand_lamp")==Vector4.ZERO,"empty light still bound physical emitter")
	if not preview.is_empty():
		var output:=FileAccess.open("user://hero-proof.json",FileAccess.WRITE)
		output.store_string(JSON.stringify(preview))
		output.close()
	print("Hero equipment-light audit: ",count," poses; ",checks," checks; failures ",failures)
	quit(failures)
