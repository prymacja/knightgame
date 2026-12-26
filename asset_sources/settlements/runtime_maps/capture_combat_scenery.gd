extends SceneTree
## Independent production-engine oracle for the Python settlement adapter.
## godot --headless --path abbey4 --script /absolute/path/capture_combat_scenery.gd -- /tmp/combat-oracle
const Trees=preload("res://expedition/wilderness_art.gd")
const Props=preload("res://expedition/wilderness_props.gd")
const Supplies=preload("res://dungeon_prop_art.gd")
const Layout=preload("res://expedition/layout.gd")
const TREE_KEYS=["Combat_Tree_Birch","Combat_Tree_Dead_Ash","Combat_Tree_Fir","Combat_Tree_Oak_1","Combat_Tree_Willow","Combat_Tree_Beech","Combat_Tree_Chestnut","Combat_Tree_Hornbeam","Combat_Tree_Linden","Combat_Tree_Oak_2"]
const SUPPLY_KEYS={"Combat_Crate":"crate","Combat_Barrel":"barrel","Combat_Crate_Stack_Small":"crate_stack_small","Combat_Crate_Stack_Medium":"crate_stack_medium","Combat_Crate_Stack_Large":"crate_stack_large","Combat_Barrel_Side":"barrel_side","Combat_Barrel_Stack":"barrel_stack","Combat_Crate_Stack_Four":"crate_stack_four","Combat_Barrel_Stack_Three":"barrel_stack_three"}
var out:=""
var records:Dictionary={}
var solar:=Vector2(.38/(.72*sqrt(.75)),-.58*.5/(.72*sqrt(.75)))
var ground:=Vector2(103.3,207.7)
func _initialize()->void:run.call_deferred()
func save(key:String,heading:int,img:Image,anchor:Vector2,shadow:Dictionary,foot:Vector2,bounds:Rect2)->void:
	var rect:=img.get_used_rect()
	var crop:=img.get_region(rect)
	var name:=key+"_"+str(heading*45)
	crop.save_png(out.path_join(name+".png"))
	shadow.texture.get_image().save_png(out.path_join(name+"_shadow.png"))
	records[name]={"anchor":[anchor.x-rect.position.x,anchor.y-rect.position.y],"shadow_anchor":[-shadow.offset.x/2.,-shadow.offset.y/2.],"foot":[foot.x,foot.y],"bounds_native":[(bounds.position.x-foot.x)/2.,(bounds.position.y-foot.y)/2.,(bounds.end.x-foot.x)/2.,(bounds.end.y-foot.y)/2.]}
func run()->void:
	out=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for species in TREE_KEYS.size():
		var art:=Trees.tree(species)
		var shadow:=Trees.tree_cast(art.image,art.anchor,solar,art.root_basal,Trees.ROOT_FLARE_ROWS[species])
		var rect:=Trees.tree_rect({"position":ground,"species":species})
		var foot:Vector2=rect.position+Vector2(art.anchor)*2.
		var radius:float=Trees.TREE_RADII[species]
		save(TREE_KEYS[species],0,art.image,art.anchor,shadow,foot,Rect2(foot-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	for family in ["wagon","grain","boulder","fallen","stump"]:
		for id:String in Props.names(family):
			var key:="Combat_"+id.capitalize().replace(" ","_")
			var meta:=Props.meta(id)
			var page:Image=Props.atlas(id).color.get_image()
			for h in int(meta.directions):
				var prop:Dictionary={"kind":id,"heading":h,"position":ground}
				var source:=Rect2i(Props.source(prop))
				var img:=page.get_region(source)
				var shadow:=Props.solar_shadow(prop,99,solar)
				save(key,h,img,meta.anchor,shadow,Props.root(prop),Props.footprint(prop))
	if not Supplies.load_atlases():push_error("Unable to load source prop atlases");quit(1);return
	for key:String in SUPPLY_KEYS:
		var kind:String=SUPPLY_KEYS[key]
		for h in 8:
			var prop:=Layout._prop(kind,h,ground,key,{})
			var page:=Supplies.atlas_image(prop)
			var source:=Rect2(Supplies.cell(prop))
			var dest:=Supplies.dest(prop)
			var anchor:=Supplies.ANCHOR if kind in Supplies.BASE_KINDS else Supplies.LARGE_ANCHOR
			var foot:=dest.position+anchor*2.
			var mask:=BitMap.new();mask.create_from_image_alpha(page,.13)
			var pose:=Transform2D(0.,Vector2(2.,2.),0.,dest.position)
			var shadow:=Trees.atlas_shadow(mask,source,pose,Vector2.ZERO,foot,solar)
			# Dungeon collision was built around prop.position; the drawn root
			# snaps independently. Compare exact half-size, not their legacy
			# off-grid center offset when placing metric settlement props.
			var half:=Layout.prop_half_size(kind,h)
			save(key,h,page.get_region(Rect2i(source)),anchor,shadow,foot,Rect2(foot-half,half*2.))
	var f:=FileAccess.open(out.path_join("oracle.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(records))
	print("Combat scenery production oracle: ",records.size()," exact poses")
	quit()
