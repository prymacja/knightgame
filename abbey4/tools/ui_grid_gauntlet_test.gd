extends SceneTree

# Paired former exact geometry algorithms are correctness oracles, not an
# FPS assertion. Real Game Flow/Equipment/Item Spawner controls are used.
const Menu=preload("res://menu_theme.gd")
const Gear=preload("res://equipment_data.gd")
const FollowerPicker=preload("res://camp_follower_inventory.gd")
var checks:=0
var failures:=0
var rng:=RandomNumberGenerator.new()
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames()->void:
	await process_frame;await process_frame
func measure(label:String,old:Callable,next:Callable,n:int)->void:
	var a:Array[int]=[];var b:Array[int]=[]
	for i in n:
		var one:=old if i%2==0 else next;var two:=next if i%2==0 else old
		var start:=Time.get_ticks_usec();one.call();var first:=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec();two.call();var second:=Time.get_ticks_usec()-start
		a.append(first if i%2==0 else second);b.append(second if i%2==0 else first)
	a.sort();b.sort();print("PAIRED ",label," n=",n," old median/p95 ",a[n/2]/1000.,"/",a[ceili(n*.95)-1]/1000.," ms new ",b[n/2]/1000.,"/",b[ceili(n*.95)-1]/1000.," ms")
func legacy_spawn(tuning,point:Vector2)->Control:
	var scroller:Control=tuning.spawn_grid.get_parent()
	if not Rect2(Vector2.ZERO,scroller.size).has_point(scroller.get_global_transform_with_canvas().affine_inverse()*point):return null
	for id in tuning.spawn_cells:
		var cell:Control=tuning.spawn_cells[id]
		if cell.is_visible_in_tree() and Rect2(Vector2.ZERO,cell.size).has_point(cell.get_global_transform_with_canvas().affine_inverse()*point):return cell
	return null
func legacy_holes(panel)->Array[Rect2]:
	var holes:Array[Rect2]=[]
	for cell in panel.body_cells.values()+panel.grid_cells:
		if not cell.is_visible_in_tree() or cell.item_id not in panel.selection_ids:continue
		var transform:Transform2D=panel.window.get_global_transform_with_canvas().affine_inverse()*cell.get_global_transform_with_canvas()
		var at:=Rect2(transform*Vector2.ZERO,transform*cell.size-transform*Vector2.ZERO)
		if cell.destination in ["backpack","accessories"]:
			var scroller:=cell.get_parent().get_parent() as ScrollContainer
			var scroll_transform:Transform2D=panel.window.get_global_transform_with_canvas().affine_inverse()*scroller.get_global_transform_with_canvas()
			at=at.intersection(Rect2(scroll_transform*Vector2.ZERO,scroll_transform*scroller.size-scroll_transform*Vector2.ZERO))
		if at.has_area():holes.append(at)
	return holes
func legacy_drop(panel,point:Vector2,id:String):
	var exact=panel._cell_at(point)
	if is_instance_valid(exact):return exact
	if not panel._contains_equipment(point) or panel._figure_hit(point):return null
	var bounds:Rect2=panel._cell_canvas_rect(panel.window)
	var radius:float=panel.CELL_SIDE*.5*bounds.size.x/panel.window.size.x
	var best
	var best_distance:=radius*radius
	var best_center:=INF
	for candidate in panel.body_cells.values()+panel.horse_cells.values()+panel.column_empty_cells.values()+panel.grid_cells:
		if not candidate.is_visible_in_tree():continue
		var clip_bounds:Rect2=panel._cell_canvas_rect(panel.horse_panel) if candidate.destination in Gear.HORSE_SLOTS else bounds
		var rect:Rect2=panel._cell_canvas_rect(candidate).intersection(clip_bounds)
		if candidate.destination in ["backpack","accessories"]:
			var scroller:=candidate.get_parent().get_parent() as ScrollContainer
			rect=rect.intersection(panel._cell_canvas_rect(scroller))
		if not rect.has_area():continue
		var distance:=point.distance_squared_to(point.clamp(rect.position,rect.end))
		var center:=point.distance_squared_to(rect.get_center())
		if distance>best_distance or (is_equal_approx(distance,best_distance) and center>=best_center):continue
		if not panel._near_drop_eligible(id,candidate):continue
		best=candidate;best_distance=distance;best_center=center
	return best
func actual_points(scroll:ScrollContainer,cells:Array)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var clip:=scroll.get_global_rect()
	for cell in cells:
		var b:Rect2=cell.get_global_rect().intersection(clip)
		if not b.has_area():continue
		result.append(b.get_center());result.append(b.position+Vector2(.25,.25));result.append(b.end-Vector2(.25,.25));result.append(b.end+Vector2(2.,2.))
	for i in 100:result.append(Vector2(rng.randf_range(clip.position.x-8.,clip.end.x+8.),rng.randf_range(clip.position.y-8.,clip.end.y+8.)))
	return result
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("gauntlet-ui-grid-"+name+".png"))==OK,"Actual rendered "+name)
func run()->void:
	rng.seed=739
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://ui-grid-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.pause_stage();demo._open_settings(true);var tuning=flow.tuning;tuning.open_item_spawner();await frames()
	var scroller:=tuning.spawn_grid.get_parent() as ScrollContainer
	var cells:Array=tuning.spawn_grid.get_children()
	var same:=true;var points_count:=0;var late:=Vector2.ZERO
	for fraction in [0.,.22,.54,1.]:
		scroller.scroll_vertical=roundi(scroller.get_v_scroll_bar().max_value*fraction);await frames()
		var points:=actual_points(scroller,cells)
		for point in points:
			same=same and legacy_spawn(tuning,point)==tuning._spawn_cell_at(point)
			points_count+=1
		for cell in cells:
			var rect:Rect2=cell.get_global_rect()
			if scroller.get_global_rect().has_point(rect.get_center()):late=rect.get_center()
	check(same,"Spawner index equals original exhaustive native rect lookup for %d interior/gutter/partial/scrolled/outside points"%points_count)
	measure("last scrolled spawner hover",func():legacy_spawn(tuning,late),func():tuning._spawn_cell_at(late),120)
	var found:Control=tuning._spawn_cell_at(late)
	var pointer=root.get_node("GamePointer");pointer.pointer_position=late;tuning._process(0.)
	check(found!=null and tuning.spawn_tooltip.visible and tuning.spawn_tooltip_label.text==Gear.item_info(found.get_meta("spawn_id")).label,"Actual tooltip uses exact catalog ID on last scrolled cell")
	await snap("spawner")
	tuning.hide();demo.resume_stage();demo.pause_stage()
	var gear=demo.inventory
	check(gear.add_gear_copy("mace",512,.75),"512 physical copies in live inventory")
	var panel=flow.equipment
	var eligible:Array=gear.backpack.duplicate();eligible=eligible.filter(func(id):return not str(id).is_empty())
	panel.open_selection(gear,demo.supplies(),eligible,"Choose item to Mend");await frames()
	var bag:=panel.backpack_area.get_child(0) as ScrollContainer
	var holes_same:=true
	for fraction in [0.,.28,.57,1.]:
		bag.scroll_vertical=roundi(bag.get_v_scroll_bar().max_value*fraction);await frames();panel._update_selection_shade()
		holes_same=holes_same and legacy_holes(panel)==panel.selection_shade.holes
	check(holes_same,"Exact old selection-shade hole rectangles, order and clipping across 512-copy inventory")
	measure("selection overlay, 512 copies",func():legacy_holes(panel),panel._update_selection_shade,40)
	await snap("selection")
	panel.close();await frames();panel.open(gear,false,demo.supplies());await frames()
	bag=panel.backpack_area.get_child(0) as ScrollContainer
	var id:String=gear.body.right_arm
	var drop_same:=true;var drop_count:=0;var last_gutter:=Vector2.ZERO
	for fraction in [0.,.40,1.]:
		bag.scroll_vertical=roundi(bag.get_v_scroll_bar().max_value*fraction);await frames()
		var points:=actual_points(bag,panel.grid_cells.filter(func(c):return c.destination=="backpack"))
		for point in points:
			drop_same=drop_same and legacy_drop(panel,point,id)==panel._drop_cell_at(point,id);drop_count+=1
		for cell in panel.grid_cells:
			if cell.destination=="backpack" and bag.get_global_rect().has_point(cell.get_global_rect().get_center()):last_gutter=cell.get_global_rect().end+Vector2(2.,2.)
	check(drop_same,"Nearest eligible gutter snap identical for %d actual equipment points, including scrolled and clipped rows"%drop_count)
	measure("gutter drop, 512 copies",func():legacy_drop(panel,last_gutter,id),func():panel._drop_cell_at(last_gutter,id),50)
	panel.close();await frames()
	# Real follower picker uses the same item cells and native grid. A
	# stable pair of border resources is safe because no caller edits them.
	var container:=Control.new();root.add_child(container);container.size=Vector2(1280,720)
	var picker:=FollowerPicker.new();container.add_child(picker);picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var start:=Time.get_ticks_usec();picker.build(gear,demo.supplies(),eligible,"Choose item to Mend");print("PROFILE follower picker 512-copy initial CPU ",(Time.get_ticks_usec()-start)/1000.," ms")
	await frames()
	var old_styles:Dictionary={}
	for cell in picker.grid_cells:old_styles[cell.get_theme_stylebox("panel").get_instance_id()]=true
	check(old_styles.size()<=2 and picker.grid_cells.size()>=512,"Follower picker shares exactly two unchanged native border styles")
	var subset:Array=eligible.slice(0,200)
	var style_ok:=true
	for selection in [subset,eligible,[],subset]:
		picker.set_eligible(selection)
		for cell in picker.grid_cells:
			var selected:bool=cell.item_id in selection
			var style:StyleBoxFlat=cell.get_theme_stylebox("panel")
			style_ok=style_ok and cell.self_modulate==(Color.WHITE if selected else Color(.5,.5,.5,1.)) and style.border_color==(Color("d2ac70") if selected else Color("62583e"))
	check(style_ok,"All selected/dim camp slots match original alpha and native border colors after reassignment")
	measure("follower eligibility 512 copies",func():
		for selection in [subset,eligible]:
			for cell in picker.grid_cells:
				var selected:bool=cell.item_id in selection
				cell.self_modulate=Color.WHITE if selected else Color(.5,.5,.5,1.)
				cell.add_theme_stylebox_override("panel",Menu.button(Color("0b0c0b"),Color("d2ac70") if selected else Color("62583e")))
	,func():
		# Force same real state transition, not the no-op fast path.
		picker.set_eligible(subset);picker.set_eligible(eligible)
	,20)
	container.queue_free();await frames()
	# Large-bag capacity is legal, not a proposal to redesign/virtualize it.
	var remaining:int=Gear.MAX_GEAR_COPIES-gear.gear_reserves.size()
	check(gear.add_gear_copy("mace",remaining,.75),"Legal maximum 4096 physical reserves")
	start=Time.get_ticks_usec();panel.open(gear,false,demo.supplies());print("PROFILE max capacity EQ initial CPU ",(Time.get_ticks_usec()-start)/1000.," ms")
	await frames();bag=panel.backpack_area.get_child(0) as ScrollContainer;bag.scroll_vertical=int(bag.get_v_scroll_bar().max_value);await frames()
	var max_candidates:int=panel._visible_grid_cells().size()
	check(max_candidates<80 and panel.grid_cells.size()>4096,"Visible clipped-row candidates bounded at max bag capacity")
	var max_eq_point:=Vector2.ZERO
	for cell in panel.grid_cells:
		if cell.destination=="backpack" and bag.get_global_rect().has_point(cell.get_global_rect().get_center()):max_eq_point=cell.get_global_rect().end+Vector2(2.,2.)
	measure("max reserve gutter drop",func():legacy_drop(panel,max_eq_point,id),func():panel._drop_cell_at(max_eq_point,id),30)
	panel.close()
	print("UI grid gauntlet: ",checks," checks, ",failures," failures")
	quit(failures)
