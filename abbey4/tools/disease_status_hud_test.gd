extends SceneTree

const Pop=preload("res://settlement_population.gd")
const Icons=preload("res://status_icons.gd")
const Disease=preload("res://disease_status.gd")
const Burn=preload("res://burn_status.gd")
const Poison=preload("res://poison_status.gd")
const Hudson=preload("res://hud_art.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var contacted:=0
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

func contact_signal()->void:contacted+=1

func native_audit()->void:
	var distinct:Dictionary={}
	var valid:=Icons.PITCH==2. and Icons.SIZE==40.
	for id in Icons.ICONS:
		var image:Image=Icons.ICONS[id].get_image()
		var colors:Dictionary={}
		valid=valid and image.get_size()==Vector2i(20,20)
		for y in 20:
			for x in 20:
				var ink:=image.get_pixel(x,y)
				valid=valid and ink.a==1.
				colors[ink.to_rgba32()]=true
		valid=valid and colors.size()>=10
		distinct[hash(image.get_data())]=true
	check(valid and distinct.size()==3,"Three distinct authored native 20x20 square medallions with opaque worn frames and deliberate palette ramps")
	var combinations:=true
	for bits in 8:
		var active:=Icons.active((bits&1)!=0,(bits&2)!=0,(bits&4)!=0)
		var expected:Array[String]=[]
		for i in 3:
			if bits&(1<<i):expected.append(Icons.ORDER[i])
		var boxes:=Icons.cells(Vector2(281,15),active)
		combinations=combinations and active==expected and boxes.size()==expected.size()
		for i in boxes.size():
			combinations=combinations and boxes[i].position==Vector2(282+44*i,16) and boxes[i].size==Vector2(40,40)
	check(combinations,"All eight active-status combinations retain compact order, exact two-pixel pitch and no empty slots")
	check(Disease.restored(true) and not Disease.restored(false) and not Disease.restored(null) and not Disease.restored("true") and not Disease.restored(1),"Legacy missing and non-boolean malformed disease fields default to healthy")

func resident(role:String,at:Vector2,variant:=0)->Dictionary:
	return {"role":role,"body":"leper" if role=="leper" else "male","look":{"skin":0,"variant":variant,"missing_side":-1},"position":at,"home":at,"target":at,"heading":0,"wait":100.,"walking":false,"phase":0.,"speed":16.,"cache":{},"pose":{},"at_ease":false}

func contact_audit()->void:
	var pop:=Pop.new()
	pop.area=Rect2(0,0,500,500)
	pop.leper_contacted.connect(contact_signal)
	pop.actors.assign([resident("man",Vector2(160,220))])
	contacted=0
	pop.move_player(Vector2(100,220),Vector2(180,220))
	check(contacted==0,"Healthy resident physical push does not transmit disease")
	pop.actors.assign([resident("leper",Vector2(160,220))])
	pop.move_player(Vector2(100,195),Vector2(190,195))
	check(contacted==0,"Passing above the visible body but outside ground contact does not infect")
	var result:=pop.move_player(Vector2(100,220),Vector2(180,220))
	check(contacted>0 and result.distance_to(Vector2(180,220))<.01 and pop._gap(pop.actors[0].position,result)>=pop._radius(pop.actors[0])+pop.player_contact_radius,"Actual long-frame projected collision/push transmits disease without penetrating the resident")
	contacted=0
	pop.actors.assign([resident("leper",Vector2(148,200),6)])
	var other:Dictionary=pop.actors[0]
	other.target=Vector2(100,200);other.walking=true
	for n in 180:pop._update_actor(other,1./60.,Vector2(100,200))
	check(contacted>0 and pop._gap(other.position,Vector2(100,200))>=pop.player_contact_radius+pop._radius(other),"Approaching crawl resident transmits on its own physical contact, never passing through hero")
	var seen:Dictionary={};var sides:Dictionary={};var speeds:=true
	pop.rng.seed=12143
	for n in 1200:
		var look:=pop._look_for("leper")
		seen[look.variant]=true;sides[look.missing_side]=true
		var speed:=pop._resident_speed("leper",look)
		if look.variant<3:speeds=speeds and speed>=14. and speed<=21.
		elif look.variant<6:speeds=speeds and speed>=48. and speed<=78.
		else:speeds=speeds and speed>=10. and speed<=15.
	check(seen.size()==9 and sides.size()==2 and speeds,"All nine appearance variants and both missing sides roll; hobble/crawl appropriately slower than normal one-arm locomotion")

# Audit actual movement into the extended tips of the low prone art,
# in all headings, plus a side pass outside its true narrow footprint.
# Contact points are projected from the same ground dimensions used by
# the rig, not from its tall sprite bounding box or a broad proximity area.
func crawler_contact_audit()->void:
	var pop:=Pop.new()
	pop.area=Rect2(0,0,500,500)
	pop.leper_contacted.connect(contact_signal)
	var pivot:=Vector2(250,250)
	var front_back:=true
	var side_miss:=true
	var stationary:=true
	for heading in 8:
		var forward:=Vector2.from_angle(heading*TAU/8.)
		var right:=forward.rotated(PI*.5)
		var pitch:=Vector2(2.,1.02)
		var along:Vector2=(forward*pitch/Pop.COLLISION_ASPECT).normalized()
		# Planted hands and both knee stumps' anatomical native ground
		# locations from the production pose, independent of collision API.
		for endpoint:Array in [[Vector2(-5.5,12.),1,2.1],[Vector2(5.5,12.),1,2.1],[Vector2(-2.45,-9.6),-1,3.04],[Vector2(2.45,-9.6),-1,3.04]]:
			var crawler:=resident("leper",pivot,6+heading%3)
			crawler.heading=heading
			pop.actors.assign([crawler])
			var point:Vector2=pivot+(forward*float(endpoint[0].y)+right*float(endpoint[0].x))*pitch
			var side:int=endpoint[1]
			var distance:float=Pop.PLAYER_RADIUS+float(endpoint[2])
			var from:=point+along*(distance+4.)*side*Pop.COLLISION_ASPECT
			var to:=point+along*(distance-.85)*side*Pop.COLLISION_ASPECT
			contacted=0
			var result:=pop.move_player(from,to)
			front_back=front_back and contacted>0 and pop._gap(pivot,to)>Pop.PLAYER_RADIUS+14. and result.is_equal_approx(to)
			front_back=front_back and pop._resident_player_gap(crawler,crawler.position,result)>=Pop.PLAYER_RADIUS-.001 and crawler.heading==heading
			# The same footprint works for a stationary/debug overlap.
			crawler.position=pivot;crawler.target=pivot;crawler.pushed_for=0.
			contacted=0;pop.advance(0.,to)
			stationary=stationary and contacted>0
		var crawler:=resident("leper",pivot,6+heading%3)
		crawler.heading=heading;pop.actors.assign([crawler])
		var across:=along.rotated(PI*.5)
		# Just beyond the actual torso and clear of all the grounded
		# extremities, but INSIDE the old centre circle. Test both sides.
		for side:int in [-1,1]:
			var from:=pivot+across*35.*side*Pop.COLLISION_ASPECT
			var to:=pivot+across*24.7*side*Pop.COLLISION_ASPECT
			contacted=0
			var result:=pop.move_player(from,to)
			side_miss=side_miss and contacted==0 and result.is_equal_approx(to) and crawler.position==pivot
		# Full sidelong crossing just beyond even the outstretched hands.
		var offset:=across*28.
		var from:=pivot+(offset-along*60.)*Pop.COLLISION_ASPECT
		var to:=pivot+(offset+along*60.)*Pop.COLLISION_ASPECT
		contacted=0
		var result:=pop.move_player(from,to)
		side_miss=side_miss and contacted==0 and result.is_equal_approx(to) and crawler.position==pivot
	check(front_back,"Real swept player movement contacts BOTH off-axis hands and BOTH knee stumps in all 8 headings outside the old circle, pushes clear and keeps orientation")
	check(side_miss,"All 8 near-side approaches and sidelong passes outside the true footprint neither infect nor obstruct the player")
	check(stationary,"Stationary contact at the extended anatomical points in every heading also transmits")
	# Check the actual baked low hand/knee pixels, not just anatomical
	# constants, in both full side profiles and extreme walking frames.
	var art_exact:=true
	var rig=preload("res://leper_art.gd").new()
	for variant:int in [6,7,8]:
		for heading:int in [0,4]:
			for frame_id:int in [2,6]:
				rig.look={"variant":variant,"missing_side":-1};rig.render("Walk",frame_id,heading)
				var image:Image=rig.pixels
				for side:int in [-1,1]:
					var pixel:=Vector2i(-1,-1)
					for y in range(rig.ANCHOR.y-6,rig.ANCHOR.y+8):
						for x in range(rig.ANCHOR.x-20,rig.ANCHOR.x+20):
							if image.get_pixel(x,y).a<.5:continue
							if pixel.x<0 or (x-pixel.x)*side>0:pixel=Vector2i(x,y)
					var crawler:=resident("leper",pivot,variant);crawler.heading=heading;pop.actors.assign([crawler])
					# Remove the modest projected elevation of the wrapped
					# stump/hand; these low texels sit directly above ground.
					var ground:=pivot+(Vector2(pixel-rig.ANCHOR)+Vector2(.5,.5))*2.+Vector2(0,2.4)
					var to:=ground+Vector2((Pop.PLAYER_RADIUS-1.)*side,0.)
					contacted=0;pop.move_player(to+Vector2(side*3.,0.),to)
					art_exact=art_exact and contacted>0 and absf(ground.x-pivot.x)>20.
	check(art_exact,"All 24 extreme opaque ground-pixel hand/stump contacts in actual baked side-profile walk frames are infectious")
	# Horse/player and crawler are two projected line segments, rather
	# than testing one object's pivot against the other's long axis.
	pop.player_contact_axis=Vector2.RIGHT;pop.player_contact_radius=21.
	var crawler:=resident("leper",pivot,7);crawler.heading=2;pop.actors.assign([crawler])
	contacted=0
	var miss:Vector2=pivot+Vector2(-66.,12.)
	var pass_at:=pop.move_player(miss-Vector2(4,0),miss)
	var no_mounted_contact:=contacted==0 and pass_at.is_equal_approx(miss)
	var touch:=pivot+Vector2(-56.,12.)
	var pushed:=pop.move_player(miss,touch)
	check(no_mounted_contact and contacted>0 and pushed.is_equal_approx(touch) and pop._resident_player_gap(crawler,crawler.position,pushed)>=pop.player_contact_radius-.001,"Mounted segment-to-segment approach distinguishes actual extended contact from nearby misses")

func press(key:int,down:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key as Key;event.pressed=down
	Input.parse_input_event(event)

# Preserve untouched normal inhabitants and choose an open, collision-safe
# actual Town walking lane for the contact demonstration.
func lane(pop:Pop,leper:Dictionary)->Vector2:
	for y in range(ceili(pop.area.position.y+20),floori(pop.area.end.y-20),20):
		for x in range(ceili(pop.area.position.x+20),floori(pop.area.end.x-145),20):
			var clear:=true
			for step in range(0,125,5):
				var at:=Vector2(x+step,y)
				if pop._blocked(at):clear=false;break
				for other in pop.actors:
					if not is_same(other,leper) and pop._gap(other.position,at)<40.:clear=false;break
				if not clear:break
			if clear:return Vector2(x,y)
	return Vector2.INF

func rendered_icon(raw:Image,id:String,at:Vector2i)->bool:
	var original:Image=Icons.ICONS[id].get_image()
	var mismatches:=0
	for y in 20:
		for x in 20:
			var expected:=original.get_pixel(x,y)
			for dy in 2:
				for dx in 2:
					var actual:=raw.get_pixelv(at+Vector2i(x*2+dx,y*2+dy))
					if absf(actual.r-expected.r)>1./255. or absf(actual.g-expected.g)>1./255. or absf(actual.b-expected.b)>1./255.:mismatches+=1
	print("Rendered ",id," at ",at,": ",mismatches," / 1600 mismatches")
	return mismatches==0

func capture(label:String)->void:
	if not graphical:return
	var path:=OS.get_temp_dir().path_join("status-hud-"+label+".png")
	root.get_texture().get_image().save_png(path)
	print("Actual status screenshot: ",path)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	native_audit()
	contact_audit()
	crawler_contact_audit()
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://disease-hud-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frame()
	demo.set_process(false)
	var town=demo.stage
	town.set_process(false)
	var population:Pop=town.inhabitants
	var lepers:Array=population.actors.filter(func(actor):return actor.role=="leper")
	check(lepers.size()==Pop.LEPER_COUNT and population.actors.size()==35 and not town.diseased and not demo.run.get("diseased",false),"Fresh Town contains one standalone non-recruitable leper, maintains population, and starts healthy")
	if lepers.is_empty():quit(1);return
	check(not lepers[0].pose.is_empty() and not lepers[0].has("offer_id") and not demo.hire_offers.any(func(a):return a.role=="leper"),"Leper renders native animation and is not in the recruitment pool")
	var actor:Dictionary=lepers[0]
	# Move the real resident into a clear local lane in Town and generate
	# real physical keyboard input through Travel._process. Retain the
	# other inhabitants for actual final rendering and collision context.
	var start:=lane(population,actor)
	check(start.is_finite(),"Find clear real Town lane without rearranging healthy residents")
	if not start.is_finite():quit(1);return
	for other:Dictionary in population.actors:
		other.target=other.position;other.wait=100.;other.walking=false
	town.player=start
	actor.position=start+Vector2(52,0);actor.target=actor.position;actor.heading=4
	population._prepare_pose(actor,population._pose_key(actor))
	var before_inventory:=Store.export_inventory(demo.inventory).duplicate(true)
	var before_hp:float=demo.run.hp;var before_stamina:float=demo.run.stamina
	press(KEY_D,true)
	for n in 12:town._process(1./60.)
	press(KEY_D,false)
	await frame()
	check(town.diseased and demo.run.get("diseased",false)==true and demo.store.load_slot(demo.run.slot).get("diseased",false)==true,"Actual walking push acquires status and immediately checkpoints it")
	check(demo.run.hp==before_hp and demo.run.stamina==before_stamina and Store.export_inventory(demo.inventory)==before_inventory,"Disease introduces no unrequested damage, stamina loss, gear change or treatment")
	if graphical:
		capture("town")
		# The normal surface menu-pass CRT deliberately alters final colors.
		# Inspect the same actual draw ungraded, then restore its usual pass.
		flow.set_process(false);flow.screen_display.hide()
		await frame()
		check(rendered_icon(root.get_texture().get_image(),"diseased",Vector2i(12,14)),"Real Town draws exact native disease medallion before screen treatment")
		flow.set_process(true);await frame()
		# Production resident renderer, nine variants in a clear Town row.
		# This isolated visual fixture is not a change to the spawn pool.
		population.actors.clear()
		for n in 9:
			var sample:=resident("leper",Vector2(160+n*120,208),n)
			sample.look.missing_side=1 if n%2 else -1
			sample.heading=[0,2,4][n%3]
			population.actors.append(sample)
			population._prepare_pose(sample,population._pose_key(sample))
		town.player=Vector2(640,412)
		town.queue_redraw();await frame();capture("town-nine-idle")
		for n in 9:
			var sample:Dictionary=population.actors[n]
			sample.walking=true;sample.heading=posmod(sample.heading+1,8);sample.phase=3.
			population._prepare_pose(sample,population._pose_key(sample))
		town.queue_redraw();await frame();capture("town-nine-walk")
	demo._open_surface("village")
	await frame()
	var village=demo.stage
	village.set_process(false)
	check(village.diseased and village.inhabitants.actors.filter(func(a):return a.role=="leper").size()==Pop.LEPER_COUNT and village.inhabitants.actors.size()==20,"Village has one independently rolled leper; acquired disease follows player")
	demo._open_surface("world")
	await frame()
	check(demo.stage.diseased and demo.stage.inhabitants==null,"Overland travel preserves the acquired status without adding lepers to the overview map")
	demo._enter_floor(0)
	await frame()
	var g=demo.stage
	g.set_process(false);g.set_physics_process(false);g.enemies.clear()
	g.settings.godmode=false
	check(g.diseased and Icons.actor_active(g)==["diseased"],"Dungeon entry restores only the persistent disease; combustion and venom remain absent")
	g.player=g.plan.rooms[0]
	g.inventory.move("torch","left_arm")
	g.inventory.set_condition("torch",1.,false)
	g.direction=Vector2.DOWN
	g.ignite_player();g.poison_player()
	g._process(0.);g.hud.queue_redraw()
	await frame()
	check(Icons.actor_active(g)==Icons.ORDER,"Burn, disease and poison coexist independently without stacking duplicate slots")
	if graphical:
		var raw:Image=g.frame.get_texture().get_image()
		var at:Vector2=g.hud.vitals_layout.health.at+Vector2(Hudson.HEALTH_SIZE.x*Hudson.PITCH+8.,0.)
		var boxes:=Icons.cells(at,Icons.actor_active(g))
		var exact:=true
		for i in boxes.size():exact=rendered_icon(raw,Icons.ORDER[i],Vector2i(boxes[i].position)) and exact
		check(exact and boxes[0].position.x>at.x-1.,"Actual lit game framebuffer matches all 4800 native-pitch status texel copies in right-of-vitals row")
		capture("combat-three")
	Burn.clear(g);Poison.clear(g)
	g._process(0.);g.hud.queue_redraw()
	await frame()
	check(Icons.actor_active(g)==["diseased"],"Expiring acute statuses immediately compacts the remaining disease icon")
	if graphical:
		var raw:Image=g.frame.get_texture().get_image();var at:Vector2=g.hud.vitals_layout.health.at+Vector2(Hudson.HEALTH_SIZE.x*Hudson.PITCH+8.,0.)
		check(rendered_icon(raw,"diseased",Vector2i(at)),"Disease occupies first active slot after acute statuses clear")
		capture("combat-disease")
	g.ignite_player();g.poison_player();demo.sleep_until_dawn()
	check(g.diseased and demo.run.diseased and not Burn.active(g) and not Poison.active(g),"Rest retains disease without inventing a cure, while clearing both old statuses")
	check(demo.checkpoint() and demo.store.load_slot(demo.run.slot).diseased,"Floor snapshot persists disease in existing save format")
	demo._resume_slot(demo.run.slot)
	await frame()
	check(demo.stage.diseased and demo.run.diseased,"Actual saved floor resume retains the permanent flag")
	print("Disease status and HUD audit: ",checks," checks, ",failures," failures")
	quit(failures)
