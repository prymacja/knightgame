extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func empty_gear():
	var g=Gear.new()
	for slot in g.body: g.body[slot]=""
	return g
func permutations(items:Array)->Array:
	if items.is_empty(): return [[]]
	var result:Array=[]
	for i in items.size():
		var remaining:=items.duplicate()
		var first=remaining.pop_at(i)
		for tail:Array in permutations(remaining): result.append([first]+tail)
	return result
func equip_ids(g,items:Array,column:String)->bool:
	var success=true
	for id in items:
		g.add_to_backpack(id)
		var destination:String=g.column_drop_slot(id,column)
		success=success and destination!="" and g.can_move_to(id,column,-1) and g.move_to(id,column,-1)
	return success
func run()->void:
	for base:String in ["hood_up","hood_down","cap"]:
		for top:String in ["helmet","reinforced_helm","nasal"]:
			for ordering:Array in permutations([base,"coif",top]):
				var g=empty_gear()
				check(equip_ids(g,ordering,"head") and g.column_layers("head")==Gear.HEAD_LAYERS and g.body.hood==base and g.body.coif_layer=="coif" and g.body.head==top and g.legal_loadout(),"Stack head independently of insertion order: "+str(ordering))
				check(not g.column_can_expand("head"),"Full three-layer head cannot expand")
	for ordering:Array in permutations(["tunic","gambeson","mail","chestplate","surcoat"]):
		var g=empty_gear()
		check(equip_ids(g,ordering,"body") and g.column_layers("body")==Gear.BODY_LAYERS and g.body.under=="tunic" and g.body.padding=="gambeson" and g.body.mail_layer=="mail" and g.body.chest=="chestplate" and g.body.outer=="surcoat" and g.legal_loadout(),"Full ordered body: "+str(ordering))
		check(not g.column_can_expand("body"),"Full five-layer body cannot expand")
	var g=empty_gear()
	check(equip_ids(g,["hood_up","coif","helmet"],"head") and equip_ids(g,["tunic","gambeson","mail","chestplate","surcoat"],"body"),"Equip every layer")
	for id in ["hood_up","coif","helmet","gambeson","mail","chestplate"]: g.set_condition(id,.47,false)
	check(is_equal_approx(g.damage_multiplier(),.49),"All five currently protective layers contribute protection")
	g.add_to_backpack("cap")
	g.add_to_backpack("reinforced_cuirass")
	check(g.move("cap","head") and g.body.hood=="cap" and g.location("hood_up")=="backpack" and g.body.coif_layer=="coif" and g.body.head=="helmet","Replacing base cap/cowl preserves coif and helmet")
	check(is_equal_approx(g.damage_multiplier(),.44),"Leather cap adds the sixth independent protective layer")
	check(g.move("reinforced_cuirass","chest") and g.body.chest=="reinforced_cuirass" and g.location("chestplate")=="backpack" and g.body.padding=="gambeson" and g.body.mail_layer=="mail","Replacing top armor preserves lower layers")
	check(g.condition_of("chestplate")==.47 and g.condition_of("hood_up")==1.,"Condition follows displaced items")
	g.add_to_backpack("mitre")
	g.add_to_backpack("bishop_vestments")
	var before:=Store.export_inventory(g)
	check(g.column_drop_slot("mitre","head")=="" and not g.can_move("mitre","head") and not g.move("mitre","head") and Store.export_inventory(g)==before,"Mitre rejects existing head base/coif atomically")
	check(g.column_drop_slot("bishop_vestments","body")=="" and not g.move("bishop_vestments","body") and Store.export_inventory(g)==before,"Bishop vestments reject body armor atomically")
	check(g.move("coif","backpack") and g.move("cap","backpack") and g.move("mitre","head") and not g.column_can_expand("head") and g.column_layers("head")==["head"],"Mitre only allowed and collapses head column")
	before=Store.export_inventory(g)
	check(not g.move("hood_up","head") and not g.move("coif","head") and Store.export_inventory(g)==before,"Mitre is exclusive in either insertion direction")
	check(g.move("helmet","head") and g.move("coif","head") and g.move("cap","head"),"Replace mitre and rebuild ordinary layers")
	for slot in ["padding","mail_layer","chest","outer"]: check(g.move(g.body[slot],"backpack"),"Remove any layer independently: "+slot)
	check(g.move("bishop_vestments","body") and g.column_layers("body")==["under"] and not g.column_can_expand("body"),"Exclusive vestments equip alone")
	before=Store.export_inventory(g)
	check(not g.move("gambeson","body") and not g.move("mail","body") and not g.move("surcoat","body") and Store.export_inventory(g)==before,"Vestments block each other layer without loss")
	check(g.move("tunic","body") and g.column_can_expand("body"),"Normal tunic can replace exclusive vestments")
	check(g.move("gambeson","chest") and g.move("mail","chest") and g.move("chestplate","chest") and g.move("surcoat","body"),"Legacy chest moves route by canonical category")
	var saved:=Store.export_inventory(g)
	var restored=Gear.new()
	Store.restore_inventory(restored,saved)
	check(Store.export_inventory(restored)==saved,"Canonical complete layered equipment saves and restores exactly")
	Store.restore_inventory(restored,{"body":{"head":"coif","hood":"hood_up","under":"tunic","chest":"mail","padding":"gambeson","right_arm":"sword","left_arm":"shield"},"backpack":["helmet","chestplate"],"condition":{"coif":.42,"mail":.31}})
	check(restored.body.head=="" and restored.body.coif_layer=="coif" and restored.body.hood=="hood_up" and restored.body.mail_layer=="mail" and restored.body.chest=="" and restored.body.padding=="gambeson" and restored.condition_of("coif")==.42 and restored.condition_of("mail")==.31,"Legacy cap/coif and chest armor migrate with original lower layers and condition")
	check(restored.move("helmet","head") and restored.move("chestplate","chest") and restored.column_layers("head")==Gear.HEAD_LAYERS and restored.column_layers("body")==["under","padding","mail_layer","chest"],"Legacy save can stack new top layers")
	Store.restore_inventory(restored,{"body":{"head":"cap","hood":"hood_down","under":"bishop_vestments","chest":"chestplate","padding":"gambeson","mail_layer":"mail","outer":"surcoat"},"condition":{"cap":.3,"mail":.6}})
	check(restored.body.hood=="hood_down" and restored.location("cap")=="backpack" and restored.condition_of("cap")==.3 and restored.column_layers("body")==["under"],"Conflicting old save retains preferred canonical base and vestments")
	check(["chestplate","gambeson","mail","surcoat"].all(func(id):return restored.location(id)=="backpack") and restored.condition_of("mail")==.6,"Incompatible legacy armor safely stowed with durability")
	Store.restore_inventory(restored,{"body":{"head":"mitre","hood":"hood_up","coif_layer":"coif","under":"tunic"},"condition":{"coif":.2}})
	check(restored.column_layers("head")==["head"] and restored.location("hood_up")=="backpack" and restored.location("coif")=="backpack" and restored.condition_of("coif")==.2,"Legacy mitre exclusivity stows other headwear without loss")
	g=empty_gear()
	g.body.head="coif"
	g.body.hood="cap"
	g.body.chest="mail"
	g.body.padding="gambeson"
	g.add_to_backpack("helmet")
	g.add_to_backpack("chestplate")
	check(g.move("helmet","head") and g.move("chestplate","chest") and g.body.coif_layer=="coif" and g.body.mail_layer=="mail","Legacy direct assignment routes on subsequent transaction")
	var look:Dictionary={"head":"nasal","hood":"hood_up","coif_layer":"coif","chest":"reinforced_cuirass","padding_layer":"gambeson","mail_layer":"mail","garment":"cassock","tunic":true,"surcoat":true,"right_arm":"sword","left_arm":"shield","padding":Color.RED}
	check(g.equip_studio(look) and g.body.hood=="hood_up" and g.body.coif_layer=="coif" and g.body.head=="nasal" and g.body.padding=="gambeson" and g.body.mail_layer=="mail" and g.body.chest=="reinforced_cuirass" and g.body.under=="cassock" and g.appearance.padding==Color.RED,"Canonical Studio look uses separate gambeson item and dye")
	check(g.location("cap")=="backpack" and g.location("helmet")=="backpack" and g.location("chestplate")=="backpack","Studio stows replaced physical armor")
	before=Store.export_inventory(g)
	look.head="mitre"
	check(not g.equip_studio(look) and Store.export_inventory(g)==before,"Invalid Studio layer combination rejects atomically")
	look.erase("coif_layer")
	look.head="coif"
	look.erase("mail_layer")
	look.chest="mail"
	check(g.equip_studio(look) and g.body.head=="" and g.body.coif_layer=="coif" and g.body.chest=="" and g.body.mail_layer=="mail" and g.body.padding=="gambeson","Legacy Studio visible top choices route to real slots")

	Store.restore_inventory(restored,{"body":{"hood":"torch","left_arm":"torch","right_arm":"sword"},"backpack":["torch"],"torch_reserve":1,"condition":{"torch":.3}})
	check(restored.torch_count()==4 and restored.body.hood=="" and restored.condition_of("torch")==.3,"Malformed old wear slot containing spare torch migrates without loss")
	print("Equipment layers audit: ",checks," checks; failures ",failures)
	quit(failures)
