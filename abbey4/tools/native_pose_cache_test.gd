extends SceneTree
# Paired A/B benchmark in a single process, with identical appearance and
# exact rendered pixels/material/depth. No frame-rate-dependent threshold.
const Rig=preload("res://wardrobe.gd")
const Follower=preload("res://expedition/follower_visual_rig.gd")
const Pop=preload("res://settlement_population.gd")
const Party=preload("res://surface_party.gd")
const Painting=preload("res://painting.gd")
class LegacySignature extends "res://expedition/follower_visual_rig.gd":
	func _serialized_pose_state()->Array:
		return [var_to_bytes(look),var_to_bytes([colors,metal])]

var checks:=0
var failures:=0
var profile_mode:bool="--profile" in OS.get_cmdline_user_args()
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)
func exact(a,b)->bool:
	return a.pixels.get_data()==b.pixels.get_data() and a.relief.get_data()==b.relief.get_data() and a.detail.get_data()==b.detail.get_data() and a.visible_stamps==b.visible_stamps and a.shield_face_pixels==b.shield_face_pixels and a.primary_arm_pose==b.primary_arm_pose and a.wicks==b.wicks
func median(values:Array[float])->float:
	values.sort()
	return values[values.size()/2]
func looks()->Array:
	var result:Array=[]
	for i in 8:
		var look:=Rig.DEFAULT.duplicate(true)
		look.head=["helmet","nasal","coif",""][i%4]
		look.chest=["chestplate","mail","gambeson",""][i%4]
		look.tunic=i!=5
		look.surcoat=i%2==0
		look.cloth=Color.from_hsv(float(i)/8.,.3,.42)
		look.right_arm=["sword","spear","mace","halberd","battle_axe","torch","shield","wooden_shield"][i]
		look.left_arm=["wooden_shield","shield","buckler","buckler","shield","","sword","spear"][i]
		look.hood=["hood_up","hood_down",""][i%3]
		look.skin=i%3
		look.cape="cape" if i%2==0 else ""
		look.skeleton=i==5
		look.cynocephalus=i==6
		result.append(look)
	return result

func warm(rigs:Array)->void:
	for h in range(4):
		for f in [0,2,4,6]:
			for rig in rigs:rig.render("Walk",f,h,.1)
func sample_steady(rigs:Array)->float:
	for rig in rigs:rig.render("Idle",0,2,.1)
	var started:=Time.get_ticks_usec()
	for i in (1500 if profile_mode else 150):
		for rig in rigs:rig.render("Idle",0,2,.1)
	return (Time.get_ticks_usec()-started)/1000.
func sample_turns(rigs:Array)->float:
	var started:=Time.get_ticks_usec()
	for repetition in 2:
		warm(rigs)
	return (Time.get_ticks_usec()-started)/1000.

func sample_crop(frames:Array,legacy:bool)->float:
	var started:=Time.get_ticks_usec()
	for repetition in (12 if profile_mode else 2):
		for native:Image in frames:
			var image:=native
			if legacy:
				image=native.duplicate()
				image.resize(native.get_width()*2,native.get_height()*2,Image.INTERPOLATE_NEAREST)
			var crop:=image.get_region(image.get_used_rect())
			var texture:=ImageTexture.create_from_image(crop)
			if texture==null:push_error("crop texture unavailable")
	return (Time.get_ticks_usec()-started)/1000.

func sample_solar_keys(rigs:Array,legacy:bool)->float:
	var cache:Dictionary={}
	for rig in rigs:
		rig.render("Idle",0,2,.1)
		var key:Variant=str(["rig",rig.get_instance_id(),rig.last,0,9]) if legacy else Painting.solar_rig_key(rig,0.,9)
		cache[key]=true
	var started:=Time.get_ticks_usec()
	var hits:=0
	for i in (1500 if profile_mode else 150):
		for rig in rigs:
			var key:Variant=str(["rig",rig.get_instance_id(),rig.last,0,9]) if legacy else Painting.solar_rig_key(rig,0.,9)
			hits+=int(cache.has(key))
	check(hits==(12000 if profile_mode else 1200),"Unchanged outdoor pose cache hits for %s"%("string" if legacy else "structural key"))
	return (Time.get_ticks_usec()-started)/1000.

func run()->void:
	var old:Array=[]
	var current:Array=[]
	for look in looks():
		var a:=LegacySignature.new()
		a.look=look.duplicate(true)
		old.append(a)
		var b:=Follower.new()
		b.look=look.duplicate(true)
		current.append(b)
	var equivalent:=true
	for clip in ["Idle","Walk","Guard","Across","Jab","AtEase"]:
		for h in 8:
			for i in current.size():
				var a=old[i];var b=current[i]
				var frame:=3 if clip in ["Walk","Guard","Across","Jab"] else 0
				a.render(clip,frame,h,.08)
				b.render(clip,frame,h,.08)
				equivalent=equivalent and exact(a,b)
	check(equivalent,"384 warm/cold mixed skeletal, canine and human poses are RGB/material/crest/depth exact")
	# In-place dictionary edits cannot accidentally alias the snapshots.
	var a=old[0];var b=current[0]
	var invalidates:=true
	for i in range(6):
		match i:
			0:
				a.look.cloth=Color("734e3e")
				b.look.cloth=a.look.cloth
			1:
				a.look.head="nasal"
				b.look.head=a.look.head
			2:
				a.colors["t"]=Color("ad8471")
				b.colors["t"]=a.colors["t"]
			3:
				a.metal["t"]=Color(.23,.41,.13,1.)
				b.metal["t"]=a.metal["t"]
			4:
				a.look.right_arm="shield"
				a.look.left_arm="sword"
				b.look.right_arm=a.look.right_arm
				b.look.left_arm=a.look.left_arm
			5:
				a.look.crest="cross"
				b.look.crest=a.look.crest
		var old_changed:bool=a.render("Idle",0,2,.08)
		var new_changed:bool=b.render("Idle",0,2,.08)
		invalidates=invalidates and old_changed==new_changed and exact(a,b)
	check(invalidates,"Appearance, material and hand edits invalidate with exact output")
	warm(old);warm(current)
	var same_old:Array[float]=[]
	var same_new:Array[float]=[]
	var turn_old:Array[float]=[]
	var turn_new:Array[float]=[]
	for repeat in 5:
		for mode in ([0,1] if repeat%2==0 else [1,0]):
			var rigs:Array=old if mode==0 else current
			if mode==0:
				same_old.append(sample_steady(rigs))
				turn_old.append(sample_turns(rigs))
			else:
				same_new.append(sample_steady(rigs))
				turn_new.append(sample_turns(rigs))
	print("Signature repeated poses: %d calls median legacy %.2fms cached %.2fms"%[12000 if profile_mode else 1200,median(same_old),median(same_new)])
	print("Warm assembled turns: 256 poses median legacy %.2fms cached %.2fms"%[median(turn_old),median(turn_new)])
	print("Shared cache ",Rig.part_cache_metrics())
	var key_old:Array[float]=[];var key_new:Array[float]=[]
	for repeat in 5:
		for mode in ([0,1] if repeat%2==0 else [1,0]):
			if mode==0:key_old.append(sample_solar_keys(current,true))
			else:key_new.append(sample_solar_keys(current,false))
	print("Solar shadow cache lookup: %d calls median string %.2fms structural %.2fms"%[12000 if profile_mode else 1200,median(key_old),median(key_new)])
	var solar_pose=current[0]
	solar_pose.render("Idle",0,2,.1)
	var saved_key:=Painting.solar_rig_key(solar_pose,0.,9)
	var solar_cache:Dictionary={saved_key:true}
	solar_pose.render("Walk",3,5,.1)
	check(not solar_cache.has(Painting.solar_rig_key(solar_pose,0.,9)),"Different pose does not reuse incorrect shadow")
	solar_pose.render("Idle",0,2,.1)
	check(solar_cache.has(Painting.solar_rig_key(solar_pose,0.,9)) and not solar_cache.has(Painting.solar_rig_key(solar_pose,4.,9)) and not solar_cache.has(Painting.solar_rig_key(solar_pose,0.,10)),"Previous exact pose remains reusable; jump height and daylight still distinct")
	check(Rig.shared_bytes<=Rig.SHARED_BYTE_LIMIT and Rig.shared_pages.size()<=Rig.SHARED_PAGE_LIMIT,"Existing shared atlas caps retained")

	# The original surface path duplicated each native texel into 2x2
	# before cropping/uploading. Compare the actual new cache texture after
	# nearest resampling, including offsets and deterministic feet.
	var pop:=Pop.new()
	pop.rng.seed=177
	var party:=Party.new()
	var frames:Array=[]
	var old_bytes:=0
	var new_bytes:=0
	var pixel_equal:=true
	var pop_equal:=true
	for role in ["knight","woman","elder","priest","monk","nun","knight","woman"]:
		var look:Dictionary=pop._look_for(role)
		var body:String=pop._body(role)
		var record:Dictionary={"id":str(frames.size()),"look":look,"body":body,"role":role}
		var actor:Dictionary={"record":record,"cache":{},"pose":{},"role":role,"body":body,"look":look}
		for h in 8:
			var key:=Vector3i(h,2,1)
			var legacy:=party.pixels_for(record,"Walk",key.y,h)
			var legacy_crop:Image=legacy.image.get_region(legacy.used)
			party._prepare(actor,key)
			var native:Image=actor.pose.texture.get_image()
			var logical:=native.duplicate()
			logical.resize(native.get_width()*2,native.get_height()*2,Image.INTERPOLATE_NEAREST)
			pixel_equal=pixel_equal and logical.get_data()==legacy_crop.get_data() and actor.pose.offset==Vector2(legacy.used.position-legacy.anchor*2) and actor.pose.size==Vector2(legacy.used.size)
			old_bytes+=legacy_crop.get_data().size()
			new_bytes+=native.get_data().size()
			var world_native:=party.pixels_for(record,"Walk",key.y,h,false,true)
			frames.append(world_native.image.duplicate())
			# Actual settlement role cache uses the native image in all modes.
			pop._prepare_pose(actor,key)
			var resident:Image=actor.pose.texture.get_image()
			pop_equal=pop_equal and resident.get_data()==native.get_data() and actor.pose.pitch==2.
	check(pixel_equal,"Actual surface follower cache output equals old nearest display and exact grounded offsets")
	check(pop_equal,"Actual settlement caches retain native pixels and uniform pitch for every body type")
	check(old_bytes==new_bytes*4,"Native cached texture payload is exactly one quarter of prior doubled art")
	print("64 actual surface pose payloads: old %d bytes native %d bytes (%.1f%% less)"%[old_bytes,new_bytes,100.*(1.-float(new_bytes)/old_bytes)])
	var crops_old:Array[float]=[];var crops_new:Array[float]=[]
	for repeat in 5:
		for mode in ([0,1] if repeat%2==0 else [1,0]):
			if mode==0:crops_old.append(sample_crop(frames,true))
			else:crops_new.append(sample_crop(frames,false))
	print("Surface crop/upload: %d poses median doubled %.2fms native %.2fms"%[768 if profile_mode else 128,median(crops_old),median(crops_new)])
	print("Native pose cache audit ",checks," checks, ",failures," failures")
	quit(failures)
