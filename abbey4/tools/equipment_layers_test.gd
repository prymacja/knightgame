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
		check(equip_ids(g,ordering+["cape"],"body") and g.column_layers("body")==Gear.BODY_LAYERS and g.body.under=="tunic" and g.body.padding=="gambeson" and g.body.mail_layer=="mail" and g.body.chest=="chestplate" and g.body.outer=="surcoat" and g.body.cape=="cape" and g.legal_loadout(),"Full ordered body: "+str(ordering))
		check(not g.column_can_expand("body"),"Full six-layer body cannot expand")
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
	check(g.column_drop_slot("mitre","head")=="head" and g.can_move("mitre","head") and Store.export_inventory(g)==before,"Checking full-column mitre replacement is nonmutating")
	check(g.move("mitre","head") and not g.column_can_expand("head") and g.column_layers("head")==["head"],"Mitre replaces every head layer and collapses column")
	check(["cap","coif","helmet"].all(func(id):return g.location(id)=="backpack") and is_equal_approx(g.condition_of("coif"),.47),"Every replaced head item is safely stowed with its condition")
	before=Store.export_inventory(g)
	check(not g.move("hood_up","head") and not g.move("coif","head") and Store.export_inventory(g)==before,"Ordinary lower layers cannot stack over mitre")
	check(g.move("helmet","head") and g.move("coif","head") and g.move("cap","head"),"Replace mitre and rebuild ordinary layers")
	before=Store.export_inventory(g)
	check(g.column_drop_slot("bishop_vestments","body")=="under" and g.can_move("bishop_vestments","body") and Store.export_inventory(g)==before,"Checking full-column vestment replacement is nonmutating")
	check(g.move("bishop_vestments","body") and g.column_layers("body")==["under"] and g.column_can_expand("body"),"Exclusive vestments replace protective layers; cape can still be worn")
	check(["tunic","gambeson","mail","reinforced_cuirass","surcoat"].all(func(id):return g.location(id)=="backpack") and is_equal_approx(g.condition_of("mail"),.47),"Every replaced Body item safely stowed with condition")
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
	check(g.equip_studio(look) and g.column_layers("head")==["head"] and g.location("hood_up")=="backpack" and g.location("coif")=="backpack" and g.location("nasal")=="backpack","Legacy Studio mitre choice safely stows all lower layers")
	look.erase("coif_layer")
	look.head="coif"
	look.erase("mail_layer")
	look.chest="mail"
	check(g.equip_studio(look) and g.body.head=="" and g.body.coif_layer=="coif" and g.body.chest=="" and g.body.mail_layer=="mail" and g.body.padding=="gambeson","Legacy Studio visible top choices route to real slots")

	Store.restore_inventory(restored,{"body":{"hood":"torch","left_arm":"torch","right_arm":"sword"},"backpack":["torch"],"torch_reserve":1,"condition":{"torch":.3}})
	check(restored.torch_count()==4 and restored.body.hood=="" and restored.condition_of("torch")==.3,"Malformed old wear slot containing spare torch migrates without loss")
	# Cowl has one new stock item and two states. Worn and backpack
	# toggles keep exact physical locations, dye, and owned uniqueness.
	g=empty_gear()
	g.gold=20
	g.appearance.hood_color=Color("4e617b")
	check("hood_up" in Gear.registered_ids() and "hood_up" in Gear.SHOP_STOCK and "hood_down" not in Gear.registered_ids() and "hood_down" not in Gear.SHOP_STOCK,"Single stock cowl, folded state remains supported")
	check(g.buy("hood_up"),"Acquire one cowl")
	var cowl_index:int=g.backpack.find("hood_up")
	check(g.toggle_cowl("hood_up") and g.backpack[cowl_index]=="hood_down" and not g.owns("hood_up") and g.acquisition_owns("hood_up"),"Backpack state toggles same cell")
	var prior_gold:int=g.gold
	check(not g.buy("hood_up") and g.gold==prior_gold and not g.buy("hood_down"),"Folded cowl blocks another redundant purchase")
	g.add_to_backpack("hood_up")
	g.add_to_backpack("hood_down")
	check(g.backpack.count("hood_down")==1 and not g.owns("hood_up"),"Direct grants do not duplicate either cowl state")
	check(g.move("hood_down","head") and g.toggle_cowl("hood_down") and g.body.hood=="hood_up" and g.appearance.hood_color==Color("4e617b"),"Worn cowl toggles in place without dye change")
	var snapshot:=Store.export_inventory(g)
	check(not g.toggle_cowl("hood_down") and not g.toggle_cowl("cap") and Store.export_inventory(g)==snapshot,"Unowned and non-cowl toggle requests do nothing")
	check(g.toggle_cowl("hood_up"),"Fold worn cowl")
	Store.restore_inventory(restored,Store.export_inventory(g))
	check(restored.body.hood=="hood_down" and restored.appearance.hood_color==Color("4e617b") and restored.acquisition_owns("hood_up") and not restored.owns("hood_up"),"Folded state and arbitrary dye survive actual save roundtrip")
	var studio_look:Dictionary={"head":"","hood":"hood_up","coif_layer":"","chest":"","padding_layer":"","mail_layer":"","garment":"","tunic":false,"surcoat":false,"right_arm":"","left_arm":"","hood_color":Color("4e617b")}
	check(restored.equip_studio(studio_look) and restored.body.hood=="hood_up" and not restored.owns("hood_down"),"Changing state in Studio does not grant another cowl")
	# Older saves could own one of each state ID. Both physical items
	# remain in their exact slots after exchanging the two state labels.
	Store.restore_inventory(restored,{"body":{"hood":"hood_up","head":"helmet","coif_layer":"coif"},"backpack":["","hood_down","cap"],"appearance":{"hood_color":Color("7d3540")}})
	restored.condition["hood_up"]=.24
	restored.condition["hood_down"]=.76
	check(restored.toggle_cowl("hood_up") and restored.body.hood=="hood_down" and restored.backpack[1]=="hood_up" and restored.body.coif_layer=="coif" and restored.body.head=="helmet","Worn legacy dual-cowl state swap retains both physical positions")
	check(restored.condition["hood_down"]==.24 and restored.condition["hood_up"]==.76 and restored.appearance.hood_color==Color("7d3540"),"Legacy state exchange preserves individual condition data and dye")
	check(restored.toggle_cowl("hood_up") and restored.body.hood=="hood_up" and restored.backpack[1]=="hood_down","Backpack legacy dual-cowl state swap is reversible")
	var dual:=Store.export_inventory(restored)
	Store.restore_inventory(restored,dual)
	check(restored.body.hood=="hood_up" and restored.backpack[1]=="hood_down" and restored.backpack.count("hood_down")==1,"Both legacy physical cowls survive save migration")
	g=empty_gear()
	check(equip_ids(g,["mitre"],"head") and equip_ids(g,["bishop_vestments"],"body"),"Exclusive garments equip into empty columns too")
	print("Equipment layers audit: ",checks," checks; failures ",failures)
	quit(failures)
