extends SceneTree
# Run from Abbey4 with the archived GLB on a real renderer. Writes the two runtime
# textures into abbey4. No Blender or 3D resources are loaded by the 2D game.
const Poses = preload("res://tools/shadow_archive_poses.gd")
const FallPose = preload("res://tools/amphisbaena_fall_pose.gd")
var actors: Array[Node3D] = []
const CELL := 128
const SIDES := 16
const PIVOT := Vector2(64,78)
var views: Array[SubViewport] = []
var sheets: Array[Image] = []
var cells: Array[Rect2i] = []
var anchors := PackedVector2Array()
var cursor := Vector2i(1,1)
var bottom := 1

func _initialize():
	await process_frame
	var args := OS.get_cmdline_user_args()
	var kind := "amphisbaena"
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if args.is_empty() or doc.append_from_file(args[0],state)!=OK:
		push_error("Pass archived amphisbaena.glb absolute path")
		quit(1)
		return
	var original=doc.generate_scene(state)
	Poses.prepare_amphisbaena_wings(original)
	var scene:=PackedScene.new()
	for node in original.find_children("*","Node",true,false):node.owner=original
	scene.pack(original)
	original.free()
	var fall_only:bool="--fall-only" in args
	var clips: Dictionary = {"Fall":FallPose.FRAMES} if fall_only else Poses.CLIPS[kind]
	var offsets := {}
	var frame := 0
	var old_atlas:Resource
	if fall_only:
		old_atlas=load("res://art/amphisbaena.tres")
		offsets=old_atlas.get_meta("clips").duplicate()
		offsets.erase("Fall")
		cells.assign(old_atlas.get_meta("cells"))
		anchors=old_atlas.get_meta("anchors")
		cells.resize(92*SIDES)
		anchors.resize(92*SIDES)
		frame=92
	var space := World3D.new()
	for i in 2:
		var view := SubViewport.new()
		view.world_3d = space
		view.size = Vector2i.ONE*CELL*4
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = CELL*4./15.
		camera.far = 165.
		camera.environment = Environment.new()
		camera.environment.background_mode = Environment.BG_COLOR
		camera.environment.background_color = Color(0,0,0,0)
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		view.add_child(camera)
		camera.position = Vector3(0,1,1)*(32. if i==0 else 76.)
		camera.look_at(Vector3.ZERO)
		camera.current = true
		views.append(view)
		sheets.append(Image.create_empty(2048,4096,false,Image.FORMAT_RGBA8))
		if fall_only:
			var old:=Image.load_from_file(ProjectSettings.globalize_path("res://art/amphisbaena"+("_spec" if i else "")+".png"))
			bottom=1
			for rect:Rect2i in cells:
				bottom=maxi(bottom,rect.end.y+1)
			cursor=Vector2i(1,bottom+1)
			for rect:Rect2i in cells:sheets[i].blit_rect(old,rect,rect.position)
	var group := Node3D.new()
	group.scale = Vector3(1.,sqrt(2.),sqrt(2.))
	views[0].add_child(group)
	var paint := ShaderMaterial.new()
	# Pre-shade the miniature in broad planes. Leave illumination to
	# the painted game's moving lantern, including its material pass.
	paint.shader = Shader.new()
	paint.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform int kind;
void fragment() {
	vec3 swatch = pow(max(COLOR.rgb,vec3(0.)),vec3(.45455));
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float key = max(0.,dot(n,normalize(vec3(-.34,.83,.4))));
	float rim = pow(1.-abs(dot(n,VIEW)),2.);
	float light = .40+.94*key+.22*max(0.,n.y)*rim;
	float horn = smoothstep(.44,.62,swatch.r);
	float skin = smoothstep(.04,.12,swatch.g-swatch.r);
	vec3 pigment = swatch*mix(vec3(1.09,1.02,.92),vec3(.77,.87,.96),skin);
	float metal = smoothstep(.18,.48,swatch.g) * (1.-smoothstep(.1,.32,swatch.r-swatch.g));
	if(kind==1) pigment *= vec3(.83,.88,.94);
	if(kind==2) pigment *= vec3(1.6,1.52,1.34);
	if(kind==0) pigment *= vec3(1.19,1.21,1.15);
	if(kind==3) pigment *= vec3(1.05,1.17,1.27);
	if(kind==1 || kind==3) {
		float cloth = smoothstep(.1,.34,swatch.r-swatch.g);
		pigment = mix(pigment,pigment*vec3(.75,.96,.93)+vec3(.0,.023,.025),cloth);
	}
	if(CAMERA_POSITION_WORLD.y>60.) {
		ALBEDO=vec3(.105+.15*key+.14*horn,.29+.35*horn+.12*skin,.12*horn);
		if(kind==1) ALBEDO=vec3(.04+.51*metal,.87,.16*horn);
		if(kind==3) ALBEDO=vec3(.12+.46*horn,.53,horn);
	} else {
		vec3 base = pigment*(.10+floor(light*6.)/6.)*(1.-.53*rim);
		base += smoothstep(.79,1.,key)*vec3(.09,.13,.105);
		ALBEDO = base;
	}
}
"""
	paint.set_shader_parameter("kind",Poses.CLIPS.keys().find(kind))
	for side in SIDES:
		var turntable := Node3D.new()
		group.add_child(turntable)
		var pivot := cell_origin(side,4)+PIVOT-Vector2.ONE*CELL*2
		turntable.position = Vector3(pivot.x,0,pivot.y)/15.
		var model: Node3D = scene.instantiate()
		turntable.add_child(model)
		if kind=="amphisbaena":
			var anim: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			model.set_meta("animator",anim)
		actors.append(model)
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = paint
	await process_frame
	var shadow:FileAccess
	if fall_only:shadow=FileAccess.open(OS.get_temp_dir().path_join("amphisbaena-fall.bin"),FileAccess.WRITE)
	for clip in clips:
		offsets[clip] = Vector2i(frame,clips[clip])
		for i in clips[clip]:
			await process_frame
			for side in SIDES:
				if fall_only:FallPose.set_pose(actors[side],i,TAU*side/SIDES)
				else:Poses.set_pose(actors[side],kind,clip,i,TAU*side/SIDES)
			if fall_only:
				var triangles:=FallPose.vertices(actors[0])
				shadow.store_32(triangles.size())
				for v in triangles:
					shadow.store_float(v.x*30.);shadow.store_float(v.z*30.);shadow.store_float(v.y*30.)
			await RenderingServer.frame_post_draw
			var pigment := views[0].get_texture().get_image()
			var surface := views[1].get_texture().get_image()
			pigment.convert(Image.FORMAT_RGBA8)
			surface.convert(Image.FORMAT_RGBA8)
			for side in SIDES:
				var src := Rect2i(Vector2i(cell_origin(side,4)),Vector2i.ONE*CELL)
				var crop := pigment.get_region(src).get_used_rect()
				if fall_only and i==0:
					var old_region:Rect2i=cells[side]
					crop=Rect2i(Vector2i(PIVOT-anchors[side]),old_region.size)
				if not crop.has_area() or not Rect2i(1,1,CELL-2,CELL-2).encloses(crop):
					push_error("Missing or clipped pose %d, direction %d" % [frame,side])
					quit(1)
					return
				if cursor.x+crop.size.x+1>2048:
					cursor=Vector2i(1,bottom+1)
				cells.append(Rect2i(cursor,crop.size))
				anchors.append(PIVOT-Vector2(crop.position))
				crop.position += src.position
				var sprite := pigment.get_region(crop)
				var spec := surface.get_region(crop)
				if fall_only and i==0:
					sprite=sheets[0].get_region(cells[side]);spec=sheets[1].get_region(cells[side])
				else:woodcut(sprite,spec,crop.position)
				sheets[0].blit_rect(sprite,Rect2i(Vector2i.ZERO,crop.size),cursor)
				sheets[1].blit_rect(spec,Rect2i(Vector2i.ZERO,crop.size),cursor)
				cursor.x += crop.size.x+2
				bottom=maxi(bottom,cursor.y+crop.size.y+1)
			frame += 1
		print("Baked ",clip," through frame ",frame)
	if fall_only:shadow.close()
	var dest := ProjectSettings.globalize_path("res://").path_join("art/").simplify_path()
	if bottom>4096:
		push_error("Atlas exceeds page size")
		quit(1)
		return
	var atlas := Resource.new()
	var stem := kind if kind=="amphisbaena" else kind+"_turn"
	atlas.set_meta("clips",offsets)
	atlas.set_meta("cells",cells)
	atlas.set_meta("anchors",anchors)
	if ResourceSaver.save(atlas,dest.path_join(stem+".tres"))!=OK:
		quit(1)
		return
	print(cells.size()," sprites, 2048 x ",bottom)
	for layer in views.size():
		var file := dest.path_join(stem+("_spec" if layer else "")+".png")
		sheets[layer].crop(2048,bottom)
		if sheets[layer].save_png(file)!=OK:
			push_error(file)
			quit(1)
			return
		print(file)
	for view:SubViewport in views:view.queue_free()
	await process_frame
	quit()

func cell_origin(i: int, columns: int) -> Vector2:
	return Vector2(i%columns,floori(float(i)/columns))*CELL

# Quantize after coverage sampling. The screen stays registered to the
# figure's ground origin even when a moving limb changes the crop.
const DOTS := [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
func woodcut(src: Image, spec: Image, offset: Vector2i) -> void:
	var raw := src.duplicate() as Image
	var size := src.get_size()
	for y in size.y:
		for x in size.x:
			var c := raw.get_pixel(x,y)
			if c.a<.36:
				src.set_pixel(x,y,Color.TRANSPARENT)
				spec.set_pixel(x,y,Color.TRANSPARENT)
				continue
			var m := spec.get_pixel(x,y)
			var coverage := maxf(.5,c.a)
			m = m/coverage
			m.a = 1.
			spec.set_pixel(x,y,m)
			c = c/coverage
			var tone := c.get_luminance()
			var edge := 0
			for dir in [Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT]:
				var p: Vector2i = Vector2i(x,y)+dir
				if p.x<0 or p.y<0 or p.x>=size.x or p.y>=size.y or raw.get_pixelv(p).a<.36:
					edge += 1
			var threshold: float = (DOTS[((y+offset.y)%4)*4+(x+offset.x)%4]+.5)/16.
			var level := tone*(.7 if edge>0 and tone<.48 else 1.)
			var value := clampf(floor((level-.035)*7.+threshold)/7.+.045,.045,1.)
			var ink := Color(.045,.044,.058)
			var hue := c/maxf(.05,tone)
			var rgb := ink.lerp(hue*value,smoothstep(.02,.18,value))
			src.set_pixel(x,y,Color(rgb.r,rgb.g,rgb.b,1.))