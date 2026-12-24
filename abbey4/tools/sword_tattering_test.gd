extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Settings=preload("res://tuning.gd")
var failures:=0
var samples:=0

func check(ok:bool,message:String) -> void:
	if not ok:
		failures+=1
		if failures<=15: push_error(message)

func _initialize() -> void:
	run.call_deferred()

func button_named(parent:Node,caption:String) -> Button:
	for node in parent.find_children("*","Button",true,false):
		if node.text==caption: return node
	return null

func run() -> void:
	var r:=Rig.new()
	# Every slider setting: stable, monotonic weathering and intact newest steel.
	for y in range(24,78,3):
		for x in range(28,92,3):
			for radial in [85,180,244]:
				for age in [0,50,100,150,180,196,211,226,240,255]:
					var previous:=true
					for strength in range(0,101,5):
						r.set_sword_tattering(strength/100.)
						var kept:=r.sword_tatter_keeps(Vector2i(x,y),age,radial)
						check(previous or not kept,"Increasing tattering added an ink pixel")
						if age==255: check(kept,"Maximum tattering erased new steel")
						previous=kept
						samples+=1
	var poses:=0
	# Both hands, all headings, all strike clips and held/recovering frames.
	# Each variant shares the same actual steel motion, while old contact
	# follows the visible art. Test reused poses without flushing the caches.
	for reflected in [false,true]:
		r.look.right_arm="shield" if reflected else "sword"
		r.look.left_arm="sword" if reflected else "shield"
		for heading in 8:
			for clip in r.CLIPS:
				if r.CLIPS[clip]!=14 or clip=="Jab" or clip=="AirJab": continue
				for f in [6,9,12]:
					var masks:Array=[]
					var moving:PackedByteArray
					var prior:=0
					for strength in [0,25,50,75,100,0]:
						r.set_sword_tattering(strength/100.)
						check(r.render(clip,f,heading,.12),"Same-pose setting did not invalidate rig render")
						check(r.split_sword_sweep,"Sword sweep missing")
						var ink:=r.sweep_pigments
						var mask:=r.spark
						var motion:=r.sword_motion_regions(3,9)
						var contact:=0
						for y in range(mask.get_used_rect().position.y,mask.get_used_rect().end.y):
							for x in range(mask.get_used_rect().position.x,mask.get_used_rect().end.x):
								var p:=Vector2i(x,y)
								var hit:=mask.get_pixelv(p).a>.13
								check(hit==(ink.get_pixelv(p).a>.13) and hit==(r.sword_zone_at(p)!=r.SwordZone.NONE),"Visible/lingering contact mismatch")
								if hit: contact+=1
						if masks.is_empty():
							moving=motion.get_data()
							masks=[mask.get_data(),ink.get_data(),r.sword_regions.get_data()]
						elif strength==0:
							check(mask.get_data()==masks[0] and ink.get_data()==masks[1] and r.sword_regions.get_data()==masks[2],"Returning to baseline did not recover exact cached pixels")
						else: check(contact<=prior,"Stronger weathering added old contact")
						check(motion.get_data()==moving,"Slider altered full moving-steel collision")
						prior=contact
						if f<=9:
							var seg:=r.sword_segment(float(f-3)/6.)
							for i in 21:
								var p:=Vector2i(seg[0].lerp(seg[1],float(i)/20.).round())
								if r.mirror: p.x=-p.x-1
								p+=r.ANCHOR
								check(r.sword_zone_at(p)!=r.SwordZone.NONE and ink.get_pixelv(p).to_html(false) in ["f4e8cc","fff5dd"],"Actual leading edge no longer solid")
						poses+=1
	# Live menu, persistent values, reset defaults, and actual game entry path.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	var tuning=flow.tuning
	button_named(tuning.main_page,"Settings").pressed.emit()
	check(tuning.tabs.current_tab==0 and not tuning.sliders.has("sword_tattering") and not tuning.sliders.has("wear"),"Hidden metrics have no Visuals or Mechanics sliders")
	tuning.values.sword_tattering=.75
	tuning.values.wear=.4
	var path:="user://sword-tattering-test.json"
	tuning.path=path
	button_named(tuning.settings_page,"Save").pressed.emit()
	var saved=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved is Dictionary and is_equal_approx(saved.sword_tattering,.75) and is_equal_approx(saved.wear,.4),"Hidden values survive save")
	var reloaded:=Settings.new()
	reloaded.path=path
	root.add_child(reloaded)
	check(not reloaded.sliders.has("sword_tattering") and not reloaded.sliders.has("wear") and is_equal_approx(reloaded.values.sword_tattering,.75) and is_equal_approx(reloaded.values.wear,.4),"Saved hidden values reload without controls")
	reloaded.queue_free()
	button_named(tuning.settings_page,"Reset defaults").pressed.emit()
	check(tuning.values.sword_tattering==0. and tuning.values.wear==1.,"Reset defaults also resets hidden settings")
	tuning.values.sword_tattering=.75
	tuning.escape()
	flow.open_destination("dungeon") # Developer-only combat fixture.
	await process_frame
	await process_frame
	var game=flow.active
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.cut=0
	game.swing_duration=.495
	game.swing=.1824
	game.attack_pose_hold=true
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm="shield"
	game.painting.trace_headless()
	var knight:Rig=game.painting.knight
	check(knight.sword_tatter_percent==0 and knight.split_sword_sweep and knight.j.frame==9,"Full sharpness must override Studio preview preference")
	var clean:=knight.sweep_pigments.get_data()
	var steel:=knight.sword_motion_regions(3,9).get_data()
	game.inventory.set_condition("sword",.25,false)
	game.painting.trace_headless()
	check(knight.sword_tatter_percent==75 and knight.sweep_pigments.get_data()!=clean,"Sharpness did not refresh held strike")
	check(knight.sword_motion_regions(3,9).get_data()==steel,"Condition altered real moving steel")
	var hard:=knight.sweep_pigments.get_data()
	tuning.values.sword_tattering=0.
	game.painting.trace_headless()
	check(knight.sweep_pigments.get_data()==hard,"Hidden Studio preview value changed live durability art")
	game.inventory.set_condition("sword",0.,false)
	game.painting.trace_headless()
	check(knight.sword_tatter_percent==100,"Zero sharpness does not reach maximum weathering")
	game.inventory.set_condition("sword",1.,false)
	game.painting.trace_headless()
	check(knight.sweep_pigments.get_data()==clean,"Sharpening did not restore cached clean art")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Sword tattering: ",samples," monotonic samples; ",poses," pose variants; hidden settings, Save, reload, reset and cached held strikes; failures ",failures)
	quit(failures)
