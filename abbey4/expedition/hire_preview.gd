extends Panel
## Read-only paper doll of the actual offer, not an inventory or second player.
## Its fixed box and foot pivot retain the original sprite pitch and prevent
## layout jumps during row-hover, and no child captures pointer input.
const Roster=preload("res://expedition/follower_roster.gd")
const MenuTheme=preload("res://menu_theme.gd")
const Gear=preload("res://equipment_data.gd")
const Equipment=preload("res://equipment.gd")
const Artists=preload("res://item_icons.gd")
const SurfaceParty=preload("res://surface_party.gd")
const Heraldry=preload("res://heraldry.gd")
const EXTENT:=Vector2(440,548)
const CIVIL_EXTENT:=Vector2(268,268)
const FOOT:=Vector2(220,254)
const CELL:=68.
const GAP:=6.
var art:=Artists.new()
var rigs:=SurfaceParty.new()
var portrait:=TextureRect.new()
var gear_root:=Control.new()
var skills_label:=Label.new()
var displayed_id:=""
var displayed_gear:Array[String]=[]
var displayed_signature:Array=[]
var portrait_cache:Dictionary={}
const PORTRAIT_CACHE_LIMIT:=12

func _ready()->void:
	size=EXTENT
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	theme=MenuTheme.make(18)
	add_theme_stylebox_override("panel",MenuTheme.window())
	MenuTheme.attach(self)
	portrait.name="Portrait"
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_SCALE
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(portrait)
	gear_root.name="Equipment"
	gear_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gear_root.size=EXTENT
	add_child(gear_root)
	skills_label.name="Skills"
	skills_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	skills_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	skills_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	skills_label.add_theme_font_size_override("font_size",16)
	add_child(skills_label)
	hide()

# A visit owns a small, static candidate roster. Cache just each final
# cropped portrait, not full Wardrobe sheets or discarded controls. Use the
# same crest image identities as the real native wardrobe render to detect
# an edited design under an existing candidate ID.
func _portrait_signature(offer:Dictionary)->Array:
	var look:Dictionary=offer.get("look",{})
	var crest:=str(look.get("crest",""))
	var revision:Array=[]
	if not crest.is_empty() and Heraldry.resolve(crest)==crest:
		var record:=Heraldry.design(crest)
		for field:String in ["shield","cloth","breast","cape","cape_field","surcoat_charge_front","surcoat_charge_back"]:revision.append(record[field].get_instance_id())
		revision.append(record.dye)
		revision.append(record.simple_surcoat_dye)
	return [str(offer.get("role","")),str(offer.get("body","male")),look.duplicate(true),revision]

func show_offer(offer:Dictionary,row:Control=null)->void:
	var id:=str(offer.get("id",""))
	var knight:bool=offer.role=="knight"
	var extent:=EXTENT if knight else CIVIL_EXTENT
	var desired_position:=Vector2.ZERO
	if not knight and is_instance_valid(row):
		# The holder remains reserved so changing portrait size never shifts
		# the list underneath the pointer.
		var parent_control:=get_parent() as Control
		var desired_y:=row.get_global_rect().get_center().y-parent_control.global_position.y-extent.y*.5
		desired_position.y=clampf(desired_y,-parent_control.global_position.y+8.,get_viewport_rect().size.y-parent_control.global_position.y-extent.y-8.)
	var signature:=_portrait_signature(offer)
	var skills:=Roster.skills_of(offer)
	var visual_signature:=[signature,skills,desired_position]
	if id==displayed_id and visible and displayed_signature==visual_signature:return
	clear_offer()
	displayed_id=id
	displayed_signature=visual_signature
	size=extent
	position=desired_position
	var cached:Dictionary=portrait_cache.get(id,{})
	if cached.is_empty() or cached.signature!=signature:
		var pose:=rigs.pixels_for(offer,"AtEase" if knight else "Idle",0,2)
		if pose.is_empty():return
		var used_rect:Rect2i=pose.used
		var crop:Image=pose.image.get_region(used_rect)
		cached={"signature":signature,"texture":ImageTexture.create_from_image(crop),"used":used_rect,"anchor":pose.anchor}
		if not portrait_cache.has(id) and portrait_cache.size()>=PORTRAIT_CACHE_LIMIT:portrait_cache.erase(portrait_cache.keys()[0])
		portrait_cache[id]=cached
	var used:Rect2i=cached.used
	portrait.texture=cached.texture
	portrait.size=Vector2(used.size)*Equipment.FIGURE_ZOOM
	if knight:
		portrait.position=FOOT+Vector2(used.position-cached.anchor*2)*Equipment.FIGURE_ZOOM
	else:
		portrait.position=((Vector2(size.x,190.)-portrait.size)*.5).snapped(Vector2.ONE*Equipment.FIGURE_ZOOM)
	if offer.role=="knight":
		var look:Dictionary=offer.look
		art.configure(look)
		var head:Array[String]=[]
		for key in ["head","coif_layer","hood"]:
			var item:=str(look.get(key,""))
			if not item.is_empty():head.append(item)
		var body:Array[String]=[]
		var cape:=str(look.get("cape",""))
		if cape in ["cape","heraldic_cape","cloak_down","cloak_up"]:body.append(cape)
		if look.get("surcoat",false):body.append(preload("res://surcoat_art.gd").type_for(look))
		for key in ["chest","mail_layer","padding_layer"]:
			var item:=str(look.get(key,""))
			if not item.is_empty():body.append(item)
		if look.get("tunic",false):body.append(str(look.get("garment","")) if not str(look.get("garment","")).is_empty() else "tunic")
		_column("Head",Vector2(20,41),head)
		_column("Body",Vector2(352,41),body)
		_column("Right arm",Vector2(129,408),[str(look.get("right_arm",""))])
		_column("Left arm",Vector2(243,408),[str(look.get("left_arm",""))])
	skills_label.text="Skills: "+(", ".join(skills) if not skills.is_empty() else "None")
	skills_label.position=Vector2(12,500 if knight else 190)
	skills_label.size=Vector2(size.x-24,size.y-skills_label.position.y-8)
	show()

func _column(title:String,at:Vector2,items:Array)->void:
	if items.is_empty():return
	var caption:=Label.new()
	caption.text=title
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.position=at-Vector2(11,25)
	caption.size=Vector2(CELL+22,22)
	caption.add_theme_font_size_override("font_size",16)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gear_root.add_child(caption)
	for i in items.size():
		var id:=str(items[i])
		if not Gear.ITEMS.has(id):continue
		var cell:=Equipment.ItemCell.new()
		cell.name="Gear_%s_%s"%[title.replace(" ",""),i]
		cell.position=at+Vector2(0,i*(CELL+GAP))
		cell.size=Vector2(CELL,CELL)
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		cell.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		cell.add_theme_stylebox_override("panel",MenuTheme.button(Color("0b0c0b"),Color("62583e")))
		cell.icon=art.icon(id)
		cell.show_item(id,"")
		gear_root.add_child(cell)
		displayed_gear.append(id)

func dismiss_offer(id:String)->void:
	if displayed_id==id:clear_offer()

func clear_offer()->void:
	displayed_id=""
	displayed_signature.clear()
	displayed_gear.clear()
	portrait.texture=null
	for child in gear_root.get_children():
		gear_root.remove_child(child)
		child.queue_free()
	hide()
