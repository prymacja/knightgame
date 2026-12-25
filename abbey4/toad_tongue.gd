extends RefCounted
## A giant toad attacks with a committed physical tongue ray, rather than a
## moving bite body. World distances and height share the two-unit native grid.
const REACH:=102.
const WIND:=.60
const RECOVER:=.58
const RADIUS:=1.6
const TARGET_HEIGHT:=19.
const STRIKE_SHAPE:=[0.,-.3,-.7,-1.,0.,1.,.65,.3,.1,0.]
const JAW_SHAPE:=[0.,.1,.25,.5,.75,1.,.6,.35,.1,0.]
const DARK:=Color("#71453e")
const MID:=Color("#936054")
const LIGHT:=Color("#b77c67")

static func strike_phase(mode:String,timer:float)->float:
	return clampf((1.-timer/WIND)*.5 if mode=="wind" else .5+.5*(1.-timer/RECOVER),0.,.999999)

static func extension(phase:float)->float:
	# Two planted gathering frames first, then a short fast flick. The
	# contact frame is at .5 exactly; remaining frames curl back into the jaw.
	if phase<.5:return smoothstep(.28,.5,phase)
	return 1.-smoothstep(.5,.85,phase)

static func heading(facing:Vector2)->Vector2:
	return Vector2.from_angle(roundf(facing.angle()*8./TAU)*TAU/8.)

static func mouth(pos:Vector2,facing:Vector2,frame:int)->Vector3:
	# Mouth vertex from asset_sources/beasts/bake.py; z remains physical
	# height; the actual ground anchor equals the renderer's snapped pivot.
	var f:=clampi(frame,0,9)
	var strike:float=STRIKE_SHAPE[f]
	var z:=6.48-.95*maxf(0.,-strike)-float(JAW_SHAPE[f])*.13
	var ground:=pos.snapped(Vector2.ONE*2.)+heading(facing)*(2.*(10.3+strike*1.45))
	return Vector3(ground.x,ground.y,z*2.)

static func committed_target(pos:Vector2,aim:Vector2)->Vector2:
	return pos+ (aim-pos).limit_length(REACH)

static func clip_terrain(game,origin:Vector2,end:Vector2)->Vector2:
	# First obstacle along the world-plane segment. A wall, root/rock or
	# new prop capsule may enter the lane after telegraph (or knockback).
	if game.dungeon_bounds.has_point(end) and game._clear_path(origin,end,RADIUS):return end
	var low:=0.;var high:=1.
	for i in 12:
		var mid:=(low+high)*.5
		var point:=origin.lerp(end,mid)
		if game.dungeon_bounds.has_point(point) and game._clear_path(origin,point,RADIUS):low=mid
		else:high=mid
	return origin.lerp(end,low)

static func circle_entry(a:Vector2,b:Vector2,center:Vector2,radius:float)->float:
	# Parametric first intersection on the actual finite tongue ray.
	var path:=b-a
	var l:=path.length()
	if l<.001:return 0. if a.distance_to(center)<=radius else INF
	var axis:=path/l
	var delta:=center-a
	var across:=absf(delta.cross(axis))
	if across>radius:return INF
	var half:=sqrt(maxf(0.,radius*radius-across*across))
	var near:=delta.dot(axis)-half
	var far:=delta.dot(axis)+half
	if near>l or far<0.:return INF
	return clampf(near/l,0.,1.)

static func guard_entry(stage,a:Vector2,b:Vector2)->float:
	# The same native shield-reticle row runs as conventional guarding.
	# Rotate this actual tongue ray into the reticle's authored ground plane.
	if not stage.guard or not (stage.inventory.can_guard() or stage.inventory.has_weak_guard()):return INF
	if (a-stage.player).dot(stage.direction)<=0.:return INF
	var angle:float=PI*.5-stage.direction.angle()
	var start:Vector2=(a-stage.player).rotated(angle)
	var delta:Vector2=(b-a).rotated(angle)
	var nearest:=INF
	for run:Rect2 in stage.guard_runs():
		var box:=run.grow(RADIUS)
		var lo:=0.;var hi:=1.
		for component in 2:
			if absf(delta[component])<.0001:
				if start[component]<box.position[component] or start[component]>box.end[component]:lo=INF;break
			else:
				var p:float=(box.position[component]-start[component])/delta[component]
				var q:float=(box.end[component]-start[component])/delta[component]
				lo=maxf(lo,minf(p,q));hi=minf(hi,maxf(p,q))
		if lo<=hi:nearest=minf(nearest,lo)
	return nearest

static func contact(stage,d,target:Vector2)->Dictionary:
	# A sidestep must actually leave the finite ray; broad angular reach
	# is not sufficient. A shield can intercept before the body, while a
	# rear guard uses the existing ordinary armor/invulnerability pathway.
	var planned:=committed_target(d.pos,d.tongue_aim)
	# Knockback can move a committed creature beyond its original aim.
	# Never let a fixed ray reverse through the mouth/body.
	if d.strike.dot(d.pos.direction_to(planned))<.55:
		return {"hit":false,"end":d.pos,"height":TARGET_HEIGHT}
	var end:=clip_terrain(stage,d.pos,planned)
	var origin:Vector2=d.pos
	var m:=mouth(d.pos,d.strike,5)
	var lip:=Vector2(m.x,m.y)
	if origin.distance_to(end)>origin.distance_to(lip) and (lip-origin).dot(end-origin)>0.:
		# The eight-direction mouth can sit a few world units off the
		# exact aim. Check its actual path too, not only the body's ray.
		var clear_lip:=clip_terrain(stage,origin,lip)
		if clear_lip.distance_squared_to(lip)>.04:
			return {"hit":false,"end":clear_lip,"height":TARGET_HEIGHT}
		origin=lip
		end=clip_terrain(stage,origin,end)
	var shield:=guard_entry(stage,origin,end) if d.ally_target==null and (d.pos-stage.player).dot(stage.direction)>0. else INF
	var body:=circle_entry(origin,end,target,12.+RADIUS)
	var visible:bool=stage._clear_path(d.pos,target)
	var hit:bool=visible and minf(shield,body)<INF and (d.ally_target==null or d.ally_target.alive())
	# The endpoint remains at the struck surface during recoil. An empty
	# attack extends to its locked point; it cannot track a dodging target.
	var t:=minf(shield,body)
	var guard_hit:=Vector2.INF
	if hit and shield<body:
		# Retain the actual intercepted native run, not the unrelated
		# centre-to-centre ray used for conventional short melee attacks.
		var local:Vector2=(origin.lerp(end,shield)-stage.player).rotated(PI*.5-stage.direction.angle())
		var nearest:=INF
		for run:Rect2 in stage.guard_runs():
			var point:=local.clamp(run.position,run.end)
			if local.distance_squared_to(point)<nearest:
				nearest=local.distance_squared_to(point);guard_hit=point
	return {"hit":hit,"end":origin.lerp(end,t) if hit else end,"height":24. if hit and shield<body else TARGET_HEIGHT,"guard_hit":guard_hit}

static func cells(pos:Vector2,facing:Vector2,phase:float,end:Vector2,end_height:=TARGET_HEIGHT)->Array:
	# Orthographic projection uses x,y-z, the exact toad atlas convention.
	# Rasterize an independent 2–3 texel taper, not a rescaled/rotated sprite
	# or antialiased screen line. Per-texel ground depth permits the body,
	# foreground figures and walls to occlude the ribbon normally.
	var progress:=extension(phase)
	if progress<=.025 or not end.is_finite():return []
	var root:=mouth(pos,facing,floori(phase*10.))
	var a:=Vector2(root.x,root.y)
	var tip:=a.lerp(end,progress)
	if (tip-a).dot(heading(facing))<0. or a.distance_to(tip)<.7:return []
	var tip_z:=lerpf(root.z,end_height,progress)
	var n:=maxi(2,ceili(a.distance_to(tip)/.8))
	var samples:Dictionary={}
	for i in n+1:
		var t:=float(i)/n
		var floor_at:=a.lerp(tip,t)
		var lift:=lerpf(root.z,tip_z,t)+sin(t*PI)*3.2*progress
		var center:=floor_at-Vector2(0.,lift)
		# Supple tongue is broad at the base, narrower through the shaft,
		# with a small rounded sticky tip (no fork or angular arrow point).
		var r:=lerpf(2.,1.20,t)+1.55*smoothstep(.88,1.,t)
		var native:=center.snapped(Vector2.ONE*2.)
		for y in range(-1,2):
			for x in range(-1,2):
				var at:=native+Vector2(x,y)*2.
				var distance:float=at.distance_to(center)
				if distance>r+.74:continue
				var sample_color:=LIGHT if at.y<center.y-.45 and distance<r*.95 else MID if distance<=r*.78 else DARK
				if samples.has(at) and float(samples[at].distance)<=distance:continue
				samples[at]={"pixel":at,"ground":floor_at,"height":lift,"color":sample_color,"distance":distance}
	return samples.values()

# Main Sprite Studio animation scrubber uses the same discrete ribbon at
# a representative 94-unit range; actual Test area aim is free/shorter.
const PREVIEW_ANCHOR:=Vector2i(64,64)
static var _preview_ribbon_bounds:=Rect2i()
static func preview_ribbon_bounds()->Rect2i:
	# The body is supplied by the editor's exact atlas extent. Compute
	# the finite native ribbon union once so its tip cannot leave the
	# Studio window at the same fixed pixel pitch.
	if _preview_ribbon_bounds.has_area():return _preview_ribbon_bounds
	for h:int in 8:
		var facing:=Vector2.from_angle(h*TAU/8.)
		for frame:int in STRIKE_SHAPE.size():
			for pixel:Dictionary in cells(Vector2.ZERO,facing,float(frame)/10.,facing*94.):
				var r:=Rect2i(Vector2i(Vector2(pixel.pixel)*.5),Vector2i.ONE)
				_preview_ribbon_bounds=_preview_ribbon_bounds.merge(r) if _preview_ribbon_bounds.has_area() else r
	return _preview_ribbon_bounds

static func preview_sprite(body:Image,anchor:Vector2,frame:int,side:int,recolor:Callable)->Image:
	var image:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	var facing:=Vector2.from_angle(side*TAU/8.)
	var ribbon:=cells(Vector2.ZERO,facing,float(frame)/10.,facing*94.)
	for pixel:Dictionary in ribbon:
		if pixel.ground.y<=0.:image.set_pixelv(PREVIEW_ANCHOR+Vector2i(Vector2(pixel.pixel)*.5),recolor.call(pixel.color))
	image.blend_rect(body,Rect2i(Vector2i.ZERO,body.get_size()),PREVIEW_ANCHOR-Vector2i(anchor))
	for pixel:Dictionary in ribbon:
		if pixel.ground.y>0.:image.set_pixelv(PREVIEW_ANCHOR+Vector2i(Vector2(pixel.pixel)*.5),recolor.call(pixel.color))
	return image
