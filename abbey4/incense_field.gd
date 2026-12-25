extends RefCounted

## Lingering incense is a conservative, sparse concentration field, separate
## from the short-lived rising censer puffs. It never uses gameplay RNG.
## Each 24-world-unit cell stores raw concentration by ingredient. The fixed
## time step exchanges mass only over open cardinal edges; closed masonry
## reflects the flux rather than swallowing it or passing it through walls.
const CELL:=24.
const NATIVE_PITCH:=2.
const STEP:=.25
const MAX_ENTRIES:=768
const MAX_FUELS:=8
const MAX_PENDING:=64
const MAX_CACHE:=4096
const EPS:=.005
const MAX_MASS:=30.
const MAX_ALPHA:=.34
const INDOOR_HALF_LIFE:=42.
const OUTDOOR_HALF_LIFE:=1.65
const INDOOR_DIFFUSION:=.36
const OUTDOOR_DIFFUSION:=.64
const EDGES:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const COORD_LIMIT:=100000
const INDOOR_ABSENCE_LIMIT:=180.
const OUTDOOR_ABSENCE_LIMIT:=22.

# fuel -> {Vector2i: float}. The aggregate is derived for display/query only.
var fuels:Dictionary={}
var total:Dictionary={}
var pending:Array[Dictionary]=[]
var carry:=0.
var revision:=0
var _walkable:=Callable()
var _whole_tile_open:=Callable()
var _open_cache:Dictionary={}
var _edge_cache:Dictionary={}
var _clip_cache:Dictionary={}
var _dirty:=true
var _mesh:ArrayMesh
static var _noise:ImageTexture

static func cell(at:Vector2)->Vector2i:return Vector2i((at/CELL).floor())
static func center(key:Vector2i)->Vector2:return (Vector2(key)+Vector2(.5,.5))*CELL
static func opacity(mass:float)->float:return MAX_ALPHA*(1.-exp(-maxf(0.,mass)*.9))

func has_live()->bool:return not total.is_empty() or not pending.is_empty()
func active_count()->int:return total.size()
func active_regions()->Array[Rect2]:
	var result:Array[Rect2]=[]
	for key:Vector2i in total:result.append(Rect2(Vector2(key)*CELL,Vector2.ONE*CELL))
	return result
func active_bounds()->Rect2:
	var bounds:=Rect2()
	for key:Vector2i in total:
		var box:=Rect2(Vector2(key)*CELL,Vector2.ONE*CELL)
		bounds=bounds.merge(box) if bounds.has_area() else box
	return bounds

func clear()->void:
	fuels.clear();total.clear();pending.clear();carry=0.
	invalidate_walkability()
	_mesh=null;_dirty=true

# A newly opened doorway or altered floor mask can invalidate cached edges.
# Call only on actual topology changes, not for actor/prop movement.
func invalidate_walkability()->void:
	_open_cache.clear();_edge_cache.clear();_clip_cache.clear();_dirty=true;revision+=1

# Optional owner-supplied conservative proof; false means unknown, not
# blocked. Its answer must imply every native cell centre is walkable.
# Generic callers and all ambiguous boundaries use the original oracle.
func set_rectangle_probe(probe:Callable)->void:
	if probe==_whole_tile_open:return
	_whole_tile_open=probe
	_clip_cache.clear();_dirty=true;revision+=1

func _valid_key(key:Vector2i)->bool:
	return absi(key.x)<COORD_LIMIT and absi(key.y)<COORD_LIMIT
func _point_open(at:Vector2)->bool:
	return not _walkable.is_valid() or bool(_walkable.call(at))
func _cell_open(key:Vector2i)->bool:
	if not _valid_key(key):return false
	if not _walkable.is_valid():return true
	if not _open_cache.has(key):
		if _open_cache.size()>=MAX_CACHE:_open_cache.clear()
		_open_cache[key]=_point_open(center(key))
	return bool(_open_cache[key])
func _line_open(a:Vector2,b:Vector2)->bool:
	if not _walkable.is_valid():return true
	var count:=maxi(1,ceili(a.distance_to(b)/4.))
	for i in range(count+1):
		if not _point_open(a.lerp(b,float(i)/float(count))):return false
	return true
func _edge_open(key:Vector2i,other:Vector2i)->bool:
	if not _cell_open(key) or not _cell_open(other):return false
	if not _walkable.is_valid():return true
	# Undirected cache: either direction must use the exact same aperture.
	var a:=key if key.x<other.x or key.x==other.x and key.y<other.y else other
	var b:=other if a==key else key
	var cache_key:=Vector4i(a.x,a.y,b.x,b.y)
	if not _edge_cache.has(cache_key):
		if _edge_cache.size()>=MAX_CACHE*2:_edge_cache.clear()
		_edge_cache[cache_key]=_line_open(center(key),center(other))
	return bool(_edge_cache[cache_key])

# Passive strength is typically .12 every two seconds; a strong sweep is
# strength 1.0 once at the committed swing centre. Subsequent step() binds
# the floor's geometry before accepting the deposition. Fuel is its item ID.
func emit(at:Vector2,fuel:String,strength:float=1.,swing:bool=false)->void:
	if not at.is_finite() or fuel.is_empty() or fuel.length()>64 or not is_finite(strength) or strength<=0.:return
	if not _valid_key(cell(at)):return
	if pending.size()>=MAX_PENDING:return
	pending.append({"at":at,"fuel":fuel,"mass":clampf(strength,0.,4.)*(6. if swing else .8),"swing":swing})

func _add(values:Dictionary,key:Vector2i,mass:float)->void:
	values[key]=minf(MAX_MASS,float(values.get(key,0.))+mass)

func _deposit()->void:
	if pending.is_empty():return
	for birth:Dictionary in pending:
		var id:String=birth.fuel
		if not fuels.has(id):
			if fuels.size()>=MAX_FUELS:continue
			fuels[id]={}
		var at:Vector2=birth.at
		if not _point_open(at):continue
		var key:=cell(at)
		# An emitter close to a wall can land in a cell whose centre is in
		# masonry. Select the nearest connected legal centre, never across it.
		if not _cell_open(key) or not _line_open(at,center(key)):
			var best:=INF
			var nearest:=key
			for edge:Vector2i in EDGES:
				var candidate:=key+edge
				var distance:=at.distance_squared_to(center(candidate))
				if distance<best and _cell_open(candidate) and _line_open(at,center(candidate)):
					best=distance;nearest=candidate
			if not is_finite(best):continue
			key=nearest
		var values:Dictionary=fuels[id]
		var mass:float=birth.mass
		if not birth.swing:_add(values,key,mass);continue
		# A swing ejects a wide, soft initial cloud. Blocked directions
		# retain their share at the source, without teleporting any smoke.
		var stay:=mass*.40
		for edge:Vector2i in EDGES:
			if _edge_open(key,key+edge):_add(values,key+edge,mass*.15)
			else:stay+=mass*.15
		_add(values,key,stay)
	pending.clear()
	_trim_and_aggregate()

func _bind_geometry(walkable:Callable)->void:
	# The owner may pass equivalent Callables each tick. Compare target and
	# method identity; an actual floor/geometry change must invalidate caches.
	if walkable!=_walkable:
		_walkable=walkable
		invalidate_walkability()

func step(delta:float,outdoors:bool,walkable:Callable=Callable())->void:
	_bind_geometry(walkable)
	_deposit()
	if total.is_empty():carry=0.;return
	if not is_finite(delta) or delta<=0.:return
	# Fixed steps independent of redraw frequency. Bound a hitch to two
	# seconds of active catch-up; inactive floor aging has a separate API.
	carry+=minf(delta,2.)
	while carry+1.e-7>=STEP and not total.is_empty():
		carry=maxf(0.,carry-STEP)
		_tick(outdoors)
	if total.is_empty():carry=0.

func _tick(outdoors:bool)->void:
	var share:float=(OUTDOOR_DIFFUSION if outdoors else INDOOR_DIFFUSION)*.25
	var decay:=pow(.5,STEP/(OUTDOOR_HALF_LIFE if outdoors else INDOOR_HALF_LIFE))
	for fuel:String in fuels.keys():
		var prior:Dictionary=fuels[fuel]
		var next:Dictionary={}
		for key:Vector2i in prior:
			if not _cell_open(key):continue
			var mass:=float(prior[key])*decay
			if mass<EPS:continue
			var stay:=mass
			for edge:Vector2i in EDGES:
				var other:=key+edge
				if _edge_open(key,other):
					var moved:=mass*share
					stay-=moved
					_add(next,other,moved)
			_add(next,key,stay)
		fuels[fuel]=next
	_trim_and_aggregate()

func _trim_and_aggregate()->void:
	# Bounded memory and deterministic pruning: weakest concentrations
	# leave first. Resolve equal values by stable fuel name/cell coordinates.
	var entries:Array[Array]=[]
	for fuel:String in fuels.keys():
		var values:Dictionary=fuels[fuel]
		for key:Vector2i in values.keys():
			var mass:=float(values[key])
			if mass<EPS:values.erase(key)
			else:entries.append([mass,fuel,key])
	if entries.size()>MAX_ENTRIES:
		entries.sort_custom(func(a:Array,b:Array)->bool:
			if a[0]!=b[0]:return a[0]>b[0]
			if a[1]!=b[1]:return a[1]<b[1]
			return a[2].x<b[2].x if a[2].x!=b[2].x else a[2].y<b[2].y)
		for n in range(MAX_ENTRIES,entries.size()):fuels[entries[n][1]].erase(entries[n][2])
	total.clear()
	for fuel:String in fuels.keys():
		if fuels[fuel].is_empty():fuels.erase(fuel);continue
		for key:Vector2i in fuels[fuel]:total[key]=float(total.get(key,0.))+float(fuels[fuel][key])
	_dirty=true;revision+=1
	if total.is_empty():_mesh=null

# Raw nonnegative concentration, by exact ingredient or all smoke. An AI
# can choose a private fuel response later; this function is not repulsion.
func sample(at:Vector2,fuel:String="")->float:
	if not at.is_finite():return 0.
	var values:Dictionary=total if fuel.is_empty() else fuels.get(fuel,{})
	var mass:=float(values.get(cell(at),0.))
	return mass if mass>0. and _point_open(at) else 0.
func avoidance_cost(at:Vector2,fuel:String="")->float:return 1.-exp(-sample(at,fuel))

# Save only sparse finite concentrations. Coordinates are plain integer
# arrays (compatible with the existing Variant save), no geometry/mesh data.
func snapshot()->Dictionary:
	var records:Dictionary={}
	for fuel:String in fuels:
		var rows:Array=[]
		for key:Vector2i in fuels[fuel]:rows.append([key.x,key.y,float(fuels[fuel][key])])
		records[fuel]=rows
	var queued:Array=[]
	for birth:Dictionary in pending:queued.append([birth.at.x,birth.at.y,birth.fuel,birth.mass,birth.swing])
	return {"version":1,"carry":carry,"fuels":records,"pending":queued}
func restore(data:Dictionary)->void:
	clear()
	if data.get("version",0)!=1 or not data.get("fuels",{}) is Dictionary:return
	var remainder:float=float(data.get("carry",0.))
	carry=clampf(remainder,0.,STEP) if is_finite(remainder) else 0.
	var records:Dictionary=data.fuels
	var count:=0
	for id in records:
		if fuels.size()>=MAX_FUELS or count>=MAX_ENTRIES:break
		if not id is String or id.is_empty() or id.length()>64 or not records[id] is Array:continue
		var values:Dictionary={}
		for row in records[id]:
			if count>=MAX_ENTRIES:break
			if not row is Array or row.size()!=3:continue
			if not (row[0] is int or row[0] is float) or not (row[1] is int or row[1] is float) or not (row[2] is int or row[2] is float):continue
			var x:=float(row[0]);var y:=float(row[1]);var mass:=float(row[2])
			if not is_finite(x) or not is_finite(y) or not is_finite(mass) or absf(x)>=COORD_LIMIT or absf(y)>=COORD_LIMIT or mass<EPS:continue
			var key:=Vector2i(int(x),int(y))
			values[key]=minf(mass,MAX_MASS);count+=1
		if not values.is_empty():fuels[id]=values
	if data.get("pending",[]) is Array:
		for row in data.get("pending",[]):
			if pending.size()>=MAX_PENDING:break
			if not row is Array or row.size()!=5 or not row[2] is String or not row[4] is bool:continue
			if not (row[0] is int or row[0] is float) or not (row[1] is int or row[1] is float) or not (row[3] is int or row[3] is float):continue
			var at:=Vector2(float(row[0]),float(row[1]));var m:=float(row[3])
			if not at.is_finite() or not is_finite(m) or m<=0. or not _valid_key(cell(at)):continue
			emit(at,row[2],m/(6. if row[4] else .8),row[4])
	_trim_and_aggregate()

# A short return runs a bounded number of exact diffusion steps; for a
# longer absence, apply the remainder as conservative decay. Never spend
# minutes of simulation on load. A full rest leaves a clear room.
func advance_absence(seconds:float,outdoors:bool,walkable:Callable=Callable())->void:
	if not is_finite(seconds) or seconds<=0.:return
	if seconds>=(OUTDOOR_ABSENCE_LIMIT if outdoors else INDOOR_ABSENCE_LIMIT):clear();return
	_bind_geometry(walkable);_deposit()
	var exact:=minf(seconds,2.)
	step(exact,outdoors,walkable)
	var rest:=seconds-exact
	if rest<=0.:return
	var fade:=pow(.5,rest/(OUTDOOR_HALF_LIFE if outdoors else INDOOR_HALF_LIFE))
	for id:String in fuels:
		for key:Vector2i in fuels[id]:fuels[id][key]*=fade
	_trim_and_aggregate()

# Corner density interpolates only connected cells. Empty open neighbours
# provide natural feathering; closed edges don't bleed through masonry.
func _corner(key:Vector2i,x:int,y:int)->float:
	var xkey:=key+Vector2i(x,0);var ykey:=key+Vector2i(0,y)
	var diagonal:=key+Vector2i(x,y)
	var sum:=float(total.get(key,0.));var n:=1.
	var openx:=_edge_open(key,xkey);var openy:=_edge_open(key,ykey)
	if openx:sum+=float(total.get(xkey,0.));n+=1.
	if openy:sum+=float(total.get(ykey,0.));n+=1.
	if openx and _edge_open(xkey,diagonal) or openy and _edge_open(ykey,diagonal):sum+=float(total.get(diagonal,0.));n+=1.
	return opacity(sum/n)

# Full tiles submit one quad. At masonry boundaries, test native centres
# and clip partial 2-unit horizontal runs rather than tinting wall interiors.
func _clip_rects(key:Vector2i)->Array:
	if not _walkable.is_valid():return [Rect2(Vector2.ZERO,Vector2.ONE*CELL)]
	if _clip_cache.has(key):return _clip_cache[key]
	var base:=Vector2(key)*CELL
	if _whole_tile_open.is_valid() and bool(_whole_tile_open.call(Rect2(base,Vector2.ONE*CELL))):
		var proved:=[Rect2(Vector2.ZERO,Vector2.ONE*CELL)]
		if _clip_cache.size()>=MAX_CACHE:_clip_cache.clear()
		_clip_cache[key]=proved
		return proved
	# Prove all 144 native centres, even when a narrow wall lies wholly
	# between a coarser tile probe. Each tile caches its exact row spans.
	# One full quad remains the compact result for an ordinary open cell.
	var full:=true
	var runs:Array=[]
	for y in 12:
		var start:=-1
		for x in range(13):
			var open:=x<12 and _point_open(base+Vector2(x*2+1,y*2+1))
			if x<12 and not open:full=false
			if open and start<0:start=x
			if not open and start>=0:
				runs.append(Rect2(start*2,y*2,(x-start)*2,2));start=-1
	if full:runs=[Rect2(Vector2.ZERO,Vector2.ONE*CELL)]
	if _clip_cache.size()>=MAX_CACHE:_clip_cache.clear()
	_clip_cache[key]=runs
	return runs

static func _mist_texture()->ImageTexture:
	if _noise!=null:return _noise
	var pixels:=Image.create_empty(12,12,false,Image.FORMAT_RGBA8)
	# Tattered neutral-white opacity modulation on a native two-unit grid.
	# No per-flame or particle time; all spatial overlap has already been
	# combined into one capped aggregate concentration before this texture.
	for y in 12:
		for x in 12:
			var n:=posmod(x*31+y*73+x*y*17+x*x*7+y*y*3,97)
			var wave:=sin(float(x+y)*.71)+cos(float(x-y)*.83)
			var a:=clampf(.66+wave*.085+float(n)/97.*.26,.42,1.)
			pixels.set_pixel(x,y,Color(.94,.94,.94,a))
	_noise=ImageTexture.create_from_image(pixels)
	return _noise

func _alpha_at(corners:Vector4,uv:Vector2)->float:
	return lerpf(lerpf(corners.x,corners.y,uv.x),lerpf(corners.z,corners.w,uv.x),uv.y)

# One cached mesh, no per-cell alpha stacking or texture readback. The lit
# viewport's caller supplies the world->native transform and optional
# darkness visibility material. Mesh is rebuilt only after simulation.
func _build_mesh()->void:
	_dirty=false;_mesh=null
	if total.is_empty():return
	var candidates:Dictionary={}
	for key:Vector2i in total:
		for y in range(-1,2):
			for x in range(-1,2):
				var near:=key+Vector2i(x,y)
				if _cell_open(near):candidates[near]=true
	var vertices:=PackedVector3Array();var colors:=PackedColorArray();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
	for key:Vector2i in candidates:
		var corners:=Vector4(_corner(key,-1,-1),_corner(key,1,-1),_corner(key,-1,1),_corner(key,1,1))
		if maxf(maxf(corners.x,corners.y),maxf(corners.z,corners.w))<.003:continue
		var base:=Vector2(key)*CELL
		var flip_x:=posmod(key.x+key.y,2)==1;var flip_y:=posmod(key.x-key.y,3)==1
		for rect:Rect2 in _clip_rects(key):
			var first:=vertices.size()
			for p:Vector2 in [rect.position,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y),rect.end]:
				var t:=p/CELL
				vertices.append(Vector3(base.x+p.x,base.y+p.y,0.))
				colors.append(Color(1.,1.,1.,_alpha_at(corners,t)))
				uv.append(Vector2(1.-t.x if flip_x else t.x,1.-t.y if flip_y else t.y))
			indices.append_array(PackedInt32Array([first,first+1,first+2,first+1,first+3,first+2]))
	if vertices.is_empty():return
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	_mesh=ArrayMesh.new();_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func draw(canvas:CanvasItem)->void:
	if total.is_empty():return
	if _dirty:_build_mesh()
	if _mesh!=null:canvas.draw_mesh(_mesh,_mist_texture())
