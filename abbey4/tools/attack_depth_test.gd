extends SceneTree

# Audit the same native rig used by the game. Compare immediately before and
# after the local depth resolve, including the registered material/crest data.
class AuditedRig extends "res://wardrobe.gd":
	var checked := 0
	var overlaps := 0
	var failures := 0
	var by_weapon := {"torch":0,"sword":0,"mace":0,"spear":0}
	func resolve_strike_depth() -> void:
		var expected := {}
		if strike_depth:
			for at in shield_visible:
				if strike_ink.has(at): expected[at]=strike_ink[at]
		if expected.is_empty():
			super()
			return
		# Every covered pixel must be the actual composed striking arm/weapon,
		# not a duplicated sprite or a surviving shield crest/material texel.
		var before:Image=pixels.duplicate()
		var old_relief:Image=relief.duplicate()
		var old_crest:Dictionary=visible_stamps.duplicate()
		for at in expected:
			before.set_pixelv(at,expected[at][0])
			old_relief.set_pixelv(at,expected[at][1])
			old_crest.erase(at)
		super()
		if before.get_data()!=pixels.get_data() or old_relief.get_data()!=relief.get_data() or old_crest!=visible_stamps:
			failures+=1
			if failures<8: push_error("Incorrect local attack depth %s %s %s %s"%[primary,j.clip,j.side,j.frame])
		checked+=1
		overlaps+=expected.size()
		by_weapon[primary]+=expected.size()

var failures:=0
func check(ok:bool,message:String) -> void:
	if not ok:
		failures+=1
		if failures<20: push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--timing-only" in OS.get_cmdline_user_args():
		await live_timing()
		quit(failures)
		return
	var r:=AuditedRig.new()
	r.look.crest="keep"
	var poses:=0
	var exhaustive:bool="--exhaustive" in OS.get_cmdline_user_args()
	var attack_clips:Array=r.CLIPS.keys().filter(func(c):return r.CLIPS[c]==14)
	var sample:=Image.create_empty(14*64,8*64,false,Image.FORMAT_RGBA8)
	sample.fill(Color("27241f"))
	for item in ["torch","sword","mace","spear"]:
		for shield in r.SHIELDS:
			for reflected in [false,true]:
				r.look.right_arm=shield if reflected else item
				r.look.left_arm=item if reflected else shield
				for heading in 8:
					# Test all combinations at chosen attack boundaries and
					# full trajectories on representative standard shield
					# poses. Every attack clip is exercised; --exhaustive
					# retains the original full Cartesian product.
					var full:bool=exhaustive or (shield=="shield" and (item=="sword" or heading==2))
					var selected:int=posmod(r.SHIELDS.find(shield)+["torch","sword","mace","spear"].find(item)*2+heading+int(reflected)*3,attack_clips.size())
					var clips:Array=attack_clips if full else [attack_clips[selected]]
					for clip in clips:
						var frames:Array=range(14) if full else [0,1,7,12,13]
						for frame in frames:
							r.render(clip,frame,heading,.12)
							check(r.strike_depth==(frame>0 and frame<13 and (reflected or heading not in [3,4])),"Missing attack depth policy")
							poses+=1
					# Rest and guard must not receive attack layering.
					for clip in ["Idle","Walk","Guard","Jump","Fall"]:
						r.render(clip,0,heading,.12)
						check(not r.strike_depth and r.strike_ink.is_empty() and r.shield_visible.is_empty(),"Nonattack pose was altered")
						poses+=1
					if item=="torch" and shield=="shield" and reflected:
						for f in 14:
							r.render("Across",f,heading,.12)
							sample.blit_rect_mask(r.pixels,r.pixels,Rect2i(40,32,64,62),Vector2i(f*64,heading*64))
				print("Audited ",item," + ",shield," reflected=",reflected," poses=",poses, " overlap=",r.overlaps)
	# Check the surcoat's split sleeve and naked arm paths too.
	for outfit in ["","mail","gambeson"]:
		r.look.chest=outfit
		r.look.tunic=outfit!=""
		r.look.surcoat=outfit!=""
		for reflected in [false,true]:
			for item in ["sword","torch","mace","spear"]:
				r.look.right_arm="shield" if reflected else item
				r.look.left_arm=item if reflected else "shield"
				for heading in 8:
					for clip in (["Across","RiseReverse","AirJab"] if exhaustive else [["Across","RiseReverse","AirJab"][posmod(heading+int(reflected),3)]]):
						for frame in ([2,4,6,9,12] if exhaustive else [2,6,9,12]):
							r.render(clip,frame,heading,.12)
							poses+=1
	for item in r.by_weapon:
		check(r.by_weapon[item]>0,"No overlapping cases tested for "+item)
	check(r.failures==0,"Pigment, material or crest mismatch")
	sample.resize(sample.get_width()*2,sample.get_height()*2,Image.INTERPOLATE_NEAREST)
	sample.save_png(OS.get_temp_dir().path_join("attack-depth-native.png"))
	print("Depth audit (",("exhaustive" if exhaustive else "CI pairwise + full trajectories"),"): ",poses," poses; ",r.checked," overlapping poses; ",r.overlaps," restored pixels; ",r.by_weapon)
	await live_timing()
	quit(failures)

func live_timing()->void:
	# Actual physics entry point: clock, held frame, and recovery remain coupled.
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false)
	g.set_physics_process(false)
	g.paused=false
	g.settings.godmode=true
	g.settings.attack_speed=1.
	g.settings.attack_linger_frames=6.
	g.enemies.clear()
	g.exploration=true
	g.phase=g.Phase.FIGHT
	g.player=Vector2(824,-850)
	g.direction=Vector2.RIGHT
	g.mouse_in_window=false
	var durations:Dictionary={}
	for type in ["sword","mace","spear","torch","sword+torch","torch+ sword"]:
		var arms:PackedStringArray=type.split("+")
		g.inventory.body.right_arm=arms[0].strip_edges()
		g.inventory.body.left_arm=arms[1].strip_edges() if arms.size()>1 else "shield"
		for stab in [false,true]:
			g.swing=0.
			g.attack_linger_frames_left=0
			g.attack_pose_hold=false
			g.attack_queue=.3
			g.queued_stab=stab
			g.attack_held=false
			var frames:=0
			var held_ticks:=0
			var previous:float=0.
			for tick in 100:
				g._knight(1./60.,Vector2.ZERO,false)
				frames+=1
				if g.attack_pose_hold: held_ticks+=1
				if g.swing<=0: break
				var phase:float=g.swing_phase()
				check(phase>=previous-.03,"Attack phase reversed")
				previous=phase
			check(held_ticks==6,"Pose linger changed for "+type)
			durations[type+str(stab)]=frames
			# Configured release schedule plus the exact six held ticks.
			# Sword+torch uses the steel attack, regardless of handedness.
			var expected_weapon:String="sword" if arms.size()>1 else arms[0].strip_edges()
			var expected_frames:=ceili(g.Cut.attack_duration(expected_weapon,stab)*60.)+6
			check(frames==expected_frames,"60 Hz %s alternate %s uses configured duration + six held ticks: %d != %d"%[type,stab,frames,expected_frames])
	for stab in [false,true]:
		var suffix:=str(stab)
		var sword:int=durations["sword"+suffix]
		check(durations["sword+torch"+suffix]==sword and durations["torch+ sword"+suffix]==sword,"Steel weapon rate changed")
		check(durations["torch"+suffix]==sword,"Torch strike speed differs from sword")
	check(durations["macefalse"]<durations["swordfalse"],"Normal mace is slightly faster than sword")
	check(durations["macetrue"]>durations["swordfalse"],"Charged mace is slower than sword")
	check(durations["spearfalse"]>durations["swordtrue"],"Spear thrust is slower than sword stab")
	# Spear sweep .56s is intentionally a little faster than sword .585s.
	check(durations["speartrue"]<durations["swordfalse"],"Configured spear sweep is slightly faster than ordinary sword")
	print("60 Hz physics attack durations: ",durations,"; failures ",failures)
