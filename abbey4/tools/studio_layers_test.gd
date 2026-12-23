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
func choose(studio,key:String,value:Variant)->void:
	var index:int=studio.option_values[key].find(value)
	check(index>=0,"Studio provides "+key+"="+str(value))
	if index>=0:
		studio.options[key].select(index)
		studio.options[key].item_selected.emit(index)
func run()->void:
	var gear:=Gear.new()
	var studio:=preload("res://sprite_studio.gd").new()
	studio.model.equip(gear.body,gear.accessories)
	root.add_child(studio)
	await process_frame
	await process_frame
	for key in ["hood","coif_layer","head","garment","padding_layer","mail_layer","chest","surcoat"]:
		check(studio.options.has(key),"Studio has independent layer "+key)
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
	check(studio.size.x<=1280. and studio.size.y<=720.,"Large wardrobe does not overflow native logical viewport")
	choose(studio,"hood","hood_up")
	choose(studio,"padding_layer","gambeson")
	check(studio.model.look.head=="" and studio.model.look.garment=="","Layer choices displace exclusive preview pieces")
	check(gear.equip_studio(studio.model.look),"Explicit detached inventory transaction succeeds")
	check(gear.body.hood=="hood_up" and gear.body.padding=="gambeson" and gear.owns("mitre") and gear.owns("bishop_vestments"),"Changed layer selection safely saves old pieces")
	studio.queue_free()
	await process_frame
	await process_frame
	print("Layered Sprite Studio audit: ",checks," checks, failures ",failures)
	quit(failures)
