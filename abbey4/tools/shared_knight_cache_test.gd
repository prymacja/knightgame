extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Follower=preload("res://expedition/follower_visual_rig.gd")
const Woman=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:run.call_deferred()
func exact(a,b)->bool:
	return a.pixels.get_data()==b.pixels.get_data() and a.relief.get_data()==b.relief.get_data() and a.detail.get_data()==b.detail.get_data() and a.primary_arm_pose==b.primary_arm_pose and a.shield_face_pixels==b.shield_face_pixels and a.spark.get_data()==b.spark.get_data() and a.sword_regions.get_data()==b.sword_regions.get_data() and a.wicks==b.wicks
func outfits()->Array:
	var result:Array=[]
	for i in 8:
		var look:=Rig.DEFAULT.duplicate(true)
		look.head=["helmet","nasal","coif",""][i%4]
		look.chest=["chestplate","mail","gambeson",""][i%4]
		look.right_arm=["sword","spear","mace","halberd","battle_axe","torch","shield","wooden_shield"][i]
		look.left_arm=["wooden_shield","shield","round_wooden_shield","buckler","shield","lantern","sword","spear"][i]
		look.cloth=Color.from_hsv(float(i)/8.,.3,.42)
		look.surcoat=i%2==0
		look.tunic=true
		look.crest=["cross","keep","moon"][i%3]
		look.hood=["hood_up","hood_down",""][i%3]
		look.skin=i%3
		result.append(look)
	return result
func edge_cases()->void:
	Rig.clear_shared_part_cache()
	var rng:=RandomNumberGenerator.new()
	rng.seed=123
	var crest:=Rig.Heraldry.town_crest(0,rng,"cross","cache-test-same-id")
	var a:=Rig.new()
	var b:=Rig.new()
	b.share_parts=false
	var look:=Rig.DEFAULT.duplicate(true)
	look.crest=crest
	look.surcoat=true
	look.tunic=true
	look.padding_layer="gambeson"
	look.mail_layer="mail"
	look.coif_layer="coif"
	look.hood="hood_up"
	look.right_arm="torch"
	look.left_arm="shield"
	a.look=look.duplicate(true)
	b.look=look.duplicate(true)
	for i in 8:
		if i==2:Rig.Heraldry.town_crest(0,rng,"keep",crest)
		if i>=3:
			a.lantern_mounted=true
			b.lantern_mounted=true
			a.lantern_lit=i%2==0
			b.lantern_lit=i%2==0
		if i==5:
			a.look.right_arm="shield"
			a.look.left_arm="halberd"
			b.look=a.look.duplicate(true)
		if i==6:
			a.look.garment="cassock"
			a.look.chest=""
			a.look.padding_layer=""
			a.look.mail_layer=""
			a.look.surcoat=false
			a.look.head=""
			a.look.coif_layer=""
			b.look=a.look.duplicate(true)
		a.render("Idle",0,1,float(i)*.08)
		b.sheets.clear()
		b.alternate_sheets.clear()
		b.last=[]
		b.render("Idle",0,1,float(i)*.08)
		check(exact(a,b),"same-ID crest / mounted lantern / appearance edit %d"%i)
	var keep:Array=[]
	for i in 60:
		var r:=Rig.new()
		r.look=look.duplicate(true)
		r.look.cloth=Color.from_hsv(float(i)/60.,.5,.4)
		r.render("Idle",0,i%8)
		keep.append(r)
		check(Rig.shared_bytes<=Rig.SHARED_BYTE_LIMIT and Rig.shared_pages.size()<=Rig.SHARED_PAGE_LIMIT,"overloaded cache remains bounded")
		for active in keep:
			for bank in [active.sheets,active.alternate_sheets]:
				for page in bank.values():
					check(not page.shared or Rig.shared_pages.has(page.identity),"eviction removed all live aliases")
	print("Eviction pressure: ",Rig.part_cache_metrics())
func run()->void:
	if "--edge-only" in OS.get_cmdline_user_args():
		edge_cases()
		print("Shared cache edge checks: ",checks," failures: ",failures)
		quit(failures)
		return
	Rig.clear_shared_part_cache()
	var looks:=outfits()
	var rigs:Array=[]
	var refs:Array=[]
	for look in looks:
		var r:=Rig.new()
		r.look=look.duplicate(true)
		rigs.append(r)
		var a:=Rig.new()
		a.share_parts=false
		a.look=look.duplicate(true)
		refs.append(a)
	for motion in [["Idle",0],["Walk",3],["Guard",1],["AtEase",0],["Across",7],["Jab",8],["Pray",0],["Sit",0]]:
		for h in 8:
			for i in 8:
				var clock:=float(i)*.08
				var aim:=Vector2.from_angle(h*TAU/8.+.17)
				var reference:Rig=refs[i]
				# Private renderer has no warm page reuse, independent of global history.
				reference.sheets.clear()
				reference.alternate_sheets.clear()
				reference.last=[]
				var candidate:Rig=rigs[i]
				candidate.render(motion[0],motion[1],h,clock,aim)
				reference.render(motion[0],motion[1],h,clock,aim)
				check(exact(candidate,reference),"%s heading %d outfit %d is byte-exact"%[motion[0],h,i])
				check(Rig.shared_bytes<=Rig.SHARED_BYTE_LIMIT and Rig.shared_pages.size()<=Rig.SHARED_PAGE_LIMIT,"global cache stays bounded")
	for Type in [Woman,Elder]:
		var a=Type.new()
		var b=Type.new()
		for h in 8:
			for i in 4:
				a.look.cloth=Color.from_hsv(.13*i,.3,.5)
				b.look=a.look.duplicate(true)
				a.render("Walk",i,h)
				b.render("Walk",i,h)
				check(a.pixels.get_data()==b.pixels.get_data() and a.relief.get_data()==b.relief.get_data(),"civilian variant exact")
	print("After correctness: ",Rig.part_cache_metrics())
	# Eight production follower rigs with different weapon/cloth choices.
	Rig.clear_shared_part_cache()
	var parties:Array=[[],[]]
	for mode in 2:
		for look in looks:
			var r:=Follower.new()
			r.share_parts=bool(mode)
			r.look=look.duplicate(true)
			parties[mode].append(r)
	var timings:Array=[[],[]]
	for iteration in 5:
		for mode in ([0,1] if iteration%2==0 else [1,0]):
			var misses_before:=Rig.shared_misses
			var t:=Time.get_ticks_usec()
			for h in 8:
				for f in 8:
					for r in parties[mode]:r.render("Walk",f,h)
			timings[mode].append((Time.get_ticks_usec()-t)/1000.)
			print("Share=",bool(mode)," iteration=",iteration," new misses=",Rig.shared_misses-misses_before," ms=",timings[mode][-1])
	for mode in 2:
		var pages:Dictionary={}
		var bytes:=0
		for r in parties[mode]:
			for bank in [r.sheets,r.alternate_sheets]:
				for page in bank.values():
					if not pages.has(page):
						pages[page]=true
						bytes+=page.byte_size()
		print("Follower cache share=",bool(mode)," cold/warm ms=",timings[mode]," local unique pages=",pages.size()," bytes=",bytes," global=",Rig.part_cache_metrics())
	check(Rig.shared_hits>0 and Rig.shared_pages.size()>0,"followers actually share reusable pages")
	print("Shared cache checks: ",checks," failures: ",failures)
	quit(failures)
