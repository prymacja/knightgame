extends SceneTree

const Cloth=preload("res://natural_cloth.gd")
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Pop=preload("res://settlement_population.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Studio=preload("res://sprite_studio.gd")
const Gear=preload("res://equipment_data.gd")
const Garments=preload("res://garment_art.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func _initialize()->void: run.call_deferred()

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_temp_dir().path_join(name)
	check(root.get_texture().get_image().save_png(filename)==OK,"Studio capture "+filename)

func run()->void:
	var choices:Array=Cloth.SWATCHES.map(func(c):return Color(c))
	check(Cloth.NAMES.size()==8 and choices.size()==8 and choices.all(func(c):return choices.count(c)==1) and Cloth.NAMES==["Brown","Beige / yellow","White","Black","Red","Green","Blue","Grey"],"Eight named colors, including black, white and grey")
	check(Rig.BASIC_SWATCHES.cloth==Cloth.SWATCHES and Rig.BASIC_SWATCHES.hood_color==Cloth.SWATCHES and Female.DRESS_SWATCHES==Cloth.SWATCHES and Female.VEIL_SWATCHES==Cloth.SWATCHES and Elder.CLOTH_SWATCHES==Cloth.SWATCHES and Pop.NATURAL_DYES==Cloth.SWATCHES,"Common clothing pool in all Studio rigs and population")
	var chroma_ok:=true
	var rgb_dyes:Array=[choices[4],choices[5],choices[6]]
	for color:Color in rgb_dyes:
		var muted:=Cloth.finish(color)
		var vibrant:=Cloth.finish(color,true)
		chroma_ok=chroma_ok and muted.s<color.s and vibrant.s>color.s and vibrant.v>color.v and absf(muted.h-color.h)<.001 and absf(vibrant.h-color.h)<.001
		var hats=preload("res://decorative_hat_art.gd")
		chroma_ok=chroma_ok and hats.finish_dye("skullcap",color)==muted and hats.finish_dye("bycocket",color)==vibrant and hats.finish_dye("calotte",color)==vibrant
		chroma_ok=chroma_ok and Garments.hood_shade(color,2).s<Garments.hood_shade(color,2,false).s
	for color:Color in [choices[2],choices[3],choices[7]]:
		chroma_ok=chroma_ok and Cloth.finish(color)==color and Cloth.finish(color,true)==color
	check(chroma_ok,"Natural dye identities and neutral cloth stay intact; fine fabrics deepen chroma while commonplace fabrics fade")
	check(Gear.HABIT_COLORS==["black","brown","white"],"Habit palette remains exactly black/brown/white")
	var gen:=RandomNumberGenerator.new()
	gen.seed=3988745
	var rng_pop:=Pop.new()
	rng_pop.rng.seed=1234
	var player_colors:Dictionary={}
	var elder_colors:Dictionary={}
	var woman_colors:Dictionary={}
	var men_colors:Dictionary={}
	var in_pool:=true
	var habits_ok:=true
	var offers_ok:=true
	for i in 240:
		var randomized:=Rig.random_look(gen)
		in_pool=in_pool and randomized.cloth in choices and randomized.hood_color in choices
		player_colors[randomized.cloth]=true
		var man:=rng_pop._look_for("man")
		var woman:=rng_pop._look_for("woman")
		var elder:=rng_pop._look_for("elder")
		in_pool=in_pool and man.cloth in choices and woman.cloth in choices and elder.cloth in choices and man.hood_color in choices and woman.veil_color in choices
		men_colors[man.cloth]=true
		woman_colors[woman.cloth]=true
		elder_colors[elder.cloth]=true
		var monk:=rng_pop._look_for("monk")
		var nun:=rng_pop._look_for("nun")
		habits_ok=habits_ok and monk.garment=="habit" and monk.habit_color in Gear.HABIT_COLORS and nun.garment.trim_prefix("nun_") in Pop.HABITS and nun.veil_color==Garments.shade(nun.garment.trim_prefix("nun_"),2) and monk.hood_color==Garments.shade(Garments.resolved_habit(monk.garment,monk.habit_color),2)
		for offer:Dictionary in Roster.make_offers(i):
			if offer.role in ["woman","elder","knight"]:offers_ok=offers_ok and offer.look.cloth in choices
	check(in_pool and player_colors.size()==8 and men_colors.size()==8 and woman_colors.size()==8 and elder_colors.size()==8,"Randomized generic cloth includes all eight colors only")
	check(habits_ok,"Fixed habit colors/veil and matching hood unchanged")
	check(offers_ok,"New hired followers inherit shared generic palette")
	var elder_rig:=Elder.new()
	var old_custom:=Color("625443")
	var valid:=true
	var separation:=true
	var by_heading:Dictionary={}
	for heading in range(8):
		var hashes:Dictionary={}
		for c:Color in choices:
			elder_rig.look.cloth=c
			elder_rig.render("Idle",0,heading)
			hashes[hash(elder_rig.pixels.get_data())]=true
			var rect:=elder_rig.pixels.get_used_rect()
			for y in range(rect.position.y,rect.end.y):
				for x in range(rect.position.x,rect.end.x):
					valid=valid and elder_rig.pixels.get_pixel(x,y).a==elder_rig.relief.get_pixel(x,y).a
			var ramp:=Cloth.ramp(c)
			for k in range(1,ramp.size()):separation=separation and ramp[k].get_luminance()>ramp[k-1].get_luminance()
		by_heading[heading]=hashes.size()==8
		elder_rig.look.cloth=old_custom
		elder_rig.render("Idle",0,heading)
		valid=valid and elder_rig.look.cloth==old_custom
	check(valid and separation and by_heading.values().all(func(b):return b),"All eight dye silhouettes, native material support, distinct tonal ramps, custom old colors retained")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("elderly")
	studio.playing=false
	studio.motion_picker.select(1)
	studio.motion_picker.item_selected.emit(1)
	studio.heading=2
	studio.direction.select(2)
	# Test the expanded Body selector's actual coat dye row, not whichever
	# ColorPickerButton happens to be the last descendant of the entire
	# clothing column (collapsed quick chips and other garments have none
	# of the coat row's preset buttons).
	var body=studio.layer_selectors["elderly_body"]
	var picker:ColorPickerButton=body.dyers.get("cloth")
	var quick:ColorPickerButton=body.quick_dyers.get("cloth")
	var buttons:Array[Button]=[]
	var row:Control=null
	if is_instance_valid(picker):
		row=picker.get_parent()
		for child:Node in row.get_children():
			if child is Button and not child is ColorPickerButton:buttons.append(child)
	body.trigger.pressed.emit()
	await process_frame
	await process_frame
	var correct_row:bool=is_instance_valid(row) and row.get_parent()==body.content and row.get_child(0) is Label and row.get_child(0).text=="Coat dye"
	check(correct_row and body.popup.visible and row.is_visible_in_tree() and buttons.size()==8 and is_instance_valid(quick) and quick.is_visible_in_tree(),"Actual Elderly Studio coat row shows 8 selectable swatches")
	check(buttons.size()==8 and buttons.all(func(b):return b.is_visible_in_tree() and not b.disabled and row.get_global_rect().encloses(b.get_global_rect())),"All eight coat swatches fit in the opened Body dye row and are enabled")
	var painted:Dictionary={}
	if buttons.size()==8:
		for index in range(8):
			var button:Button=buttons[index]
			button.pressed.emit()
			studio._process(0.)
			check(studio.elderly_model.look.cloth==choices[index] and picker.color==choices[index] and quick.color==choices[index],"Actual coat dye button "+Cloth.NAMES[index])
			painted[hash(studio.elderly_model.pixels.get_data())]=true
			if index in [2,3]:
				await capture("natural-cloth-elder-"+Cloth.NAMES[index].to_lower()+".png")
	check(painted.size()==8,"All eight actual Studio choices visibly repaint the coat")
	# Bishop vestments retain their own fixed palette. Return to coat
	# via the real garment selector to verify the dye still exists.
	body.select_layer("garment","bishop_vestments")
	check(not row.visible and not quick.visible and studio.elderly_model.look.cloth==choices[7],"Fixed bishop vestments hide coat dyes without discarding the remembered color")
	body.select_layer("garment","coat")
	check(row.visible and quick.visible and picker.color==choices[7] and quick.color==choices[7],"Returning to coat restores both dye controls and the last natural color")
	body.popup.hide()
	await process_frame
	studio.queue_free()
	await process_frame
	print("Natural cloth audit: ",checks," checks; failures ",failures)
	quit(failures)
