extends RefCounted
## Native flask projectiles and clipped ground patches. Runtime textures
## are recreated from small numeric records; only those records are saved.
const Burn=preload("res://burn_status.gd")
const IDs=["water_bottle","flame_flask"]
const DURATION:=.52
const RELEASE:=.25
const RANGE:=174.
const AIR_TIME:=.47
const RADIUS:=46.
const FIRE_TIME:=12.
const MAX_FIRE:=8
const MAX_WATER:=24
const CELL:=2.
var game
var projectiles:Array=[]
var zones:Array=[]
var images:Dictionary={}
var flight_art:Dictionary={}
var impacts:Array=[]
var timer:=0.
var item:=""
var hand:="right_arm"
var axis:=Vector2.RIGHT
var released:=false

func equipped()->Array[String]:
	var result:Array[String]=[]
	for id:String in game.inventory.accessories:
		if id in IDs and game.inventory.material_count(id)>0 and id not in result:result.append(id)
	return result

static func throwing_hand(body:Dictionary)->String:
	var right:String=body.get("right_arm","")
	var left:String=body.get("left_arm","")
	return "left_arm" if right in preload("res://equipment_data.gd").SHIELDS or (not right.is_empty() and left.is_empty()) else "right_arm"

func begin()->bool:
	if timer>0. or game.hp<=0 or game.paused or game.phase in [game.Phase.WON,game.Phase.DEAD] or game._loadout_busy():return false
	var choices:=equipped()
	if choices.is_empty():return false
	item=choices[0];hand=throwing_hand(game.inventory.body);axis=game.direction
	var aimed:Vector2=game._aim_offset()
	if game.mouse_in_window and aimed.length()>9.:axis=aimed.normalized()
	if axis.length_squared()<.01:axis=Vector2.RIGHT
	timer=DURATION;released=false
	game._cancel_quick_loadout();game.ease.reset()
	game.attack_queue=0.;game.dodge_queue=0.;game.bash_queued=false
	if game.phase==game.Phase.READY:game.phase=game.Phase.FIGHT
	return true

func active()->bool:return timer>0.
func pose()->String:return "ThrowLeft" if hand=="left_arm" else "ThrowRight"
func progress()->float:return clampf(1.-timer/DURATION,0.,.999)

func _release()->void:
	if game.inventory.material_count(item)<1 or item not in equipped():return
	var ground:Vector2=game.player
	var release_height:=38.
	if game.has_method("mount_rider_offset"):release_height-=Vector2(game.mount_rider_offset()).y
	var projectile:Dictionary={"id":item,"origin":ground,"position":ground,"direction":axis,"elapsed":0.,"lift":release_height,"release_height":release_height}
	var before:int=game.inventory.material_count(item)
	var old_slots:Array[String]=game.inventory.accessories.duplicate()
	game.inventory.materials[item]=before-1
	game.inventory.sync_materials()
	projectiles.append(projectile)
	# Persist the released flask and its spent quantity together.
	if game.has_method("snapshot") and game.flow!=null and game.flow.has_method("checkpoint"):
		var prior:Dictionary=game.flow.run.get("inventory",{}).duplicate(true)
		if not game.flow.checkpoint():
			projectiles.pop_back()
			game.inventory.materials[item]=before
			game.inventory.accessories.assign(old_slots)
			game.inventory.sync_materials()
			game.flow.run.inventory=prior
			game.snapshot()
	game.inventory.changed.emit()

func advance(dt:float)->void:
	for impact in impacts.duplicate():
		impact.age+=dt
		if impact.age>.32:impacts.erase(impact)
	if timer>0.:
		timer=maxf(0.,timer-dt)
		if not released and DURATION-timer>=RELEASE:
			released=true
			if game.hp>0:_release()
	for shot in projectiles.duplicate():
		var old:Vector2=shot.position
		shot.elapsed=minf(AIR_TIME,float(shot.elapsed)+dt)
		var t:=float(shot.elapsed)/AIR_TIME
		var point:Vector2=Vector2(shot.origin)+Vector2(shot.direction)*(11.+(RANGE-11.)*t)
		# Swept motion: even the first physics tick must check the
		# space from the thrower's position to the release hand.
		var impact:=first_wall(old,point)
		if impact!=Vector2.INF:
			_shatter(str(shot.id),impact-Vector2(shot.direction)*.75)
			projectiles.erase(shot)
			continue
		shot.position=point
		shot.lift=float(shot.get("release_height",38.))*(1.-t)+40.*4.*t*(1.-t)
		if t>=1.:
			_shatter(str(shot.id),point)
			projectiles.erase(shot)
	for patch in zones.duplicate():
		if patch.id=="flame_flask":
			patch.remaining=maxf(0.,float(patch.remaining)-dt)
			if patch.remaining<=0.:
				images.erase(patch.seed);zones.erase(patch);continue
			if contains(patch,game.player) and game.jump_height()<5.:game.ignite_player()
			for foe in game.enemies:
				if foe.hp>0. and contains(patch,foe.pos):Burn.ignite(foe)
			if game.follower_party!=null:
				for a in game.follower_party.actors:
					if a.alive() and contains(patch,a.pos):game.follower_party.ignite(a)


static func entry_fraction(a:Vector2,b:Vector2,box:Rect2)->float:
	var low:=0.;var high:=1.;var d:=b-a
	for i in 2:
		if absf(d[i])<.00001:
			if a[i]<box.position[i] or a[i]>box.end[i]:return INF
		else:
			var p:float=(box.position[i]-a[i])/d[i]
			var q:float=(box.end[i]-a[i])/d[i]
			low=maxf(low,minf(p,q));high=minf(high,maxf(p,q))
			if low>high:return INF
	return low if high>=0. and low<=1. else INF

func first_wall(a:Vector2,b:Vector2)->Vector2:
	var best:=INF
	for wall:Rect2 in game.walls+game.voids:
		if not wall.grow(.01).intersects(Rect2(a,b-a).abs().grow(.02)):continue
		best=minf(best,entry_fraction(a,b,wall))
	return a.lerp(b,best) if best!=INF else Vector2.INF

func _shatter(id:String,center:Vector2)->void:
	var patch:Dictionary={"id":id,"position":center,"remaining":FIRE_TIME if id=="flame_flask" else 0.,"seed":hash([center,game.clock,id,zones.size()])}
	var limit:=MAX_FIRE if id=="flame_flask" else MAX_WATER
	var same:=zones.filter(func(z):return z.id==id)
	if same.size()>=limit:
		images.erase(same[0].seed);zones.erase(same[0])
	zones.append(patch)
	impacts.append({"id":id,"position":center,"age":0.,"seed":patch.seed})
	_build_patch(patch)
	if is_instance_valid(game.painting):game.painting.queue_redraw()

func _mask_allows(center:Vector2,p:Vector2)->bool:
	return first_wall(center,p)==Vector2.INF

func _build_patch(patch:Dictionary)->void:
	var size:=int(RADIUS/CELL)*2+2
	var pigment:=Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	var material:=Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	var center:Vector2=patch.position
	var top:Vector2=(center-Vector2.ONE*size).snapped(Vector2.ONE*CELL)
	var sites:Array[Vector2]=[]
	var nearby:Array[Rect2]=[]
	for wall:Rect2 in game.walls+game.voids:
		if wall.intersects(Rect2(top,Vector2.ONE*size*CELL)):nearby.append(wall)
	var fire:bool=patch.id=="flame_flask"
	for y in size:
		for x in size:
			var p:=top+Vector2(x*CELL+1.,y*CELL+1.)
			var radial:=p.distance_to(center)/RADIUS
			var grain:=float(posmod(hash(Vector3i(x,y,int(patch.seed))),101))/100.
			if radial>1. or radial>.89+grain*.10:continue
			var blocked:=false
			for wall:Rect2 in nearby:
				if entry_fraction(center,p,wall)!=INF:blocked=true;break
			if blocked:continue
			var c:Color
			if fire:
				c=Color("4a2421").lerp(Color("ac5427"),grain*.70+.15)
				if grain>.80:c=Color("c27937")
				material.set_pixel(x,y,Color(.11,.35,.15))
				if grain>.94 and (x%3==0 or y%3==0):sites.append(p)
			else:
				c=Color("303a3e").lerp(Color("6e7980"),grain*.65+(.12 if y<size/2 else 0.))
				if radial>.80:c=c.darkened(.22)
				if grain>.97:c=Color("859394")
				material.set_pixel(x,y,Color(.89,.38,.32))
			pigment.set_pixel(x,y,c)
	if fire and sites.is_empty():sites.append(center)
	images[patch.seed]={"pigment":ImageTexture.create_from_image(pigment),"material":ImageTexture.create_from_image(material),"alpha":pigment,"top":top,"sites":sites}

func contains(patch:Dictionary,p:Vector2)->bool:
	# A covered texel has its centre within RADIUS, so an extra full
	# native pixel conservatively contains every accepted sample.
	var delta:=p-Vector2(patch.position)
	if absf(delta.x)>RADIUS+CELL or absf(delta.y)>RADIUS+CELL:return false
	if not images.has(patch.seed):_build_patch(patch)
	var tex:Dictionary=images[patch.seed]
	var at:=Vector2i(((p-Vector2(tex.top))/CELL).floor())
	var pixels:Image=tex.alpha
	return Rect2i(Vector2i.ZERO,pixels.get_size()).has_point(at) and pixels.get_pixelv(at).a>.5

func water_at(p:Vector2)->bool:
	for patch:Dictionary in zones:
		if patch.id=="water_bottle" and contains(patch,p):return true
	return false

func draw_ground(canvas,view:Rect2)->void:
	for patch:Dictionary in zones:
		if not view.grow(RADIUS).has_point(patch.position):continue
		if not images.has(patch.seed):_build_patch(patch)
		var tex:Dictionary=images[patch.seed]
		var rect:=Rect2(tex.top,tex.pigment.get_size()*CELL)
		canvas.draw_texture_rect(tex.pigment,rect,false)
		RenderingServer.canvas_item_add_texture_rect(canvas.surface_canvas,rect,tex.material.get_rid(),false,Color.WHITE)

func draw_fire(canvas,view:Rect2)->void:
	var tex:=Burn.texture()
	for patch:Dictionary in zones:
		if patch.id!="flame_flask" or not view.grow(RADIUS+20.).has_point(patch.position):continue
		var data:Dictionary=images.get(patch.seed,{})
		if data.is_empty():continue
		for i in data.sites.size():
			var p:Vector2=data.sites[i]
			var frame:=posmod(floori(game.clock*12.+float(i)*1.7),6)
			var rect:=Rect2((p-Vector2(7,16)).snapped(Vector2.ONE*CELL),Vector2(Burn.CELL)*CELL)
			var region:=Rect2(Vector2(frame*Burn.CELL.x,0),Vector2(Burn.CELL))
			canvas.draw_texture_rect_region(tex,rect,region,Color(1.,1.,0.))
			RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,rect,tex.get_rid(),region,Color(.12,0.,Burn.MATERIAL_TAG))

static func flask_pixels(fire:bool,lit:bool)->Image:
	var art:=Image.create_empty(7,9,false,Image.FORMAT_RGBA8)
	var rows:=["...s...","..lms..","..lms..",".lMMms.","lMMmdms","lMmmdds","lMmmdds",".lmmms.","..sss.."]
	var colors={"s":Color("45403b"),"l":Color("d4c7a6"),"M":Color("858b87") if not fire else Color("b08541"),"m":Color("446d79") if not fire else Color("965226"),"d":Color("293f4f") if not fire else Color("613424")}
	for y in rows.size():
		for x in rows[y].length():
			var k:String=rows[y][x]
			if colors.has(k):art.set_pixel(x,y,colors[k])
	if fire and lit:
		art.set_pixel(3,0,Color("f7c96b"));art.set_pixel(4,1,Color("d47729"));art.set_pixel(3,1,Color("fff0ba"))
	return art

func draw_projectiles(canvas,view:Rect2)->void:
	# Short native glass/water spray (or hot sparks) at actual collision.
	for impact:Dictionary in impacts:
		if not view.grow(40.).has_point(impact.position):continue
		var t:=float(impact.age)/.32
		for i in 12:
			var angle:=float(i)*TAU/12.+float(posmod(int(impact.seed),16))*.1
			var p:Vector2=impact.position+Vector2.from_angle(angle)*(4.+24.*t)
			if not _mask_allows(impact.position,p):continue
			var air:=Vector2.UP*(16.*4.*t*(1.-t))
			var shade:=Color("e39845") if impact.id=="flame_flask" else Color("8ba3ad")
			shade.a=1.-t
			canvas.draw_rect(Rect2((p+air).snapped(Vector2.ONE*CELL),Vector2.ONE*CELL),shade)
	for shot:Dictionary in projectiles:
		if not view.grow(80.).has_point(shot.position):continue
		var id:String=shot.id
		if not flight_art.has(id):
			var image:=flask_pixels(id=="flame_flask",true)
			flight_art[id]=ImageTexture.create_from_image(image)
		var p:Vector2=(Vector2(shot.position)-Vector2(0,float(shot.lift))).snapped(Vector2.ONE*CELL)
		var texture:Texture2D=flight_art[id]
		var dest:=Rect2(p-texture.get_size()*CELL*.5,texture.get_size()*CELL)
		canvas.draw_texture_rect(texture,dest,false)
		RenderingServer.canvas_item_add_texture_rect(canvas.surface_canvas,dest,texture.get_rid(),false,Color(.45,.4,.4))

func snapshot()->Dictionary:
	return {"projectiles":projectiles.duplicate(true),"zones":zones.duplicate(true)}
func restore(raw:Dictionary)->void:
	projectiles.clear();zones.clear();images.clear();impacts.clear();timer=0.
	for shot in raw.get("projectiles",[]):
		if shot is Dictionary and shot.get("id","") in IDs and shot.get("position") is Vector2 and shot.get("origin") is Vector2 and shot.get("direction") is Vector2 and float(shot.get("elapsed",AIR_TIME))<AIR_TIME:
			projectiles.append(shot.duplicate(true))
	for patch in raw.get("zones",[]):
		if patch is Dictionary and patch.get("id","") in IDs and patch.get("position") is Vector2 and patch.has("seed") and (patch.id=="water_bottle" or float(patch.get("remaining",0.))>0.):
			zones.append(patch.duplicate(true));_build_patch(zones.back())
