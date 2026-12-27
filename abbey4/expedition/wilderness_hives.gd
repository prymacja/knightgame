extends RefCounted
## Low reachable wax nests attached to existing physical scenery.
const Scenery=preload("res://expedition/wilderness_props.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Layout=preload("res://expedition/layout.gd")
const ROOT:="res://art/wilderness_props/"
const MAX_HIVES:=2
const ACTOR_LIMIT:=12
const SMOKE_SECONDS:=5.
const SMOKE_RANGE:=58.
static var _art:Dictionary={}
static var _attachments:Dictionary={}
static var _shadows:Dictionary={}

static func art(standing:=false)->Dictionary:
	if _art.has(standing):return _art[standing]
	var stem:="beehive_standing" if standing else "beehive"
	if not ResourceLoader.exists(ROOT+stem+".png") or not ResourceLoader.exists(ROOT+stem+"_spec.png"):return {}
	var color:Texture2D=load(ROOT+stem+".png")
	var spec:Texture2D=load(ROOT+stem+"_spec.png")
	var image:=color.get_image()
	if image.is_compressed():image.decompress()
	if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
	var used:=image.get_used_rect()
	if not used.has_area() or color.get_size()!=spec.get_size():return {}
	# Authored world-native anchor, attachment and actual mesh samples.
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+stem+".json"))
	if not data is Dictionary:return {}
	var top:=Vector2(float(data.attachment[0]),float(data.attachment[1]))
	var base:=Vector2(float(data.anchor[0]),float(data.anchor[1]))
	var points:=PackedVector3Array()
	var unique:Dictionary={}
	for p:Array in data.shadow_points:unique[Vector3i(roundi(p[0]),roundi(p[1]),roundi(p[2]))]=true
	for p:Vector3i in unique:points.append(Vector3(p))
	_art[standing]={"color":color,"spec":spec,"image":image,"top":top,"base":base,"points":points,"size":color.get_size()*2.,"used":used}
	return _art[standing]

static func hive_art(hive:Dictionary)->Dictionary:
	return art(hive.get("host","")=="tree")

static func rect(hive:Dictionary)->Rect2:
	var a:=hive_art(hive)
	if a.is_empty():return Rect2()
	return Rect2((Vector2(hive.attach)-Vector2(a.top)*2.).snapped(Vector2.ONE*2.),a.size)

static func _ground_clear(plan:Dictionary,at:Vector2,radius:float)->bool:
	if not Rect2(plan.bounds).grow(-radius).has_point(at):return false
	for tree:Dictionary in plan.trees:
		if at.distance_to(tree.position)<float(tree.radius)+radius:return false
	for rock:Vector3 in plan.rocks:
		if at.distance_to(Vector2(rock.x,rock.y))<rock.z+radius:return false
	for prop:Dictionary in plan.props:
		if Layout.prop_bounds(prop).grow(radius).has_point(at):return false
	for scenery:Dictionary in plan.get("scenery",[]):
		for cap:Dictionary in Scenery.capsules(scenery):
			if Scenery.distance_to(cap,at)<float(cap.r)+radius:return false
	return true

static func _loot_ground(plan:Dictionary,origin:Vector2)->Vector2:
	for gap in range(12,101,4):
		for i in 12:
			var a:=Vector2.DOWN.rotated(float(i/2+1)*(1. if i%2==0 else -1.)*TAU/12.) if i>0 else Vector2.DOWN
			var p:Vector2=(origin+a*gap).snapped(Vector2.ONE*2.)
			if _ground_clear(plan,p,12.):return p
	return Vector2.INF

# Find an opaque timber pixel around the central lower trunk; attach the
# hanging hive there, not to an arbitrary rectangular sprite boundary.
static func _tree_attach(tree:Dictionary)->Vector2:
	var info:=Trees.tree(int(tree.species))
	var pivot:Vector2=info.anchor
	var desired:=Vector2i(pivot+Vector2(1,-21))
	var image:Image=info.image
	var chosen:=_nearest_opaque(image,Rect2i(Vector2i.ZERO,image.get_size()),desired)
	return Trees.tree_rect(tree).position+Vector2(chosen)*2.

static func _nearest_opaque(image:Image,cell:Rect2i,desired:Vector2i)->Vector2i:
	var best:=desired;var distance:=INF
	for y in range(maxi(cell.position.y,desired.y-9),mini(cell.end.y,desired.y+10)):
		for x in range(maxi(cell.position.x,desired.x-9),mini(cell.end.x,desired.x+10)):
			var point:=Vector2i(x,y)
			if image.get_pixelv(point).a<=.5:continue
			var gap:=Vector2(point-desired).length_squared()
			if gap<distance:best=point;distance=gap
	if not is_finite(distance):
		for y in range(cell.position.y,cell.end.y):
			for x in range(cell.position.x,cell.end.x):
				var point:=Vector2i(x,y)
				if image.get_pixelv(point).a<=.5:continue
				var gap:=Vector2(point-desired).length_squared()
				if gap<distance:best=point;distance=gap
	return best

static func _fallen_attach(prop:Dictionary)->Vector2:
	var key:="%s:%d"%[prop.kind,prop.heading]
	if not _attachments.has(key):
		var a:=Scenery.atlas(prop.kind)
		if a.is_empty():return prop.position
		var cell:=Rect2i(Scenery.source(prop))
		var image:Image=a.color.get_image()
		if image.is_compressed():image.decompress()
		var desired:=cell.position+Vector2i(a.meta.anchor)+Vector2i(0,-11)
		_attachments[key]=Vector2(_nearest_opaque(image,cell,desired)-cell.position)*2.
	return Scenery.rect(prop).position+Vector2(_attachments[key])

static func generate(plan:Dictionary,seed_value:int)->Array:
	var out:Array=[]
	if art().is_empty():return out
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_value,0x68697665))
	# Keep the entire living-enemy roster within the twelve shader slots.
	# Very dense rat packs simply have fewer or no hives to release.
	var free:=mini(MAX_HIVES,ACTOR_LIMIT-plan.enemies.size())
	if free<=0:return out
	for i in plan.trees.size():
		if out.size()>=free:break
		var tree:Dictionary=plan.trees[i]
		if tree.species>=10 or rng.randf()>=.022:continue
		var ground:=_loot_ground(plan,tree.position)
		if not ground.is_finite():continue
		out.append({"id":"wild_hive_tree_%d"%i,"host":"tree","host_index":i,"attach":_tree_attach(tree),"origin":tree.position,"position":ground,"kind":"wild_beehive","loot":{"honeycomb":1},"loot_v2":true})
	for i in plan.get("scenery",[]).size():
		if out.size()>=free:break
		var prop:Dictionary=plan.scenery[i]
		if not str(prop.kind).begins_with("fallen_") or rng.randf()>=.085:continue
		var ground:=_loot_ground(plan,prop.position)
		if not ground.is_finite():continue
		out.append({"id":"wild_hive_fallen_%d"%i,"host":"fallen","host_index":i,"attach":_fallen_attach(prop),"origin":prop.position,"position":ground,"kind":"wild_beehive","loot":{"honeycomb":1},"loot_v2":true})
	return out

# Use the actual opaque hive pixels and the exact native weapon trace,
# including fresh motion masks. No distance-only damage to a branch.
static func overlaps(canvas,hive:Dictionary)->bool:
	if not canvas.tracing:return false
	var a:=hive_art(hive)
	if a.is_empty():return false
	var dest:=rect(hive)
	var active:Rect2=canvas._active_trace_box()
	if not active.has_area():return false
	var area:Rect2=dest.intersection(active)
	if not area.has_area() and (not canvas.contact_margin_enabled or not dest.intersects(active.grow(canvas._weapon_margin_radius()*2.))):return false
	var size:Vector2i=canvas.knight.spark.get_size()
	for y in range(floori(area.position.y*.5),ceili(area.end.y*.5)):
		for x in range(floori(area.position.x*.5),ceili(area.end.x*.5)):
			var p:=Vector2(x*2+1,y*2+1)
			if not dest.has_point(p):continue
			var local:=Vector2i((p-canvas.trace_top)*.5)
			if not Rect2i(Vector2i.ZERO,size).has_point(local):continue
			if a.image.get_pixelv(Vector2i((p-dest.position)*.5)).a<=.5:continue
			if canvas.knight.spark.get_pixelv(local).a>.13 or canvas._sword_motion_zone(local)!=0 or canvas._mace_motion_hit(local):
				canvas.prop_contact_point=p
				return true
	if canvas.contact_margin_enabled:
		var margin_area:Rect2=dest.intersection(active.grow(canvas._weapon_margin_radius()*2.))
		var margin:BitMap=canvas._build_contact_margin()
		for y in range(floori(margin_area.position.y*.5),ceili(margin_area.end.y*.5)):
			for x in range(floori(margin_area.position.x*.5),ceili(margin_area.end.x*.5)):
				var p:=Vector2(x*2+1,y*2+1)
				if margin_area.has_point(p) and canvas._margin_hit(p,margin,canvas.trace_top) and a.image.get_pixelv(Vector2i((p-dest.position)*.5)).a>.5:
					canvas.prop_contact_point=p
					return true
	return false

# A tiny passive emitter: continuous, differently phased wandering orbits,
# quantized to native texels on draw. No extra gameplay actors, collision,
# random-number consumption or save data. Visible only on intact nests.
static func buzz_points(hive:Dictionary,clock:float,smoked:=0.)->PackedVector2Array:
	var a:=hive_art(hive)
	var result:=PackedVector2Array()
	if a.is_empty():return result
	var used:=Rect2(a.used)
	var center:=rect(hive).position+used.get_center()*2.
	var seed:=float(posmod(hash(str(hive.id)),4096))*.073
	var count: int=ceili((5. if hive.host=="tree" else 7.)*(1.-clampf(smoked/SMOKE_SECONDS,0.,1.)))
	for i in count:
		var phase:=seed+float(i)*2.39996323
		var t:=clock*(2.5+.27*float(i%3))*(1. if i%2==0 else -1.)+phase
		var orbit:=used.size+Vector2(7.+4.*sin(clock*1.6+phase),5.+4.*cos(clock*1.3+phase))
		var p:Vector2=(center+Vector2(cos(t),sin(t*1.13+phase*.31))*orbit).snapped(Vector2.ONE*2.)
		if not result.has(p):result.append(p)
	return result

static func draw(pigment:RID,material:RID,hive:Dictionary,index:int,clock:=0.,smoked:=0.)->void:
	var a:=hive_art(hive)
	if a.is_empty():return
	var dest:=rect(hive)
	# Same owner and depth pass as its tree/log, including tree opacity.
	RenderingServer.canvas_item_add_texture_rect(pigment,dest,a.color.get_rid(),false,Color(1.,1.,0.))
	RenderingServer.canvas_item_add_texture_rect(material,dest,a.spec.get_rid(),false,Color(float(index)/255.,1.,.235))
	for p:Vector2 in buzz_points(hive,clock,smoked):
		var dot:=Rect2(p,Vector2.ONE*2.)
		RenderingServer.canvas_item_add_rect(pigment,dot,Color("211d15"))
		# Retain the host's fade/owner and a matte small aerial surface.
		RenderingServer.canvas_item_add_rect(material,dot,Color(float(index)/255.,.16,.235))

static func shadow_foot(hive:Dictionary)->Vector2:
	return rect(hive).position+Vector2(hive_art(hive).base)*2.

static func solar(hive:Dictionary,slot:int,ray:Vector2)->Dictionary:
	var a:=hive_art(hive)
	if a.is_empty():return {}
	var key:=Vector2i(slot,1 if hive.host=="tree" else 0)
	if _shadows.has(key):return _shadows[key]
	var projected:=PackedVector2Array()
	var lo:=Vector2.ZERO;var hi:=Vector2.ZERO
	for point:Vector3 in a.points:
		var p:=Vector2(point.x,point.y)+ray*point.z
		projected.append(p);lo=lo.min(p);hi=hi.max(p)
	var pad:=ceili(ray.length())+2
	var origin:=Vector2i(lo.floor())-Vector2i.ONE*pad
	var dims:=Vector2i(hi.ceil())+Vector2i.ONE*pad-origin+Vector2i.ONE
	var img:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var side:=Vector2(ray.y,-ray.x).normalized()
	var offsets:PackedVector2Array=PackedVector2Array([Vector2.ZERO,side*.4,-side*.4,ray*.42,-ray*.42])
	for p:Vector2 in projected:
		for delta:Vector2 in offsets:
			img.set_pixelv(Vector2i((p+delta).round())-origin,Color.WHITE)
	_shadows[key]={"texture":ImageTexture.create_from_image(img),"offset":Vector2(origin)*2.,"size":Vector2(dims)*2.,"solar":ray}
	return _shadows[key]
