extends Control
# A native 40x40-pixel miniature celestial globe. The 2-logical-pixel
# texel matches item icons and pointer art, not the changing map zoom.
const Calendar=preload("res://expedition/run_calendar.gd")
const MenuTheme=preload("res://menu_theme.gd")
const NATIVE:=40
const CENTER:=Vector2(19.5,19.5)
const RADIUS:=15.9
const BODY_NIGHT:=[Color("101b2c"),Color("17283a"),Color("213448"),Color("2b3d51"),Color("394e62")]
const BODY_DAY:=[Color("6d4a25"),Color("906530"),Color("b38642"),Color("cea353"),Color("ddbb74")]
const BODY_DUSK:=[Color("4b2a25"),Color("6a3827"),Color("8d4a2d"),Color("ac6437"),Color("c7844b")]
const MOON:=[Color("96968b"),Color("bdb7a1"),Color("d6cfb2")]
const BAYER:=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
var page:ImageTexture
var previous_solar:=-1
var previous_lunar:=-1
var hover_phase:=""
var tip_style:StyleBoxFlat

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	tip_style=MenuTheme.button(MenuTheme.WELL,MenuTheme.EDGE)

func set_minutes(minutes:float)->void:
	var solar:=roundi(Calendar.solar_minute(minutes)*.5)
	var lunar:=roundi(Calendar.lunar_phase(minutes)*512.)
	if solar==previous_solar and lunar==previous_lunar:return
	previous_solar=solar
	previous_lunar=lunar
	var image:=render_native(float(solar)*2.,float(lunar)/512.)
	if page==null:page=ImageTexture.create_from_image(image)
	else:page.update(image)
	queue_redraw()

func _process(_delta:float)->void:
	# The custom pointer drives hover without catching map clicks or focus.
	var pointer:=get_tree().root.get_node_or_null("GamePointer")
	var at:=get_local_mouse_position()
	if is_instance_valid(pointer):at=get_global_transform_with_canvas().affine_inverse()*pointer.pointer_position
	var next:=""
	if is_visible_in_tree() and previous_solar>=0 and moon_at(float(previous_solar)*2.,at):
		next=phase_label(float(previous_lunar)/512.)
	if next!=hover_phase:
		hover_phase=next
		queue_redraw()

func _draw()->void:
	if page!=null:draw_texture_rect(page,Rect2(Vector2.ZERO,Vector2.ONE*NATIVE*2.),false)
	if not hover_phase.is_empty():
		var width:=MenuTheme.FONT.get_string_size(hover_phase,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+16.
		var box:=Rect2(Vector2(NATIVE*2.-width,84.),Vector2(width,28.))
		draw_style_box(tip_style,box)
		draw_string(MenuTheme.FONT,box.position+Vector2(8.,20.),hover_phase,HORIZONTAL_ALIGNMENT_LEFT,-1,18,MenuTheme.INK)

static func phase_label(lunar:float)->String:
	return ["New moon","Waxing crescent","First quarter","Waxing gibbous","Full moon","Waning gibbous","Last quarter","Waning crescent"][posmod(roundi(fposmod(lunar,1.)*8.),8)]

static func _sun(solar:float)->Vector3:
	var angle:float=(solar-720.)/1440.*TAU
	return Vector3(-sin(angle),0.,cos(angle))

static func _moon_geometry(sun:Vector3)->Vector3:
	var night_width:=RADIUS*(1.-sun.z)
	return Vector3(-signf(sun.x)*(RADIUS-night_width*.5),-2.5,minf(4.7,night_width*.34))

static func moon_at(solar:float,local:Vector2)->bool:
	# Hit the exact rendered native lunar disk (including dark new moon),
	# not the illuminated face, the bezel, or an invisible midday moon.
	if not Rect2(Vector2.ZERO,Vector2.ONE*NATIVE*2.).has_point(local):return false
	var sun:=_sun(solar)
	var moon:=_moon_geometry(sun)
	var p:Vector2=(local*.5).floor()-CENTER
	if p.length()>RADIUS or moon.z<1.8:return false
	var xy:=p/RADIUS
	var depth:=sqrt(maxf(0.,1.-xy.length_squared()))
	return Vector3(xy.x,xy.y,depth).dot(sun)<-.10 and ((p-Vector2(moon.x,moon.y))/maxf(1.,moon.z)).length_squared()<=1.


static func _threshold(x:int,y:int)->float:
	return (float(BAYER[(x&3)+((y&3)*4)])+.5)/16.

static func _ink(ramp:Array,value:float,threshold:float)->Color:
	var index:=clampf(value,0.,.9999)*float(ramp.size()-1)
	return ramp[mini(ramp.size()-1,floori(index)+(1 if fposmod(index,1.)>threshold else 0))]

# Orthographic projection of a turning hemisphere. A curved terminator
# reveals more or less of the dark face, not a flat pie chart. The
# terminator also picks up a rusty sunset rim, cool dawn on the reverse.
static func render_native(solar:float,lunar:float)->Image:
	var image:=Image.create(NATIVE,NATIVE,false,Image.FORMAT_RGBA8)
	var sun:=_sun(solar)
	var evening:=solar>=720.
	# Fit the lunar disk inside the projected visible night segment.
	# Near midday the segment collapses; naturally foreshorten the small
	# glyph and stop drawing it when there is no legible room.
	var moon:=_moon_geometry(sun)
	var moon_center:=Vector2(moon.x,moon.y)
	var moon_radius:=moon.z
	var moon_light:=Vector2(sin(lunar*TAU),-cos(lunar*TAU))
	for y in NATIVE:
		for x in NATIVE:
			var p:=Vector2(x,y)-CENTER
			var radius:=p.length()
			if radius>19.2:continue
			var t:=_threshold(x,y)
			# Narrow ornamental brass bezel, dark inset and four studs.
			if radius>RADIUS:
				var upper:=(-p.x-p.y)/27.
				var metal:=Color("342b20")
				if radius>=18.15:metal=Color("645236") if upper>-.1 else Color("42372b")
				elif radius>=17.25:metal=Color("b29a62") if upper>.14 else Color("816b46")
				elif radius>=16.45:metal=Color("675033") if upper>.1 else Color("473828")
				if radius>17.15 and radius<19.1 and (absf(p.x)<1.1 or absf(p.y)<1.1):metal=Color("d6b77c") if upper>=0. else Color("9b7a4c")
				image.set_pixel(x,y,metal)
				continue
			var xy:=p/RADIUS
			var depth:=sqrt(maxf(0.,1.-xy.length_squared()))
			var surface:=Vector3(xy.x,xy.y,depth)
			var incidence:=surface.dot(sun)
			var illumination:=clampf(.23+depth*.5-xy.y*.16-xy.x*.13,.08,.99)
			var shade:Color
			if incidence<-.12:
				shade=_ink(BODY_NIGHT,illumination,t)
				# Sparse, fixed manuscript stars attached to the night
				# face; limit them to deep dark pigment, no floating specks.
				if incidence<-.30 and ((x*37+y*61+x*y*3)%97==1):shade=Color("74746d")
			elif incidence<.22:
				var transition:=smoothstep(-.12,.22,incidence)
				if evening:
					shade=_ink(BODY_DUSK,illumination*.9,t) if transition>t else _ink(BODY_NIGHT,illumination,t)
				else:
					shade=_ink(BODY_DAY,illumination*.68,t) if transition>t else _ink(BODY_NIGHT,illumination,t)
			else:
				shade=_ink(BODY_DAY,illumination,t)
				if evening and incidence<.42 and t>.45:shade=_ink(BODY_DUSK,illumination,t)
			# A rotating lunar disk lies wholly on the visible night face.
			# Its lit crescent grows on the right, and shrinks on the left.
			# The new moon remains a subdued disk, not a false full moon.
			var m:Vector2=(p-moon_center)/maxf(1.,moon_radius)
			if moon_radius>=1.8 and incidence<-.10 and m.length_squared()<=1.:
				var mz:=sqrt(maxf(0.,1.-m.length_squared()))
				var lunar_incidence:=Vector2(m.x,mz).dot(moon_light)
				var lunar_shade:=clampf(.55-m.y*.20-m.x*.10,.0,1.)
				if lunar_incidence>0.:
					shade=_ink(MOON,lunar_shade,t)
					if (x*11+y*7+x*y)%17==0:shade=shade.darkened(.16)
				else:
					shade=Color("202b35") if m.length()<.86 else Color("546070")
			image.set_pixel(x,y,shade)
	return image
