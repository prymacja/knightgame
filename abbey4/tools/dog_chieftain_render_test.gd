extends SceneTree
## Production atlas, height receiver, body-only contact and actual live
## pose/caster binding, plus detached Studio and physical Test controls.
const Kind=preload("res://enemy_kind.gd")
const Chief=preload("res://dog_chieftain.gd")
const Studio=preload("res://sprite_studio.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Layout=preload("res://expedition/layout.gd")
const ID="dog_chieftain"
const STEM="res://art/dog_chieftain_turn"
var checks:=0
var failures:=0
var graphical:=false
func check(ok:bool,what:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
	if graphical:await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if not graphical:return
	await frames(2)
	var path:=OS.get_temp_dir().path_join("dog-chieftain-"+label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual in-game capture "+label)
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
	stage.hud.set_process(false)
	stage.settings.distance=32.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage.settings.brightness=1.;stage.settings.global_light=0.
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var atlas:Resource=load(STEM+".tres")
	var spans:Dictionary=atlas.get_meta("clips")
	var cells:Array=atlas.get_meta("cells")
	var pivots:PackedVector2Array=atlas.get_meta("anchors")
	var ink:Image=(load(STEM+".png") as Texture2D).get_image()
	var spec:Image=(load(STEM+"_spec.png") as Texture2D).get_image()
	var height:Image=(load(STEM+"_receiver.png") as Texture2D).get_image()
	var full:BitMap=load(STEM+"_hit_mask.res")
	var body:BitMap=load(STEM+"_body_hit_mask.res")
	check(cells.size()==528 and pivots.size()==cells.size() and atlas.get_meta("directions")==8,"66 genuine pose cells in eight native headings")
	check(ink.get_size()==spec.get_size() and ink.get_size()==height.get_size() and full.get_size()==ink.get_size() and body.get_size()==ink.get_size(),"All physical and visible surfaces registered to identical atlas dimensions")
	var every:=true
	var omitted:=0
	var high:=0
	for clip in ["Idle","Walk","Stalk","Smash","Stab","Dash","Recoil","Fall"]:
		var span:Vector2i=spans[clip]
		for f in [0,span.y/2,span.y-1]:
			for h in 8:
				var r:Rect2i=cells[(span.x+f)*8+h]
				var crop:=ink.get_region(r)
				var rgba:=crop.get_data()
				var normal:=spec.get_region(r).get_data()
				var lift:=height.get_region(r).get_data()
				every=every and crop.get_used_rect().has_area()
				for y in r.size.y:
					for x in r.size.x:
						var n:=(y*r.size.x+x)*4
						var p:=r.position+Vector2i(x,y)
						var opaque:=rgba[n+3]>0
						every=every and rgba[n+3]==normal[n+3] and rgba[n+3]==lift[n+3] and full.get_bitv(p)==opaque and (not body.get_bitv(p) or opaque)
						if opaque:
							high=maxi(high,lift[n])
							if not body.get_bitv(p):omitted+=1
	check(every and high>112 and omitted>100,"Native pigment/material/height/full mask align; tall geometry and weapon-only contact exclusion witnessed")
	var rig:=Rig.new();rig.select_entity(ID)
	check(Kind.spawn_ids().has(ID) and rig.action()=="Smash" and rig.motions().has("Stab") and rig.motions().has("Dash") and rig.motions().has("Stalk"),"Registered admin card and unique native Studio motions")
	var studio:=Studio.new();root.add_child(studio);await frames()
	studio._set_body_type(ID);studio.playing=false;studio.turning=false;studio.clip="Smash";studio.clock=6.;studio.heading=2;studio._process(0.)
	check(studio.body_type==ID and studio.enemy_model.region==cells[(spans.Smash.x+6)*8+2],"Actual Studio selects native overhead impact cell")
	await capture("studio-smash")
	var area:=Area.new();area.configure_preview(studio.enemy_model,ID,{});root.add_child(area);await frames();area.set_physics_process(false)
	area.aim_valid=false;area.facing=Vector2.RIGHT;area.player=Vector2(300,220)
	var start:Vector2=area.player
	area.request_enemy_action("Stab")
	area.advance_preview(Chief.preview_duration("Stab")*.8,Vector2.ZERO,false,false)
	check(area.pose_clip=="Stab" and area.player.x>start.x,"Detached Test drives the native committed stab")
	await capture("test-stab")
	area.request_enemy_action("Idle");area.facing=Vector2.RIGHT;start=area.player
	area.request_enemy_action("Dash");area.advance_preview(Chief.preview_duration("Dash")*.80,Vector2.ZERO,false,false)
	check(area.pose_clip=="Dash" and area.player.x<start.x,"Detached retreat moves backward, not forward")
	area.request_enemy_action("Idle");area.advance_preview(.12,Vector2.LEFT,true,false)
	check(area.pose_clip=="Stalk" and area.guard_held,"Actual moving guard uses authored stalking cycle")
	area.queue_free();studio.queue_free();await frames()
	change_scene_to_file("res://game_flow.tscn");await frames();var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://chief-render-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	demo._enter_floor(Layout.BOSS_TWO_FLOOR);await frames()
	var stage=demo.stage;freeze(stage)
	var chief=stage.boss_actor()
	check(chief!=null and chief.creature==ID and stage.is_chieftain_boss(),"Actual authored Boss-2 instantiates new actor")
	if chief==null or chief.creature!=ID:quit(failures+1);return
	stage.floor_state.chieftain_awake=true
	stage.player=stage._resolve_player(chief.pos+Vector2(100,50))
	stage.inventory.body.left_arm="lantern";stage.inventory.set_condition("lantern",1.)
	var slot:int=stage.enemies.find(chief)
	var model:Dictionary=stage.SHADOW_VOXELS.get_meta("models")[ID]
	var bound:=true
	for motion in ["Idle","Walk","Stalk","Smash","Stab","Dash","Recoil","Fall"]:
		for heading in 8:
			var axis:=Vector2.from_angle(heading*TAU/8.)
			chief.hp=0. if motion=="Fall" else chief.max_hp
			chief.mode="dead" if motion=="Fall" else "stagger" if motion=="Recoil" else "wind" if motion in ["Smash","Stab","Dash"] else "walk" if motion in ["Walk","Stalk"] else "idle"
			chief.chief_move=motion.to_lower();chief.chief_shield=1.;chief.chief_guard_wait=0.;chief.hit_stun=0.
			chief.tactic="chief_stalk" if motion=="Stalk" else ""
			chief.turn_heading=heading;chief.strike=axis;chief.tactic_facing=axis;chief.recoil_facing=axis
			chief.timer=DeathPose.duration(ID)*.4 if motion=="Fall" else .1
			chief.stagger_time=.48;chief.stride=.25
			var info:Dictionary=stage.painting.enemy_shadow_pose(chief)
			stage._bind_actor_shadows()
			var pose:PackedInt32Array=stage.light.get_shader_parameter("actor_shadow_pose")
			var expected:int=int(model.first)+int(info.frame)+1
			var r:Rect2i=cells[int(info.frame)*8+heading]
			var p:Vector2=pivots[int(info.frame)*8+heading]
			var recv:Vector4=stage.light.get_shader_parameter("boss_receiver_rect")
			bound=bound and info.heading==heading and pose[slot]==expected and stage.light.get_shader_parameter("actor_shadow_double_mask")==1<<slot and stage.light.get_shader_parameter("actor_shadow_large_mask")==0 and stage.light.get_shader_parameter("chief_receiver_slot")==slot and recv==Vector4(r.position.x,r.position.y,r.size.x,r.size.y) and stage.light.get_shader_parameter("boss_receiver_origin")==chief.pos.snapped(Vector2(2,2))-p*2.
	check(bound,"All 64 directional live and collapse pose witnesses bind the matching physical caster and native-height receiver, not Basilisk scaling")
	chief.hp=chief.max_hp;chief.mode="idle";chief.timer=0.;chief.tactic="";chief.turn_heading=2;chief.tactic_facing=Vector2(1,1)
	chief.turn_heading=1
	stage.boss_bar._process(1.)
	stage._process(0.);await capture("boss2-idle")
	for move in ["smash","stab","dash"]:
		chief.mode="wind";chief.chief_move=move;chief.strike=Vector2(1,1);chief.turn_heading=1;chief.timer=.001
		stage._process(0.);await capture("boss2-"+move)
	chief.mode="walk";chief.tactic="chief_stalk";chief.strike=Vector2(1,1);chief.tactic_facing=Vector2(1,1);chief.turn_heading=1;chief.stride=.4
	stage._process(0.);await capture("boss2-stalk")
	check(stage.painting._body_contact_mask(chief,load(STEM+".png"))==body,"Production contact route uses body-only alpha mask")
	stage.enemies.erase(chief);stage._bind_actor_shadows()
	check(stage.light.get_shader_parameter("actor_shadow_double_mask")==0 and stage.light.get_shader_parameter("chief_receiver_slot")==-1,"Removing the boss clears only its distinct native receiver and double caster")
	print("Dog-Headed Chieftain render audit: ",checks," checks, ",failures," failures")
	quit(failures)
const DeathPose=preload("res://death_presentation.gd")
