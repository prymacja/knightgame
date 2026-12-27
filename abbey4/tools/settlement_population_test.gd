extends SceneTree

const Pop=preload("res://settlement_population.gd")
const Sets=preload("res://settlement_wardrobes.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Arms=preload("res://heraldry.gd")
const Garments=preload("res://garment_art.gd")
const Hair=preload("res://long_hair_art.gd")
const Elder=preload("res://elderly_studio_rig.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void: run.call_deferred()

func capture(path:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_temp_dir().path_join(path)
	root.get_texture().get_image().save_png(file)
	print("Actual settlement screenshot: ",file)

func male_head(look:Dictionary,rich:=false)->String:
	if not str(look.head).is_empty():return look.head
	if rich:return "bare"
	return "bare" if str(look.hood).is_empty() else look.hood

func female_head(look:Dictionary,rich:=false)->String:
	if not str(look.headwear).is_empty():return look.headwear
	if not rich and look.hood=="hood_up":return "hood_up"
	if look.veil:return "veil"
	if not rich and look.hood=="hood_down":return "hood_down"
	return "bare"

func bump(counts:Dictionary,key:String)->void:counts[key]=counts.get(key,0)+1

func uniform_dyes()->Array:
	return Pop.NATURAL_DYES.map(func(c):return [c,12.5])

func distribution(counts:Dictionary,table:Array,n:int,label:String)->void:
	for row:Array in table:
		check(absf(float(counts.get(row[0],0))/n-float(row[1])/100.)<.035,label+" "+str(row[0]))

func visible_woman_dyes(look:Dictionary)->Array:
	var dyes:Array=[]
	if look.headwear in Sets.DECORATIVE_HATS and look.headwear!="straw_hat":dyes.append(look.decorative_hat_color)
	elif look.headwear in ["hennin","embroidered_cap"]:dyes.append(look.headwear_color)
	if look.veil:dyes.append(look.veil_color)
	if look.hood=="hood_down":dyes.append(look.hood_color)
	return dyes

func audit_matching()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=177129
	for set_name in ["peasant_woman","burgher_woman"]:
		var matched:=0
		var eligible:=0
		var seen:Dictionary={}
		var fixed_ok:=true
		for i in 2400:
			var look:=Sets.roll(set_name,true,rng)
			var dyes:=visible_woman_dyes(look)
			if not dyes.is_empty():
				eligible+=1
				if dyes.all(func(c):return c==look.cloth):matched+=1
				seen[look.cloth]=true
			if look.hood=="hood_up":fixed_ok=fixed_ok and look.hood_color==Pop.WHITE_COWL
			if look.headwear=="straw_hat":fixed_ok=fixed_ok and not look.has("decorative_hat_color")
		var portion:=float(matched)/maxi(eligible,1)
		check(portion>=.83 and portion<=.91 and seen.size()==8 and fixed_ok,"Coordinated "+set_name+" headwear strongly preferred, all natural dress dyes preserved")
		print(set_name," matching: ",matched,"/",eligible," (",100.*portion,"%)")

func audit_looks()->void:
	var pop:=Pop.new()
	pop.rng.seed=17795
	const N:=2400
	var rural_men:Dictionary={};var rural_women:Dictionary={}
	var town_men:Dictionary={};var town_women:Dictionary={}
	var rich_men:=0;var rich_women:=0;var fine_men:=0;var fine_women:=0
	var apron:=0;var outer_men:=0;var outer_women:=0
	var rural_cloth:Dictionary={};var rich_cloth:Dictionary={}
	var habits:=0;var elder_female:=0;var priest_caps:=0;var priest_black:=0;var priest_outer:=0
	var monk_outer:=0;var nun_outer:=0;var monk_cloaks:=0
	var bishop_hair:Dictionary={};var bishop_beard:Dictionary={}
	var valid:=true
	var colors:Array=Pop.NATURAL_DYES.map(func(c):return Color(c))
	for i in N:
		var man:=pop._look_for("man")
		bump(rural_men,male_head(man))
		bump(rural_cloth,man.cloth.to_html(false))
		valid=valid and man.skin==0 and man.tunic and man.garment=="" and man.chest=="" and man.right_arm=="" and man.left_arm=="" and man.cloth in colors and man.wardrobe_set=="peasant_man"
		var woman:=pop._look_for("woman")
		bump(rural_women,female_head(woman))
		bump(rural_cloth,woman.cloth.to_html(false))
		if woman.apron:apron+=1
		valid=valid and woman.skin==0 and woman.garment=="medieval_dress" and woman.wardrobe_set=="peasant_woman"
		if woman.hood=="hood_up":valid=valid and woman.hood_color==Pop.WHITE_COWL and woman.veil
		for look:Dictionary in [man,woman]:
			var head:String=look.get("head",look.get("headwear",""))
			if head in Sets.DECORATIVE_HATS:
				valid=valid and look.hood in ["","hood_down"] and not look.get("veil",false)
				if head!="straw_hat":valid=valid and look.decorative_hat_color in colors
		var town_man:=pop._look_for("man","",true)
		if town_man.wardrobe_set=="burgher_man":
			rich_men+=1
			bump(rich_cloth,town_man.cloth.to_html(false))
			bump(town_men,male_head(town_man,true))
			if town_man.garment=="fine_tunic":fine_men+=1
			if town_man.cape!="" or town_man.hood=="hood_down":outer_men+=1
			valid=valid and town_man.head not in ["straw_hat","skullcap","pileus_cornutus"] and town_man.hood!="hood_up" and town_man.tunic and town_man.chest==""
		var town_woman:=pop._look_for("woman","",true)
		if town_woman.wardrobe_set=="burgher_woman":
			rich_women+=1
			bump(rich_cloth,town_woman.cloth.to_html(false))
			bump(town_women,female_head(town_woman,true))
			if town_woman.garment=="fine_dress":fine_women+=1
			if town_woman.cape!="" or town_woman.hood=="hood_down":outer_women+=1
			valid=valid and town_woman.hood!="hood_up" and town_woman.headwear not in ["straw_hat","skullcap","pileus_cornutus","beekeeping_hat"]
		for look:Dictionary in [man,town_man]:
			valid=valid and Gear.legal_headwear(look.head,look.hood,look.coif_layer)
			if look.head in Sets.DECORATIVE_HATS:
				valid=valid and look.hood in ["","hood_down"] and look.cape!="cloak_up"
				if look.head!="straw_hat":valid=valid and look.decorative_hat_color in colors
		for look:Dictionary in [woman,town_woman]:
			if look.headwear in Sets.DECORATIVE_HATS:
				valid=valid and look.hood in ["","hood_down"] and not look.veil and look.cape!="cloak_up"
				if look.headwear!="straw_hat":valid=valid and look.decorative_hat_color in colors
		var priest:=pop._look_for("priest")
		if priest.head=="skullcap":
			priest_caps+=1
			if priest.decorative_hat_color==Sets.BLACK:priest_black+=1
			valid=valid and priest.decorative_hat_color in [Sets.BLACK,Sets.WHITE_COWL]
		if priest.cape!="" or priest.hood=="hood_down":priest_outer+=1
		valid=valid and priest.garment=="cassock" and priest.hair and priest.tonsure and not priest.beard and priest.head in ["","skullcap"] and priest.hood in ["","hood_down"] and Gear.legal_headwear(priest.head,priest.hood,priest.coif_layer)
		if priest.cape=="cape":valid=valid and priest.cape_color==Sets.BLACK
		elif priest.cape!="":valid=valid and priest.cloak_color==Sets.BLACK
		var monk:=pop._look_for("monk")
		var habit:=Garments.resolved_habit(monk.garment,monk.habit_color)
		var habit_dye:=Garments.shade(habit,2)
		if monk.hood=="hood_down":habits+=1
		valid=valid and monk.skin==0 and monk.garment=="habit" and monk.hair and monk.tonsure and not monk.beard and monk.habit_color in Sets.HABITS and monk.head=="" and (monk.hood=="" if monk.cape in ["cloak_up","cloak_down"] else monk.hood in ["hood_up","hood_down"]) and monk.hood_color==habit_dye
		if monk.cape!="":
			monk_outer+=1
			if monk.cape in ["cloak_up","cloak_down"]:monk_cloaks+=1
			valid=valid and (monk.cape_color if monk.cape=="cape" else monk.cloak_color)==habit_dye
		var nun:=pop._look_for("nun")
		var nun_dye:=Garments.shade(nun.garment.trim_prefix("nun_"),2)
		valid=valid and nun.skin==0 and nun.apron and (nun.hood=="" if nun.cape=="cloak_down" else nun.hood=="hood_up") and nun.hood_color==Pop.WHITE_COWL and nun.veil and nun.veil_color==nun_dye
		if nun.cape!="":
			nun_outer+=1
			valid=valid and (nun.cape_color if nun.cape=="cape" else nun.cloak_color)==nun_dye
		var elder:=pop._look_for("elder")
		if Hair.STYLES.has(elder.hairstyle):
			elder_female+=1
			valid=valid and elder.beard_length=="none"
		else:valid=valid and Elder.MALE_HAIRSTYLES.has(elder.hairstyle)
		valid=valid and elder.skin==0 and elder.staff=="cane"
		var bishop:=pop._look_for("bishop","",true)
		bishop_hair[bishop.hairstyle]=true;bishop_beard[bishop.beard_length]=true
		valid=valid and bishop.skin==0 and bishop.head=="mitre" and bishop.garment=="bishop_vestments" and bishop.staff=="crozier" and Elder.MALE_HAIRSTYLES.has(bishop.hairstyle)
	check(valid,"All weighted outfits keep role geometry, natural dyes, clerical layers and compatible hats")
	distribution(rural_cloth,uniform_dyes(),N*2,"Peasant main fabric weights")
	distribution(rich_cloth,uniform_dyes(),rich_men+rich_women,"Burgher main fabric weights")
	distribution(rural_men,Sets.PEASANT_MAN_HEAD,N,"Village male head")
	distribution(rural_women,Sets.PEASANT_WOMAN_HEAD,N,"Village female head")
	distribution(town_men,Sets.BURGHER_MAN_HEAD,rich_men,"Town burgher male head")
	distribution(town_women,Sets.BURGHER_WOMAN_HEAD,rich_women,"Town burgher female head")
	check(absf(float(apron)/N-.5)<.035,"Village apron independent 50% distribution")
	check(absf(float(rich_men)/N-.82)<.035 and absf(float(rich_women)/N-.82)<.035 and absf(float(fine_men)/rich_men-.82)<.035 and absf(float(fine_women)/rich_women-.82)<.035,"Town commoners mostly wealthy burghers and fine clothing")
	check(absf(float(outer_men)/rich_men-.5)<.035 and absf(float(outer_women)/rich_women-.15)<.035,"Half burgher men and rarer women wear cape/cowl/cloak")
	check(absf(float(priest_caps)/N-.62)<.035 and absf(float(priest_black)/priest_caps-.5)<.045 and absf(float(priest_outer)/N-.6)<.035,"Priests often wear black/white skullcaps or black mantle")
	check(absf(float(habits)/(N-monk_cloaks)-.5)<.035 and absf(float(elder_female)/N-.5)<.035 and absf(float(monk_outer)/N-.14)<.035 and absf(float(nun_outer)/N-.14)<.035,"Traditional monastic head choices, rare matching outer cloth, both elderly hairstyles")
	check(bishop_hair.keys()==["tonsure"] and bishop_beard.keys()==["none"],"Bishop always has a tonsure and no beard")
	var knight_rolls:Dictionary={}
	for i in N:
		var roles:=Pop.ordinary_roles(false,pop.rng)
		bump(knight_rolls,str(roles.count("knight")))
		valid=valid and roles.size()==20 and roles.count("bishop")==0 and roles.count("leper")==1 and roles.count("bard")==0
		roles=Pop.ordinary_roles(true,pop.rng)
		valid=valid and roles.size()==Pop.TOWN_COUNT and roles.count("bishop")==1 and roles.count("knight")==5 and roles.count("leper")==1 and roles.count("elder")==2 and roles.count("peasant_man")+roles.count("peasant_woman")==7 and roles.count("burgher_man")+roles.count("burgher_woman")==9 and roles.count("bard")==1 and roles.count("priest")+roles.count("monk")+roles.count("nun")==9
	check(valid,"Exact 10/10/10 Town groups plus 5 knights and unchanged villages")
	distribution(knight_rolls,[["1",90],["2",10]],N,"Village nonhireable knight visits")
	print("Sampled weighted sets (",N," each): village men ",rural_men," women ",rural_women,"; town burgher men ",town_men," women ",town_women,"; village knights ",knight_rolls)


func audit_tonsure()->void:
	var rig=preload("res://wardrobe.gd").new()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	rig.look=Sets.roll("priest",true,rng)
	rig.look.merge({"head":"","hood":"","cape":"","hair_color":Color("664332"),"beard":false},true)
	var ok:=true
	for heading in 8:
		for pose in [["Idle",0],["Walk",3]]:
			rig.look.hair=false
			rig.look.tonsure=false
			rig.render(pose[0],pose[1],heading)
			var bare:Image=rig.pixels.duplicate()
			rig.look.hair=true
			rig.render(pose[0],pose[1],heading)
			var short_hair:Image=rig.pixels.duplicate()
			rig.look.tonsure=true
			rig.render(pose[0],pose[1],heading)
			var scalp:=0
			var ring:=0
			var used:=short_hair.get_used_rect()
			for y in range(used.position.y,used.end.y):
				for x in range(used.position.x,used.end.x):
					var old:=short_hair.get_pixel(x,y)
					var bald:=bare.get_pixel(x,y)
					var new:Color=rig.pixels.get_pixel(x,y)
					if old==bald:continue
					if new==bald and new.a>0.:scalp+=1
					if new==old:ring+=1
			ok=ok and scalp>=2 and ring>=3 and rig.pixels.get_used_rect()==rig.relief.get_used_rect()
	check(ok,"Clergy tonsure has a real shaved crown and hair ring in all eight headings and walking poses")

func native_outfit_audit()->void:
	var pop:=Pop.new()
	pop.rng.seed=123791
	var combinations:Dictionary={}
	for i:int in 480:
		for role:String in ["man","woman","elder","priest","monk","nun","bishop"]:
			var look:=pop._look_for(role,"",i%2==0)
			var key:=[role,look.wardrobe_set,look.get("head",""),look.get("headwear",""),look.get("hood",""),look.get("veil",false),look.get("cape",""),look.get("garment","")]
			if not combinations.has(key):combinations[key]={"role":role,"body":pop._body(role),"look":look}
	var valid:=true
	var distinct:Dictionary={}
	var illustrated:Dictionary={}
	for record:Dictionary in combinations.values():
		var rig=pop._renderer(record.body)
		var look:Dictionary=record.look
		var hat:String=look.get("headwear","") if record.body=="female" else look.get("head","")
		for heading:int in 8:
			rig.look=look.duplicate(true)
			rig.render("Idle",0,heading,0.)
			var pigment:PackedByteArray=rig.pixels.get_data()
			var relief:Image=rig.relief
			valid=valid and rig.pixels.get_used_rect()==relief.get_used_rect() and rig.pixels.get_used_rect().has_area()
			if record.role=="bishop":valid=valid and rig.joints.get("staff_id","")=="crozier"
			if hat in Sets.DECORATIVE_HATS:
				# Removing a compatible selected hat must change native
				# visible pigment, including when a lowered cowl is worn.
				rig.look=look.duplicate(true)
				rig.look["headwear" if record.body=="female" else "head"]=""
				rig.render("Idle",0,heading,0.)
				valid=valid and pigment!=rig.pixels.get_data()
				distinct[record.body+":"+hat]=true
		var image_key:String=record.role+":"+str(look.wardrobe_set)+":"+hat
		if not illustrated.has(image_key):illustrated[image_key]=record
	check(valid and combinations.size()>45,"Every sampled complete wardrobe combination renders all eight headings with visible compatible hats and matched native materials")
	# The pointed cap is deliberately excluded from every generated outfit.
	check(not distinct.has("male:pileus_cornutus") and not distinct.has("female:pileus_cornutus") and not distinct.has("elder:pileus_cornutus"),"No spontaneous pointed hats in any wardrobe")
	check(distinct.has("male:skullcap") and distinct.has("female:bycocket") and distinct.has("elder:calotte") and distinct.size()>=11,"Native wardrobe audit covers allowed decorative variants across the three body rigs")
	print("Native wardrobe combinations audited: ",combinations.size()," (",combinations.size()*8," directional poses); hat witnesses ",distinct.keys())
	if DisplayServer.get_name()!="headless":
		# Native contact grid shows actual seeded outfit combinations and
		# authored anchors, not separately redrawn or scaled art.
		var samples:Array=[]
		for key:String in ["man:peasant_man:straw_hat","man:burgher_man:bycocket","man:burgher_man:calotte","man:peasant_man:skullcap","woman:peasant_woman:straw_hat","woman:burgher_woman:hennin","woman:burgher_woman:embroidered_cap","woman:burgher_woman:bycocket","elder:elder:calotte","priest:priest:skullcap","monk:monk:","nun:nun:","bishop:bishop:mitre"]:
			if illustrated.has(key):samples.append(illustrated[key])
		var sheet:=Image.create_empty(8*44,samples.size()*65,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("292a23"))
		for y:int in samples.size():
			var record:Dictionary=samples[y]
			var rig=pop._renderer(record.body)
			for h:int in 8:
				rig.look=record.look.duplicate(true)
				rig.render("Idle",0,h,0.)
				var used:Rect2i=rig.pixels.get_used_rect()
				var at:=Vector2i(h*44+22,y*65+54)+used.position-Vector2i(rig.ANCHOR)
				sheet.blit_rect_mask(rig.pixels,rig.pixels,used,at)
		sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
		check(sheet.save_png(OS.get_temp_dir().path_join("settlement-wardrobe-native.png"))==OK,"Actual authored wardrobe turnaround grid")

func signatures(pop)->Array:
	var result:Array=[]
	for actor:Dictionary in pop.actors: result.append([actor.role,actor.look.duplicate(true),actor.position])
	return result

func crest_fingerprints(pop)->Dictionary:
	var result:Dictionary={}
	for actor:Dictionary in pop.actors:
		if actor.role=="knight": result[actor.look.crest]=hash(Arms.design(actor.look.crest).shield.get_data())
	return result

# Pedestrians use the conservative grown foot rectangles. Mounted residents
# use the actual projected horse capsule, with different vertical clearance.
# Neither the foot rectangle nor the mounted rider centre alone is a valid
# collision witness for the whole horse at a street/building edge.
func resident_position_clear(pop,actor:Dictionary)->bool:
	return pop._resident_clear(actor,actor.position,actor.position,actor.heading) if pop._mounted(actor) else not pop._blocked(actor.position)

func audit_mounted_margin(stage)->void:
	var pop=stage.inhabitants
	var riders:Array=pop.actors.filter(func(a):return pop._mounted(a))
	var witness:=false
	if not riders.is_empty():
		var actor:Dictionary=riders[0]
		# Search the authored Town geometry for a native witness, not a
		# synthetic or relaxed tolerance: horizontal horses can legally
		# skirt a top/bottom edge within the old all-axis foot envelope.
		for box:Rect2 in stage.physical_obstacles:
			for offset in [-16.,-15.,-14.,-13.,-12.,box.size.y+12.,box.size.y+13.,box.size.y+14.,box.size.y+15.,box.size.y+16.]:
				for t in [0.,.25,.5,.75,1.]:
					var p:=box.position+Vector2(box.size.x*t,offset)
					if not pop._blocked(p) or not stage._scenery_clear(p,p,true,Vector2.RIGHT) or not pop._resident_clear(actor,p,p,0):continue
					var actual:Dictionary=actor.duplicate();actual.position=p;actual.heading=0
					var blocked:Dictionary=actual.duplicate();blocked.position=box.get_center()
					witness=resident_position_clear(pop,actual) and not resident_position_clear(pop,blocked)
					if witness:
						print("Mounted clearance witness: ",p," outside physical capsule blocker but inside pedestrian margin; interior position rejected")
						break
				if witness:break
			if witness:break
	check(witness,"Mounted audit accepts actual clear capsule at a foot-margin edge and rejects real building penetration")

func audit_stage(stage,town:bool)->void:
	var pop=stage.inhabitants
	check(pop!=null and pop.actors.size()==(Pop.TOWN_COUNT if town else 20),"Correct actual settlement resident count")
	if pop==null: return
	var counts:Dictionary={}
	var civic_counts:Dictionary={"peasant":0,"burgher":0,"clergy":0,"knight":0}
	var quarters:Dictionary={}
	var valid:=true
	var nearest:=INF
	for actor:Dictionary in pop.actors:
		counts[actor.role]=counts.get(actor.role,0)+1
		var set_name:String=actor.look.get("wardrobe_set","")
		var civic_group:="knight" if actor.role=="knight" else "clergy" if actor.role in ["monk","nun","priest","bishop"] else "burgher" if set_name.begins_with("burgher") else "peasant"
		civic_counts[civic_group]+=1
		var head:String=actor.look.get("head",actor.look.get("headwear",""))
		valid=valid and head!="pileus_cornutus" and (civic_group!="burgher" or head not in ["straw_hat","skullcap"])
		quarters[Vector2i(int(actor.position.x>=pop.area.get_center().x),int(actor.position.y>=pop.area.get_center().y))]=true
		valid=valid and actor.look.skin==0 and resident_position_clear(pop,actor) and not actor.pose.is_empty()
		for other:Dictionary in pop.actors:
			if not is_same(actor,other): nearest=minf(nearest,actor.position.distance_to(other.position))
		if actor.role=="knight":
			var arms:Array=[actor.look.right_arm,actor.look.left_arm]
			valid=valid and actor.look.tunic and actor.look.surcoat and actor.look.crest.begins_with("town-knight-" if town else "village-knight-") and arms.any(func(item):return item in ["sword","mace","spear"]) and arms.any(func(item):return item in Gear.SHIELDS)
		if actor.role=="bard":valid=valid and town and actor.look.head=="bycocket" and actor.look.garment=="fine_tunic" and actor.body=="male"
		if actor.role=="bishop":valid=valid and actor.body=="elder" and actor.look.head=="mitre" and actor.look.staff=="crozier" and not actor.has("offer_id")
		if not town and actor.role=="knight":valid=valid and not actor.has("offer_id")
		var pose:Dictionary=actor.pose
		valid=valid and pose.size==Vector2(pose.texture.get_size())*float(pose.pitch) and pose.pitch==2.
	check(not town or crest_fingerprints(pop).size()==5,"All five wandering knights have distinct registered heraldry")
	check(not town or civic_counts=={"peasant":10,"burgher":10,"clergy":10,"knight":5},"Actual town has exact caste quotas, including five knights")
	check(valid,"All initial actors have pale skin, safe feet, real cropped native art and valid knight equipment")
	check(counts.get("priest",0)>=1 and counts.get("monk",0)>=1 and counts.get("nun",0)>=1 and counts.get("elder",0)==2 and counts.get("man",0)>0 and counts.get("woman",0)>0 and counts.get("bard",0)==(1 if town else 0) and counts.get("bishop",0)==(1 if town else 0) and (counts.get("knight",0)==5 if town else counts.get("knight",0) in [1,2]),"Guaranteed clergy, bishop in Town, common men/women, Town and rare Village knights")
	check(quarters.size()==4 and nearest>=35.,"Residents distributed across four quarters with separation")
	var starts:Dictionary={}
	for i in pop.actors.size(): starts[i]=pop.actors[i].position
	var start:=Time.get_ticks_usec()
	var worst_usec:=0
	var max_builds:=0
	var samples:Array[float]=[]
	var valid_walk:=true
	for frame in 360:
		var t:=Time.get_ticks_usec()
		pop.advance(1./60.,stage.player)
		var cost:=Time.get_ticks_usec()-t
		samples.append(float(cost)/1000.)
		worst_usec=maxi(worst_usec,cost)
		max_builds=maxi(max_builds,pop.last_build_count)
		for actor:Dictionary in pop.actors:
			var clear:=resident_position_clear(pop,actor)
			if valid_walk and (not clear or actor.cache.size()>Pop.CACHE_LIMIT):
				print("Settlement walk failure: seed ",pop.entry_seed," frame ",frame," actor ",actor.role," mounted ",pop._mounted(actor)," position ",actor.position," clearance ",clear," cache ",actor.cache.size())
			valid_walk=valid_walk and clear and actor.cache.size()<=Pop.CACHE_LIMIT
	var moved:=0
	var cache_entries:=0
	for i in pop.actors.size():
		var actor:Dictionary=pop.actors[i]
		if actor.position.distance_to(starts[i])>12.: moved+=1
		cache_entries+=actor.cache.size()
	check(valid_walk and max_builds<=Pop.FRAME_BUDGET,"Wandering stays outside obstacles, cache and per-frame build budget bounded")
	check(moved>=int(pop.actors.size()*.8),"Most residents genuinely walk across the map and vary poses")
	samples.sort()
	print("Settlement ","Town" if town else "Village",": ",pop.actors.size()," NPCs, cache entries ",cache_entries,", pose builds ",pop.total_builds,", p50 ms ",samples[180],", p95 ms ",samples[342],", worst ms ",float(worst_usec)/1000.,", build max ",max_builds,", 360 sim frames ms ",float(Time.get_ticks_usec()-start)/1000.)
	print("Population initial ms: ",pop.initial_ms)
	for role in pop.pose_costs:
		var costs:Array=pop.pose_costs[role]
		costs.sort()
		print("Pose cost ",role,": median ",costs[costs.size()/2]," max ",costs[-1]," of ",costs.size())
	stage.queue_redraw()

func stress_placement(stage)->void:
	var sample:=Pop.new()
	sample.area=stage.inhabitants.area
	sample.obstacles.assign(stage.inhabitants.obstacles)
	sample.resident_spawns.assign(stage.inhabitants.resident_spawns)
	sample.bind_parked_mount(stage.inhabitants.parked_mount,stage.inhabitants.parked_mount_heading)
	var valid:=true
	var closest:=INF
	for seed:int in 48:
		sample.rng.seed=seed+1642
		sample.actors.clear()
		for role:String in Pop.ordinary_roles(true,sample.rng):
			var at:=sample._spot(stage.player)
			valid=valid and at.is_finite() and not sample._blocked(at)
			if not at.is_finite():break
			for actor:Dictionary in sample.actors:closest=minf(closest,at.distance_to(actor.position))
			sample.actors.append({"position":at,"role":role})
		valid=valid and sample.actors.size()==Pop.TOWN_COUNT
	check(valid and closest>=25.,"48 seeded sets fit all 35 actual town residents without skipped/overlapping positions")
	print("Town 48-seed placement stress min spacing: ",closest)
	for seed:int in [11,23,42]:
		var actual:=Pop.new()
		actual.populate(true,stage.inhabitants.area,stage._settlement_obstacles(),stage.player,seed)
		check(actual.actors.size()==Pop.TOWN_COUNT and actual.actors.all(func(actor):return not actual._blocked(actor.position) and not actor.pose.is_empty()),"Full native 35-actor Town pose build seed "+str(seed))
		print("Full Town seed ",seed," initial pose/placement ms: ",actual.initial_ms)


func rendered_cost(stage,label:String,animate:=true)->void:
	if DisplayServer.get_name()=="headless": return
	var samples:Array[float]=[]
	for i in 36:
		var start:=Time.get_ticks_usec()
		if animate: stage._process(1./60.)
		else: stage.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image()
		samples.append(float(Time.get_ticks_usec()-start)/1000.)
	samples.sort()
	print("Completed rendered ",label," frames ","with NPC updates" if animate else "with static NPC poses"," p50 ms ",samples[18],", p95 ms ",samples[34],", max ms ",samples[-1])

func run()->void:
	audit_matching()
	audit_looks()
	audit_tonsure()
	native_outfit_audit()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://settlement-population-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	var start:=Time.get_ticks_usec()
	demo._start_run()
	await process_frame
	print("Fresh Town entry ms (including checkpoint): ",float(Time.get_ticks_usec()-start)/1000.)
	var town=demo.stage
	town.set_process(false)
	demo.set_process(false)
	var before_inventory:=Store.export_inventory(demo.inventory).duplicate(true)
	var original_player:Vector2=town.player
	var original_profile:Dictionary=demo.run.profile.duplicate(true)
	audit_stage(town,true)
	audit_mounted_margin(town)
	stress_placement(town)
	check(town.player==original_player and Store.export_inventory(demo.inventory)==before_inventory,"Decorative movement does not modify player or gear")
	await rendered_cost(town,"Town",false)
	await rendered_cost(town,"Town")
	await capture("knight-settlement-town.png")
	var crest_rng:=RandomNumberGenerator.new()
	crest_rng.seed=1897
	var old_town_crest:=Arms.town_crest(0,crest_rng)
	var old_town_pigment:PackedByteArray=Arms.design(old_town_crest).shield.get_data()
	var previous:Array=signatures(town.inhabitants)
	var crests:=crest_fingerprints(town.inhabitants)
	demo._open_surface("town",original_player)
	await process_frame
	town=demo.stage
	town.set_process(false)
	check(signatures(town.inhabitants)!=previous and crest_fingerprints(town.inhabitants)!=crests,"Town entry rerolls residents and transient heraldic pigments")
	demo.run.village_id=""
	demo._open_surface("village")
	await process_frame
	var village=demo.stage
	village.set_process(false)
	audit_stage(village,false)
	await rendered_cost(village,"Village",false)
	await rendered_cost(village,"Village")
	await capture("knight-settlement-village.png")
	# Force a deterministic ordinary village visit containing two knight
	# visitors, while the actual Tavern still has no hireable knights.
	var visit_seed:=-1
	var visit_rng:=RandomNumberGenerator.new()
	for seed:int in 100:
		visit_rng.seed=seed
		if Pop.ordinary_roles(false,visit_rng).count("knight")==2:visit_seed=seed;break
	check(visit_seed>=0,"Deterministic rare two-knight village visit available")
	if visit_seed>=0:
		village._populate_settlement(visit_seed)
		var visitors:Array=village.inhabitants.actors.filter(func(actor):return actor.role=="knight")
		check(visitors.size()==2 and visitors.all(func(actor):return not actor.has("offer_id") and actor.look.crest.begins_with("village-knight-")) and demo.hire_offers.all(func(offer):return offer.role!="knight")," Actual rare second Village visitor is armed, nonhireable and separately named")
		check(Arms.design(old_town_crest).shield.get_data()==old_town_pigment,"Village visitor crest registration cannot overwrite old Town crest")

	previous=signatures(village.inhabitants)
	demo._open_surface("village")
	await process_frame
	village=demo.stage
	village.set_process(false)
	check(signatures(village.inhabitants)!=previous,"Village entry rerolls roles, outfits and positions")
	check(demo.run.profile==original_profile and Store.export_inventory(demo.inventory)==before_inventory,"Repeated settlement entries never modify the live character")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(not saved.has("inhabitants") and saved.inventory==before_inventory and saved.profile==original_profile,"Population and heraldry never modify saved character or layout")
	demo._open_surface("world")
	await process_frame
	check(demo.stage.inhabitants==null,"Overland World Map has no local residents")
	demo._open_surface("shop")
	await process_frame
	check(demo.stage.mode=="town" and demo.stage.inhabitants!=null and demo.suspended and demo.surface_service=="armorer","Armorer is a modal over the same paused town residents")
	# Studio playground inherits Town's view, but is deliberately not a town.
	var test_area=preload("res://sprite_test_area.gd").new()
	var rig=preload("res://wardrobe.gd").new()
	test_area.configure_preview(rig,"male",{})
	root.add_child(test_area)
	await process_frame
	check(test_area.inhabitants==null,"Isolated Studio Test never spawns inhabitants")
	test_area.queue_free()
	print("Settlement population audit ",checks," checks; failures ",failures)
	quit(failures)