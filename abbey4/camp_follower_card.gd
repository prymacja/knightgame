extends Button
## Reusable native-pitch camp portrait card. It may be a display-only card
## (Skills/Affinity) or the real clickable target button in Heal.
const MenuTheme=preload("res://menu_theme.gd")

class AffinityMeter extends Control:
	const RED:=Color("b04a43")
	const YELLOW:=Color("d8b94f")
	const GREEN:=Color("5b985f")
	const INK:=Color("302c23")
	const DOT:=Color("e0d1a2")
	var value:=.5
	func track_rect()->Rect2:
		# All marks live on the same logical two-pixel native UI grid.
		var width:=floorf((size.x-8.)/8.)*8.
		return Rect2(Vector2(roundf((size.x-width)*.5),12.),Vector2(width,8.))
	func position_at(fraction:float)->Vector2:
		var track:=track_rect()
		return Vector2(track.position.x+track.size.x*clampf(fraction,0.,1.),track.get_center().y)
	func _draw()->void:
		var track:=track_rect()
		if track.size.x<=0.:return
		draw_rect(track.grow(2.),INK)
		for x in range(0,int(track.size.x),2):
			var t:=float(x)/maxf(2.,track.size.x-2.)
			var c:=RED.lerp(YELLOW,t*2.) if t<=.5 else YELLOW.lerp(GREEN,(t-.5)*2.)
			draw_rect(Rect2(track.position+Vector2(x,0),Vector2(2,track.size.y)),c)
		for i in 5:
			var at:=position_at(i*.25)
			draw_rect(Rect2(at-Vector2(3,3),Vector2(6,6)),INK)
			draw_rect(Rect2(at-Vector2(2,2),Vector2(4,4)),DOT)
		# Upside-down native-pixel triangle, with the point exactly on
		# the chosen affinity tick; it does not change the underlying ramp.
		var marker:=position_at(value).x
		for row in 4:
			var width:=float(4-row)*2.
			draw_rect(Rect2(Vector2(marker-width*.5,2.+row*2.),Vector2(width,2.)),DOT)
	func _ready()->void:
		custom_minimum_size=Vector2(100,24)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

var portrait:TextureRect
var caption:Label
var meter:AffinityMeter
var record_id:=""
var fully_healthy:=false
var requested_width:=132.

func build(id:String,title:String,sprite:Texture2D,width:=132.,affinity:=-1.,selectable:=false)->void:
	record_id=id
	text=""
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=Control.MOUSE_FILTER_STOP if selectable else Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_ALL if selectable else Control.FOCUS_NONE
	if not selectable:
		for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
			add_theme_stylebox_override(state,MenuTheme.button(Color("222320"),Color("786646")))
	var content:=VBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",2)
	add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
	var image_box:=CenterContainer.new()
	image_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Keep every sprite at its actual fine-pixel pitch, never stretch a
	# smaller follower or rescale weapons. Allow a taller sprite to fit.
	var portrait_height:=maxf(86.,sprite.get_height() if sprite!=null else 0.)
	image_box.custom_minimum_size=Vector2(0,portrait_height)
	image_box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(image_box)
	portrait=TextureRect.new()
	portrait.texture=sprite
	portrait.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP
	portrait.custom_minimum_size=sprite.get_size() if sprite!=null else Vector2.ZERO
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image_box.add_child(portrait)
	caption=Label.new()
	caption.text=title
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size",14)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)
	requested_width=maxf(width,portrait.custom_minimum_size.x+12.)
	# Actual wrapped cognomens can occupy four lines at this native font
	# size. Measure the complete caption rather than clipping the name or
	# pushing the affinity meter invisibly below the card.
	var font:=caption.get_theme_font("font")
	var measured:=font.get_multiline_string_size(title,HORIZONTAL_ALIGNMENT_CENTER,requested_width-12.,14)
	var lines:=maxf(1.,ceilf(measured.y/maxf(1.,font.get_height(14))))
	var caption_height:=maxf(42.,ceilf(measured.y+4.*lines))
	caption.custom_minimum_size=Vector2(0,caption_height)
	if affinity>=0.:
		meter=AffinityMeter.new()
		meter.name="AffinityMeter"
		meter.value=clampf(affinity,0.,1.)
		content.add_child(meter)
	var height:=portrait_height+caption_height+2.+12.+(26. if meter!=null else 0.)
	custom_minimum_size=Vector2(requested_width,height)
