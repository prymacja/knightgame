extends Control

const MenuTheme=preload("res://menu_theme.gd")

signal finished(data: Dictionary,error: String)
const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Composer=preload("res://arms_composer.gd")
const Pixel=preload("res://arms_pixel_art.gd")
const Pixels=preload("res://arms_pixel_catalog.gd")
const EQUIPMENT_PREVIEW_SIZE:=Vector2i(168,96)
const EQUIPMENT_HEADINGS:=[6,2,4] # back cape, front surcoat, broad shield face
const HUMAN_FEET_Y:=44
const HORSE_TOP:=54
const GALLERY_FRAME_INSET:=14
const SLOTS:=["field","pattern","charge","outline","third"]
const HIDDEN_SWATCH:="Bronze" # Keep the catalog index stable for saved arts and existing templates.
const PALETTES:=[["Traditional",0,2,4],["Royal",3,0,5],["Forest",4,5,0],["Imperial",6,0,5],["Crimson",2,5,0]]
var catalog:Dictionary=Pixels.catalog()
var draft:Dictionary
var payload:Dictionary
var preview:=TextureRect.new()
var knight:=TextureRect.new()
var notice:=Label.new()
var tabs:=TabContainer.new()
var lists:={}
var searches:={}
var visible_rows:={}
var flips:={}
var pickers:={}
var color_rows:={}
var charge_rows:Array=[]
var pixel_mode:=false
var display_image:Image
static var pixel_atlas:ImageTexture
var atlas_texture:ImageTexture=Pixels.gallery()
var closing:=false
var dirty:=false

func button(parent:Control,title:String,action:Callable) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=44
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func dice(parent:Control,caption:String,action:Callable) -> Button:
	var die:=Button.new()
	die.tooltip_text=caption
	die.accessibility_name=caption
	die.custom_minimum_size=Vector2(45,40)
	die.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var art:=Image.create_empty(24,24,false,Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			if x in [0,11] and y in [0,11]: continue
			var c:=Color("b89764") if x in [0,11] or y in [0,11] else Color("332820")
			if (x in [2,3,8,9] and y in [2,3,8,9]) or (x in [5,6] and y in [5,6]): c=Color("f1d29a")
			art.fill_rect(Rect2i(x*2,y*2,2,2),c)
	die.icon=ImageTexture.create_from_image(art)
	die.texture_filter=TEXTURE_FILTER_NEAREST
	die.pressed.connect(action)
	parent.add_child(die)
	return die

func open(project:Dictionary,roll:bool,original:Dictionary={}) -> void:
	theme=MenuTheme.make(19)
	MenuTheme.attach(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	draft=project.duplicate(true)
	draft.merge({"pattern":"plain","charge":"coverage-lion-2","colors":{}})
	draft.colors.merge({"field":"#913b31","pattern":"#dbad5e","charge":"#e2d5ad","outline":"#251f1b","third":"#28642f"})
	var shade:=ColorRect.new()
	shade.color=Color("10100f")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var columns:=HBoxContainer.new()
	add_child(columns)
	columns.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	columns.offset_left=68
	columns.offset_top=51
	columns.offset_right=-68
	columns.offset_bottom=-51
	columns.add_theme_constant_override("separation",24)
	columns.add_child(tabs)
	tabs.size_flags_horizontal=SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel",get_theme_stylebox("panel","PanelContainer"))
	for state in ["selected","unselected","hovered"]:
		var style:=MenuTheme.pointed_compact(MenuTheme.SELECTED if state=="selected" else (MenuTheme.HOVER if state=="hovered" else MenuTheme.BUTTON),MenuTheme.EDGE if state=="unselected" else MenuTheme.GOLD)
		style.content_margin_left=26
		style.content_margin_right=26
		style.content_margin_top=8
		style.content_margin_bottom=8
		tabs.add_theme_stylebox_override("tab_"+state,style)
		tabs.add_theme_color_override("font_"+state+"_color",Color("ebc98e") if state=="selected" else Color("c4b397"))
	tabs.add_theme_constant_override("h_separation",15)
	tabs.add_theme_font_size_override("font_size",23)
	charge_rows=catalog.charges.filter(func(a):return a.get("selectable",true))
	_gallery("pattern",catalog.patterns)
	_gallery("charge",charge_rows)
	_colors()
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.x=406
	columns.add_child(panel)
	var side:=VBoxContainer.new()
	var inset:=MarginContainer.new()
	panel.add_child(inset)
	for edge in ["top","bottom","left","right"]: inset.add_theme_constant_override("margin_"+edge,19)
	inset.add_child(side)
	side.alignment=BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation",7)
	for art in [preview,knight]:
		side.add_child(art)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter=TEXTURE_FILTER_NEAREST
	preview.custom_minimum_size.y=218
	knight.custom_minimum_size=Vector2(EQUIPMENT_PREVIEW_SIZE*2)
	# The assembled preview already has exactly two logical pixels per
	# authored world texel. Keep it centered without a second scale pass.
	knight.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	side.add_child(notice)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size",16)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	side.add_child(actions)
	button(actions,"Cancel",close)
	dice(actions,"Roll arms",randomize_arms)
	var use:=button(side,"Use these arms",apply)
	use.add_theme_stylebox_override("normal",get_theme_stylebox("pressed","Button"))
	use.add_theme_stylebox_override("hover",MenuTheme.pointed_button(Color("51442e"),MenuTheme.GOLD))
	use.add_theme_color_override("font_color",Color("ebc98e"))
	use.add_theme_font_size_override("font_size",23)
	use.custom_minimum_size.y=50
	if roll: randomize_arms()
	elif not original.is_empty() and not (draft.get("pixelArtVersion",0)==1 and draft.get("fieldEdgeVersion",0)<1):
		payload=original.duplicate(true)
		_show()
	else: _compose()
	lists.pattern.grab_focus()

func _used_art(design:Dictionary, ids:Array) -> void:
	var field:Dictionary=design.get("field",{})
	if field.get("kind","")=="semy" and field.has("charge"): ids.append(field.charge)
	for part in field.get("parts",[]): _used_art(part,ids)
	for layer in design.get("layers",[]):
		if layer.get("type","")=="charges": ids.append(layer.get("art",""))
		elif layer.get("type","")=="escutcheon": _used_art(layer.design,ids)

func _credits() -> void:
	var ids: Array=[]
	var composition=draft.get("advanced",null)
	if composition is Dictionary and not composition.is_empty(): _used_art(composition,ids)
	elif not str(draft.get("charge","")).is_empty(): ids.append(draft.charge)
	var lines:=PackedStringArray()
	var seen:={}
	for id in ids:
		if seen.has(id): continue
		seen[id]=true
		var i:=_find(catalog.charges,str(id))
		if i<0: continue
		var art:Dictionary=catalog.charges[i]
		var mark:=" · AI generated" if art.get("aiGenerated",false) else (" · AI-assisted" if art.get("aiAssisted",false) else "")
		lines.append(str(art.name)+mark+"\n"+str(art.get("attribution",""))+"\n"+
			str(art.get("license",""))+"\n"+str(art.get("page","")))
	var dialog:=AcceptDialog.new()
	dialog.title="Artwork credits"
	dialog.dialog_text="\n\n".join(lines) if not lines.is_empty() else "This design has no charge artwork."
	dialog.min_size=Vector2i(640,240)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _set_preview(image:Image) -> void:
	display_image=image
	_update_preview()

func _update_preview() -> void:
	if display_image==null: return
	var image:=display_image.duplicate() as Image
	if pixel_mode: image.resize(48,48,Image.INTERPOLATE_NEAREST)
	preview.texture=ImageTexture.create_from_image(image)
	preview.texture_filter=TEXTURE_FILTER_NEAREST

func _set_pixel_mode(enabled:bool) -> void:
	pixel_mode=enabled
	if enabled and pixel_atlas==null: pixel_atlas=Pixels.gallery(true)
	for slot in lists:
		var list:ItemList=lists[slot]
		list.texture_filter=TEXTURE_FILTER_NEAREST
		for i in list.item_count:
			var texture:=list.get_item_icon(i) as AtlasTexture
			if texture==null: continue
			var index:=int(texture.region.position.y/texture.region.size.y)*16+int(texture.region.position.x/texture.region.size.x)
			texture.atlas=pixel_atlas if enabled else atlas_texture
			texture.region=Rect2i(Vector2i(index%16,int(index/16))*32,Vector2i(32,32)) if enabled else _rect(index)
	_update_preview()

func _page(title:String) -> VBoxContainer:
	var padding:=MarginContainer.new()
	padding.name=title
	tabs.add_child(padding)
	for edge in ["top","bottom","left","right"]: padding.add_theme_constant_override("margin_"+edge,12)
	var page:=VBoxContainer.new()
	page.add_theme_constant_override("separation",12)
	padding.add_child(page)
	return page

func _caption(title:String) -> String:
	# ItemList wraps on individual characters. Split long labels on spaces.
	if title.length()<16: return title
	var mid:=-1
	for i in title.length():
		if title[i]==" " and absf(i-title.length()*.5)<absf(mid-title.length()*.5):
			mid=i
	if mid<0: return title
	return title.left(mid)+"\n"+title.substr(mid+1)

func _gallery(slot:String,rows:Array) -> void:
	var page:=_page(slot.capitalize())
	var search:=LineEdit.new()
	search.placeholder_text="Search "+slot+"s"
	search.clear_button_enabled=true
	searches[slot]=search
	page.add_child(search)
	# ItemList clips to its entire Control, including its own panel style.
	# Put the ornamental window on a parent: scrolling art, selection and
	# scrollbar are now clipped to the clear interior, never the gilded rim.
	var frame:=PanelContainer.new()
	var frame_style:=get_theme_stylebox("panel","PanelContainer").duplicate() as StyleBox
	frame_style.set_content_margin_all(GALLERY_FRAME_INSET)
	frame.add_theme_stylebox_override("panel",frame_style)
	frame.size_flags_vertical=SIZE_EXPAND_FILL
	page.add_child(frame)
	var list:=ItemList.new()
	lists[slot]=list
	frame.add_child(list)
	list.clip_contents=true
	list.size_flags_vertical=SIZE_EXPAND_FILL
	list.allow_search=false
	list.texture_filter=TEXTURE_FILTER_NEAREST
	list.max_columns=4 if slot=="charge" else 5
	list.max_text_lines=2 if slot=="charge" else 1
	list.fixed_column_width=146 if slot=="charge" else 116
	list.add_theme_constant_override("h_separation",12)
	list.add_theme_constant_override("v_separation",13)
	list.add_theme_constant_override("icon_margin",7)
	list.fixed_icon_size=Vector2i(80,80)
	list.icon_mode=ItemList.ICON_MODE_TOP
	list.add_theme_font_size_override("font_size",17)
	list.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	list.add_theme_stylebox_override("selected",MenuTheme.pointed_compact(MenuTheme.SELECTED,MenuTheme.GOLD))
	list.add_theme_stylebox_override("selected_focus",MenuTheme.pointed_compact(MenuTheme.SELECTED,MenuTheme.GOLD))
	list.add_theme_color_override("font_color",Color("d4c6ac"))
	list.item_selected.connect(func(i:int):
		if slot=="charge": i-=1
		if i>=0:
			var selected:Dictionary=visible_rows[slot][i]
			draft[slot]=selected.id
			if slot=="pattern" and selected.has("colors"):
				draft.colors.field=selected.colors[0]
				draft.colors.pattern=selected.colors[1]
		else: draft[slot]=""
		_edit())
	search.text_changed.connect(func(_value:String):_populate_gallery(slot,rows))
	_populate_gallery(slot,rows)
	var key:="flip"+slot.capitalize()
	flips[key]=button(page,"Mirror "+slot,func():
		draft[key]=not draft.get(key,false)
		_edit())
	flips[key].toggle_mode=true

func _populate_gallery(slot:String,rows:Array) -> void:
	var list:ItemList=lists[slot]
	list.clear()
	visible_rows[slot]=[]
	var query:=str(searches[slot].text).strip_edges().to_lower()
	if slot=="charge": list.add_item("None")
	for row in rows:
		if not query.is_empty() and not (str(row.name)+" "+str(row.id)+" "+str(row.get("keywords",""))).to_lower().contains(query): continue
		visible_rows[slot].append(row)
		var texture:=AtlasTexture.new()
		texture.atlas=pixel_atlas if pixel_mode and pixel_atlas!=null else atlas_texture
		var index:=int(row.index)
		texture.region=Rect2i(Vector2i(index%16,int(index/16))*32,Vector2i(32,32)) if pixel_mode and pixel_atlas!=null else _rect(index)
		var mark:=" · AI generated" if row.get("aiGenerated",false) else (" · AI edit" if row.get("aiAssisted",false) else "")
		if _noncommercial(row): mark+=" · NC"
		var i:=list.add_item(_caption(row.name)+mark if slot=="charge" else row.name,texture)
		list.set_item_tooltip(i,str(row.name)+mark)
	_sync_list(slot)

func _sync_list(slot:String) -> void:
	var list:ItemList=lists[slot]
	var current:=str(draft.get(slot,""))
	if slot=="charge":
		var i:=_find(catalog.charges,current)
		if i>=0: current=str(catalog.charges[i].get("canonicalId",current))
	var rows:Array=visible_rows.get(slot,[])
	var target:=-1
	if slot=="charge" and current.is_empty(): target=0
	for i in rows.size():
		if rows[i].id==current:
			target=i+int(slot=="charge")
			break
	if target<0 or target>=list.item_count:
		list.deselect_all()
	elif not list.is_selected(target):
		list.select(target)
		list.ensure_current_is_visible()

func _colors() -> void:
	var page:=_page("Colors")
	for slot in SLOTS:
		var row:=HBoxContainer.new()
		color_rows[slot]=row
		page.add_child(row)
		var label:=Label.new()
		label.text="Charge ink" if slot=="outline" else slot.capitalize()
		label.custom_minimum_size.x=124
		row.add_theme_constant_override("separation",7)
		row.add_child(label)
		var picker:=preload("res://pointed_color_picker.gd").new()
		row.add_child(picker)
		picker.edit_alpha=false
		if slot=="outline": picker.tooltip_text="Changes only the charge linework, never the field or shield rim."
		picker.custom_minimum_size=Vector2(70,46)
		pickers[slot]=picker
		picker.color_changed.connect(func(c:Color):
			draft.colors[slot]="#"+c.to_html(false)
			_edit())
		for tone in catalog.colors:
			if str(tone[0])==HIDDEN_SWATCH:continue
			var swatch:=button(row,"",func():
				draft.colors[slot]=tone[1]
				_edit())
			swatch.tooltip_text=tone[0]
			for state in ["normal","hover","pressed"]:
				var dye:=Color(tone[1])
				var box:=MenuTheme.pointed_compact(dye,dye.darkened(.25) if state=="normal" else Color("ddc28f"))
				box.set_content_margin_all(0.)
				swatch.add_theme_stylebox_override(state,box)
	for palette in PALETTES:
		var b:=button(page,palette[0],func():
			for i in 3: draft.colors[SLOTS[i]]=catalog.colors[palette[i+1]][1]
			_edit())
		var dyes:Array[Color]=[]
		for i in 3:dyes.append(Color(catalog.colors[palette[i+1]][1]))
		b.icon=ImageTexture.create_from_image(palette_chips(dyes))

static func palette_chips(dyes:Array[Color])->Image:
	# Three separately tapered native chips with a 2-logical-pixel gap.
	# Author the short silhouette directly at the established pixel pitch.
	var strip:=Image.create_empty(108,20,false,Image.FORMAT_RGBA8)
	for i in mini(dyes.size(),3):
		var dye:=dyes[i]
		var rim:=dye.darkened(.25)
		for y in 10:
			var inset:=maxi(0,3-mini(y,9-y))
			for x in range(inset,17-inset):
				var top:=y==0 or x<maxi(0,3-mini(y-1,10-y)) or x>=17-maxi(0,3-mini(y-1,10-y))
				var bottom:=y==9 or x<maxi(0,3-mini(y+1,8-y)) or x>=17-maxi(0,3-mini(y+1,8-y))
				var edge:=x==inset or x==16-inset or top or bottom
				var c:=dye if not edge else (rim.lightened(.11) if top or x==inset else rim.darkened(.10))
				strip.fill_rect(Rect2i(i*36+x*2,y*2,2,2),c)
	return strip

static func _rect(index:int) -> Rect2i:
	return Pixel.rect(index)

static func _find(rows:Array,id:String) -> int:
	for i in rows.size():
		if rows[i].id==id: return i
	return -1

static func _noncommercial(art:Dictionary) -> bool:
	return (str(art.get("license",""))+" "+str(art.get("attribution",""))).to_upper().contains("BY-NC")

func randomize_arms() -> void:
	draft=random_project()
	tabs.current_tab=0
	_edit()

static func random_project() -> Dictionary:
	var catalog:Dictionary=Pixels.catalog()
	var draft:={"version":2,"name":"Personal arms","colors":{}}
	draft.pattern=catalog.patterns.pick_random().id
	var available:Array=catalog.charges.filter(func(a):return a.get("selectable",true) and not _noncommercial(a))
	draft.charge=available.pick_random().id
	var metal:bool=randi()%2==0
	draft.colors.field=catalog.colors[([0,5] if metal else [1,2,3,4,6,8]).pick_random()][1]
	draft.colors.charge=catalog.colors[([1,2,3,4,6,8] if metal else [0,5]).pick_random()][1]
	draft.colors.pattern=catalog.colors.pick_random()[1]
	draft.colors.outline="#211d18"
	draft.colors.third="#28642f"
	return draft

func _edit() -> void:
	draft.erase("advanced")
	draft.erase("reference")
	draft.name="Personal arms"
	if not dirty: _compose.call_deferred()
	dirty=true

func _compose() -> void:
	dirty=false
	payload=render_arms(draft)
	_show()

static func render_arms(draft:Dictionary) -> Dictionary:
	var catalog:Dictionary=Pixels.catalog()
	var atlas:=Pixels.atlas()
	var project:=draft.duplicate(true)
	project["pixelArtVersion"]=1
	project["fieldEdgeVersion"]=1
	var composition=draft.get("advanced",null)
	if composition is Dictionary and not composition.is_empty():
		var design:Dictionary=composition.duplicate(true)
		var outline:Variant=draft.get("colors",{}).get("outline",null)
		if outline!=null: design.outline=outline
		var raw:=Composer.native_image(design,catalog,atlas)
		return {"project":project,"png":Pixel.encoded(Pixel.finish_composition(raw)),
			"pigment_png":Pixel.encoded(raw)}
	var pattern_index:=maxi(0,_find(catalog.patterns,draft.get("pattern","plain")))
	var plate:=atlas.get_region(_rect(int(catalog.patterns[pattern_index].index)))
	if draft.get("flipPattern",false): plate.flip_x()
	var idx:=_find(catalog.charges,draft.get("charge",""))
	var emblem:Image
	if idx>=0:
		emblem=atlas.get_region(_rect(int(catalog.charges[idx].index)))
		if draft.get("flipCharge",false): emblem.flip_x()
	var inks:Dictionary=draft.get("colors",{})
	var ink:=Color(inks.get("outline","#251f1b"))
	var symbol:=Color(inks.get("charge","#e2d5ad"))
	var base:=Color(inks.get("field","#913b31"))
	var colors:Array=[base,Color(inks.get("third","#28642f")),base,Color(inks.get("pattern","#dbad5e"))]
	var field:=Image.create_empty(Pixel.CELL,Pixel.CELL,false,Image.FORMAT_RGBA8)
	var pigments:=field.duplicate() as Image
	for y in Pixel.CELL:
		for x in Pixel.CELL:
			var v:=plate.get_pixel(x,y)
			if v.a<.5: continue
			var c:=Pixel.pattern_color(roundi(v.r*255.),colors,true)
			var plain:=Pixel.pattern_color(roundi(v.r*255.),colors,false)
			if emblem:
				var p:=emblem.get_pixel(x,y)
				if p.a>.5:
					c=Pixel.charge_color(p,symbol,ink,true)
					plain=Pixel.charge_color(p,symbol,ink,false)
			field.set_pixel(x,y,c)
			pigments.set_pixel(x,y,plain)
	return {"project":project,"png":Pixel.encoded(field),"pigment_png":Pixel.encoded(pigments)}

func _show() -> void:
	var source:=Image.new()
	source.load_png_from_buffer(Marshalls.base64_to_raw(payload.png))
	_set_preview(source)
	_show_knight(payload)
	notice.text="Editing replaces the saved composition." if draft.has("advanced") else ""
	notice.visible=not notice.text.is_empty()
	for slot in SLOTS: pickers[slot].color=Color(draft.colors[slot])
	var pattern_index:=_find(catalog.patterns,str(draft.pattern))
	color_rows.third.visible=pattern_index>=0 and catalog.patterns[pattern_index].get("third",false)
	for key in flips: flips[key].set_pressed_no_signal(draft.get(key,false))
	for slot in lists: _sync_list(slot)

# The three specimens deliberately isolate the different heraldic surfaces.
# Use the actual idle Wardrobe and horse covering compositor, never the
# small EQ icons or a separately hand-painted imitation of the field.
static func equipment_preview(data:Dictionary)->Image:
	var sheet:=Image.create_empty(EQUIPMENT_PREVIEW_SIZE.x,EQUIPMENT_PREVIEW_SIZE.y,false,Image.FORMAT_RGBA8)
	var crest:=Arms.register(data,true)
	if crest.is_empty():return sheet
	var rig:=Rig.new()
	rig.look.crest=crest
	rig.look.right_arm=""
	for i in EQUIPMENT_HEADINGS.size():
		rig.look.cape="heraldic_cape" if i==0 else ""
		rig.look.surcoat=i==1
		rig.look.left_arm="shield" if i==2 else ""
		rig.render("Idle",0,EQUIPMENT_HEADINGS[i])
		var area:=rig.pixels.get_used_rect()
		var feet:=Vector2i(36+i*48,HUMAN_FEET_Y)
		sheet.blit_rect(rig.pixels,area,feet+area.position-Rig.ANCHOR)
	# Only the editor needs this extra resource. Don't pull the large horse
	# geometry/gear atlases into the creator or title dependency graph.
	var horse_art=load("res://horse_art.gd")
	var horse:=horse_art.equipped_pose(horse_art.pose(Vector2.RIGHT,false,0.,0.,"brown"),{"caparison":"heraldic_caparison"},{"crest":crest}) as Dictionary
	var image:Image=horse.texture.get_image().get_region(Rect2i(horse.region))
	var area:=image.get_used_rect()
	# Keep every original horse pixel, and centre its complete profile below
	# the figures. The production compositor omits the charge on the cloth.
	sheet.blit_rect(image,area,Vector2i((EQUIPMENT_PREVIEW_SIZE.x-area.size.x)/2,HORSE_TOP))
	return sheet

func _show_knight(data:Dictionary) -> void:
	var sheet:=equipment_preview(data)
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	knight.texture=ImageTexture.create_from_image(sheet)

func apply() -> void:
	if dirty: _compose()
	if is_inside_tree():get_tree().call_group("soundscape","play","quill",-18.)
	close(payload)

func close(data:Dictionary={},error:String="") -> void:
	if closing: return
	closing=true
	finished.emit(data,error)
	queue_free()
