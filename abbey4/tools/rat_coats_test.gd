extends SceneTree
const Pool=preload("res://expedition/wildlife_pool.gd")
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
	else:print("PASS ",what)
func run()->void:
	var rat_counts:=[0,0,0,0]
	var wolf_counts:=[0,0,0,0]
	var changed:=0;var packs:=0
	var old_shape:=true;var consistent:=true;var pack_ok:=true
	var rat_seed:=-1
	for seed_value in range(-4000,4000):
		for mode in ["medium","swarm"]:
			var base:=Pool.generate(seed_value,"forest",mode)
			var next:=Pool.generate(seed_value,"forest",mode,true)
			consistent=consistent and next==Pool.generate(seed_value,"forest",mode,true)
			if base.foes.size()!=next.foes.size() or base.theme!=next.theme:old_shape=false;continue
			var counts:=[0,0,0,0]
			for i in next.foes.size():
				var a:Dictionary=base.foes[i].duplicate()
				var b:Dictionary=next.foes[i].duplicate()
				if Kind.family(a.sprite)!=Kind.family(b.sprite):old_shape=false
				var id:String=b.sprite
				a.erase("sprite");b.erase("sprite")
				if a!=b:old_shape=false
				if next.theme=="rats":rat_counts[Pool.RATS.find(id)]+=1;counts[Pool.RATS.find(id)]+=1
				if next.theme=="wolves":counts[Pool.WOLVES.find(id)]+=1
			if rat_seed==-1 and mode=="swarm":
				var plains:=Pool.generate(seed_value,"plains",mode,true)
				if plains.theme=="rats" and Pool.RATS.all(func(id):return plains.foes.any(func(foe):return foe.sprite==id)):rat_seed=seed_value
			if next.theme=="wolves":
				var dominant:int=counts.find(counts.max())
				packs+=1;wolf_counts[dominant]+=1
				var outliers:int=next.foes.size()-counts.max()
				pack_ok=pack_ok and outliers<=1
				if outliers==1:changed+=1
	check(consistent and old_shape,"Coat RNG deterministic and preserves all previous roster identity, HP and family data")
	check(rat_counts[0]>rat_counts[1] and rat_counts[1]>rat_counts[2] and rat_counts[2]>rat_counts[3] and rat_counts[3]>0,"Rat colors follow descending rarity")
	check(wolf_counts[0]>wolf_counts[1] and wolf_counts[1]>wolf_counts[2] and wolf_counts[2]>wolf_counts[3] and wolf_counts[3]>0,"Wolf dominant colors follow descending rarity")
	check(pack_ok and float(changed)/packs>.20 and float(changed)/packs<.30,"Wolf pack has at most one outlier; roughly one-quarter of packs")
	print("Rat counts ",rat_counts,"; wolf dominant counts ",wolf_counts,"; outliers ",changed,"/",packs)
	var orig="res://art/giant_rat_turn"
	var source:Image=(load(orig+".png") as Texture2D).get_image()
	var spec:Image=(load(orig+"_spec.png") as Texture2D).get_image()
	var mask:Image=(load(orig+"_palette.png") as Texture2D).get_image()
	var meta:Resource=load(orig+".tres")
	var colors:Dictionary={}
	for id:String in Pool.RATS:
		var path:="res://art/"+id+"_turn"
		var ink:Image=(load(path+".png") as Texture2D).get_image()
		var relief:Image=(load(path+"_spec.png") as Texture2D).get_image()
		var tags:Image=(load(path+"_palette.png") as Texture2D).get_image()
		var atlas:Resource=load(path+".tres")
		var p:=ink.get_data();var q:=source.get_data();var r:=relief.get_data()
		var same:=true
		var body_changed:=false
		for i in range(0,p.size(),4):
			if p[i+3]!=q[i+3]:same=false;break
			if p[i+3]==0:continue
			var material:Vector3i=Vector3i(r[i],r[i+1],r[i+2])
			var changeable:=material in [Vector3i(5,47,10),Vector3i(6,50,10),Vector3i(5,43,9),Vector3i(8,56,11)]
			var different:bool=p[i]!=q[i] or p[i+1]!=q[i+1] or p[i+2]!=q[i+2]
			if different and not changeable:same=false;break
			if different:body_changed=true
		colors[id]=hash(p)
		check(same and (body_changed or id=="giant_rat") and spec.get_data()==r and mask.get_data()==tags.get_data() and atlas.get_meta("cells")==meta.get_meta("cells") and atlas.get_meta("anchors")==meta.get_meta("anchors"),id+" exact native geometry/material, original flesh detail and mate palette")
		var rig:=Rig.new();rig.select_entity(id)
		for heading in 8:
			rig.render("Strike",5,heading)
			var cell:Rect2i=meta.get_meta("cells")[(16+5)*8+heading]
			if rig.fine_pixels().get_data()!=ink.get_region(cell).get_data():same=false
		check(same and id in Kind.spawn_ids() and id in Rig.ids() and Kind.family(id)=="giant_rat",id+" all heading Studio pose pixels and gameplay registration")
	check(colors.values().size()==4 and colors.values().all(func(v):return colors.values().count(v)==1),"Four distinct pigments")
	# Existing active encounters must stay original. Only versioned coats
	# change; same footprints mean identical scenery and positions.
	var data:Dictionary={"seed":rat_seed,"terrain":"plains","approach":Vector2.RIGHT,"difficulty":"swarm","wildlife_pool_v2":true,"outdoor_props_v3":true}
	var legacy:=Land.generate(data)
	data.wildlife_coats_v3=true
	var versioned:=Land.generate(data)
	var restored:=Land.generate(data)
	var exact:=true
	for i in legacy.enemies.size():
		var a:Dictionary=legacy.enemies[i].duplicate();a.erase("sprite")
		var b:Dictionary=versioned.enemies[i].duplicate();b.erase("sprite")
		if a!=b:exact=false
	var l:=legacy.duplicate();var v:=versioned.duplicate();l.erase("enemies");v.erase("enemies")
	check(exact and l==v and versioned==restored and legacy.enemies.all(func(e):return e.sprite=="giant_rat"),"Versioned layout only changes pigment identity; all old positions and scenery remain exact")
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("expedition");await process_frame
	var demo=current_scene.active
	demo.store.directory="user://rat-coat-audit";demo.seed_text="42";demo._start_run();await process_frame
	demo._travel("world");await process_frame
	data.merge({"return_position":demo.stage.player,"return_zoom":1,"state":Land.state()})
	demo.run.minutes=720.
	demo._enter_wilderness(data,"entry");await process_frame
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	var live:=true;var live_ids:Dictionary={}
	for i in stage.enemies.size():
		var d=stage.enemies[i];live_ids[d.creature]=true
		live=live and d.creature==versioned.enemies[i].sprite and d.radius==10. and stage._actor_position_clear(d.pos,d.radius)
	check(live and live_ids.size()==4,"Actual mixed swarm instantiates four exact identified coats")
	if DisplayServer.get_name()!="headless":
		stage.player=stage.plan.bounds.get_center()+Vector2.LEFT*32.;stage.direction=Vector2.RIGHT;stage.mouse_in_window=false
		stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
		stage._process(0.);stage.painting.queue_redraw()
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("rat-coats-actual.png"))==OK,"Actual daytime versioned swarm captured")
	check(demo.checkpoint(),"Checkpoint exact swarm")
	demo._resume_slot(demo.run.slot);await process_frame
	stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	check(stage.plan.enemies==versioned.enemies and demo.run.encounter.wildlife_coats_v3,"Resume retains exact coat identities")
	print("Rat coat audit: ",checks," checks, ",failures," failures");quit(failures)
