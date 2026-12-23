extends SceneTree

## Compare the production baked and exact fallback geometry and measure
## first-pass and warmed rig frame costs for every weapon and gesture.
const Rig = preload("res://wardrobe.gd")
const Cut = preload("res://blade.gd")
const ITEMS = ["sword","spear","mace","halberd","battle_axe","torch"]
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func ms(start:int)->float:
	return float(Time.get_ticks_usec()-start)/1000.

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func run()->void:
	var start:=Time.get_ticks_usec()
	var r:=Rig.new()
	print("Load baked geometry and first rig: ",snappedf(ms(start),.1)," ms")
	check(Rig.sword_base_cache.size()>=480 and Rig.head_base_cache.size()>=2400 and Rig.charge_wake_bases.size()==320,"Complete native attack bake loaded")
	r.look=Rig.DEFAULT.duplicate()
	r.look.left_arm="shield"
	for weapon in ITEMS:
		r.look.right_arm=weapon
		for special in [false,true]:
			var cut:int=Cut.attack_cut(weapon,special,0)
			var clip:String="Jab" if cut==Cut.THRUST else Cut.CLIPS[cut]
			r.charged_mace=Cut.charged_weapon(weapon) and special
			var original:Array=[]
			for repeat in range(2):
				r.set_sword_tattering(.07)
				var times:Array[float]=[]
				for frame in range(14):
					var tick:=Time.get_ticks_usec()
					r.render(clip,frame,0,float(frame)/60.,Vector2.RIGHT)
					times.append(ms(tick))
					var signature:=[hash(r.spark.get_data()),hash(r.sweep_pigments.get_data()),hash(r.pixels.get_data())]
					# Windup poses can retain irrelevant prior trail data;
					# active/recovering pose pigments and masks must match.
					if repeat==0:original.append(signature)
					elif frame>=4:check(signature==original[frame],"%s %s frame %d cache mismatch"%[weapon,clip,frame])
				var total:=0.
				for t in times:total+=t
				print(weapon," ",clip," pass ",repeat," mean=",snappedf(total/14.,.01)," max=",snappedf(times.max(),.01))
	# Compare the actual cached and noncached raster at every heading,
	# including worn weapons, reflected hands and charged fringe.
	for weapon in ITEMS:
		for heading in range(8):
			for wear in [.0,.67]:
				var clip:="FallCut" if weapon in Rig.CHARGED_HEAD_WEAPONS else "Across"
				r.look.right_arm=weapon if heading%2==0 else "shield"
				r.look.left_arm="shield" if heading%2==0 else weapon
				r.charged_mace=weapon in Rig.CHARGED_HEAD_WEAPONS
				r.set_sword_tattering(wear)
				r.last=[]
				r.render(clip,9,heading)
				var before:=[r.spark.get_data(),r.sweep_pigments.get_data(),r.pixels.get_data()]
				var sword_key:=Vector3i(Cut.CLIPS.find(r.j.clip),int(r.j.side),9)
				var head_key:=Vector4i(Rig.HEAD_WEAPONS.find(weapon),Cut.CLIPS.find(r.j.clip),int(r.j.side),9)
				var old_wake:Variant=Rig.charge_wake_bases.get(head_key)
				if weapon=="sword":
					var path_key:=Vector2i(Cut.CLIPS.find(r.j.clip),int(r.j.side))
					var sample:int=96
					check(Rig.sword_path_cache[path_key][sample]==r._raster_sword_sample(float(sample)/(6*Rig.SWORD_SAMPLES_PER_FRAME),r.spark.get_size()),"Regenerated sword path matches bake")
				else:
					var path_key:=Vector3i(Rig.HEAD_WEAPONS.find(weapon),Cut.CLIPS.find(r.j.clip),int(r.j.side))
					var sample:int=96
					var prior:PackedInt32Array=Rig.head_path_cache[path_key][sample]
					var prior_geom:Array=Rig.head_geometry_cache[path_key][sample]
					Rig.head_path_cache[path_key].erase(sample)
					Rig.head_geometry_cache[path_key].erase(sample)
					check(prior==r._head_sample(sample) and prior_geom==r._head_geometry(sample),"Regenerated head path matches bake")
				Rig.sword_base_cache.erase(sword_key)
				Rig.head_base_cache.erase(head_key)
				Rig.charge_wake_bases.erase(head_key)
				Rig.sword_frame_cache.clear()
				Rig.head_frame_cache.clear()
				r.last=[]
				r.render(clip,9,heading)
				check(before==[r.spark.get_data(),r.sweep_pigments.get_data(),r.pixels.get_data()],"%s direction %d wear %.2f baked/fallback mismatch"%[weapon,heading,wear])
				if old_wake!=null:Rig.charge_wake_bases[head_key]=old_wake
	print("Combat frame cache audit ",checks," checks; failures ",failures)
	quit(failures)
