extends SceneTree
# Offline only. Read the original model and rebake Abbey4 sheets.
const CLIPS={"Idle":16,"Walk":20,"Strike":60,"Recoil":8,"Fall":2}
var actors: Array[Node3D] = []
const CELL := 128
const SIDES := 8
const PIVOT := Vector2(64,78)
var views: Array[SubViewport] = []
var sheets: Array[Image] = []
var cells: Array[Rect2i] = []
var anchors := PackedVector2Array()
var cursor := Vector2i(1,1)
var bottom := 1

func _initialize():
	await process_frame
	var kind:="penitent"
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path("res://../asset_sources/assets/penitent.glb").simplify_path(),state)!=OK:
		quit(1)
		return
	var scene:=doc.generate_scene(state)
	var clips:=CLIPS
	var offsets := {}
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
	float light = .73+.46*key+.12*max(0.,n.y)*rim;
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
		ALBEDO=vec3(.5+.5*n.xy,horn);
		if(kind==1) ALBEDO=vec3(.04+.51*metal,.87,.16*horn);
		if(kind==3) ALBEDO=vec3(.12+.46*horn,.53,horn);
	} else {
		vec3 base = pigment*(.10+floor(light*6.)/6.)*(1.-.53*rim);
		base += smoothstep(.79,1.,key)*vec3(.09,.13,.105);
		ALBEDO = base;
	}
}
"""
	paint.set_shader_parameter("kind",2)
	for side in SIDES:
		var turntable := Node3D.new()
		group.add_child(turntable)
		var pivot := cell_origin(side,4)+PIVOT-Vector2.ONE*CELL*2
		turntable.position = Vector3(pivot.x,0,pivot.y)/15.
		var model: Node3D = scene.duplicate()
		turntable.add_child(model)
		if kind=="amphisbaena":
			var anim: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			model.set_meta("animator",anim)
		actors.append(model)
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = paint
	await process_frame
	scene.free()
	var frame := 0
	for clip in clips:
		offsets[clip] = Vector2i(frame,clips[clip])
		for i in clips[clip]:
			await process_frame
			for side in SIDES:
				set_pose(actors[side],kind,clip,i,TAU*side/SIDES)
			await RenderingServer.frame_post_draw
			var pigment := views[0].get_texture().get_image()
			var surface := views[1].get_texture().get_image()
			pigment.convert(Image.FORMAT_RGBA8)
			surface.convert(Image.FORMAT_RGBA8)
			for side in SIDES:
				var src := Rect2i(Vector2i(cell_origin(side,4)),Vector2i.ONE*CELL)
				var crop := pigment.get_region(src).get_used_rect()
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
				woodcut(sprite,spec,crop.position)
				sheets[0].blit_rect(sprite,Rect2i(Vector2i.ZERO,crop.size),cursor)
				sheets[1].blit_rect(spec,Rect2i(Vector2i.ZERO,crop.size),cursor)
				cursor.x += crop.size.x+2
				bottom=maxi(bottom,cursor.y+crop.size.y+1)
			frame += 1
		print("Baked ",clip," through frame ",frame)
	var dest := "res://art/"
	if bottom>4096:
		push_error("Atlas exceeds page size")
		quit(1)
		return
	var atlas := Resource.new()
	var stem := kind if kind=="amphisbaena" else kind+"_turn"
	atlas.set_meta("clips",offsets)
	atlas.set_meta("directions",SIDES)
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


	# Disconnected fragments from the tips of the mask can survive MSAA.
	# Keep the connected silhouette and its matching normal pixels.
	var seen:=BitMap.new()
	seen.create(size)
	var largest:=PackedVector2Array()
	for y in size.y:
		for x in size.x:
			if seen.get_bit(x,y) or src.get_pixel(x,y).a==0.:continue
			var island:=PackedVector2Array([Vector2(x,y)])
			seen.set_bit(x,y,true)
			var k:=0
			while k<island.size():
				var p:=Vector2i(island[k])
				k+=1
				for dy in range(-1,2):
					for dx in range(-1,2):
						var q:=p+Vector2i(dx,dy)
						if q.x<0 or q.y<0 or q.x>=size.x or q.y>=size.y:continue
						if seen.get_bitv(q) or src.get_pixelv(q).a==0.:continue
						seen.set_bitv(q,true)
						island.append(q)
			if island.size()>largest.size():
				var previous:=largest
				largest=island
				island=previous
			for p in island:
				src.set_pixelv(Vector2i(p),Color.TRANSPARENT)
				spec.set_pixelv(Vector2i(p),Color.TRANSPARENT)

func set_pose(actor:Node3D,_kind:String,clip:String,i:int,angle:float) -> void:
	var t:float=float(i)/(CLIPS[clip]-1)
	var cycle:float=TAU*i/CLIPS[clip]
	var walk:=clip=="Walk"
	var jump:=clip=="Strike"
	var coil:=smoothstep(0.,.29,t)*(1.-smoothstep(.30,.42,t)) if jump else 0.
	var fly:=smoothstep(.30,.45,t)*(1.-smoothstep(.57,.93,t)) if jump else 0.
	var land:=sin(PI*clampf((t-.75)/.25,0.,1.)) if jump else 0.
	var recoil:=sin(t*PI) if clip=="Recoil" else 0.
	var hip:=Vector3(0,.52-.15*coil-.09*land,-.28-.12*coil)
	var pitch:=.98+.30*coil+.42*fly-.34*recoil+.16*land+.045*sin(cycle*2.)
	var spine:=Basis(Vector3.RIGHT,pitch)
	var shoulder:=hip+spine*Vector3.UP*.62
	actor.get_node("Ribs").transform=Transform3D(spine,hip)
	actor.get_node("Mask").transform=Transform3D(Basis(Vector3.RIGHT,.32+.24*coil-.26*recoil),hip+spine*Vector3.UP*.76)
	for s in [-1,1]:
		var suffix:="L" if s==1 else "R"
		var beat:=cycle+(PI if s<0 else 0.)
		var step:=sin(beat) if walk else 0.
		var lift:=maxf(0.,cos(beat)) if walk else 0.
		var arm:=shoulder+Vector3(.23*s,.035*s*step,.06*s*step)
		var fist:=Vector3(.50*s,.055+.21*lift,.60+.35*step-.18*coil)
		fist=fist.lerp(arm+Vector3(.18*s,.02,1.08),fly)
		var axis:=Vector3(s*.47,.86,.06)
		var basis:=Basis(Quaternion(axis.normalized(),(fist-arm).normalized())).scaled(Vector3.ONE*clampf(arm.distance_to(fist)/axis.length(),.74,1.18))
		actor.get_node("Claw"+suffix).transform=Transform3D(basis,arm)
		var rear:=sin(beat+PI*.78) if walk else 0.
		actor.get_node("Paw"+suffix).transform=Transform3D(Basis(Vector3.RIGHT,.38+.58*rear+.93*fly+.38*coil),hip+Vector3(s*.14,.06*absf(rear),0))
	actor.transform=Transform3D(Basis(Vector3.UP,PI*.5-angle).scaled(Vector3.ONE*1.36),Vector3.UP*(.45*fly+.04*absf(sin(cycle))*float(walk)))
