extends RefCounted
## New low outdoor scenery from authored model-native pigment/material,
## physical ground capsules and sampled canonical 3D surfaces. All source
## coordinates use native texels, one native texel = two world units.
const ROOT:="res://art/wilderness_props/"
const CELL:=2.
const MAX_SCENERY:=6
const WIDTH:=271 # existing prop shadow primitive texture width
const MAX_NIGHT_BOXES:=32
static var _metas:Dictionary={}
static var _atlases:Dictionary={}
static var _shadows:Dictionary={}
static var _lists:Dictionary={}
static var solar_bakes:=0

static func names(family:String)->Array:
	if _lists.has(family):return _lists[family]
	var result:Array=[]
	for file:String in DirAccess.get_files_at(ROOT):
		if not file.ends_with(".json"):continue
		var id:=file.get_basename()
		if (id.begins_with(family+"_") or id==family) and ResourceLoader.exists(ROOT+id+".png") and ResourceLoader.exists(ROOT+id+"_spec.png"):
			if not meta(id).is_empty():result.append(id)
	result.sort()
	_lists[family]=result
	return result

static func meta(id:String)->Dictionary:
	if _metas.has(id):return _metas[id]
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+id+".json"))
	if not data is Dictionary or not data.has("cell") or not data.has("anchor") or not data.has("capsules") or not data.has("shadow_points") or int(data.get("directions",0)) not in [1,8]:return {}
	var cell:=Vector2i(int(data.cell[0]),int(data.cell[1]))
	var anchor:=Vector2(float(data.anchor[0]),float(data.anchor[1]))
	var capsules:Array=[]
	var radius:=0.
	for raw:Array in data.capsules:
		if raw.size()!=5 or float(raw[4])<=0.:continue
		var a:=Vector2(float(raw[0]),float(raw[1]))
		var b:=Vector2(float(raw[2]),float(raw[3]))
		var r:=float(raw[4])
		capsules.append({"a":a,"b":b,"r":r})
		radius=maxf(radius,maxf(a.length(),b.length())+r)
	# Model surfaces can have sub-native samples. Deduplicate onto the
	# presentation grid just once for cached solar projection.
	var unique:Dictionary={}
	var max_z:=0.
	for raw:Array in data.shadow_points:
		if raw.size()!=3:continue
		var p:=Vector3(float(raw[0]),float(raw[1]),maxf(0.,float(raw[2])))
		if not p.is_finite():continue
		unique[Vector3i(p.round())]=true
		max_z=maxf(max_z,p.z)
		radius=maxf(radius,Vector2(p.x,p.y).length())
	var points:=PackedVector3Array()
	for p:Vector3i in unique:points.append(Vector3(p))
	if cell.x<=0 or cell.y<=0 or capsules.is_empty() or points.is_empty():return {}
	var result:Dictionary={"cell":cell,"anchor":anchor,"directions":int(data.directions),"capsules":capsules,"points":points,"radius":radius*CELL+4.,"height":minf(127.,maxf(max_z,float(data.get("height",0.)))*CELL)}
	_metas[id]=result
	return result

static func angle(prop:Dictionary)->float:
	return float(posmod(int(prop.heading),int(meta(prop.kind).directions)))*TAU/8.

static func atlas(id:String)->Dictionary:
	if not _atlases.has(id):
		var m:=meta(id)
		if m.is_empty():return {}
		var color:Texture2D=load(ROOT+id+".png")
		var spec:Texture2D=load(ROOT+id+"_spec.png")
		if color==null or spec==null or Vector2i(color.get_size())!=Vector2i(m.cell.x*m.directions,m.cell.y) or spec.get_size()!=color.get_size():return {}
		_atlases[id]={"color":color,"spec":spec,"meta":m}
	return _atlases[id]

static func rect(prop:Dictionary)->Rect2:
	var m:=meta(prop.kind)
	return Rect2((Vector2(prop.position)-Vector2(m.anchor)*CELL).snapped(Vector2.ONE*CELL),Vector2(m.cell)*CELL)

static func source(prop:Dictionary)->Rect2:
	var m:=meta(prop.kind)
	var heading:=posmod(int(prop.heading),int(m.directions))
	return Rect2(Vector2(heading*m.cell.x,0),Vector2(m.cell))

static func root(prop:Dictionary)->Vector2:
	return rect(prop).position+Vector2(meta(prop.kind).anchor)*CELL

static func capsules(prop:Dictionary)->Array:
	var result:Array=[]
	var origin:=root(prop)
	var turn:=angle(prop)
	for c:Dictionary in meta(prop.kind).capsules:
		result.append({"a":origin+Vector2(c.a).rotated(turn)*CELL,"b":origin+Vector2(c.b).rotated(turn)*CELL,"r":float(c.r)*CELL})
	return result

static func capsule_bounds(c:Dictionary)->Rect2:
	var a:Vector2=c.a;var b:Vector2=c.b
	return Rect2(a.min(b),a.max(b)-a.min(b)).grow(float(c.r))

static func footprint(prop:Dictionary)->Rect2:
	var out:=Rect2(root(prop),Vector2.ZERO)
	for c:Dictionary in capsules(prop):out=out.merge(capsule_bounds(c))
	return out

static func distance_to(c:Dictionary,p:Vector2)->float:
	var a:Vector2=c.a;var b:Vector2=c.b
	return p.distance_to(a if a==b else Geometry2D.get_closest_point_to_segment(p,a,b))

static func segment_distance(c:Dictionary,a:Vector2,b:Vector2)->float:
	if a==b:return distance_to(c,a)
	var ca:Vector2=c.a;var cb:Vector2=c.b
	if ca==cb:return Geometry2D.get_closest_point_to_segment(ca,a,b).distance_to(ca)
	var nearest:PackedVector2Array=Geometry2D.get_closest_points_between_segments(a,b,ca,cb)
	return nearest[0].distance_to(nearest[1])

static func push(c:Dictionary,p:Vector2,radius:float)->Vector2:
	var a:Vector2=c.a;var b:Vector2=c.b
	var near:Vector2=a if a==b else Geometry2D.get_closest_point_to_segment(p,a,b)
	var offset:=p-near
	var clearance:=float(c.r)+radius
	if offset.length_squared()>=clearance*clearance:return p
	var away:=offset.normalized()
	if away.is_zero_approx():away=Vector2.RIGHT if a==b else (b-a).orthogonal().normalized()
	return near+away*(clearance+.02)

static func solar_key(prop:Dictionary,slot:int)->String:
	return "%s:%d:%d"%[prop.kind,posmod(int(prop.heading),int(meta(prop.kind).directions)),slot]

static func solar_ready(prop:Dictionary,slot:int)->bool:return _shadows.has(solar_key(prop,slot))

static func solar_shadow(prop:Dictionary,slot:int,solar:Vector2)->Dictionary:
	var key:=solar_key(prop,slot)
	if _shadows.has(key):
		var cast:Dictionary=_shadows[key]
		_shadows.erase(key)
		_shadows[key]=cast
		return cast
	var turn:=angle(prop)
	var projected:=PackedVector2Array()
	var low:=Vector2.ZERO;var high:=Vector2.ZERO
	for point:Vector3 in meta(prop.kind).points:
		var p:=Vector2(point.x,point.y).rotated(turn)+solar*point.z
		projected.append(p);low=low.min(p);high=high.max(p)
	var pad:=ceili(solar.length())+2
	var origin:=Vector2i(low.floor())-Vector2i.ONE*pad
	var finish:=Vector2i(high.ceil())+Vector2i.ONE*pad
	var dims:=finish-origin+Vector2i.ONE
	var img:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	# Each real surface sample fills its projected native cell. A few
	# sub-cell offsets along the sun ray prevent gaps at grazing angles;
	# no silhouette hull or circular contact blob is added.
	var side:=Vector2(solar.y,-solar.x).normalized()
	var offsets:PackedVector2Array=PackedVector2Array([Vector2.ZERO,side*.4,-side*.4,solar*.42,-solar*.42])
	for p:Vector2 in projected:
		for offset:Vector2 in offsets:
			img.set_pixelv(Vector2i((p+offset).round())-origin,Color.WHITE)
	var info:Dictionary={"texture":ImageTexture.create_from_image(img),"offset":Vector2(origin)*CELL,"size":Vector2(dims)*CELL,"solar":solar,"image":img}
	if _shadows.size()>=96:_shadows.erase(_shadows.keys()[0])
	_shadows[key]=info
	solar_bakes+=1
	return info

# Night lamps use the existing bounded analytic prop interpreter rather
# than a new shader/texture path. Fit boxes to actual 3D sampled surface
# volumes in the interpreter's unwarped local plane; preserve gaps where
# possible while capping ray primitive work for Compatibility hardware.
static func night_volume(prop:Dictionary)->Dictionary:
	var turn:=angle(prop)
	var points:=PackedVector3Array()
	var lo:=Vector2.ZERO;var hi:=Vector2.ZERO
	for point:Vector3 in meta(prop.kind).points:
		var floor:=Vector2(point.x,point.y).rotated(turn)*CELL
		lo=lo.min(floor);hi=hi.max(floor)
		points.append(Vector3(floor.x,floor.y/.70,point.z*CELL))
	var step:=8.
	var bins:Dictionary={}
	while true:
		bins.clear()
		for p:Vector3 in points:
			var key:=Vector3i((p/step).floor())
			if bins.has(key):
				var old:Array=bins[key]
				old[0]=Vector3(old[0]).min(p);old[1]=Vector3(old[1]).max(p)
			else:bins[key]=[p,p]
		if bins.size()<=MAX_NIGHT_BOXES:break
		step+=2.
	var row:Array=[float(bins.size()),0.,0.,0.]
	for box:Array in bins.values():
		var a:Vector3=box[0]-Vector3(1.,1.,1.)
		var b:Vector3=box[1]+Vector3(1.,1.,1.)
		a.z=maxf(0.,a.z)
		row.append_array([1.,1.,0.,0.,0.,0.,0.,0.,a.x,a.y,a.z,0.,b.x,b.y,b.z,0.,0.,0.,0.,0.])
	return {"row":row,"bounds":Rect2(lo,hi-lo).grow(2.)}

static func append_night_rows(base:ImageTexture,volumes:Array)->ImageTexture:
	if volumes.is_empty():return base
	var old:=base.get_image()
	var data:=old.get_data().to_float32_array()
	var first:=old.get_height()
	data.resize(WIDTH*(first+volumes.size())*4)
	for i in volumes.size():
		var row:Array=volumes[i].row
		for x in row.size():data[(first+i)*WIDTH*4+x]=float(row[x])
	return ImageTexture.create_from_image(Image.create_from_data(WIDTH,first+volumes.size(),false,Image.FORMAT_RGBAF,data.to_byte_array()))
