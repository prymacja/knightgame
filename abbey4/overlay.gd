extends Node2D

const StyleHUDCatalog = preload("res://styles/catalog.gd")
var style_hud = preload("res://styles/hud.gd").new()
const Arms=preload("res://heraldry.gd")
const HUDArt=preload("res://hud_art.gd")
const StatusIcons=preload("res://status_icons.gd")
const OrganArt=preload("res://organ_hud.gd")
const OrganClock=preload("res://organ_vitals_clock.gd")
const LEGACY_VITALS_VISIBLE:=false
var organ_clock:=OrganClock.new()
var debug_vitals:Dictionary={}
var local_sanity:=1.
var local_sinfulness:=0.
var _identity_cache:String=""
var _identity_camp:=false
var _identity_geometry:Dictionary={}
var organ_hover:=-1
var crest_source:Texture2D
var crest_display:Texture2D
var crest_rim:Texture2D
var vitals_layout:Dictionary={}
const ItemArt=preload("res://item_icons.gd")
const Gear=preload("res://equipment_data.gd")
const ActionHint=preload("res://action_hint.gd")
const Menu=preload("res://menu_theme.gd")
const PARCHMENT := Color("e1d3b1")
const GOLD := Color("b19563")
const DARK := Color("100f0d")
var game
var face := Menu.FONT
var reticle := Node2D.new()
var markers := Node2D.new()
# Independent material-aware loot layer: the usual aim cursor stays
# above the actor, while loot cues must be behind its visible silhouette.
var loot_cues := Node2D.new()
var loot_preview_layer := Node2D.new()
var action_hint_layer:=Node2D.new()
var loot_art := ItemArt.new()
var loot_prompt:Dictionary={}
# Cache only the visible preview. The current prompt remains authoritative
# for interaction and hover while old preview art gracefully fades away.
var loot_preview_snapshot:Dictionary={}
var loot_preview_items:Array=[]
var loot_preview_progress:=0.
var loot_preview_active:=false
var loot_sweep_active:=false
var loot_sweep_cancelled:=false
var loot_sweep_last:=Vector2.ZERO
var loot_sweep_taken:Dictionary={}

const LOOT_PREVIEW_FADE_SECONDS:=.18
const RETICLE_FADE_SECONDS := .12
var sword_alpha := 0.
var guard_alpha := 0.
var weak_display := false
var guard_display_item := ""
var guard_fill := 1.

func _process(delta: float) -> void:
	_update_organ_vitals(delta)
	if game.has_method("loot_markers"):
		loot_cues.queue_redraw()
		loot_prompt=game.interaction_prompt()
		_update_loot_preview(delta)
		loot_preview_layer.queue_redraw()
		action_hint_layer.queue_redraw()
	var step := delta/RETICLE_FADE_SECONDS
	var active: bool = game.hp>0 and not game.paused and not _cinematic_active() and game.phase!=game.Phase.WON
	var bashing:bool=active and game.bash_remaining>0.
	var guarding: bool = active and (game.guard or game.shieldless_aim or bashing)
	var charging:bool=active and game.mounted_charge_active()
	var aiming: bool = active and not game.throwables.aiming and not game.throwables.active() and not charging and not guarding and game.inventory.can_attack() and game.swing<=0. and not game.attack_pose_hold
	if guarding:
		guard_display_item = game.bash_shield if bashing else game.inventory.shield_item()
		# A permanently broken shield occupies the hand but has no
		# defensive function. Use the same small arc as shieldless aim.
		weak_display = guard_display_item in ["","buckler"]
	elif not guard_display_item.is_empty() and game.inventory.condition_of(guard_display_item)<=0.:
		guard_display_item=""
		weak_display=true
	# Retain the last active shape while it fades, including the last
	# absorbed impact. Normalize all fills to their own barrier capacity.
	if guarding or guard_alpha>0.:
		guard_fill = (clampf(game.barrier_shown/game.guard_capacity(guard_display_item),0.,1.) if game.inventory.condition_of(guard_display_item)>0. else 0.) if guard_display_item!="" else 1.
	var next_sword := 0. if charging else move_toward(sword_alpha,float(aiming),step)
	var next_guard := float(game.bash_reticle_alpha()) if bashing else move_toward(guard_alpha,float(guarding),step)
	if next_sword!=sword_alpha or next_guard!=guard_alpha:
		sword_alpha = next_sword
		guard_alpha = next_guard
		reticle.modulate.a = smoothstep(0.,1.,guard_alpha)
		reticle.queue_redraw()
		markers.queue_redraw()
		queue_redraw()

func _ready() -> void:

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	reticle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	markers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loot_cues.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loot_preview_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	action_hint_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mask:=ShaderMaterial.new()
	mask.shader=preload("res://guard_mask.gdshader")
	mask.set_shader_parameter("expedition",game.has_method("draw_wall_details"))
	mask.set_shader_parameter("surfaces",game.surface_buffer.get_texture())
	reticle.material=mask
	reticle.draw.connect(_barrier.bind(reticle))
	# World cues are composited after lighting, before the one shared zoom.
	game.lit.add_child(reticle)
	markers.draw.connect(_draw_markers.bind(markers))
	game.lit.add_child(markers)
	# Reuse the already-rasterized actor/material buffer rather than a
	# rectangular cutout; individual hand, shield, weapon and body pixels
	# cover the loot cue while holes and wall silhouette remain untouched.
	var loot_mask:=ShaderMaterial.new()
	loot_mask.shader=preload("res://loot_marker_mask.gdshader")
	loot_mask.set_shader_parameter("surfaces",game.surface_buffer.get_texture())
	loot_cues.material=loot_mask
	loot_cues.draw.connect(_draw_loot_markers.bind(loot_cues))
	game.lit.add_child(loot_cues)
	# Keep the native strike marker above the loot cue.
	game.lit.move_child(loot_cues,markers.get_index())
	loot_preview_layer.draw.connect(_draw_loot_preview)
	add_child(loot_preview_layer)
	action_hint_layer.draw.connect(_draw_action_hint)
	add_child(action_hint_layer)
	# Register the active floor's native pixel size/style with the persistent pointer.
	var pointer:=get_tree().root.get_node_or_null("GamePointer")
	if pointer!=null: pointer.call("bind_game",game)

var cues: SubViewport

func set_arena_style(key: String) -> void:
	# Keep the same native coordinates and wall mask as the default cues.
	# A transparent layer lets them retain their ink through scene grading.
	if not cues:
		cues=SubViewport.new()
		cues.size=game.lit.size
		cues.disable_3d=true
		cues.transparent_bg=true
		game.add_child(cues)
	var active := key!="Default"
	cues.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	for node: Node2D in [reticle,loot_cues,markers]:
		var parent: SubViewport=cues if active else game.lit
		if node.get_parent()!=parent:
			node.reparent(parent,false)
		node.queue_redraw()
	if active:
		game.zoom.set_shader_parameter("cues",cues.get_texture())
		var palette: Array=StyleHUDCatalog.PRESETS[key]
		reticle.material.set_shader_parameter("guard_ink",Color(palette[4]))
		reticle.material.set_shader_parameter("guard_shadow",Color(palette[3]))
		reticle.material.set_shader_parameter("notches",style_hud.divisions(key))
	else:
		reticle.material.set_shader_parameter("notches",0)

func _words(words: String, center: Vector2, size: int, color := PARCHMENT) -> void:
	var native_size:=clampi(size,12,48)
	var pos := center-Vector2(face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,native_size).x/2,0)
	Menu.draw_native_text(self,face,pos,words,native_size,color,Color(0,0,0,.83))

func _diamond(p: Vector2,r: float,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)



func _seal(center: Vector2) -> void:
	draw_arc(center,20,0,TAU,48,GOLD,1.5,true)
	draw_arc(center,12,0,TAU,36,GOLD,1.0,true)
	for i in 16:
		var ray := Vector2.from_angle(PI*i/8)
		draw_line(center+ray*23,center+ray*(34 if i%2==0 else 27),GOLD,1.3,true)
	_diamond(center,9,PARCHMENT)
	_diamond(center,6,DARK)
	for side in [-1,1]:
		draw_line(center+Vector2(45*side,0),center+Vector2(154*side,0),GOLD,1)
		_diamond(center+Vector2(159*side,0),4,GOLD)

func _screen(world: Vector2) -> Vector2:
	return (world-game.camera)*(game.VIEW*2./game.view_size)

func _native(world: Vector2) -> Vector2:
	return (world+game.painting.position)/game.LIGHT_CELL

func _slash_marker() -> Vector2:
	var origin: Vector2 = game.player_combat_foot()-Vector2(0,36.)
	return _native(origin+game.direction*game.Cut.marker_reach(game.inventory.weapon_item()))

func _draw_markers(target: Node2D) -> void:
	if game.paused or _cinematic_active() or game.mounted_charge_active() or game.phase in [game.Phase.DEAD,game.Phase.WON]:
		return
	if game.throwables.aiming:
		for dot:Vector2 in game.throwables.preview_dots():
			target.draw_rect(Rect2(_native(dot).floor(),Vector2.ONE),PARCHMENT)
		return
	if game.throwables.active():return
	if game.arena_style!="Default":
		if sword_alpha>0.:
			style_hud.aim(target,game.arena_style,_slash_marker().floor(),smoothstep(0.,1.,sword_alpha),false)
		return
	if sword_alpha>0.:
		var marker := _slash_marker().floor()
		var opacity := smoothstep(0.,1.,sword_alpha)
		for y in range(-3,4):
			for x in range(-3,4):
				var r2 := x*x+y*y
				if r2>10 or r2==0:
					continue
				var ink := PARCHMENT if r2>=4 and r2<=5 else DARK
				target.draw_rect(Rect2(marker+Vector2(x,y),Vector2.ONE),Color(ink,opacity))

func _draw_action_hint()->void:
	if game.paused or _cinematic_active() or game.hp<=0 or game.phase in [game.Phase.DEAD,game.Phase.WON]: return
	var lines:Array=[]
	if game.has_method("mount_action_hint"):
		var hint:String=game.mount_action_hint()
		if not hint.is_empty():lines.append(hint)
	if not loot_prompt.is_empty():
		if loot_prompt.has("camp_hint"):lines.append(loot_prompt.camp_hint)
		lines.append(loot_prompt.text)
	if not lines.is_empty():
		var top_offset:=0.
		var layout:=_loot_preview_layout()
		if not layout.is_empty():
			for i in lines.size():
				var baseline:=ActionHint.baseline(face,lines[i],lines.size()-1-i)
				if baseline.x<layout.rect.end.x and baseline.y>=layout.rect.position.y:
					top_offset=maxf(top_offset,baseline.y-layout.rect.position.y+7.)
		ActionHint.draw_lines(action_hint_layer,face,lines,PARCHMENT,top_offset)

func _draw_loot_markers(target:Node2D)->void:
	if game.paused or _cinematic_active() or game.phase in [game.Phase.DEAD,game.Phase.WON] or not game.has_method("loot_markers"):
		return
	for marker:Dictionary in game.loot_markers(Rect2(game.camera,game.view_size).grow(76.)):
		var seed:=loot_marker_seed(marker.id,marker.position)
		_draw_loot_marker(target,_native(marker.position).floor(),marker.rare,marker.opacity,seed)

# Stable marker identity and world position, never a camera-relative cell or
# RNG state. Both the flowing pulse and independently glinting pixels are
# functions of elapsed simulation time, with smooth temporal interpolation.
static func loot_marker_seed(id:String,position:Vector2)->int:
	return hash(id)^hash(position)

static func loot_marker_phase(seed:int)->float:
	return float(seed&0xffff)/65536.

static func loot_marker_noise(cell:Vector2i,tick:int,seed:int)->float:
	return float(hash(Vector3i(cell.x+(seed&0x7fff),cell.y+((seed>>15)&0x7fff),tick))&0xffff)/65535.

# A single broad energy pulse crosses the entire shaft and fades out before
# the next one begins. Every pulse has one fixed, height-tapered density pattern:
# masks are three 39-bit columns (left, center, right), least significant bit
# at ground level. Upper cells are increasingly sparse except the tip, kept in each pulse
# at the measured head height so tattering cannot shorten the shaft. Phase, starting
# pattern, and slow glints are world-keyed, never camera- or frame-keyed.
const LOOT_SHAFT_HEIGHT:=38 # actual opaque standing body max (8 headings, 4 Idle frames)
const LOOT_PULSE_SECONDS:=7.
const LOOT_PULSE_HALF_WIDTH:=15.
const LOOT_PATTERN_MASKS: Array = [
	[0x091d16bfff, 0x4cbf59ffbf, 0x0c8ad4ffff],
	[0x000b3dffff, 0x58b8f5dfff, 0x1028c2ffff],
	[0x0458f36fff, 0x6506ff9fff, 0x239ae0e7ff],
	[0x20318c2cff, 0x40b5efd7ff, 0x2084f8fbff],
	[0x1a94fdffff, 0x469349bfff, 0x0242c69fff],
	[0x1489bcffff, 0x62e1dfbfff, 0x0635f73dff],
	[0x0c59f8ef7f, 0x56837fbfff, 0x12227a7aff],
	[0x10b2437fff, 0x62c78f9fff, 0x04c4bb6eff],
	[0x019177fbff, 0x40ef50ffff, 0x0c5850b77f],
	[0x00475ff7ff, 0x45063cefff, 0x00030d9fff],
	[0x02402277ff, 0x405c50afff, 0x0a4f8d77bf],
	[0x127f54ffff, 0x73435e7f7f, 0x10e29eefff],
	[0x00203fffff, 0x405845fbff, 0x095459bfff],
	[0x210696bdbf, 0x6200b3efff, 0x04a2bf3fff],
	[0x085499bfff, 0x4d0bdef7ff, 0x0220f1ff7f],
	[0x0882f867ff, 0x7c1695e5ff, 0x0060dafddf],
]

static func loot_marker_cycle(elapsed:float,seed:int)->float:
	return elapsed/LOOT_PULSE_SECONDS+loot_marker_phase(seed)

static func loot_marker_pattern(elapsed:float,seed:int)->int:
	return posmod(floori(loot_marker_cycle(elapsed,seed))+((seed>>16)&15),16)

static func loot_marker_has_pixel(cell:Vector2i,elapsed:float,seed:int)->bool:
	if cell.y>0 or absi(cell.x)>1: return true # persistent ground ring
	if -cell.y>LOOT_SHAFT_HEIGHT: return false
	var mask:int=LOOT_PATTERN_MASKS[loot_marker_pattern(elapsed,seed)][cell.x+1]
	return (mask & (1<<(-cell.y)))!=0

static func loot_marker_pulse(cell:Vector2i,elapsed:float,seed:int)->float:
	var travel:=float(LOOT_SHAFT_HEIGHT)+2.*LOOT_PULSE_HALF_WIDTH
	var center:=fposmod(loot_marker_cycle(elapsed,seed),1.)*travel-LOOT_PULSE_HALF_WIDTH
	return 1.-smoothstep(0.,LOOT_PULSE_HALF_WIDTH,absf(float(-cell.y)-center))

static func loot_marker_base(cell:Vector2i,elapsed:float,seed:int)->float:
	var offset:=loot_marker_noise(cell,-1,seed)*2.5
	var sample:=elapsed*.75+offset
	var tick:=floori(sample)
	var glint:=lerpf(loot_marker_noise(cell,tick,seed),loot_marker_noise(cell,tick+1,seed),smoothstep(0.,1.,sample-float(tick)))
	var feather:=1.-smoothstep(0.,18.,float(-cell.y))
	return lerpf(.44,.84,glint)*feather

static func loot_marker_shimmer(cell:Vector2i,elapsed:float,seed:int)->float:
	# Circle/base use a persistent slow shimmer. Higher shaft pixels visibly
	# follow the travelling pulse, with the missing-pixel mask held fixed
	# until its next pulse. No dark "off" state at the bottom of the shaft.
	var base:=loot_marker_base(cell,elapsed,seed)
	if not loot_marker_has_pixel(cell,elapsed,seed): return base
	if cell.y>=-4 and absi(cell.x)>1 or cell.y>0: return base
	var pulse:=loot_marker_pulse(cell,elapsed,seed)
	return maxf(base,pulse*lerpf(.82,1.,loot_marker_noise(cell,loot_marker_pattern(elapsed,seed),seed)))

func _draw_loot_marker(target:Node2D,at:Vector2,rare:bool,opacity:float,seed:int)->void:
	var radius:=4.
	var ink:=Color("d96245") if rare else Color("ddb65c")
	var shadow:=Color("382013")
	# Snap every stroke to a single native cell. The vertical stem overrides
	# the ring instead of double-painting its pixels (which would blend two
	# 25%-opaque pixels at the join and make it incorrectly bright).
	for y in range(-LOOT_SHAFT_HEIGHT,5):
		for x in range(-6,7):
			var color:=Color.TRANSPARENT
			if y<=0 and absi(x)<=1:
				color=shadow if x!=0 else (ink if y<-2 else ink.lightened(.22))
			elif y>=-4:
				var r:=Vector2(x,float(y)/.62).length()
				if absf(r-radius)<.83:
					color=ink
				elif absf(r-radius)<1.65:
					color=shadow
			if color.a>0.:
				color.a=opacity*loot_marker_shimmer(Vector2i(x,y),game.clock,seed)
				if color.a>0.:
					target.draw_rect(Rect2(at+Vector2(x,y),Vector2.ONE),color)


# The loot strip is a fixed screen HUD, not a world-space tooltip. Real
# slots retain the integer 2x inventory icon pitch and two-pixel gaps.
# The centered strip leaves bottom-left throwables and ordinary
# right-hand action hints clear. Large piles wrap upward, each row centered.
func loot_preview_geometry(count:int)->Dictionary:
	if count<=0: return {}
	const CELL:=Vector2(74,75)
	const SLOT:=Vector2(72,73)
	const MARGIN:=18.
	const COLUMNS:=12
	var columns:=mini(COLUMNS,count)
	var rows:=ceili(float(count)/float(columns))
	var size:=Vector2(columns,rows)*CELL-(CELL-SLOT)
	var rect:=Rect2(Vector2(roundf((game.VIEW.x*2.-size.x)*.5),game.VIEW.y*2.-MARGIN-size.y),size)
	return {"rect":rect,"columns":columns,"count":count,"cell":CELL,"slot":SLOT}

func loot_preview_cell(layout:Dictionary,index:int)->Rect2:
	var columns:=int(layout.columns)
	var row:=floori(float(index)/float(columns))
	var occupied:=mini(columns,int(layout.count)-row*columns)
	var x:float=layout.rect.position.x+roundf((columns-occupied)*Vector2(layout.cell).x*.5)
	return Rect2(Vector2(x,layout.rect.end.y-layout.slot.y)+Vector2(index%columns,-row)*Vector2(layout.cell),Vector2(layout.slot))


func loot_preview_index(layout:Dictionary,items:Array,mouse:Vector2)->int:
	if layout.is_empty(): return -1
	for i in items.size():
		if loot_preview_cell(layout,i).has_point(mouse): return i
	return -1

func loot_preview_hover(layout:Dictionary,items:Array,mouse:Vector2)->String:
	var i:=loot_preview_index(layout,items,mouse)
	if i<0: return ""
	var id:String=items[i].id
	if loot_sweep_taken.has(id):return ""
	return "Gold" if id=="gold" else str(Gear.item_info(id).get("label",id.capitalize()))

func loot_hover_geometry(name:String,mouse:Vector2)->Rect2:
	var text_width:=ceilf(face.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
	var size:=Vector2(text_width+12.,27.)
	var y:=mouse.y+20.
	if y+size.y>708.: y=mouse.y-size.y-20.
	return Rect2(Vector2(clampf(mouse.x+22.,12.,1268.-size.x),clampf(y,12.,708.-size.y)).round(),size)

func _clear_loot_preview()->void:
	loot_sweep_active=false
	loot_sweep_cancelled=false
	loot_sweep_taken.clear()
	loot_preview_snapshot={}
	loot_preview_items=[]
	loot_preview_progress=0.
	loot_preview_active=false
	loot_preview_layer.modulate.a=0.

func _update_loot_preview(delta:float)->void:
	if game.paused or _cinematic_active() or game.hp<=0 or game.phase in [game.Phase.DEAD,game.Phase.WON]:
		_clear_loot_preview()
		return
	var current:Dictionary={}
	if loot_prompt.has("loot") and loot_prompt.has("loot_at") and not loot_prompt.loot.is_empty():
		current={"loot_at":loot_prompt.loot_at,"loot_id":loot_prompt.get("loot_id",""),"loot":loot_prompt.loot}
	if loot_sweep_active:
		# Hold screen geometry and item identity fixed until release. A new
		# marker can never become part of this gesture.
		if not loot_sweep_cancelled and not current.is_empty() and current.loot_id==loot_preview_snapshot.loot_id and current.loot_at==loot_preview_snapshot.loot_at:
			loot_preview_active=true
			return
		loot_preview_active=false
		loot_sweep_cancelled=true
		return
	# The same pile reflows immediately after a selected stack is removed.
	# Different piles still fade the old snapshot before showing the new
	# one; re-entering the same pile reverses its fade.
	var same_pile:bool=not current.is_empty() and not loot_preview_snapshot.is_empty() and current.loot_id==loot_preview_snapshot.loot_id and current.loot_at==loot_preview_snapshot.loot_at
	if not current.is_empty() and (loot_preview_snapshot.is_empty() or (same_pile and current!=loot_preview_snapshot)):
		loot_art.configure(game.inventory.appearance)
		var items:Array=[]
		for id:String in current.loot:
			if int(current.loot[id])<=0: continue
			var icon:=loot_art.icon(id)
			if icon!=null: items.append({"id":id,"count":int(current.loot[id]),"icon":icon})
		if not items.is_empty():
			loot_preview_snapshot=current.duplicate(true)
			loot_preview_items=items
	loot_preview_active=not loot_preview_snapshot.is_empty() and current==loot_preview_snapshot
	loot_preview_progress=move_toward(loot_preview_progress,1. if loot_preview_active else 0.,delta/LOOT_PREVIEW_FADE_SECONDS)
	loot_preview_layer.modulate.a=smoothstep(0.,1.,loot_preview_progress)
	if not loot_preview_active and loot_preview_progress<=0.:
		_clear_loot_preview()

func _loot_preview_layout()->Dictionary:
	if game.paused or _cinematic_active() or game.hp<=0 or game.phase in [game.Phase.DEAD,game.Phase.WON] or loot_preview_snapshot.is_empty() or loot_preview_progress<=0.:
		return {}
	# Fixed viewport geometry is shared by drawing, hover and picking.
	return loot_preview_geometry(loot_preview_items.size())

# Liang-Barsky slab clipping handles large single motion events and avoids
# sampling the cursor at arbitrary intervals across narrow slot edges.
static func loot_sweep_intersects(cell:Rect2,a:Vector2,b:Vector2)->bool:
	var delta:=b-a
	var lo:=0.
	var hi:=1.
	for axis in 2:
		if absf(delta[axis])<.00001:
			if a[axis]<cell.position[axis] or a[axis]>=cell.end[axis]:return false
			continue
		var t0:float=(cell.position[axis]-a[axis])/delta[axis]
		var t1:float=(cell.end[axis]-a[axis])/delta[axis]
		lo=maxf(lo,minf(t0,t1))
		hi=minf(hi,maxf(t0,t1))
		if hi<lo:return false
	return true

func loot_sweep_begin(mouse:Vector2)->bool:
	var layout:=_loot_preview_layout()
	if loot_preview_index(layout,loot_preview_items,mouse)<0:return false
	# Fading slots absorb the press without ever transferring stale loot.
	loot_sweep_active=loot_preview_active
	loot_sweep_cancelled=false
	loot_sweep_last=mouse
	loot_sweep_taken.clear()
	if loot_sweep_active:loot_sweep_motion(mouse)
	return true

func loot_sweep_motion(mouse:Vector2)->void:
	if not loot_sweep_active or loot_sweep_cancelled:return
	var live:Dictionary=game.interaction_prompt()
	if live.get("loot_id","")!=loot_preview_snapshot.loot_id or live.get("loot_at",Vector2.INF)!=loot_preview_snapshot.loot_at:
		loot_preview_active=false
		loot_sweep_cancelled=true
		loot_sweep_last=mouse
		return
	# If a pile is left during the gesture, subsequent entry doesn't silently
	# restart collecting across the missing path.
	if not loot_preview_active:return
	var layout:=_loot_preview_layout()
	if layout.is_empty():return
	var candidates:Array=[]
	for i in loot_preview_items.size():
		var id:String=loot_preview_items[i].id
		if loot_sweep_taken.has(id) or not live.loot.has(id):continue
		if loot_sweep_intersects(loot_preview_cell(layout,i),loot_sweep_last,mouse):candidates.append(id)
	loot_sweep_last=mouse
	if candidates.is_empty():return
	for id in game.collect_preview_items(loot_preview_snapshot.loot_id,candidates):loot_sweep_taken[id]=true
	loot_prompt=game.interaction_prompt()
	loot_preview_layer.queue_redraw()
	loot_cues.queue_redraw()
	action_hint_layer.queue_redraw()

func loot_sweep_end()->void:
	if not loot_sweep_active:return
	loot_sweep_active=false
	loot_sweep_cancelled=false
	# The old marker may be fading after leaving range. Never redraw
	# already-collected slots on release while its fade completes.
	var reflow:=not loot_sweep_taken.is_empty()
	if reflow:
		loot_preview_items=loot_preview_items.filter(func(item):return not loot_sweep_taken.has(item.id))
	loot_sweep_taken.clear()
	loot_prompt=game.interaction_prompt()
	# A partially accepted stack may have the same count as the original
	# frozen snapshot (e.g. a loose unit was merged before the claim).
	# Rebuild a still-live pile on release even in that equality case;
	# otherwise the retained units become an invisible, unclickable slot.
	if reflow and loot_prompt.get("loot_id","")==loot_preview_snapshot.get("loot_id","") and loot_prompt.get("loot_at",Vector2.INF)==loot_preview_snapshot.get("loot_at",Vector2.INF):
		loot_preview_snapshot["loot"]={}
	_update_loot_preview(0.)
	loot_preview_layer.queue_redraw()
	loot_cues.queue_redraw()

func loot_preview_click(mouse:Vector2)->bool:
	var handled:=loot_sweep_begin(mouse)
	if handled:loot_sweep_end()
	return handled

func _draw_loot_preview()->void:
	var layout:=_loot_preview_layout()
	if layout.is_empty(): return
	var items:=loot_preview_items
	var target:=loot_preview_layer
	for i in items.size():
		var cell:=loot_preview_cell(layout,i)
		var origin:=cell.position
		target.draw_rect(cell,Color("1c1a14"),true)
		target.draw_rect(cell,Color("53452e"),false,1.)
		if loot_sweep_taken.has(items[i].id):continue
		target.draw_texture_rect(items[i].icon,Rect2(origin+Vector2(4,2),Vector2(64,64)),false)
		var quantity:=str(items[i].count)
		var pos:=Menu.slot_quantity_origin(cell,face,quantity)
		Menu.draw_slot_quantity(target,face,pos,quantity)
	# Draw the name only while the pointer lies over an actual live slot.
	# Input is resolved on the floor before it can latch a combat attack.
	var mouse:Vector2=game.pointer
	var hovered:=loot_preview_hover(layout,items,mouse) if game.mouse_in_window and loot_preview_active else ""
	if not hovered.is_empty():
		var label:=loot_hover_geometry(hovered,mouse)
		# Keep the item name above the entire strip, never over another slot.
		label.position.y=maxf(12.,minf(label.position.y,layout.rect.position.y-label.size.y-6.))
		target.draw_rect(label,Color("141310"))
		target.draw_rect(label,Color("53452e"),false,1.)
		Menu.draw_native_text(target,face,label.position+Vector2(6,18),hovered,15,PARCHMENT)

func _barrier(target: Node2D) -> void:
	if guard_alpha<=0. or game.paused or _cinematic_active() or game.phase in [game.Phase.DEAD,game.Phase.WON]:
		return
	var foreground:=0
	for i in game.walls.size():
		if game.has_method("draw_wall_details") or game.player.y<game.walls[i].end.y:
			foreground|=1<<i
	target.material.set_shader_parameter("foreground_walls",foreground)
	var center: Vector2 = _native(game.player_combat_foot()-game.CHEST)
	target.material.set_shader_parameter("behind_knight",game.inventory.shield_type(guard_display_item)!="shield" and game.direction.y<-.195)
	var mask: Texture2D = game.guard_texture(guard_display_item)
	var origin: Vector2 = game.guard_origin(guard_display_item)
	var size := mask.get_size()
	target.draw_set_transform(center,game.direction.angle()-PI*.5)
	if game.has_method("draw_wall_details"):
		target.material.set_shader_parameter("fill",guard_fill)
		target.draw_texture(mask,-origin)
		target.draw_set_transform(Vector2.ZERO)
		return
	target.draw_texture(mask,-origin,Color(.64,.64,.64,.52))
	var extent: float = size.x*guard_fill
	if extent>0.:
		var crop := Rect2((size.x-extent)*.5,0,extent,size.y)
		target.draw_texture_rect_region(mask,Rect2(crop.position-origin,crop.size),crop)
	target.draw_set_transform(Vector2.ZERO)

func _prepare_crest() -> void:
	var icon:=Arms.presentation_icon(game.inventory.appearance.get("crest",""))
	if icon!=crest_source:
		crest_source=icon
		crest_display=HUDArt.crest_display(icon)
		crest_rim=HUDArt.crest_frame(crest_display)
		vitals_layout=HUDArt.vital_layout(crest_display,crest_rim)

func throw_slot(index:int,count:=3)->Rect2:
	return Rect2(Vector2(18.,702.-68.-74.*(count-1-index)),Vector2(68,68))

func _draw_throw_slots()->void:
	var slots:Array[String]=game.throwables.equipped()
	for i in slots.size():
		var id:String=slots[i]
		var cell:=throw_slot(i,slots.size())
		draw_rect(cell,Color("1c1a14"),true)
		draw_rect(cell,Color("b19563") if i==0 else Color("53452e"),false,1.)
		draw_texture_rect(loot_art.icon(id),Rect2(cell.position+Vector2(2,2),Vector2(64,64)),false)
		var quantity:=str(game.inventory.material_count(id))
		Menu.draw_slot_quantity(self,face,Menu.slot_quantity_origin(cell,face,quantity),quantity)

func _draw_crest(legacy:=false) -> void:
	var at:Vector2=HUDArt.crest_origin(crest_display) if legacy else organ_layout().crest.position
	draw_texture(crest_rim,at-Vector2.ONE*HUDArt.CREST_RIM)
	draw_texture(crest_display,at)

func _cinematic_active()->bool:
	return game.has_method("boss_intro_active") and game.boss_intro_active()

func _run_data()->Dictionary:
	return game.flow.run if is_instance_valid(game.flow) and "run" in game.flow else {}

func sanity()->float:
	return OrganArt.fraction(_run_data().get("sanity",local_sanity),1.)

func sinfulness()->float:
	return OrganArt.fraction(_run_data().get("sinfulness",local_sinfulness),0.)

func set_sanity(value:float)->void:
	local_sanity=OrganArt.fraction(value,1.)
	var run:=_run_data()
	if not run.is_empty():run["sanity"]=local_sanity
	queue_redraw()

func set_sinfulness(value:float)->void:
	local_sinfulness=OrganArt.fraction(value,0.)
	var run:=_run_data()
	if not run.is_empty():run["sinfulness"]=local_sinfulness
	queue_redraw()

func real_vitals()->Dictionary:
	return {"health":clampf(float(game.hp)*.01,0.,1.),"stamina":clampf(game.stamina*.01,0.,1.),"sanity":sanity(),"sinfulness":sinfulness()}

func displayed_vitals()->Dictionary:
	return real_vitals() if debug_vitals.is_empty() or game.hp<=0 else debug_vitals

func enable_debug_vitals(enabled:bool)->void:
	debug_vitals=real_vitals() if enabled else {}
	queue_redraw()

func set_debug_vital(key:String,value:float)->void:
	# Presentation-only debug override: no accidental death, save mutation,
	# stamina consumption or changes to the future gameplay stubs.
	if not debug_vitals.is_empty() and debug_vitals.has(key):
		debug_vitals[key]=OrganArt.fraction(value,0.)
		queue_redraw()

func organ_layout()->Dictionary:
	var name:=OrganArt.full_name(_run_data().get("profile",{}))
	var camp:bool=game.has_method("camp_avatar_pose") and bool(game.get("camp_zoom_active"))
	if _identity_geometry.is_empty() or _identity_cache!=name or _identity_camp!=camp:
		_identity_cache=name
		_identity_camp=camp
		_identity_geometry=OrganArt.layout(face,name,camp)
	return _identity_geometry

func status_origin()->Vector2:
	return organ_layout().status

func _update_organ_vitals(dt:float)->void:
	var values:=displayed_vitals()
	var active:bool=game.hp>0 and not game.paused and game.phase not in [game.Phase.DEAD,game.Phase.WON] and not _cinematic_active()
	var effort:=clampf(game.velocity.length()/150.,0.,1.)
	if game.swing>0. or game.dodge>0. or game.throwables.active() or game.mounted_charge_active():effort=maxf(effort,.85)
	elif game.guard:effort=maxf(effort,.32)
	# If paused, the clock and its audio voice both freeze. A dead/zero-
	# Blood preview does not play or move the heart. The shared clock
	# dispatches one existing sound per animated lub-dub, at any HP.
	if organ_clock.advance(dt,values.health,values.stamina,effort,active,game.hp>0 and values.health>0.):
		get_tree().call_group("soundscape","heartbeat",game,values.health,organ_clock.beat_count)
	var next:=OrganArt.hover_index(organ_layout().rings,game.pointer) if active and game.mouse_in_window else -1
	if organ_hover!=next or active:
		organ_hover=next
		queue_redraw()

func _draw_organ_vitals()->void:
	_prepare_crest()
	var layout:=organ_layout()
	var values:=displayed_vitals()
	_draw_crest()
	for i in layout.lines.size():
		Menu.draw_native_text(self,face,layout.name_at+Vector2(0.,OrganArt.NAME_SIZE+i*OrganArt.NAME_LINE),layout.lines[i],OrganArt.NAME_SIZE,PARCHMENT,Color.BLACK)
	OrganArt.draw_reticle(self,layout.rings[0],0,values.health,organ_clock.heart_frame(),values.sinfulness)
	OrganArt.draw_reticle(self,layout.rings[1],1,values.stamina,organ_clock.lungs_frame(),0.)
	OrganArt.draw_reticle(self,layout.rings[2],2,values.sanity,0,values.sanity)
	StatusIcons.draw(self,status_origin(),StatusIcons.actor_active(game))
	if organ_hover>=0 and not game.paused and not _cinematic_active():
		var caption:String=OrganArt.LABELS[organ_hover]
		var width:=ceilf(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+16.
		var box:Rect2=layout.rings[organ_hover]
		var tip:=Rect2(Vector2(minf(1254.-width,box.end.x+10.),box.get_center().y-14.),Vector2(width,28.))
		if tip.intersects(box):tip.position.x=box.position.x-width-10.
		draw_rect(tip,Color("141310"))
		draw_rect(tip,Color("53452e"),false,1.)
		Menu.draw_native_text(self,face,tip.position+Vector2(8.,20.),caption,18,PARCHMENT)

func _draw_legacy_vitals()->void:
	_prepare_crest()
	HUDArt.draw_meter(self,vitals_layout.health.at,HUDArt.HEALTH_SIZE,game.hp,HUDArt.HEALTH_TINT,vitals_layout.health.hidden)
	HUDArt.draw_meter(self,vitals_layout.stamina.at,HUDArt.STAMINA_SIZE,game.stamina,HUDArt.STAMINA_TINT,vitals_layout.stamina.hidden)
	_draw_crest(true)
	var status_at:Vector2=vitals_layout.health.at+Vector2(HUDArt.HEALTH_SIZE.x*HUDArt.PITCH+8.,0.)
	StatusIcons.draw(self,status_at,StatusIcons.actor_active(game))

func location_title() -> String:
	# The regional title remains part of the encounter plan; it is
	# not duplicated on the actual combat HUD beside the campaign clock.
	if game.is_wilderness():return ""
	if game.has_method("floor_title"):return String(game.floor_title())
	return "Exploration" if game.exploration else "Level %d" % (game.wave+1)

# Expedition owns the calendar and floor label together, independent of
# the chosen combat HUD style. Standalone arena/test titles stay intact.
func uses_dungeon_clock()->bool:
	return game.has_method("floor_title") and not game.is_wilderness() and is_instance_valid(game.flow) and "floor_hud" in game.flow

func _draw() -> void:
	var expedition: bool = game.has_method("floor_title")
	var title := "" if uses_dungeon_clock() else location_title()
	if game.arena_style!="Default":
		style_hud.draw(self,game,title,LEGACY_VITALS_VISIBLE)
		return
	if LEGACY_VITALS_VISIBLE:_draw_legacy_vitals()
	else:_draw_organ_vitals()
	_draw_throw_slots()
	if game.god_mode():
		_words("God mode",Vector2(1148,142 if game.is_wilderness() or uses_dungeon_clock() else 91),16,GOLD)
	if not title.is_empty():_words(title,Vector2(640,36),17)
	for i in (0 if expedition else 3):
		_diamond(Vector2(616+24*i,63),6,GOLD)
		_diamond(Vector2(616+24*i,63),4,PARCHMENT if i<=game.wave else DARK)
	if game.death_reveal_active():return
	if game.phase in [game.Phase.DEAD,game.Phase.WON]:
		draw_rect(Rect2(0,0,1280,720),Color(0.015,0.017,0.016,0.72))
		if not game.paused:
			_seal(Vector2(640,256))
			_words("Game over" if game.hp<=0 else "Victory",Vector2(640,355),50)
			var escape_label := "Pause" if game.flow else "Quit"
			if not expedition:
				_words(game.Bindings.hint("restart")+"   Restart       Esc   " + escape_label,Vector2(640,418),21,GOLD)
		return
	if game.paused:
		return
	if game.exploration and not expedition:
		_words("T    Return to combat       ·       F2    Toggle CRT",Vector2(640,670),20)
	elif game.phase==game.Phase.REST:
		_words("Level complete",Vector2(640,127),28)
	elif not expedition and (game.phase==game.Phase.READY or (game.wave==0 and game.phase_time<4)):
		_words("WASD   Move   ·   LMB   Fire   ·   RMB   Block   ·   Space   Jump   ·   T   Explore   ·   Esc   Pause" if game.inventory.weapon_item()=="rocket" else "WASD   Move   ·   Hold LMB   Slash   ·   Double-click   Stab   ·   RMB   Block   ·   Space   Jump   ·   T   Explore   ·   Esc   Pause",Vector2(640,670),20)
