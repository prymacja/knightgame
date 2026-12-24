extends Button
## Clickable native idle atlas turntable; no re-rendering, no variable
## per-frame scaling. The registered ground pivot stays fixed as it turns.
const SPRITE_SCALE:=2.
const TURN_SECONDS:=8.
const IDLE_FPS:=9.
const Kind=preload("res://enemy_kind.gd")
const SHEETS:={
	"penitent": [preload("res://art/penitent_turn.png"),preload("res://art/penitent_turn.tres"),"Leaping Demon"],
	"cantor": [preload("res://art/cantor_turn.png"),preload("res://art/cantor_turn.tres"),"Sorcerer Demon"],
	"dragon": [preload("res://art/amphisbaena.png"),preload("res://art/amphisbaena.tres"),"Amphisbaena"],
	"drake": [preload("res://art/drake_turn.png"),preload("res://art/drake_turn.tres"),"Drake"],
	"small_demon": [preload("res://art/small_demon_turn.png"),preload("res://art/small_demon_turn.tres"),"Small Demon"],
	"skeleton": [preload("res://art/skeleton_turn.png"),preload("res://art/skeleton_turn.tres"),"Skeleton Warrior"],
	"bandit": [preload("res://art/bandit_idle_preview.res"),preload("res://art/bandit_idle_preview.tres"),"Bandit"]}
var sprite_id: String
var heading:=0
var idle_frame:=0
var ground_y:=148.
var elapsed:=0.
var sides:=8
var clip:Vector2i
var cells:Array[Rect2i]
var pivots:PackedVector2Array
var atlas_texture:=AtlasTexture.new()
var preview:=TextureRect.new()

static func ids()->Array:return Kind.spawn_ids()

func configure(id:String)->void:
	sprite_id=id
	var sheet:Array=SHEETS.get(id,[])
	if sheet.is_empty():
		# New bestiary thumbnails are small authored native Idle banks,
		# not entire gameplay texture loads during launcher startup.
		var path:="res://art/%s_turn"%id
		var preview_path:=path+"_preview.res"
		if ResourceLoader.exists(preview_path):
			var native:Resource=load(preview_path)
			sheet=[native.get_meta("texture"),native,Kind.label(id)]
		else:
			sheet=[load(path+".png"),load(path+".tres"),Kind.label(id)]
	var atlas:Resource=sheet[1]
	sides=int(atlas.get_meta("directions",16))
	clip=atlas.get_meta("clips")["Idle"]
	cells.assign(atlas.get_meta("cells"))
	pivots=atlas.get_meta("anchors")
	atlas_texture.atlas=sheet[0]
	tooltip_text=sheet[2]
	ground_y=128. if id in ["penitent","cantor","dragon","bandit"] else 148.
	custom_minimum_size=Vector2(192,168 if ground_y==128. else 216)
	if Kind.new_creature(id):
		var above:=0.
		var below:=0.
		var side:=0.
		for k in range(clip.x*sides,(clip.x+clip.y)*sides):
			above=maxf(above,pivots[k].y)
			below=maxf(below,float(cells[k].size.y)-pivots[k].y)
			side=maxf(side,maxf(pivots[k].x,float(cells[k].size.x)-pivots[k].x))
		ground_y=maxf(128.,above*SPRITE_SCALE+8.)
		custom_minimum_size=Vector2(maxf(192.,side*SPRITE_SCALE*2.+8.),maxf(168.,ground_y+below*SPRITE_SCALE+8.))
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview.texture=atlas_texture
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_SCALE
	preview.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	resized.connect(_show_frame)
	_show_frame()

func _process(delta:float)->void:
	if not is_visible_in_tree() or sprite_id.is_empty(): return
	elapsed=fposmod(elapsed+delta,TURN_SECONDS*float(clip.y))
	var next_heading:=int(floorf(elapsed*float(sides)/TURN_SECONDS))%sides
	var next_frame:=int(floorf(elapsed*IDLE_FPS))%clip.y
	if next_heading==heading and next_frame==idle_frame:return
	heading=next_heading
	idle_frame=next_frame
	_show_frame()

func _show_frame()->void:
	var index:=(clip.x+idle_frame)*sides+heading
	var cell:=cells[index]
	atlas_texture.region=Rect2(cell)
	preview.size=Vector2(cell.size)*SPRITE_SCALE
	preview.position=Vector2(floorf(size.x*.5),ground_y)-pivots[index]*SPRITE_SCALE
