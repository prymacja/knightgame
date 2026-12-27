extends SceneTree

const Rig=preload("res://wardrobe.gd")
class LayerAudit extends "res://wardrobe.gd":
	var head_cells:Dictionary={}
	var bowl_cells:Dictionary={}
	var in_head:=false
	var head_overlaps:=0
	var overlap_poses:=0
	var failures:=0
	func dress(joints:Dictionary) -> void:
		head_cells.clear()
		bowl_cells.clear()
		super(joints)
	func head() -> void:
		in_head=true
		super()
		in_head=false
	func part(name:String,draw:Callable,color:=Color.WHITE,cloth:=false,shield_part:=false) -> void:
		super(name,draw,color,cloth,shield_part)
		if not in_head and not (depth_layer==SHIELD_LAYER and name.begins_with("held")): return
		var page:Parts=sheets[name+"@"+color.to_html()+("ease"+str(mirror) if j.clip=="AtEase" else "")]
		var cell:Array=page.frames[key]
		var covered:=Rect2i(cell[1],cell[0].size)
		var target:=head_cells if in_head else bowl_cells
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				var at:=Vector2i(x,y)
				var src:Vector2i=at-covered.position+cell[0].position
				var pigment:=page.ink.get_pixelv(src)
				if pigment.a>0.: target[at]=[pigment,page.map.get_pixelv(src),cell[2].get(at,[])]
	func resolve_strike_depth() -> void:
		# A front southward bowl must be the actual visible top layer
		# at every facial overlap before the existing weapon resolve.
		var front_south:bool=j.fore.y>.3 and (j.shield_front or j.guard or (right_hand_heater() and j.fore.x>.6))
		if front_south and secondary in SHIELDS:
			var count:=0
			for at in head_cells:
				if not bowl_cells.has(at): continue
				count+=1
				var expected:Array=bowl_cells[at]
				if pixels.get_pixelv(at)!=expected[0] or relief.get_pixelv(at)!=expected[1] or visible_stamps.get(at,[])!=expected[2]:
					failures+=1
					if failures<10: push_error("Head obscured near bowl %s %s %s"%[j.clip,j.side,j.frame])
			head_overlaps+=count
			if count>0: overlap_poses+=1
		super()

var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		if failures<=15: push_error(msg)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var r:=LayerAudit.new()
	var poses:=0
	var exhaustive:bool="--exhaustive" in OS.get_cmdline_user_args()
	r.look.crest="keep"
	var proof:=Image.create_empty(14*72,4*72,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	for headgear in ["helmet","nasal","coif","","cap","reinforced_helm"]:
		r.look.head=headgear
		for reflected in [false,true]:
			for shield in r.SHIELDS:
				for item in ["sword","mace","torch"]:
					r.look.right_arm=shield if reflected else item
					r.look.left_arm=item if reflected else shield
					for heading in [1,2,3]:
						# Ordinary CI covers every headgear/hand/shield/weapon/
						# southern-heading combination at the contact poses; a
						# standard helmet/sword also traverses every clip frame.
						# --exhaustive restores the original Cartesian product.
						var full:bool=exhaustive or (r.look.head=="helmet" and item=="sword" and shield=="shield")
						var clips:Array=r.CLIPS.keys() if full else ["Idle","Guard","Across","Rise","Jab"]
						for clip in clips:
							var frames:Array=range(r.CLIPS[clip]) if full else ([0] if clip=="Idle" else [3] if clip=="Guard" else [5,9])
							for frame in frames:
								r.render(clip,frame,heading,.12)
								poses+=1
								if r.look.head=="helmet" and item=="sword" and shield=="shield" and heading==2 and clip in ["Across","Rise"]:
									var row:=2*int(reflected)+["Across","Rise"].find(clip)
									proof.blit_rect_mask(r.pixels,r.pixels,Rect2i(36,35,72,72),Vector2i(frame*72,row*72))
	check(r.failures==0 and r.head_overlaps>0,"Near shield/head occlusion failed or no overlaps")
	print("Front-shield head audit (",("exhaustive" if exhaustive else "CI pairwise + full trajectories"),"): ",poses," poses; ",r.overlap_poses," intersecting poses; ",r.head_overlaps," bowl pixels; failures ",r.failures)
	proof.resize(proof.get_width()*2,proof.get_height()*2,Image.INTERPOLATE_NEAREST)
	proof.save_png(OS.get_temp_dir().path_join("south-shield-depth.png"))
	# Mace's narrow moving-head sweep is independent of visual weathering.
	var m:=Rig.new()
	var total:=0
	var retired:=0
	var preview:=Image.create_empty(8*100,3*100,false,Image.FORMAT_RGBA8)
	preview.fill(Color("27241f"))
	for reflected in [false,true]:
		m.look.right_arm="shield" if reflected else "mace"
		m.look.left_arm="mace" if reflected else "shield"
		for heading in 8:
			for clip in m.CLIPS:
				if m.CLIPS[clip]!=14 or clip.ends_with("Jab"): continue
				for f in [4,6,9,12]:
					var baseline:PackedByteArray
					var prior:=0
					for strength in [0,50,100]:
						m.set_sword_tattering(strength/100.)
						m.render(clip,f,heading,.12)
						check(m.weathered_mace_sweep and not m.split_sword_sweep,"Mace did not use independent weathered ribbon")
						check(m.sweep_pigments.get_data()==m.spark.get_data(),"Mace old contact and art differ")
						var full:=m.mace_motion_regions(3,f)
						var motion:=full.get_data()
						if strength==0: baseline=motion
						else: check(baseline==motion,"Tattering altered actual moving-head ribbon")
						var count:=0
						for y in range(m.spark.get_used_rect().position.y,m.spark.get_used_rect().end.y):
							for x in range(m.spark.get_used_rect().position.x,m.spark.get_used_rect().end.x):
								var p:=Vector2i(x,y)
								if m.spark.get_pixelv(p).a>.13:
									count+=1
									check(full.get_pixelv(p).r>0.,"Weathered mace created contact outside original arc")
						if strength>0: check(count<=prior,"Tattering increased old mace contact")
						prior=count
						var full_count:=0
						for value in motion:
							if value>0: full_count+=1
						retired+=full_count-count
						if f<=9:
							var tip:=Vector2i((m.j.grip+m.weapon_offset("mace",m.j.blade)).round())
							if m.mirror: tip.x=-tip.x-1
							check(m.spark.get_pixelv(m.ANCHOR+tip).a>.83,"Mace leading head lost its solid contact")
						total+=1
						if not reflected and clip=="Across" and f==9:
							var at:=Vector2i(heading*100,(strength/50)*100)
							var area:=Rect2i(22,18,100,100)
							preview.blend_rect(m.sweep_pigments,area,at)
							preview.blit_rect_mask(m.pixels,m.pixels,area,at)
	check(retired>0,"Mace weathering did not remove old ink")
	preview.resize(preview.get_width()*2,preview.get_height()*2,Image.INTERPOLATE_NEAREST)
	preview.save_png(OS.get_temp_dir().path_join("mace-tatter-headings.png"))
	print("Mace ribbon: ",total," poses; ",retired," retired contacts; failures ",failures)
	await live_contact()
	quit(failures+r.failures)

func live_contact()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.player=Vector2(824,-850)
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.cut=0
	game.swing_duration=.495
	game.swing=.1824
	game.attack_pose_hold=true
	game.enemies.clear()
	game.inventory.set_condition("mace",.25,false)
	game.inventory.body.right_arm="mace"
	game.inventory.body.left_arm="shield"
	var scene=game.painting
	scene.contact_margin_enabled=false # exact original ink/zone retirement audit; separate margin audit tests widened contact
	scene.trace_headless()
	var m:Rig=scene.knight
	check(m.weathered_mace_sweep and m.j.frame==9 and scene.tracing,"Actual game did not render tattered held mace")
	var full:=m.mace_motion_regions(3,9)
	var erased:=Vector2i(-1,-1)
	for y in full.get_used_rect().size.y:
		for x in full.get_used_rect().size.x:
			var p:=Vector2i(x,y)+full.get_used_rect().position
			if full.get_pixelv(p).r>0. and m.spark.get_pixelv(p).a<=.13:
				erased=p
	check(erased.x>=0,"No erased old mace contact to probe")
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	var corner:Vector2=scene.trace_top+Vector2(erased)*2.
	for fresh in [true,false]:
		var d=game.Devil.new()
		d.hp=3.
		d.pos=game.player+Vector2(40,0)
		game.enemies.assign([d])
		game.swing_id+=1
		scene.enemy_poses.clear()
		scene.touched.clear()
		scene.inner_touched.clear()
		scene.sword_touched.clear()
		scene.sword_motion_id=game.swing_id
		scene.sword_motion_is_mace=true
		scene.sword_motion_frame=3 if fresh else 9
		scene.sword_motion=null
		scene.enemy_poses[d]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
		scene._trace_trail()
		game._sweep()
		check(is_equal_approx(d.hp,3.-game.Cut.MACE_DAMAGE if fresh else 3.) and scene.sword_touched.is_empty(),"Mace fresh motion missed, used sword damage, or discarded ink hit late entrant")
		game._sweep()
		check(is_equal_approx(d.hp,3.-game.Cut.MACE_DAMAGE if fresh else 3.),"Mace applied damage twice")
	print("Mace live skipped-frame and expired-tail contact: failures ",failures)
