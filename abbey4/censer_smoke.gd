extends RefCounted
## Purely cosmetic, deterministic native-grid puffs. No emitter texture,
## light source, surface material, physical actor, or gameplay RNG.
const SLOT:=.24
const LIFE:=1.22
const PALETTE:=[Color("191e19"),Color("33392d"),Color("51533e")]
const SHAPES:=[
	[".#","##","#."],
	[".#.","..#",".##","##."],
	[".##.","...#","..##",".##.","#..."],
	["..##.","....#","...#.","..##.",".#...","#...."]
]
var previous:=-1.
var sources:Dictionary={}
var particles:Array[Dictionary]=[]
func clear()->void:
	previous=-1.
	sources.clear()
	particles.clear()
func has_live()->bool:
	return not particles.is_empty()
static func puff(seed:int,slot:int,origin:Vector2,front:bool)->Dictionary:
	# A private per-birth seed, entirely independent of game RNG.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed,slot))
	return {"birth":slot*SLOT,"origin":origin,"front":front,
		"drift":rng.randf_range(-3.,3.),"rise":rng.randf_range(24.,30.),
		"phase":rng.randf_range(0.,TAU),"flip":rng.randi_range(0,1)}
static func plume(p:Dictionary,clock:float)->Array[Dictionary]:
	var age:float=clock-p.birth
	if age<0. or age>=LIFE:return []
	var t:=age/LIFE
	var center:Vector2=(Vector2(p.origin)+Vector2(p.drift*age+sin(clock*2.1-age*4.+p.phase*.12)*5.*t,-p.rise*age*(1.12-.32*t))).snapped(Vector2.ONE*2.)
	var shape:Array=SHAPES[clampi(floori(t*4.),0,3)]
	var result:Array[Dictionary]=[]
	var alpha:=.57*(1.-t*t)*smoothstep(0.,.09,age)
	for y in shape.size():
		var row:String=shape[y]
		for x in row.length():
			if row[x]!="#":continue
			var offset:=Vector2(x-floori(row.length()*.5),y-floori(shape.size()*.5))*2.
			if p.flip:offset.x=-offset.x
			var color:Color=PALETTE[2 if x<row.length()/2 and y<=shape.size()/2 else 1 if y<shape.size()-1 else 0]
			color.a=alpha*(.72 if x==0 or x==row.length()-1 else 1.)
			result.append({"position":center+offset,"color":color,"front":p.front})
	return result

# Capture each particle's world position at birth, so smoke remains
# suspended in the air as the censer swings or the player moves away.
# Interpolate births across redraws; rendering frequency never drives RNG.
func cells(clock:float,foot:Vector2,rig,active:=true,allowed_hands:Variant=null)->Array[Dictionary]:
	if previous<0. or clock<previous or clock-previous>LIFE:clear()
	var current:Dictionary={}
	if active:
		for hand in rig.censer_cores:
			if allowed_hands!=null and not hand in allowed_hands:continue
			var source:Dictionary=rig.censer_cores[hand]
			current[hand]={"position":foot+Vector2(source.position)*2.,"front":source.front}
			if previous<0. or not sources.has(hand):
				var start:=puff(7811+int(hand)*538,floori(clock/SLOT),current[hand].position,source.front)
				start.birth=clock-.09
				particles.append(start)
			elif clock>previous:
				for slot in range(floori(previous/SLOT)+1,floori(clock/SLOT)+1):
					var t:=clampf((float(slot)*SLOT-previous)/(clock-previous),0.,1.)
					particles.append(puff(7811+int(hand)*538,slot,Vector2(sources[hand].position).lerp(current[hand].position,t),source.front))
	while particles.size()>14:particles.pop_front()
	previous=clock
	sources=current
	var output:Dictionary={}
	var actor_top:=foot-Vector2(rig.ANCHOR)*2.
	for i in range(particles.size()-1,-1,-1):
		if clock-float(particles[i].birth)>=LIFE:particles.remove_at(i);continue
		for cell:Dictionary in plume(particles[i],clock):
			# Far-side smoke rising behind the torso stays naturally
			# occluded by native opaque body pixels, not painted over them.
			if not cell.front:
				var at:=Vector2i(((Vector2(cell.position)-actor_top)*.5).floor())
				if Rect2i(Vector2i.ZERO,rig.pixels.get_size()).has_point(at) and rig.pixels.get_pixelv(at).a>.5:continue
			var key:=Vector2i(cell.position)
			if not output.has(key) or cell.color.a>output[key].color.a:output[key]=cell
	var result:Array[Dictionary]=[]
	result.assign(output.values())
	return result

func draw(canvas:CanvasItem,clock:float,foot:Vector2,rig,active:=true,allowed_hands:Variant=null)->void:
	for cell:Dictionary in cells(clock,foot,rig,active,allowed_hands):
		canvas.draw_rect(Rect2(cell.position,Vector2.ONE*2.),cell.color)

func composite_preview(image:Image,clock:float,rig)->void:
	for cell:Dictionary in cells(clock,Vector2(rig.ANCHOR)*2.,rig):
		var at:=Vector2i(cell.position)
		for y in 2:
			for x in 2:
				var p:=at+Vector2i(x,y)
				if Rect2i(Vector2i.ZERO,image.get_size()).has_point(p):
					image.set_pixelv(p,image.get_pixelv(p).blend(cell.color))
