extends SceneTree
const Creator=preload("res://character_creator.gd")
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0
var confirmed:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func capture(name:String)->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))
func run()->void:
	var creator:=Creator.new()
	creator.expedition_setup=true
	creator.profile={"name":"John","cognomen":"The Brave"}
	root.add_child(creator)
	await process_frame
	creator.character_confirmed.connect(func(_profile:Dictionary):confirmed+=1)
	var no_notes:=true
	for label in creator.find_children("*","Label",true,false):
		no_notes=no_notes and label.text!="Unlocked cognomens" and not label.text.begins_with("Roll a title")
	check(no_notes and creator._studio_button.text=="Edit Crest","Redundant cognomen text omitted and Edit Crest always shown")
	var omitted:=creator._patron_details({"feast":"March 1","patronOf":""})
	var known:=creator._patron_details({"feast":"March 1","patronOf":"Travelers"})
	check(omitted=="Feast: March 1" and creator._patron_details({"feast":"March 1","patronOf":"Not recorded"})==omitted and known.contains("Patron of: Travelers"),"Only recorded patronage lines appear")
	var pool:=creator._eligible_cognomens()
	var last:=creator._cognomen.text
	var cycles:=true
	for cycle in 3:
		var seen:Dictionary={}
		for roll in pool.size():
			creator._roll_cognomen()
			var title:=creator._cognomen.text
			cycles=cycles and pool.has(title) and title!=last and not seen.has(title)
			seen[title]=true
			last=title
		cycles=cycles and seen.size()==pool.size()
	check(pool.size()>3 and cycles,"Three complete cognomen cycles deplete pool without repeats, including boundaries")
	creator._roll_cognomen()
	var first:=creator._cognomen.text
	creator._choices.hairstyle.select(3)
	creator._refresh_appearance()
	var before:=creator._cognomen_seen.duplicate()
	creator._roll_cognomen()
	check(creator._eligible_cognomens().has(creator._cognomen.text) and (not before.has(creator._cognomen.text) or before.size()>=creator._eligible_cognomens().size()) and creator._cognomen.text!=first,"Appearance changes keep deck state while excluding ineligible titles")
	var seed:=creator._seed_field
	var widest:=0.
	var seed_font:=seed.get_theme_font("font")
	var font_size:=seed.get_theme_font_size("font_size")
	for digit in "0123456789":
		widest=maxf(widest,seed_font.get_string_size(digit.repeat(Creator.SEED_DIGITS),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var style:=seed.get_theme_stylebox("normal")
	var exact:=ceilf((widest+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)+2.)/2.)*2.
	check(seed.get_parent().get_child(0).text=="Seed" and style is StyleBoxTexture and seed.size.x==exact and seed.custom_minimum_size.x==exact and exact<166.,"Seed field is exactly ten digits plus pointed padding and a native caret, no excess width")
	seed.text="a12x-3x456789012345"
	seed.caret_column=seed.text.length()
	seed.text_changed.emit(seed.text)
	check(seed.text=="1234567890" and creator.seed_override==seed.text,"Only ten ASCII digits survive mixed text and paste")
	seed.text="42"
	seed.text_changed.emit(seed.text)
	creator._finalize_seed()
	check(seed.text=="0000000042" and creator.seed_override.to_int()==42,"Short entered seed is zero-padded without changing numeric value")
	seed.text=""
	seed.text_changed.emit(seed.text)
	creator._finalize_seed()
	check(seed.text.is_empty() and creator.seed_override.is_empty(),"Untouched/cleared seed retains random-run behavior")
	creator.seed_override="9999999999"
	creator._submit()
	check(confirmed==0 and creator._result.text.contains("2147483647"),"Out-of-range ten-digit seed is not silently remapped or saved")
	creator.seed_override="2147483647"
	creator._submit()
	check(confirmed==1 and creator.seed_override=="2147483647","Maximum supported signed-positive seed accepted exactly")
	creator.seed_override="42"
	creator._finalize_seed()
	for id in creator._name_status().ids:
		var candidate:Dictionary=creator._patron_records.get(id,{})
		if not creator._patron_details(candidate).contains("Patron of:") and not candidate.is_empty():
			creator._patron=candidate.duplicate(true)
			creator._update_patron_display(creator._name_status())
			break
	creator._result.text=""
	check(not creator._name_feedback.text.contains("Patron of: Not recorded"),"Actual displayed patron information has no unrecorded fallback")
	await capture("creator-polished.png")
	creator.queue_free()
	await process_frame
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	var tuning=flow.tuning
	tuning.show_settings()
	check(not tuning.sliders.has("wear") and not tuning.sliders.has("sword_tattering") and tuning.values.has("wear") and tuning.values.has("sword_tattering"),"Visual metrics hidden without losing saved runtime values")
	await capture("visuals-polished.png")
	# Preserve stored values without a UI control or a null-slider reset.
	tuning.path="user://creator-hidden-visual-audit.json"
	tuning.values.wear=.4
	tuning.values.sword_tattering=.75
	tuning._save()
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(tuning.path))
	check(is_equal_approx(saved.wear,.4) and is_equal_approx(saved.sword_tattering,.75),"Saving preserves both hidden runtime values")
	for b in tuning.settings_actions.find_children("*","Button",true,false):
		if b.text=="Reset defaults":b.pressed.emit();break
	check(tuning.values.wear==1. and tuning.values.sword_tattering==0.,"Reset defaults works without hidden sliders")
	print("Creator UI polish audit: ",checks," checks; ",failures," failures")
	quit(failures)