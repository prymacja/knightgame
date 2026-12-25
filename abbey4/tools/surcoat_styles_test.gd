extends SceneTree

const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
const Studio=preload("res://heraldry_studio.gd")
const Icons=preload("res://item_icons.gd")
const Surcoat=preload("res://surcoat_art.gd")
const Store=preload("res://expedition/run_store.gd")
const PATTERNS:=["perpale","perfess","chequy","ih-pattern-per-chevron","ih-pattern-tierced-pall"]
var checks:=0
var failures:=0
var graphical:=false

func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func _initialize()->void:run.call_deferred()

func frame()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func capture(label:String)->void:
	if not graphical:return
	var path:=OS.get_temp_dir().path_join("surcoat-"+label+".png")
	root.get_texture().get_image().save_png(path)
	print("Actual surcoat screenshot: ",path)

func project(pattern:String,charge:="",flip:=false)->Dictionary:
	return {"version":2,"name":"Surcoat field audit","pattern":pattern,"charge":charge,"flipPattern":flip,"colors":{"field":"#aa3839","pattern":"#345f9a","third":"#527c35","charge":"#e9d8a0","outline":"#31231b"}}

func same_rgb(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<=1./255. and absf(a.g-b.g)<=1./255. and absf(a.b-b.b)<=1./255. and a.a==b.a

func shade(rig,x:int,y:int,w:int,fore:Vector2)->float:
	var tone:=clampi(5-absi(x+1)/2-int(y>7)-int(x==w)-int(y==0),1,6)
	if y>10:
		var fold:=posmod(x+roundi(fore.x*2.),4)
		if fold==0:tone-=2
		if fold==1 or y==19:tone+=1
		if y==20:tone-=1
	var code:String="knstmplh"[clampi(tone,0,6)]
	return .24+rig.colors[code].v*1.22

func half_width(rig,y:int,fore:Vector2)->int:
	var w:int=rig.CHEST[mini(y,18)]+1
	if absf(fore.x)>.95 and w>2:w-=1
	return w

# Paint the actual production garment part in native pose space, with
# no hands or shield to cover inspection. Independently sample the full
# pattern source and deterministic garment shade for every opaque texel.
func coat_image(rig,id:String,type:String,h:int,reflected:bool)->Image:
	Surcoat.set_type(rig.look,type)
	rig.look.crest=id
	var canonical:=posmod(4-h,8) if reflected else h
	var fore:=Vector2.from_angle(canonical*TAU/8.)
	rig.mirror=reflected
	rig.j={"fore":fore,"right":fore.orthogonal(),"torso":Vector2.ZERO,"clip":"Idle"}
	rig.sheet.fill(Color.TRANSPARENT);rig.surface.fill(Color.TRANSPARENT);rig.stamps={};rig.fabric=true
	rig.dye=rig.surcoat_dye()
	rig.coat("surcoat")
	return rig.sheet.duplicate() as Image

func exact_field(rig,image:Image,record:Dictionary)->bool:
	var field:Image=record.surcoat_field
	var fore:Vector2=rig.j.fore
	var right:Vector2=rig.j.right
	var valid:=true
	for y in 21:
		var w:=half_width(rig,y,fore)
		for x in range(-w,w+1):
			var at:Vector2i=rig.origin+Vector2i(x,y-4)
			var actual:=image.get_pixelv(at)
			if y>=15 and fore.y>.3 and absi(x-roundi(fore.x*w))<=(y-15)/3:
				valid=valid and actual.a==0.
				continue
			var lateral:=clampf(float(x)/(float(w)+.5),-.999,.999)
			var right_plane:=right.dot(Vector2(lateral,sqrt(1.-lateral*lateral)))
			if rig.mirror:right_plane=-right_plane
			var uv:=Vector2(.5-.5*right_plane,(float(y)+.5)/21.)
			var sample:=field.get_pixel(clampi(floori(uv.x*field.get_width()+.00001),0,field.get_width()-1),clampi(floori(uv.y*field.get_height()+.00001),0,field.get_height()-1))
			var expected:=sample*shade(rig,x,y,w,fore);expected.a=1.
			if not same_rgb(actual,expected.clamp()):valid=false
	return valid

func alpha_equal(a:Image,b:Image)->bool:
	if a.get_size()!=b.get_size():return false
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true

func audit_patterns()->Dictionary:
	var result:Dictionary={}
	var rig:=Rig.new()
	var icons:=Icons.new()
	for pattern in PATTERNS:
		var uncharged:=Studio.render_arms(project(pattern))
		var charged:=Studio.render_arms(project(pattern,"latin-cross"))
		var a:=Arms.register(uncharged);var b:=Arms.register(charged)
		result[pattern]=b
		var one:=Arms.design(a);var two:=Arms.design(b)
		check(one.surcoat_field.get_data()==one.cape_field.get_data() and two.surcoat_field.get_data()==one.surcoat_field.get_data() and one.surcoat_field.get_used_rect()==Rect2i(0,0,32,40),pattern+" full rectangular field exactly shares cape source and ignores charge")
		check(one.surcoat_charge_front.get_used_rect().size==Vector2i.ZERO and two.surcoat_charge_front.get_used_rect().has_area() and two.surcoat_charge_back.get_used_rect().has_area(),pattern+" separate transparent native charge reductions")
		var tie_rng:=RandomNumberGenerator.new();tie_rng.seed=hash(charged.png)
		var starter:=Arms.starter_surcoat_color({"arms":charged},tie_rng,Color("68735b"))
		check(two.simple_surcoat_dye==starter,pattern+" simple uses exact fresh-start dominant field algorithm with stable tie")
		var full:=true;var separation:=true;var simple:=true;var mirror_match:=true
		for h in 8:
			for reflected in [false,true]:
				var unmarked:=coat_image(rig,a,Surcoat.DETAILED,h,reflected)
				full=exact_field(rig,unmarked,one) and full
				var charge_img:=coat_image(rig,b,Surcoat.DETAILED,h,reflected)
				var material:=rig.surface.get_data()
				separation=separation and alpha_equal(unmarked,charge_img)
				for y in range(9,21):
					for x in range(-7,8):
						var at:Vector2i=rig.origin+Vector2i(x,y-4)
						separation=separation and unmarked.get_pixelv(at)==charge_img.get_pixelv(at)
				var simple_img:=coat_image(rig,b,Surcoat.SIMPLE,h,reflected)
				rig.look.surcoat_color=two.simple_surcoat_dye
				var plain:=coat_image(rig,b,Surcoat.PLAIN,h,reflected)
				simple=simple and plain.get_data()==simple_img.get_data() and rig.stamps.is_empty() and rig.surface.get_data()==material
			var facing:=Vector2.from_angle(h*TAU/8.)
			var reflected_facing:=Vector2.from_angle(posmod(4-h,8)*TAU/8.)
			for x in range(-5,6):mirror_match=mirror_match and absf(Surcoat.field_u(x,5,facing.orthogonal(),false)-Surcoat.field_u(-x,5,reflected_facing.orthogonal(),true))<.00001
		check(full and mirror_match,pattern+" every native garment texel samples the full field, both handednesses and all eight headings")
		check(separation,pattern+" separate charge never changes hem pigments or native silhouette")
		check(simple,pattern+" simple coat byte-identical to solid plain dye of winning tincture, no charge")
		icons.configure({"crest":b,"cloth":Color("68735b"),"surcoat_color":two.simple_surcoat_dye})
		var si:Image=icons.icon(Surcoat.SIMPLE).get_image();var pi:Image=icons.icon(Surcoat.PLAIN).get_image();var di:Image=icons.icon(Surcoat.DETAILED).get_image()
		check(si.get_size()==Vector2i(32,32) and si.get_data()==pi.get_data() and di.get_data()!=si.get_data() and alpha_equal(di,si),pattern+" actual EQ icons share native outline, simple has no charge, detailed has full field")
	# A historical advanced design may contain layered ordinaries and
	# multiple charges; its independent background remains fully opaque.
	var advanced:=project("plain")
	advanced.advanced={"field":{"kind":"quarterly","colors":["gules","azure"]},"layers":[{"type":"charges","art":"latin-cross","color":"or","count":1}]}
	var historical:=Studio.render_arms(advanced)
	var historical_id:=Arms.register(historical)
	var record:=Arms.design(historical_id)
	check(record.surcoat_field.get_used_rect()==Rect2i(0,0,32,40) and record.surcoat_charge_front.get_used_rect().has_area(),"Advanced compositions retain a full rectangular field and separately sampled charges")
	var plain_id:=Arms.register(Studio.render_arms(project("plain","latin-cross")))
	var fallback:=Arms.design(plain_id)
	check(fallback.simple_surcoat_dye==Arms._subdued(Color("aa3839")) and Arms.design("cross").simple_surcoat_dye==Arms.design("cross").dye,"Solid and legacy house crests retain single field dye")
	return result

func audit_animation(ids:Dictionary)->void:
	var rig:=Rig.new()
	rig.look.merge({"tunic":true,"chest":"chestplate","cape":"","right_arm":"sword","left_arm":""},true)
	var exact:=true
	var pairs:=0
	for pattern in PATTERNS:
		rig.look.crest=ids[pattern]
		for mirrored in [false,true]:
			rig.look.right_arm="" if mirrored else "sword"
			rig.look.left_arm="sword" if mirrored else ""
			for h in 8:
				for action in [["Idle",0],["Walk",2],["Guard",2],["Across",5],["Jump",2],["AtEase",0],["Sit",0]]:
					Surcoat.set_type(rig.look,Surcoat.SIMPLE)
					rig.render(action[0],action[1],h)
					var tinted:=rig.pixels.duplicate() as Image
					var material:PackedByteArray=rig.relief.get_data()
					Surcoat.set_type(rig.look,Surcoat.DETAILED)
					rig.render(action[0],action[1],h)
					exact=exact and tinted.get_data()!=rig.pixels.get_data() and rig.relief.get_data()==material and alpha_equal(tinted,rig.pixels)
					pairs+=1
	check(exact,"%d assembled native simple/detailed pose pairs preserve exact material registration and silhouette across turns, hands, walk, attack and rest"%pairs)
	var p:=project("perpale","latin-cross")
	var preview:=Arms.register(Studio.render_arms(p),true)
	rig.look.crest=preview
	Surcoat.set_type(rig.look,Surcoat.DETAILED)
	rig.render("Idle",0,2)
	var before:=rig.pixels.get_data()
	p.pattern="chequy";Arms.register(Studio.render_arms(p),true)
	check(rig.render("Idle",0,2) and rig.pixels.get_data()!=before,"In-place edited crest invalidates cached native garment pixels")

func audit_equipment(id:String)->void:
	var gear:=Gear.new()
	gear.gold=60
	gear.appearance={"crest":id,"cloth":Color("68735b"),"surcoat_color":Color("7a3731")}
	check(Surcoat.SIMPLE in Gear.SHOP_STOCK and Gear.spawnable_id(Surcoat.SIMPLE) and Gear.ITEMS[Surcoat.SIMPLE].slot=="outer" and Gear.ITEMS[Surcoat.SIMPLE].label!=Gear.ITEMS[Surcoat.DETAILED].label,"Simple is a distinct sellable/spawnable outer item, old detailed ID unchanged")
	for type in Surcoat.ITEMS:check(gear.buy(type),"Buy distinct physical "+type)
	check(gear.move(Surcoat.DETAILED,"outer") and gear.save_loadout(0),"Old detailed item equips and saves in canonical Body slot")
	check(gear.move(Surcoat.SIMPLE,"outer") and gear.owns(Surcoat.DETAILED) and gear.owns(Surcoat.PLAIN) and gear.save_loadout(1),"Simple replaces detailed, retains all physical copies")
	var restored:=Gear.new();var serialized:=Store.export_inventory(gear);Store.restore_inventory(restored,serialized)
	check(Store.export_inventory(restored)==serialized and restored.body.outer==Surcoat.SIMPLE and restored.apply_loadout(0) and restored.body.outer==Surcoat.DETAILED and restored.apply_loadout(1) and restored.body.outer==Surcoat.SIMPLE,"Current save and quick loadout preserve distinct IDs without migrating historical detailed/Plain IDs")
	var studio:=preload("res://sprite_studio.gd").new()
	studio.model.look.crest=id;studio.model.equip(gear.body,gear.accessories)
	root.add_child(studio)
	await frame()
	var body=studio.layer_selectors.male_body
	check(body.values_for("surcoat_type")==["",Surcoat.PLAIN,Surcoat.SIMPLE,Surcoat.DETAILED] and body.current_value("surcoat_type")==Surcoat.SIMPLE,"Actual Studio exposes one mutually exclusive choice among all three surcoats")
	body.controls.surcoat_type[Surcoat.DETAILED].set_pressed(true)
	await frame()
	check(Surcoat.type_for(studio.model.look)==Surcoat.DETAILED and not body.controls.surcoat_type[Surcoat.SIMPLE].button_pressed and gear.body.outer==Surcoat.SIMPLE,"Actual detailed checkbox updates detached preview only")
	body.trigger.pressed.emit();await frame()
	body.content.get_parent().ensure_control_visible(body.controls.surcoat_type[Surcoat.DETAILED]);await frame()
	capture("studio-types")
	body.close_button.pressed.emit();await frame()
	body.controls.surcoat_type[Surcoat.SIMPLE].set_pressed(true)
	await frame()
	check(Surcoat.type_for(studio.model.look)==Surcoat.SIMPLE and gear.equip_studio(studio.model.look) and gear.body.outer==Surcoat.SIMPLE,"Explicit detached gear transaction preserves equipped simple style")
	studio.queue_free();await frame()
	var eq:=preload("res://equipment.gd").new()
	root.add_child(eq);await frame();eq.open(gear,false);await frame()
	check(eq.body_cells.outer.item_id==Surcoat.SIMPLE and Surcoat.type_for(eq.knight.look)==Surcoat.SIMPLE,"Actual EQ paper doll and canonical slot show the simple item")
	capture("equipment-simple")
	gear.move(Surcoat.DETAILED,"outer");eq.open(gear,false);await frame()
	check(eq.body_cells.outer.item_id==Surcoat.DETAILED and Surcoat.type_for(eq.knight.look)==Surcoat.DETAILED,"Actual EQ paper doll and canonical slot show detailed pattern")
	capture("equipment-detailed")
	eq.queue_free();await frame()

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var ids:=audit_patterns()
	audit_animation(ids)
	await audit_equipment(ids["chequy"])
	if graphical:
		change_scene_to_file("res://abbey.tscn");await frame()
		var game=current_scene
		game.settings.global_light=.38;game.settings.godmode=true;game.enemies.clear()
		game.player=Vector2(918,328);game.mouse_in_window=false;game.set_physics_process(false);game.phase=game.Phase.FIGHT
		game.inventory.body.outer=Surcoat.DETAILED;game.inventory.body.left_arm="torch"
		for pattern in ["perpale","chequy","ih-pattern-per-chevron"]:
			game.inventory.appearance.crest=ids[pattern]
			game.direction=Vector2.DOWN;game._process(0.);await frame()
			check(Surcoat.type_for(game.painting.knight.look)==Surcoat.DETAILED and game.painting.knight.look.crest==ids[pattern],"Production lit dungeon actor uses detailed full field "+pattern)
			capture("dungeon-"+pattern)
		game.inventory.body.outer=Surcoat.SIMPLE;game._process(0.);await frame()
		check(Surcoat.type_for(game.painting.knight.look)==Surcoat.SIMPLE,"Production lit actor uses simple uncharged field color")
		capture("dungeon-simple")
	print("Heraldic surcoat style audit: ",checks," checks, ",failures," failures")
	quit(failures)
