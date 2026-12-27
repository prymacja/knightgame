extends RefCounted
## Low ground contact billows, native two-world-unit texels. Decorative
## only: no lights, colliders, shadows, gameplay RNG or persisted stains.
const LIMIT:=48
const FRAMES:=6
const SIZE:=Vector2i(11,7)
const HORSE_SIZE:=Vector2i(17,13)
const STEP:=18.
const SLIDE_CAP:=76.
const SLIDE_DECEL:=440.
const LEAP_MEMORY_DECEL:=155.
static var textures:Dictionary={}
var puffs:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var enabled:=true

func _init()->void:rng.seed=0x44757374

# Accumulate actual travel rather than emitting on animation or input.
# One extra at the beginning of a skid makes a hard brake readable.
static func cadence(carried:float,distance:float)->Vector2:
	if distance<=.001:return Vector2(0.,carried)
	var total:=carried+distance
	return Vector2(mini(2,floori(total/STEP)),fposmod(total,STEP))

# Deterministic two variants and six native expansion/dissolution phases.
# The same hard-alpha cells write the registered lightweight dust receiver.
static func texture(frame:int,variant:int,outdoors:bool)->Texture2D:
	var key:=Vector3i(frame,variant,int(outdoors))
	if textures.has(key):return textures[key]
	var page:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	var ramp:Array=[Color("665441"),Color("867254"),Color("a08b69")] if outdoors else [Color("554b3b"),Color("776952"),Color("97886a")]
	var radii:=[Vector2(2.1,1.3),Vector2(3.1,1.8),Vector2(4.0,2.1),Vector2(4.6,2.5),Vector2(4.9,2.6),Vector2(5.,2.8)]
	var cover:=[.95,.94,.84,.62,.40,.19]
	var r:Vector2=radii[frame]
	for y in SIZE.y:
		for x in SIZE.x:
			var q:=(Vector2(x,y)-Vector2(5.,3.2))/r
			var noise:=float(posmod(hash(Vector3i(x,y,variant+29)),997))/997.
			if q.length_squared()>.90+(noise-.5)*.45:continue
			if noise>cover[frame]:continue
			var tone:=1 if noise>.36 else 0
			if y<3 and noise<.28:tone=2
			page.set_pixel(x,y,ramp[tone])
	var result:=ImageTexture.create_from_image(page)
	textures[key]=result
	return result

# Hoof braking has a distinct, fuller dust bank. Overlapping rounded
# lobes share one silhouette and shade as one cloud, never as stacked
# translucent rectangles. Dither thins from the rim inward with age.
static func horse_texture(frame:int,variant:int)->Texture2D:
	var key:=Vector3i(frame,variant,2)
	if textures.has(key):return textures[key]
	var page:=Image.create_empty(HORSE_SIZE.x,HORSE_SIZE.y,false,Image.FORMAT_RGBA8)
	var ramp:=[Color("71634e"),Color("917d60"),Color("aa9879")]
	var scale:float=[.55,.80,1.,1.05,1.08,1.1][frame]
	var fade:float=[.99,.96,.93,.75,.55,.29][frame]
	for y in HORSE_SIZE.y:
		for x in HORSE_SIZE.x:
			var p:=(Vector2(x,y)-Vector2(8.,6.6))/scale
			p.y*=.83
			if variant==1:p.x=-p.x
			var base:float=((p-Vector2(0.,1.))/Vector2(6.7,2.9)).length_squared()
			var left:float=((p-Vector2(-3.3,-.6))/Vector2(3.6,3.8)).length_squared()
			var crest:float=((p-Vector2(.6,-2.))/Vector2(3.6,3.4)).length_squared()
			var right:float=((p-Vector2(4.5,.1))/Vector2(2.8,2.8)).length_squared()
			var shape:=minf(minf(base,left),minf(crest,right))
			var noise:=float(posmod(hash(Vector3i(x,y,variant+51)),991))/991.
			if shape>1.+(noise-.5)*.24:continue
			var threshold:=fade*(1.-smoothstep(.44,1.12,shape)*.67)
			if noise>threshold:continue
			var shade:=1
			if p.y>1.3 or (shape>.72 and noise<.30):shade=0
			elif noise<.42 and p.y<-.6:shade=2
			page.set_pixel(x,y,ramp[shade])
	var result:=ImageTexture.create_from_image(page)
	textures[key]=result
	return result

func emit(at:Vector2,axis:Vector2,strength:float,outdoors:bool,kind:String,allowed:Callable=Callable(),spread:=0.)->void:
	if not enabled or puffs.size()>=LIMIT or not at.is_finite():return
	if allowed.is_valid() and not allowed.call(at):return
	var bearing:=axis.normalized() if axis.length_squared()>.001 else Vector2.RIGHT
	puffs.append({"ground":at,"axis":bearing,"age":0.,"life":rng.randf_range(.46,.61) if kind=="horse" else rng.randf_range(.33,.51)*lerpf(.9,1.15,clampf(strength,0.,1.)),"variant":rng.randi_range(0,1),"outdoors":outdoors,"kind":kind,"rise":rng.randf_range(3.,7.),"drift":rng.randf_range(4.,8.) if kind=="horse" else rng.randf_range(1.,4.),"spread":spread})

func advance(dt:float)->void:
	for i in range(puffs.size()-1,-1,-1):
		var p:=puffs[i]
		p.age+=maxf(0.,dt)
		if p.age>=p.life:puffs.remove_at(i)

func dest(p:Dictionary)->Rect2:
	var phase:=clampf(float(p.age)/float(p.life),0.,1.)
	var horse:bool=p.kind=="horse"
	var size:=HORSE_SIZE if horse else SIZE
	var offset:Vector2=Vector2(p.axis)*(-float(p.drift)*phase)-Vector2(0.,float(p.rise)*phase)
	if horse:offset+=Vector2(p.axis).orthogonal()*float(p.spread)*phase*9.
	var top:Vector2=(Vector2(p.ground)+offset-Vector2(size)*Vector2(1.,1.45)).snapped(Vector2(2.,2.))
	return Rect2(top,Vector2(size)*2.)

func entries(view:Rect2)->Array[Dictionary]:
	if not enabled:return []
	var visible:Array[Dictionary]=[]
	for p:Dictionary in puffs:
		if view.grow(36.).has_point(p.ground):visible.append(p)
	return visible

func draw(canvas:CanvasItem,p:Dictionary)->void:
	if not enabled:return
	var phase:=clampf(float(p.age)/float(p.life),0.,.99999)
	var frame:=mini(FRAMES-1,floori(phase*FRAMES))
	var image:=horse_texture(frame,int(p.variant)) if p.kind=="horse" else texture(frame,int(p.variant),bool(p.outdoors))
	var rect:=dest(p)
	if canvas.has_method("draw_prop_sprite"):
		canvas.draw_prop_sprite(image,rect,-1,Vector2.ONE,Rect2(),false,2.+float(p.rise)*phase)
	else:canvas.draw_texture_rect(image,rect,false)
