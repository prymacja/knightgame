extends SceneTree

# The visual ribbon is drawn from the actual hurtbox instead of the retired
# oversized atlas, so every visual pixel is damaging and vice versa.
class AuditedRig extends "res://wardrobe.gd":
	var collision_before:PackedByteArray
	func sword_sweep_art() -> Image:
		collision_before=spark.get_data()
		return super()
var failures:=0
func check(ok:bool,message:String) -> void:
	if not ok:
		failures+=1
		if failures<20: push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var r:=AuditedRig.new()
	var poses:=0
	var contact_pixels:=0
	var weak_original:=0
	var colors:Dictionary={}
	var sheet:=Image.create_empty(8*88,6*80,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("27241f"))
	for reflected in [false,true]:
		r.look.right_arm="shield" if reflected else "sword"
		r.look.left_arm="sword" if reflected else "shield"
		for heading in 8:
			for clip in r.CLIPS:
				if r.CLIPS[clip]!=14: continue
				for frame in 14:
					r.render(clip,frame,heading,.12)
					var mask:Image=r.spark
					var ink:Image=r.sweep_pigments
					var before:=mask.get_data()
					if r.j.clip=="Jab":
						check(ink.get_data()==before,"Thrust appearance changed")
						continue
					check(mask.get_used_rect()==ink.get_used_rect(),"Visual boundary diverged from contact mask")
					var box:=mask.get_used_rect()
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var hit:=mask.get_pixel(x,y).a>.13
							var c:=ink.get_pixel(x,y)
							check((c.a>.13)==hit,"Visible/actual contact mismatch")
							if not hit: continue
							contact_pixels+=1
							if mask.get_pixel(x,y).a<.65: weak_original+=1
							check(c.a>.82,"Contact pixel visually too faint")
							colors[c.to_html()]=true
					check(r.spark.get_data()==r.collision_before,"Collision geometry was modified by art")
					poses+=1
			if not reflected:
				for row in 3:
					r.render(["Across","Rise","FallCut"][row],9,heading,.12)
					var box:=Rect2i(28,18,88,80)
					for variant in 2:
						var at:=Vector2i(heading*88,(row*2+variant)*80)
						var trail:Image=r.spark if variant==0 else r.sweep_pigments
						sheet.blend_rect(trail,box,at)
						sheet.blit_rect_mask(r.pixels,r.pixels,box,at)
	for item in ["torch","mace"]:
		r.look.right_arm=item
		r.look.left_arm="shield"
		for heading in 8:
			for clip in r.CLIPS:
				if r.CLIPS[clip]!=14: continue
				for f in [4,6,9,12]:
					r.render(clip,f,heading,.12)
					check(r.sweep_pigments.get_data()==r.spark.get_data(),"Other weapon trace changed")
	check(colors.size()>=4 and weak_original>0,"Original edge/inner pigment distinctions lost")
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("sword-trails-before-after.png"))
	print("Sword trail: ",poses," poses, ",contact_pixels," matching contact pixels, ",weak_original," formerly dim pixels, ",colors.size()," tones, failures ",failures)
	# Verify the actual rendered trail binding and fade at the final damaging
	# recovery pose. The CPU trace must remain active with a legible pigment.
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.direction=Vector2.RIGHT
	game.cut=0
	game.swing_duration=.495
	game.swing=.001
	game.attack_pose_hold=false
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm="shield"
	game.painting.trace_headless()
	check(game.painting.tracing,"Recovery contact window vanished")
	check(float(game.light.get_shader_parameter("trail_alpha"))>=.24-.001,"Damaging sword trail disappeared during recovery")
	check(game.light.get_shader_parameter("trail_sheet")==game.painting.knight.sweep_texture,"Renderer not bound to native sword trail")
	game.inventory.body.right_arm="mace"
	game.painting.trace_headless()
	check(float(game.light.get_shader_parameter("trail_alpha"))<.24,"Mace trail fade changed")
	game.inventory.body.right_arm="torch"
	game.painting.trace_headless()
	check(float(game.light.get_shader_parameter("trail_alpha"))==0.,"Torch white slash returned")
	print("Recovery trace/visibility failures ",failures)
	quit(failures)
