extends SceneTree
# Real Sprite Studio choices share the canonical ordered gear model.
# The viewport remains 1280x720 while the layered picker scrolls.
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func selector(studio,key:String)->Control:
	return studio.layer_selectors["male_head" if key in ["hood","coif_layer","head"] else "male_body"]
func choose(studio,key:String,value:Variant)->void:
	var menu=selector(studio,key)
	check(value in menu.values_for(key),"Studio provides "+key+"="+str(value))
	if value in menu.values_for(key):menu.select_layer(key,value)
func click_window(window:Window,control:Control)->void:
	if DisplayServer.get_name()=="headless":
		if control is CheckBox: control.set_pressed(not control.button_pressed)
		elif control is Button:control.pressed.emit()
		await process_frame
		return
	var at:=Vector2(window.position)+control.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	root.push_input(move,true)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		click.position=at
		click.global_position=at
		root.push_input(click,true)
	await process_frame
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func run()->void:
	var gear:=Gear.new()
	var studio:=preload("res://sprite_studio.gd").new()
	studio.model.equip(gear.body,gear.accessories)
	root.add_child(studio)
	await process_frame
	await process_frame
	for key in ["hood","coif_layer","head","garment","padding_layer","mail_layer","chest","surcoat"]:
		check(not selector(studio,key).values_for(key).is_empty(),"Studio has independent layer "+key)
	# Real dropdown with multi-select checkboxes, not one OptionButton per layer.
	var menu=studio.layer_selectors["male_head"]
	menu.trigger.pressed.emit()
	await process_frame
	await process_frame
	check(menu.popup.visible and menu.close_button.is_visible_in_tree(),"Head multi-choice popup opens with visible X")
	await click_window(menu.popup,menu.controls["hood"]["cap"])
	if not studio.model.look.coif_layer=="coif":await click_window(menu.popup,menu.controls["coif_layer"]["coif"])
	check(studio.model.look.hood=="cap" and studio.model.look.coif_layer=="coif","Clicking independent checkboxes retains both choices")
	await capture("knight-studio-head-layers")
	await click_window(menu.popup,menu.close_button)
	await process_frame
	check(not menu.popup.visible,"X closes popup without altering selected layers")
	choose(studio,"hood","cap")
	choose(studio,"coif_layer","coif")
	choose(studio,"head","helmet")
	choose(studio,"garment","tunic")
	choose(studio,"padding_layer","gambeson")
	choose(studio,"mail_layer","mail")
	choose(studio,"chest","chestplate")
	choose(studio,"surcoat",true)
	await process_frame
	check(studio.model.look.hood=="cap" and studio.model.look.coif_layer=="coif" and studio.model.look.head=="helmet","Preview retains three head layers")
	check(studio.model.look.tunic and studio.model.look.padding_layer=="gambeson" and studio.model.look.mail_layer=="mail" and studio.model.look.chest=="chestplate" and studio.model.look.surcoat,"Preview retains all five body layers")
	check(gear.body.hood!="cap" and gear.body.padding!="gambeson","Studio itself never changes detached gear")
	check(gear.equip_studio(studio.model.look),"Explicit detached inventory transaction succeeds")
	check(gear.body.hood=="cap" and gear.body.coif_layer=="coif" and gear.body.head=="helmet","Independent inventory transaction applies head layer order")
	check(gear.body.under=="tunic" and gear.body.padding=="gambeson" and gear.body.mail_layer=="mail" and gear.body.chest=="chestplate" and gear.body.outer=="surcoat","Independent inventory transaction applies body layer order")
	choose(studio,"head","mitre")
	choose(studio,"garment","bishop_vestments")
	check(studio.model.look.hood=="" and studio.model.look.coif_layer=="" and studio.model.look.head=="mitre","Mitre preview is exclusive")
	check(studio.model.look.padding_layer=="" and studio.model.look.mail_layer=="" and studio.model.look.chest=="" and not studio.model.look.surcoat,"Bishop preview clears armor layers")
	check(gear.equip_studio(studio.model.look),"Explicit detached inventory transaction succeeds")
	check(gear.body.head=="mitre" and gear.body.hood=="" and gear.body.coif_layer=="","Mitre saved alone")
	check(gear.body.under=="bishop_vestments" and gear.body.padding=="" and gear.body.mail_layer=="" and gear.body.chest=="" and gear.body.outer=="","Vestments saved alone")
	for id in ["cap","coif","helmet","tunic","gambeson","mail","chestplate","surcoat"]:
		check(gear.owns(id),"Every displaced item retained: "+id)
	var body_menu=studio.layer_selectors["male_body"]
	body_menu.trigger.pressed.emit()
	await process_frame
	await process_frame
	check(body_menu.popup.visible and body_menu.close_button.is_visible_in_tree(),"Body choices popup remains scrollable and closable")
	check(body_menu.quick_dyers.has("cloth") and body_menu.quick_dyers["cloth"].is_visible_in_tree(),"Primary dye picker remains beside collapsed Body field")
	body_menu.quick_dyers["cloth"].color_changed.emit(Color("575e41"))
	check(studio.model.look.cloth==Color("575e41") and body_menu.dyers["cloth"].color==Color("575e41"),"Quick dye and detailed popup dye stay synchronized")
	check(body_menu.content.get_combined_minimum_size().y>body_menu.popup.size.y,"Body can display all layers within a bounded scroll area")
	await capture("knight-studio-body-layers")
	body_menu.close_button.pressed.emit()
	check(studio.size.x<=1280. and studio.size.y<=720.,"Large wardrobe does not overflow native logical viewport")
	choose(studio,"hood","hood_up")
	choose(studio,"padding_layer","gambeson")
	check(studio.model.look.head=="" and studio.model.look.garment=="","Layer choices displace exclusive preview pieces")
	check(gear.equip_studio(studio.model.look),"Explicit detached inventory transaction succeeds")
	check(gear.body.hood=="hood_up" and gear.body.padding=="gambeson" and gear.owns("mitre") and gear.owns("bishop_vestments"),"Changed layer selection safely saves old pieces")
	studio._set_body_type("female")
	await process_frame
	await process_frame
	var female_body=studio.layer_selectors["female_body"]
	var female_head=studio.layer_selectors["female_head"]
	check(female_body.is_visible_in_tree() and female_head.is_visible_in_tree() and not body_menu.is_visible_in_tree(),"Female has exactly its own Body and Head dropdowns")
	female_body.select_layer("garment","nun_habit_brown")
	female_body.select_layer("apron",true)
	female_head.trigger.pressed.emit()
	await process_frame
	female_head.controls["hood"]["hood_up"].set_pressed(true)
	female_head.controls["veil"][true].set_pressed(true)
	female_head.select_dye("veil_color",Color("69503a"))
	check(studio.female_model.look.apron and studio.female_model.look.hood=="hood_up" and studio.female_model.look.veil and studio.female_model.look.veil_color==Color("69503a"),"Female can stack garment, apron, cowl and veil with individual dye")
	await capture("knight-studio-female-head-layers")
	female_head.close_button.pressed.emit()
	female_head.select_layer("veil",false)
	check(not studio.female_model.look.veil and studio.female_model.look.hood=="hood_up","Removing veil retains independent cowl")
	studio.queue_free()
	await process_frame
	await process_frame
	print("Layered Sprite Studio audit: ",checks," checks, failures ",failures)
	quit(failures)
