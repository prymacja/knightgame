extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Horse=preload("res://horse_art.gd")
const Land=preload("res://expedition/wilderness_floor.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func audit_profile_polearms()->void:
	var r:=Rig.new()
	var mask:Image=load("res://art/horse_profile_depth.png").get_image()
	var all_registered:=true
	var total:=0
	var by_hand:=[0,0]
	var other:=true
	for hand in [1,-1]:
		var h:=4 if hand==1 else 0
		var axis:=Vector2.from_angle(h*TAU/8.)
		for weapon in ["spear","halberd"]:
			r.look.merge({"tunic":true,"chest":"chestplate","head":"helmet","right_arm":weapon if hand==1 else "shield","left_arm":"shield" if hand==1 else weapon},true)
			for i in range(16):
				var frame:=Horse.pose(axis,i>=4,(i-4+.5)/12.,(i+.25)/2.,Horse.COATS[i%Horse.COATS.size()])
				r.mounted_heading=h;r.mount_stirrups=frame.stirrups
				var clip:String=["Idle","Guard","Jab"][i%3]
				r.render(clip,8 if clip=="Jab" else 0,h,0.,axis)
				for variant in range(4):
					var gear:={"caparison":"horse_caparison" if variant&1 else "","armor":"horse_armor" if variant&2 else ""}
					var state:=Horse.equipped_pose(frame,gear,{})
					var foot:Vector2=state.rider
					var overlay:=Horse.far_polearm_overlay(Vector2.ZERO,foot,state,r)
					var repeated:=Horse.far_polearm_overlay(Vector2.ZERO,foot,state,r)
					all_registered=all_registered and repeated==overlay and Horse.profile_sources.size()<=4
					var native:Image=state.texture.get_image()
					var material:Image=state.material.get_image()
					var found:=0
					var expected:Dictionary={}
					var mask_origin:=Vector2i((variant*2+int(h==4))*Horse.CELL.x,i*Horse.CELL.y)
					for raw:Vector2i in r.profile_visible_item:
						var p:=Vector2i(r.pixels.get_width()-1-raw.x,raw.y) if r.mirror else raw
						var cell:=p-Rig.ANCHOR+Horse.ANCHOR+Vector2i(foot*.5)
						if not Rect2i(Vector2i.ZERO,Horse.CELL).has_point(cell):continue
						var old:Array=r.profile_visible_item[raw]
						if r.pixels.get_pixelv(p)!=old[0] or r.relief.get_pixelv(p)!=old[1]:continue
						var source:=Vector2i(state.region.position)+cell
						if (mask.get_pixelv(mask_origin+cell).a>.99 or state.get("profile_hood",[]).has(cell)) and native.get_pixelv(source).a>.99:
							expected[cell]=true
					if not overlay.is_empty():
						var ink:Image=overlay.ink.get_image()
						var spec:Image=overlay.material.get_image()
						var box:Rect2i=overlay.box
						for y in range(box.size.y):
							for x in range(box.size.x):
								var p:=Vector2i(x,y)
								if ink.get_pixelv(p).a<=0.:
									all_registered=all_registered and spec.get_pixelv(p).a==0.
									continue
								var cell:=box.position+p
								var source:=Vector2i(state.region.position)+cell
								all_registered=all_registered and expected.has(cell) and ink.get_pixelv(p)==native.get_pixelv(source) and spec.get_pixelv(p)==material.get_pixelv(source)
								found+=1
					all_registered=all_registered and found==expected.size()
					total+=found
					by_hand[0 if hand==1 else 1]+=found
			for view in [-1,0,1,2,3,4,5,6,7]:
				if view==h:continue
				r.mounted_heading=view
				r.render("Idle",0,maxi(view,0))
				other=other and r.profile_item.is_empty() and r.profile_visible_item.is_empty()
	check(all_registered and total>200 and by_hand[0]>0 and by_hand[1]>0,"Exact final far polearm overlaps use only native equipped horse head pigment and material: %s"%[by_hand])
	check(other,"Other mount headings, near polearm and on-foot art retain original compositing")

func run()->void:
	audit_profile_polearms()
	var r:=Rig.new()
	var foreground:=Horse.FORE.get_image()
	var covers:=true
	var overlaps:=[0,0]
	var other:=true
	for left_shield:bool in [true,false]:
		var h:=3 if left_shield else 1
		var axis:=Vector2.from_angle(h*TAU/8.)
		for shield:String in Rig.SHIELDS:
			r.look.merge({"tunic":true,"chest":"chestplate","head":"helmet","right_arm":"sword" if left_shield else shield,"left_arm":shield if left_shield else "sword","crest":"cross"},true)
			for i in 16:
				var pose:=Horse.pose(axis,i>=4,(i-4+.5)/12.,(i+.25)/2.)
				r.mounted_heading=h
				r.mount_stirrups=pose.stirrups
				r.render("Idle",0,h)
				if not r.mounted_shield_box.has_area():covers=false;continue
				var ink:Image=r.mounted_shield_pixels
				var mat:Image=r.mounted_shield_material
				var count:=0
				for y in ink.get_height():
					for x in ink.get_width():
						var p:=Vector2i(x,y)+r.mounted_shield_box.position
						var canonical:=Vector2i(r.pixels.get_width()-1-p.x,p.y) if r.mirror else p
						var visible:=ink.get_pixel(x,y).a>.99
						covers=covers and visible==r.shield_face_pixels.has(canonical) and (mat.get_pixel(x,y).a>.99)==visible
						if not visible:continue
						count+=1
						covers=covers and ink.get_pixel(x,y)==r.pixels.get_pixelv(p) and mat.get_pixel(x,y)==r.relief.get_pixelv(p)
						var q:=Vector2i(p-Rig.ANCHOR+Horse.ANCHOR)+Vector2i(Vector2(pose.rider)*.5)
						if Rect2i(Vector2i.ZERO,Horse.CELL).has_point(q) and foreground.get_pixelv(Vector2i(pose.region.position)+q).a>.99:overlaps[0 if left_shield else 1]+=1
				covers=covers and count==r.shield_face_pixels.size()
			for other_heading:int in [-1,0,2,4,5,6,7,1 if left_shield else 3]:
				r.mounted_heading=other_heading
				r.render("Idle",0,maxi(0,other_heading))
				other=other and not r.mounted_shield_box.has_area()
	check(covers and overlaps[0]>0 and overlaps[1]>0,"Every native mounted shield variant retains exact final visible face and material; actual horse-head overlaps %s"%[overlaps])
	check(other,"No extra shield layer on foot, on other headings or on the opposite hand")
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://mounted-shield-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await settle()
	demo.run.horse_owned=true
	demo.run.horse_coat="brown"
	demo._travel("world")
	await settle()
	var world=demo.stage
	var encounter:Dictionary={"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":world.player,"return_zoom":world.zoom,"bandit_pool_v1":true,"state":Land.new_state()}
	demo._enter_wilderness(encounter,"entry")
	await settle()
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false);demo.set_process(false)
	stage.enemies.clear()
	if stage.follower_party!=null:stage.follower_party.actors.clear()
	demo.run.minutes=720.
	var out:=OS.get_temp_dir().path_join("mounted-shield-audit")
	DirAccess.make_dir_recursive_absolute(out)
	for left_shield:bool in [true,false]:
		var h:=3 if left_shield else 1
		var axis:=Vector2.from_angle(h*TAU/8.)
		stage.horse_drive.reset(axis)
		stage.direction=axis
		stage.velocity=Vector2.ZERO
		stage.inventory.body.left_arm="shield" if left_shield else "sword"
		stage.inventory.body.right_arm="sword" if left_shield else "shield"
		stage._process(0.)
		stage.painting.queue_redraw()
		await settle()
		var knight=stage.painting.knight
		check(knight.mounted_shield_box.has_area(),"Actual mounted combat draws %s-hand shield above horse"%["left" if left_shield else "right"])
		if DisplayServer.get_name()!="headless":
			var color:Image=stage.world_buffer.get_texture().get_image()
			var material:Image=stage.surface_buffer.get_texture().get_image()
			root.get_texture().get_image().save_png(out.path_join("mounted-shield-%s.png"%["left" if left_shield else "right"]))
			# Disable only the tiny second pass for one deterministic render;
			# all poses and horse sheets remain identical.
			var rect:Rect2i=knight.mounted_shield_box
			knight.mounted_shield_box=Rect2i()
			stage.painting.queue_redraw()
			await settle()
			var old_color:Image=stage.world_buffer.get_texture().get_image()
			var old_material:Image=stage.surface_buffer.get_texture().get_image()
			knight.mounted_shield_box=rect
			stage.painting.queue_redraw()
			await settle()
			check(color.get_data()!=old_color.get_data() and material.get_data()!=old_material.get_data(),"Real horse-head foreground pixels change in both pigment and material: %s"%left_shield)
	for hand in [1,-1]:
		var h:=4 if hand==1 else 0
		var axis:=Vector2.from_angle(h*TAU/8.)
		stage.horse_drive.reset(axis)
		stage.direction=axis
		stage.inventory.body.right_arm="spear" if hand==1 else "shield"
		stage.inventory.body.left_arm="shield" if hand==1 else "spear"
		stage._process(0.)
		stage.painting.queue_redraw()
		await settle()
		var knight=stage.painting.knight
		var profile:=Horse.far_polearm_overlay(stage.player,stage.player_combat_foot(),stage.horse_pose(),knight)
		check(not profile.is_empty(),"Actual arena uses far polearm head occlusion on heading %d"%h)
		if DisplayServer.get_name()!="headless":
			var color:Image=stage.world_buffer.get_texture().get_image()
			var material:Image=stage.surface_buffer.get_texture().get_image()
			root.get_texture().get_image().save_png(out.path_join("mounted-far-polearm-%d.png"%h))
			# Suppress precisely the new visual pass for a paired render.
			knight.profile_item=""
			stage.painting.queue_redraw()
			await settle()
			var old_color:Image=stage.world_buffer.get_texture().get_image()
			var old_material:Image=stage.surface_buffer.get_texture().get_image()
			root.get_texture().get_image().save_png(out.path_join("mounted-far-polearm-old-%d.png"%h))
			knight.profile_item="polearm"
			stage.painting.queue_redraw()
			await settle()
			var rect:=Horse.far_polearm_rect(stage.player,profile)
			var top:=Vector2i(((rect.position+stage.painting.position)*.5).floor())
			var native_box:=Rect2i(top,Vector2i(rect.size*.5)).grow(1)
			var confined:=true
			var changed_ink:=0
			var changed_mat:=0
			for y in range(color.get_height()):
				for x in range(color.get_width()):
					if color.get_pixel(x,y)!=old_color.get_pixel(x,y):
						changed_ink+=1
						confined=confined and native_box.has_point(Vector2i(x,y))
					if material.get_pixel(x,y)!=old_material.get_pixel(x,y):
						changed_mat+=1
						confined=confined and native_box.has_point(Vector2i(x,y))
			check(confined and changed_ink>0 and changed_mat>0,"Actual far polearm changes confined to the paired native head overlay, heading %d (%d ink/%d material)"%[h,changed_ink,changed_mat])
	# A true held attack, rather than requesting a static Jab pose.
	# Check both physical weapon hands when the forward charge settles.
	for hand in [1,-1]:
		var h:=4 if hand==1 else 0
		var axis:=Vector2.from_angle(h*TAU/8.)
		stage.phase=stage.Phase.FIGHT
		stage.stamina=100.;stage.hp=100.
		stage.horse_drive.reset(axis);stage.direction=axis
		stage.inventory.body.right_arm="spear" if hand==1 else "shield"
		stage.inventory.body.left_arm="shield" if hand==1 else "spear"
		stage.inventory.set_condition("spear",1.,false)
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
		event.position=Vector2(640,360);event.global_position=event.position
		root.push_input(event,true)
		for i in range(24):stage._knight(1./60.,Vector2.ZERO,false)
		stage.direction=axis
		stage.charge_axis=axis
		stage.painting.trace_headless(true)
		var knight=stage.painting.knight
		var state:Dictionary=stage.horse_pose()
		var result:=Horse.far_polearm_overlay(stage.player,stage.player_combat_foot(),state,knight)
		var repeat:=Horse.far_polearm_overlay(stage.player,stage.player_combat_foot(),state,knight)
		check(stage.mounted_charge_active() and knight.j.clip=="Jab" and knight.j.frame>=7 and not result.is_empty() and result==repeat,"Actual held charge retains far head occlusion and reuses unchanged textures, heading %d"%h)
		if DisplayServer.get_name()!="headless":
			stage._process(0.);stage.painting.queue_redraw()
			await settle()
			root.get_texture().get_image().save_png(out.path_join("charge-far-polearm-%d.png"%h))
		event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.pressed=false
		event.position=Vector2(640,360);event.global_position=event.position
		root.push_input(event,true)
	demo._open_surface("town",Vector2(650,520))
	await settle()
	var town=demo.stage
	town.set_process(false);town.set_physics_process(false)
	town.inventory.horse_gear.assign({"caparison":"horse_caparison","armor":"horse_armor"})
	for hand in [1,-1]:
		var h:=4 if hand==1 else 0
		town.facing=Vector2.from_angle(h*TAU/8.)
		town.inventory.body.right_arm="spear" if hand==1 else "shield"
		town.inventory.body.left_arm="shield" if hand==1 else "spear"
		town.queue_redraw()
		await settle()
		check(town.uses_horse() and town.knight.profile_item=="polearm" and not town.knight.profile_overlay.is_empty(),"Actual travel/settlement draws equipped horse head above far polearm, heading %d"%h)
		if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(out.path_join("town-far-polearm-%d.png"%h))
	print("Mounted shield foreground: ",checks," checks, ",failures," failures")
	quit(failures)
