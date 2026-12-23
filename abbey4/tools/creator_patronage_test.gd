extends SceneTree

const Creator=preload("res://character_creator.gd")
var failures:=0
var confirmed:Dictionary={}

func check(condition:bool, description:String)->void:
	print("PASS " if condition else "FAIL ",description)
	if not condition: failures+=1

func _initialize()->void:
	call_deferred("run")

func capture(path:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(OS.get_temp_dir().path_join(path))==OK,"Actual Creator render: "+path)


func run()->void:
	seed(20261223)
	var creator=Creator.new()
	creator.expedition_setup=true
	creator.profile={"name":"John","cognomen":"The Brave"}
	root.add_child(creator)
	await process_frame
	var full: Array=JSON.parse_string(FileAccess.get_file_as_string(Creator.PATRON_CATALOG))
	var all_ids: Dictionary={}
	var complete:=true
	for row:Dictionary in full:
		all_ids[row.id]=true
		var key:String=creator._normalize(row.givenName)
		complete=complete and creator._patron_records.has(row.id) and creator._patron_groups.get(key,[]).has(row.id)
	check(full.size()==2043 and all_ids.size()==2043 and complete,"All 2,043 pre-1500 source IDs are indexed by their actual given name")
	var all_eligible_names:=true
	for row:Dictionary in full:
		var key:String=creator._normalize(row.givenName)
		if not creator._rejected.has(key) and not creator._data.get("specialNameRules",{}).has(key):
			all_eligible_names=all_eligible_names and creator._random_names.has(key)
	check(all_eligible_names and creator._random_names.size()>1300 and not creator._random_names.has("pope"),"Dice pool spans every distinct eligible given name (count %d), no title-only entries" % creator._random_names.size())
	var johns:Array=creator._name_status().ids
	check(johns.size()>=44 and johns.has("C432") and johns.has("C67"),"John includes every John identity, including Pope John I and Evangelist")
	check(johns.has(creator._patron.id),"Initial John auto-matches a John saint")
	check(creator._identity_title.get_theme_font_size("font_size")>=38 and creator._name_feedback.text.contains("Feast:") and not creator._name_feedback.text.contains("Patron of: Not recorded") and not creator._name_feedback.text.contains("Recognized"),"Larger identity title and selected patron details replace redundant recognition text")
	var prior_id:String=creator._patron.id
	creator._roll_patron()
	check(johns.has(creator._patron.id) and creator._patron.id!=prior_id and creator._patron_explicit,"Patronage roll chooses a different same-name saint")
	await capture("patron-creator-john.png")
	creator._open_patron_selector()
	await process_frame
	check(creator._patron_visible.size()==johns.size(),"John selector lists all matching patrons, not the global pool")
	creator._patron_search.text="evangelist"
	creator._populate_patron_selector()
	check(creator._patron_visible.size()==1 and creator._patron_visible[0].id=="C67","Search filters to John the Evangelist")
	var committed_id:String=creator._patron.id
	creator._roll_modal_patron()
	var rolled_index:int=creator._patron_list.get_selected_items()[0]
	check(creator._patron_search.text.is_empty() and creator._patron_visible.size()==johns.size() and johns.has(creator._patron_visible[rolled_index].id) and creator._patron.id==committed_id and creator._patron_detail.text.contains("Feast:"),"Roll in selector ignores search filter, previews a matching patron with details, and waits for Choose")
	creator._patron_search.clear()
	creator._populate_patron_selector()
	var chosen:=-1
	for i in creator._patron_visible.size():
		if creator._patron_visible[i].id=="C67": chosen=i
	check(chosen>=0,"Chosen historical identity appears in menu")
	creator._patron_list.select(chosen)
	creator._patron_list.ensure_current_is_visible()
	creator._preview_patron_selection(chosen)
	await capture("patron-creator-selector.png")
	creator._select_patron(chosen)
	check(creator._name_feedback.text.begins_with(str(creator._patron.name)+"\n"),"Main details include full selected patron identity independent of button ellipsis")
	await capture("patron-creator-john.png")
	creator.character_confirmed.connect(func(profile:Dictionary):confirmed=profile)
	creator._submit()
	check(confirmed.patron.id=="C67" and confirmed.patronExplicit,"Chosen patron emitted in actual save profile")
	var previous:=confirmed.duplicate(true)
	creator.queue_free()
	await process_frame
	creator=Creator.new()
	creator.profile=previous
	root.add_child(creator)
	await process_frame
	check(creator._patron.id=="C67" and creator._patron_explicit,"Reopening saved character preserves explicit patron")
	creator._name_edit.text="Luca"
	creator._refresh_name()
	check(creator._name_status().kind=="recognized" and creator._name_status().ids.has(creator._patron.id),"Reviewed regional alias Luca resolves to same-name patron group")
	creator._name_edit.text="Freddie"
	creator._refresh_name()
	check(creator._name_status().kind=="unknown" and creator._name_status().ids.size()>=2043 and creator._continue.disabled and creator._patron.is_empty(),"Rejected nickname offers arbitrary medieval patron without a silent assignment")
	creator._name_edit.text="Zypherton"
	creator._refresh_name()
	check(creator._name_status().ids.size()>=2043,"Unrecognized invented name offers every eligible medieval patron")
	check(creator._patron_button.text=="Choose Patron Saint" and creator._name_feedback.text.is_empty(),"Unrecognized name shows explicit choice control without redundant notification")
	await process_frame
	var choice_button: Button=creator._patron_button
	var choice_font: Font=choice_button.get_theme_font("font")
	var style: StyleBox=choice_button.get_theme_stylebox("normal")
	var choice_width: float=choice_font.get_string_size(choice_button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,choice_button.get_theme_font_size("font_size")).x
	check(choice_width+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)<=choice_button.size.x,"Full Choose Patron Saint text fits real shared menu font")
	await capture("patron-creator-unknown.png")
	creator._roll_patron()
	check(creator._name_status().ids.has(creator._patron.id) and creator._patron_explicit and not creator._continue.disabled,"Unrecognized name may roll any eligible historical patron")
	creator._open_patron_selector()
	creator._patron_search.text="George"
	creator._populate_patron_selector()
	check(creator._patron_visible.size()>1 and creator._patron_visible.size()<100,"Global selector searches full medieval patron collection")
	creator._roll_modal_patron()
	check(creator._patron_visible.size()>=2043 and creator._patron_search.text.is_empty(),"Global modal roll returns to whole eligible patron pool, not search subset")
	creator._select_patron(creator._patron_list.get_selected_items()[0])
	var picked:String=creator._patron.id
	creator._name_edit.text="Newlyinvented"
	creator._refresh_name()
	check(creator._patron.id==picked and creator._patron_explicit,"Explicit patron persists while editing an unrecognized name")
	creator._name_edit.text=""
	creator._refresh_name()
	check(creator._patron.id==picked and not creator._patron_button.disabled and creator._continue.disabled,"Empty name permits arbitrary patron choice but cannot start")
	creator._name_edit.text="Jesus"
	creator._refresh_name()
	check(creator._continue.disabled and creator._patron_button.disabled,"Existing explicitly forbidden Jesus rule preserved")
	var seen:=false
	var correct:=true
	for i in range(250):
		creator._roll_name()
		var key:String=creator._normalize(creator._name_edit.text)
		correct=correct and creator._random_names.has(key) and creator._name_status().ids.has(creator._patron.id)
		seen=seen or not creator._roster.has(key)
	check(correct and seen,"Dice samples beyond 366 shortlist and always assigns an eligible matching patron")
	print("Creator patronage audit failures ",failures)
	creator.queue_free()
	await process_frame
	quit(failures)
