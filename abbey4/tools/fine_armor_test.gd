extends SceneTree
# Real catalog, condition/damage, paired native pigment/material and
# compatibility gameplay audit. Existing reinforced IDs are save keys only.
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Fine=preload("res://fine_armor_art.gd")
const Icons=preload("res://item_icons.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func capture(words:String)->void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(words+".png"))

func armor(fine:bool,head:=true,chest:=true)->Dictionary:
	return {"head":Fine.HELMET if head and fine else ("helmet" if head else ""),"chest":Fine.PLATE if chest and fine else ("chestplate" if chest else ""),"coif_layer":"","hood":"","under":"tunic","padding":"","mail_layer":"","outer":"","cape":"","right_arm":"","left_arm":""}

func equip_fine(g:Gear,head:=true,chest:=true)->void:
	if head:
		g.add_to_backpack(Fine.HELMET)
		g.move(Fine.HELMET,"head")
	if chest:
		g.add_to_backpack(Fine.PLATE)
		g.move(Fine.PLATE,"chest")

func icon_count(a:Image,b:Image)->Dictionary:
	var exact:=true
	var changed:=0
	for y in a.get_height():
		for x in a.get_width():
			var first:=a.get_pixel(x,y)
			var second:=b.get_pixel(x,y)
			exact=exact and first.a==second.a
			if first!=second:changed+=1
	return {"exact":exact,"changed":changed}

func compare_pose(normal:Rig,fine:Rig)->Dictionary:
	var exact:=true
	var unchanged_outside:=true
	var inlay:=0
	var changed:=0
	var left:=0.
	var right:=0.
	var left_n:=0
	var right_n:=0
	var used:=normal.pixels.get_used_rect().merge(fine.pixels.get_used_rect())
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			var a:=normal.pixels.get_pixel(x,y)
			var b:=fine.pixels.get_pixel(x,y)
			var sa:Color=normal.relief.get_pixel(x,y)
			var sb:Color=fine.relief.get_pixel(x,y)
			exact=exact and a.a==b.a and sa.a==sb.a
			if Fine.is_inlay(sb) and b.a>.5:
				inlay+=1
				if x<Rig.ANCHOR.x:left+=b.get_luminance();left_n+=1
				elif x>Rig.ANCHOR.x:right+=b.get_luminance();right_n+=1
			if a!=b or sa!=sb:
				changed+=1
				unchanged_outside=unchanged_outside and Fine.is_inlay(sb)
	return {"exact":exact,"outside":unchanged_outside,"inlay":inlay,"changed":changed,"left":left/maxi(1,left_n),"right":right/maxi(1,right_n)}

func run()->void:
	out=OS.get_temp_dir().path_join("knight-fine-armor")
	DirAccess.make_dir_recursive_absolute(out)
	var ordinary:=Gear.new()
	var superior:=Gear.new()
	equip_fine(superior)
	check(Gear.ITEMS[Fine.HELMET].label=="Fine Helmet" and Gear.ITEMS[Fine.PLATE].label=="Fine Plate Armor" and Fine.HELMET in Gear.SHOP_STOCK and Fine.PLATE in Gear.SHOP_STOCK and Fine.HELMET in Gear.spawn_ids() and Fine.PLATE in Gear.spawn_ids(),"Old physical save keys have new fine labels in shop and spawn catalog")
	check(is_equal_approx(ordinary.damage_multiplier(),1.) and is_equal_approx(superior.damage_multiplier(),.75),"Fine armor reduces the same raw hit 25% more than the standard complete plate and helm")
	for pair in [["helmet",Fine.HELMET],["chestplate",Fine.PLATE]]:
		check(float(Gear.ITEMS[pair[1]].protection)>float(Gear.ITEMS[pair[0]].protection) and is_equal_approx(Gear.armor_wear_cost(pair[0],20.)/Gear.armor_wear_cost(pair[1],20.),1.6),"Real superior protection and 160% wear capacity of "+str(pair[1]))
	# Exact condition wear, priority, repeated impacts, and save identity.
	for i in 10:
		ordinary.wear_armor(20.)
		superior.wear_armor(20.)
	check(ordinary.condition_of("chestplate")<.00001 and is_equal_approx(superior.condition_of(Fine.PLATE),.375) and superior.condition_of(Fine.HELMET)==1.,"Ten equal raw impacts exhaust ordinary plate but leave fine plate intact; helm stays behind its wear priority")
	for i in 6:superior.wear_armor(20.)
	check(superior.condition_of(Fine.PLATE)==0. and superior.condition_of(Fine.HELMET)==1.,"Fine plate takes sixteen identical hits to exhaust")
	superior.wear_armor(20.)
	check(is_equal_approx(superior.condition_of(Fine.HELMET),.9375),"Only after fine plate exhaustion does superior helmet begin its slower wear")
	superior.set_condition(Fine.PLATE,.42,false)
	superior.add_gear_copy(Fine.HELMET,1,.28)
	var original:=Store.export_inventory(superior)
	var restored:=Gear.new()
	Store.restore_inventory(restored,original)
	check(Store.export_inventory(restored)==original and restored.body.head==Fine.HELMET and restored.body.chest==Fine.PLATE and restored.item_tooltip(Fine.HELMET).contains("Fine Helmet") and restored.item_tooltip(Fine.PLATE).contains("160% capacity"),"Legacy equipped keys, condition-bearing copies and saved wear remain exactly compatible")
	var icons:=Icons.new()
	for pair in [["helmet",Fine.HELMET],["chestplate",Fine.PLATE]]:
		var compare:=icon_count(icons.icon(pair[0]).get_image(),icons.icon(pair[1]).get_image())
		check(compare.exact and compare.changed>=16 and compare.changed<=100,"Native 32-pixel premium icon preserves the exact ordinary armor silhouette "+str(pair[1]))

	var normal:=Rig.new()
	var fine:=Rig.new()
	normal.equip(armor(false))
	fine.equip(armor(true))
	var sheet:=Image.create(8*34,4*53,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("282d2a"))
	var all_exact:=true
	var counts:Array[int]=[]
	for heading in 8:
		for pose in [["Idle",0],["Walk",3],["Guard",1],["Across",7],["Jab",6],["AtEase",0],["Jump",0],["Pray",0],["Sit",0],["Fall",2]]:
			normal.render(pose[0],pose[1],heading)
			fine.render(pose[0],pose[1],heading)
			var result:=compare_pose(normal,fine)
			all_exact=all_exact and result.exact and result.outside and result.inlay>4
			counts.append(result.inlay)
			if pose[0] in ["Idle","Walk","AtEase","Pray"]:
				var row:=["Idle","Walk","AtEase","Pray"].find(pose[0])
				var crop:=Rect2i(Rig.ANCHOR-Vector2i(17,47),Vector2i(34,53))
				var cell:=fine.pixels.get_region(crop)
				sheet.blit_rect_mask(cell,cell,Rect2i(0,0,34,53),Vector2i(heading*34,row*53))
	check(all_exact,"All eight headings, rest, walking, strikes, guard and falls retain the exact normal armor silhouette; only gilded native pigment/material texels differ")
	print("Inlay count range ",counts.min(),"–",counts.max())
	var single_ok:=true
	for item in ["head","chest"]:
		var other:=armor(false)
		var just_one:=other.duplicate(true)
		just_one[item]=Fine.HELMET if item=="head" else Fine.PLATE
		normal.equip(other);fine.equip(just_one)
		for heading in range(8):
			normal.render("Idle",0,heading);fine.render("Idle",0,heading)
			var comparison:=compare_pose(normal,fine)
			single_ok=single_ok and comparison.exact and comparison.outside and comparison.inlay>=3
			var neck:=Rig.ANCHOR+Vector2i(fine.j.neck.round())
			var head_rect:=Rect2i(neck-Vector2i(5,5),Vector2i(11,10))
			for y in range(head_rect.position.y,head_rect.end.y):
				for x in range(head_rect.position.x,head_rect.end.x):
					if fine.pixels.get_pixel(x,y)!=normal.pixels.get_pixel(x,y) and item=="chest" and y<neck.y+1:single_ok=false
	check(single_ok,"Fine plate and fine helmet are independently rendered and do not upgrade the other item")
	normal.equip(armor(false));fine.equip(armor(true))
	var mounted_ok:=true
	var horse=preload("res://horse_art.gd")
	for heading in range(8):
		var mounted:Dictionary=horse.pose(Vector2.from_angle(heading*TAU/8.),true,.35,.2,"brown")
		for rig:Rig in [normal,fine]:
			rig.mounted_heading=heading
			rig.mount_stirrups=mounted.stirrups
		normal.render("Idle",0,heading);fine.render("Idle",0,heading)
		var comparison:=compare_pose(normal,fine)
		mounted_ok=mounted_ok and comparison.exact and comparison.outside and comparison.inlay>4
	check(mounted_ok,"Mounted wardrobe preserves exact stirrup-aligned shape and fine ornament in every heading")
	for rig:Rig in [normal,fine]:
		rig.mounted_heading=-1
		rig.mount_stirrups=PackedVector2Array()
	sheet.resize(8*34*4,4*53*4,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("native-eight-heading-audit.png"))
	# Rich armor remains separate from steel dye, layers and cache.
	var untouched:=true
	var layer_distinction:=true
	var dark:=Color("393c3f")
	normal.look.steel=dark;fine.look.steel=dark
	normal.equip(armor(false));fine.equip(armor(true))
	for heading in 8:
		for hands in [["sword","shield"],["shield","sword"]]:
			var a:=armor(false)
			var b:=armor(true)
			for record in [a,b]:
				record.right_arm=hands[0];record.left_arm=hands[1]
				record.coif_layer="coif";record.padding="gambeson";record.mail_layer="mail";record.outer="plain_surcoat";record.hood="hood_up"
			normal.equip(a);fine.equip(b)
			normal.render("Walk",2,heading);fine.render("Walk",2,heading)
			var compare:=compare_pose(normal,fine)
			untouched=untouched and compare.exact and compare.outside
			layer_distinction=layer_distinction and compare.inlay>0
	check(untouched and layer_distinction,"Fine gold remains properly occluded under all lower/outer layers, raised cowls, and either weapon hand without silhouette changes")
	normal.equip(armor(false));normal.render("Idle",0,2)
	var baseline:PackedByteArray=normal.pixels.get_data()
	var base_material:PackedByteArray=normal.relief.get_data()
	normal.equip(armor(true));normal.render("Idle",0,2)
	var fine_image:PackedByteArray=normal.pixels.get_data()
	normal.equip(armor(false));normal.render("Idle",0,2)
	check(normal.pixels.get_data()==baseline and normal.relief.get_data()==base_material and fine_image!=baseline,"Switching fine/ordinary in the same rig and shared cache does not leak ornaments onto standard armor")
	# Actual game flow, real shop labels, grant and detached studio.
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://fine-armor-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await settle()
	demo.inventory.gold=100
	demo._show_armorer()
	await settle()
	var buttons=demo.armorer_buttons
	var labels:Array=demo.dialog.find_children("*","Label",true,false).map(func(l):return l.text)
	check("Fine Helmet" in labels and "Fine Plate Armor" in labels and "Reinforced Helm" not in labels and buttons[Fine.HELMET].text=="5 gold" and buttons[Fine.PLATE].text=="7 gold","Actual Armorer shows both new names and existing compatible prices")
	await capture("actual-armorer")
	buttons[Fine.HELMET].pressed.emit();buttons[Fine.PLATE].pressed.emit()
	await settle()
	check(demo.inventory.owns(Fine.HELMET) and demo.inventory.owns(Fine.PLATE) and demo.inventory.gold==88,"Real purchases acquire both fine pieces and checkpoint their gold")
	demo._leave_supplies()
	demo.inventory.move(Fine.HELMET,"head");demo.inventory.move(Fine.PLATE,"chest")
	demo.inventory.move("plain_surcoat","backpack")
	demo.pause_stage()
	flow.equipment.open(demo.inventory,false,demo.supplies())
	await settle()
	await capture("actual-equipment")
	flow.equipment.close()
	await settle()
	demo.pause_stage();demo._open_settings(true)
	flow.tuning.open_item_spawner()
	await settle()
	var cell:Button=flow.tuning.spawn_cells[Fine.HELMET]
	var previous:int=demo.inventory.gear_copy_count(Fine.HELMET)
	cell.pressed.emit()
	check(demo.inventory.gear_copy_count(Fine.HELMET)==previous+1,"Actual Item Spawner click grants a distinct physical fine piece")
	flow.tuning.open_navigation()
	flow.tuning.open_studio()
	await settle()
	var studio=flow.tuning.studio
	var selectors:Dictionary=studio.layer_selectors
	var helmbox:CheckBox=selectors.male_head.controls.head[Fine.HELMET]
	var platebox:CheckBox=selectors.male_body.controls.chest[Fine.PLATE]
	check(helmbox.text=="Fine Helmet" and platebox.text=="Fine Plate Armor" and studio.model.look.head==Fine.HELMET and studio.model.look.chest==Fine.PLATE,"Actual Sprite Studio exposes fine armor selections with inherited outfit")
	var stored:=Store.export_inventory(demo.inventory)
	selectors.male_head.select_layer("head","helmet")
	selectors.male_body.select_layer("chest","chestplate")
	selectors.male_head.select_layer("head",Fine.HELMET)
	selectors.male_body.select_layer("chest",Fine.PLATE)
	check(Store.export_inventory(demo.inventory)==stored,"Changing fine armor in detached Sprite Studio never changes real equipment")
	studio.playing=false
	studio.turning=false
	studio.clip="Idle"
	studio.clock=0.
	studio.heading=2
	studio.direction.select(2)
	await settle()
	await capture("actual-studio")
	flow.tuning.return_studio_game()
	await settle()
	flow.open_destination("dungeon")
	await settle()
	var stage=flow.active
	stage.set_physics_process(false)
	stage.set_process(false)
	flow.set_process(false)
	flow.screen_display.present(false,flow.tuning.values,false)
	stage.settings.godmode=false
	var enemy=stage.enemies[0]
	stage.hp=100
	stage._apply_hit_damage(20.,Vector2.RIGHT,enemy)
	var ordinary_hp:int=stage.hp
	var ordinary_condition:float=stage.inventory.condition_of("chestplate")
	equip_fine(stage.inventory)
	stage.hp=100
	stage._apply_hit_damage(20.,Vector2.RIGHT,enemy)
	check(ordinary_hp==80 and stage.hp==85 and is_equal_approx(ordinary_condition,.9) and is_equal_approx(stage.inventory.condition_of(Fine.PLATE),.9375),"Actual live dungeon damage path uses both superior fine protection and longer wear life")
	stage.inventory.add_to_backpack("lantern");stage.inventory.move("lantern","left_arm")
	stage.direction=Vector2.DOWN
	stage.injury=0.
	stage._process(.01)
	await settle()
	await capture("actual-dungeon")
	print("Fine armor audit: ",checks," checks, ",failures," failures. Screenshots: ",out)
	quit(failures)
