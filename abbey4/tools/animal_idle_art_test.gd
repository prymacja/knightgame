extends SceneTree
# Original native action captures and exact source-derived caster streams.
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const DATA={
	"wolf":["Idle Yawn",100,16,1.60,Vector2i(64,64),Vector2(32,40),["wolf","wolf_brown","wolf_black","wolf_white"]],
	"dog":["Idle Yawn",100,16,1.60,Vector2i(64,64),Vector2(32,40),["dog","dog_brown","dog_black","dog_white","dog_blond"]],
	"bear":["Idle Yawn",48,16,1.80,Vector2i(96,96),Vector2(48,70),["bear"]],
	"boar":["Idle Root",48,20,2.40,Vector2i(80,80),Vector2(40,55),["boar"]],
	"giant_rat":["Idle Groom",38,24,2.40,Vector2i(64,64),Vector2(32,34),["giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white"]]
}
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func region(im:Image,cells:Array,offset:int,frame:int,h:int)->Image:
	return im.get_region(cells[(offset+frame)*8+h])
func exact_visible(a:PackedByteArray,b:PackedByteArray)->bool:
	# Godot's lossless alpha-border fix can populate hidden RGB from a
	# neighboring transparent region. Compare exact drawn texels/alpha;
	# the source bake independently verifies every raw decoded byte.
	if a.size()!=b.size():return false
	for j:int in range(0,a.size(),4):
		if a[j+3]!=b[j+3]:return false
		if a[j+3]>0 and (a[j]!=b[j] or a[j+1]!=b[j+1] or a[j+2]!=b[j+2]):return false
	return true
func tooth_count(pixels:Image,tags:Image)->int:
	var count:=0
	var a:=pixels.get_data();var t:=tags.get_data()
	for j:int in range(0,t.size(),4):
		if t[j+3]>0 and t[j]==3 and a[j]>80:count+=1
	return count
func run()->void:
	var graphical:=DisplayServer.get_name()!="headless"
	var packed:Resource=load("res://art/enemy_shadow_voxels.res")
	var models:Dictionary=packed.get_meta("models")
	var atlas:Image=packed.get_meta("texture").get_image()
	for family:String in DATA:
		var logical:Array=DATA[family]
		var clip:String=logical[0];var offset:int=logical[1];var count:int=logical[2]
		var duration:float=logical[3];var cell:Vector2i=logical[4];var pivot:Vector2=logical[5]
		var model:Dictionary=models.get(family+"_idle",{})
		check(not model.is_empty() and model.bounds.size()==count,family+" additive physical idle slot")
		if not model.is_empty():
			var base:Dictionary=models[family]
			var first:int=int(model.first);var old:int=int(base.first)
			var endpoint:=atlas.get_region(Rect2i(Vector2i(old%16,old/16)*48,Vector2i(48,48))).get_data()
			var end_ok:=true
			for i:int in [0,count-1]:
				var idx:=first+i
				end_ok=end_ok and atlas.get_region(Rect2i(Vector2i(idx%16,idx/16)*48,Vector2i(48,48))).get_data()==endpoint
			check(end_ok and model.bounds[0]==base.bounds[0] and model.bounds[-1]==base.bounds[0],family+" exact original caster at rest/recovery")
			var unique:Dictionary={}
			for i:int in count:
				var idx:=first+i
				unique[hash(atlas.get_region(Rect2i(Vector2i(idx%16,idx/16)*48,Vector2i(48,48))).get_data())]=true
			check(unique.size()>=4,family+" actual articulated, non-repeated physical model poses")
		var base_material:Image
		for name:String in logical[6]:
			var stem:="res://art/%s_turn"%name
			var meta:Resource=load(stem+".tres")
			var cells:Array=meta.get_meta("cells")
			var anchors:PackedVector2Array=meta.get_meta("anchors")
			var source:Image=(load(stem+".png") as Texture2D).get_image()
			var materials:Image=(load(stem+"_spec.png") as Texture2D).get_image()
			var tags:Image=(load(stem+"_palette.png") as Texture2D).get_image()
			var mask:BitMap=load("res://art/%s_turn_hit_mask.res"%family)
			check(meta.get_meta("clips").get(clip)==Vector2i(offset,count) and cells.size()==(offset+count)*8 and anchors.size()==cells.size() and meta.get_meta("directions")==8,name+" exact appended eight-way source index")
			var register:=source.get_size()==materials.get_size() and source.get_size()==tags.get_size() and source.get_size()==mask.get_size()
			var rest:=true
			var changes:=true
			var visible_teeth:=true
			for h:int in 8:
				var standing:=source.get_region(cells[h]).get_data()
				var phases:Dictionary={}
				for i:int in count:
					var idx:=(offset+i)*8+h
					var r:Rect2i=cells[idx]
					var c:=source.get_region(r);var m:=materials.get_region(r);var t:=tags.get_region(r)
					var used:=c.get_used_rect()
					register=register and r.size==cell and anchors[idx]==pivot and used.has_area() and used.position.x>=1 and used.position.y>=1 and used.end.x<cell.x and used.end.y<cell.y
					var a:=c.get_data();var b:=m.get_data();var p:=t.get_data()
					for k:int in range(3,a.size(),4):
						var native:=(k/4)
						if a[k]!=b[k] or a[k]!=p[k] or ((a[k]>0)!=mask.get_bit(r.position.x+native%cell.x,r.position.y+native/cell.x)):
							register=false;break
					if i in [0,count-1]:rest=rest and exact_visible(a,standing)
					phases[hash(a)]=true
				changes=changes and phases.size()>=4
				if clip=="Idle Yawn" and h in [0,1,2,3,4]:
					var baseline:=tooth_count(source.get_region(cells[h]),tags.get_region(cells[h]))
					var peak:=tooth_count(region(source,cells,offset,7,h),region(tags,cells,offset,7,h))
					visible_teeth=visible_teeth and peak>baseline
			check(register and rest and changes,name+" all added frames registered, exact rendered return to idle, meaningful motion (%s/%s/%s)"%[register,rest,changes])
			if clip=="Idle Yawn":check(visible_teeth,name+" genuinely exposed native tooth pixels from every face-visible heading")
			if name==family:base_material=materials
			else:check(base_material.get_data()==materials.get_data(),name+" coat variation retains identical physical material and silhouette")
			var rig:=Rig.new();rig.select_entity(name)
			check(rig.motions().get(clip)==count and is_equal_approx(float(count)/rig.fps(clip),duration),name+" real Studio selects native action and clock")
			rig.render(clip,count/2,1)
			check(rig.fine_pixels().get_data()==region(source,cells,offset,count/2,1).get_data(),name+" Studio uses exact native pigment without resampling")
			if name!=family:continue
			var area:=Area.new();area.configure_preview(rig,name,{})
			root.add_child(area);await process_frame
			area.size=Vector2(1280,720);area.set_physics_process(false)
			var labels:Array=[]
			for b:Button in area.test_return_buttons:labels.append(b.text)
			check(labels.has(clip.trim_prefix("Idle ")),name+" actual Test action button")
			var initial:Vector2=area.player
			area.request_enemy_action(clip)
			for i:int in 35:area.advance_preview(1./60.,Vector2.ZERO,false,false)
			check(area.pose_clip==clip and area.pose_frame>0 and area.player==initial,name+" stationary action animates in actual Test")
			for i:int in 180:area.advance_preview(1./60.,Vector2.ZERO,false,false)
			check(area.enemy_action.is_empty() and area.pose_clip=="Idle",name+" completes and returns to idle")
			area.request_enemy_action(clip)
			area.advance_preview(1./60.,Vector2.RIGHT,false,false)
			check(area.enemy_action.is_empty() and area.pose_clip=="Walk" and area.player.x>initial.x,name+" movement immediately interrupts voluntary idle")
			area.request_enemy_action(clip)
			area.advance_preview(1./60.,Vector2.ZERO,false,true)
			check(area.enemy_action==rig.action(),name+" attack immediately supersedes voluntary idle")
			if graphical:
				root.warp_mouse(Vector2(50,100));await process_frame
				area.player=area.TEST_EXTENT*Vector2(.5,.60)
				for h:int in [0,1,2,4,6]:
					area.pose_clip=clip;area.pose_frame=count/2;area.facing=Vector2.from_angle(h*TAU/8.)
					area.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
					var capture:Image=root.get_texture().get_image()
					var foot:Vector2=area.player*area.size/area.TEST_EXTENT
					var at:=Vector2i(foot)-Vector2i(128,176)
					check(capture.get_region(Rect2i(at,Vector2i(256,256))).save_png(OS.get_temp_dir().path_join("animal-idle-%s-%d.png"%[family,h]))==OK,"Actual detached rendered "+family+" heading "+str(h))
				check(not area.idle_shadow_records.is_empty() and area.idle_shadow_records.values().all(func(record):return not record.core.is_empty()),family+" actual Test uses the registered near-floor contacts, not an unattached ellipse")
			area.queue_free();await process_frame
	print("Animal idle art audit: %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
