extends Node3D

const KNIGHT = preload("res://assets/warden.glb")
const DEMON = preload("res://assets/penitent.glb")
const CANTOR = preload("res://assets/cantor.glb")
const DRAGON = preload("res://assets/amphisbaena.glb")
const REGENT = preload("res://assets/regent.glb")
const PAINT = preload("res://patina.gdshader")
const UP := Vector3.UP
var game
var king: Node3D
var hero: Node3D
var actor := {}
var particles: Array[Dictionary] = []
var tracer := ImmediateMesh.new()
var nave := preload("res://sanctuary.gd").new()
var shadows := {}


func world(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x/30.,height,point.y/30.)

func _model(scene: PackedScene, metal: float, tag: float, dye := Vector3.ONE) -> Node3D:
	var root: Node3D = scene.instantiate()
	add_child(root)
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("metal",metal)
	mat.set_shader_parameter("tag",tag)
	mat.set_shader_parameter("dye",dye)
	root.set_meta("paint",mat)
	for part in root.find_children("*","MeshInstance3D",true,false):
		part.material_override = mat
	return root

func _ready() -> void:
	nave.game = game
	add_child(nave)
	king = _model(REGENT,.14,.51,Vector3(1.,.96,.89))
	king.position = world(game.REGENT)
	king.scale = Vector3.ONE*3.
	hero = _model(KNIGHT,.72,.4,Vector3(.88,.9,.98))
	hero.scale = Vector3(.84,.99,.86)
	var strokes := MeshInstance3D.new()
	strokes.mesh = tracer
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("unpainted",true)
	strokes.material_override = m
	add_child(strokes)

func _disc(color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 1.
	shape.bottom_radius = 1.
	shape.height = .004
	shape.radial_segments = 12
	node.mesh = shape
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("dye",Vector3(color.r,color.g,color.b))
	node.material_override = mat
	add_child(node)
	return node

func _shadow(figure: Node3D,radius: float) -> void:
	if not shadows.has(figure):
		shadows[figure] = _disc(Color("121011"))
	var disc: MeshInstance3D = shadows[figure]
	disc.position = Vector3(figure.position.x,.029,figure.position.z)
	disc.scale = Vector3(radius,1.,radius*.48)
	if figure!=hero:
		var ray := disc.position-world(game.player+game.flame_offset)
		ray.y=0.
		var projection: float=radius*game.flame_power*.68*smoothstep(0.,2.,ray.length())
		disc.position+=ray.normalized()*projection
		disc.rotation.y=atan2(-ray.z,ray.x)
		disc.scale=Vector3(radius*.82+projection,1.,radius*.68)
	else:
		disc.position-=world(game.flame_offset*.25)

func sync_world(_dt: float) -> void:
	var t: float = game.clock
	nave.animate(t)
	king.get_meta("paint").set_shader_parameter("visitor",game.player)
	_warden(world(game.player),t)
	_shadow(hero,.59)
	for d in actor.keys():
		if d not in game.enemies:
			if shadows.has(actor[d]):
				shadows[actor[d]].queue_free()
				shadows.erase(actor[d])
			actor[d].queue_free()
			actor.erase(d)
	for d in game.enemies:
		_penitent(d,t)
		_shadow(actor[d],.78 if d.elite else .56)
	_marks()

func _warden(p: Vector3,t: float) -> void:
	var run := 0. if game.dodge>0. else minf(1.,game.velocity.length()/120.)
	var step := sin(float(game.stride)) * run
	var defend := 1.0 if game.guard else 0.
	var swing: float = game.swing
	var reach := smoothstep(.415,.285,swing)*smoothstep(.0,.11,swing)
	var progress := smoothstep(.285,.135,swing)
	var sweep: float = game.Cut.azimuth(game.cut,progress)
	var lift: float = game.Cut.lift(game.cut,progress)*reach
	if game.cut==game.Cut.THRUST:
		sweep = .21
	var dash := 1. if game.dodge>0. else 0.
	hero.position = p + UP*(game.jump_height()/30.+absf(step)*.049+.013*sin(4*t))
	var facing := atan2(game.direction.x,game.direction.y)
	# Quarter turn toward the viewer during the opening tableau.
	if game.phase==game.Phase.READY and not game.aimed:
		facing = 1.14
	hero.rotation.y = facing+reach*sweep*.28
	hero.rotation.x = .075*dash + .14*defend - game.injury*.32
	if game.hp<=0:
		hero.rotation.x = -smoothstep(0,.67,game.phase_time)*1.58
		hero.position.y += .18
	hero.get_node("BootR").rotation.x = -.52*step-.97*dash
	hero.get_node("BootL").rotation.x = .52*step+.24*dash
	hero.get_node("Mantle").rotation.x = .21+.066*sin(5*t)+.37*run+.21*dash
	hero.get_node("Visor").rotation.y = -reach*sweep*.23+.042*sin(2*t)
	hero.get_node("ArmR").rotation = Vector3(.13*step+lerpf(.68,.25,reach)-lift*.55,-.195*(1.-reach)+sweep*reach,-.16*reach)
	hero.get_node("ArmR").scale.z = 1.24+(.36*reach if game.cut==game.Cut.THRUST else 0.)
	hero.get_node("ArmL").rotation = Vector3(-.14*step-.55*defend,lerpf(-.6*sin(facing),-.12,defend),.049*defend)
	if dash>0. and swing<=0.:
		if not game.guard:
			hero.get_node("ArmL").rotation=Vector3(-.2,.92,1.05)
	hero.get_meta("paint").set_shader_parameter("hurt",game.injury*.51)

func _penitent(d,t: float) -> void:
	if not actor.has(d):
		if d.elite:
			actor[d] = _model(DRAGON,.13,.6,Vector3(.73,.88,.79))
			var animator: AnimationPlayer = actor[d].find_child("AnimationPlayer",true,false)
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			actor[d].set_meta("animator",animator)
		elif d.cantor:
			actor[d] = _model(CANTOR,.25,.6)
		else:
			actor[d] = _model(DEMON,.11,.6,Vector3(1.15,1.06,1.))
	var figure: Node3D = actor[d]
	var face: Vector2 = d.strike if d.mode in ["wind","lunge"] or (d.dragon and d.mode=="recover") else game.player-d.pos
	var gait := sin(float(d.stride)*1.5) if d.mode=="walk" else 0.
	var wind: float = 1.-float(d.timer)/(game.BITE_WIND if d.elite else game.WIND) if d.mode=="wind" else 0.
	var chant: float = 1.-float(d.timer)/game.CHANT if d.mode=="chant" else 0.
	var leap := 1. if d.mode=="lunge" else clampf((float(d.timer)-.21)*3.58,0.,1.) if d.mode=="recover" else 0.
	var dead := 1.-float(d.timer)/.55 if d.mode=="dead" else 0.
	var flinch := clampf(d.hurt/.12,0,1)
	var paint: ShaderMaterial = figure.get_meta("paint")
	paint.set_shader_parameter("tag",game.actor_tag(d))
	paint.set_shader_parameter("intent",wind+chant)
	paint.set_shader_parameter("hurt",flinch)
	figure.position = world(d.pos,absf(gait)*.05-.23*dead)
	if d.elite:
		_dragon(figure,d,face,dead)
		return
	figure.scale = Vector3.ONE*1.14
	if d.cantor:
		figure.position.y += .26+.089*sin(t*3.36)
		var lift := smoothstep(.01,.45,chant)
		if d.mode=="recover":
			lift = smoothstep(0.,.47,d.timer)
		figure.rotation = Vector3(-.12-.13*lift-dead*1.35,clampf(atan2(face.x,absf(face.y))*.42,-.57,.57),0)
		figure.get_node("Mask").rotation.x = -.21+.09*sin(t*3.2)-lift*.44
		for side in [-1,1]:
			var arm: Node3D = figure.get_node("SleeveR" if side<0 else "SleeveL")
			arm.rotation = Vector3(-.12,0,side*(.21+lift*1.24+.09*sin(t*3.77)))
		return
	figure.rotation = Vector3(leap*.61-.28*wind-.25*flinch-dead*1.52,atan2(face.x,face.y),.046*gait)
	figure.get_node("Mask").rotation.x = -.14+.085*sin(t*3.2+d.stride)-chant*.41
	for side in [-1,1]:
		var suffix := "R" if side<0 else "L"
		figure.get_node("Paw"+suffix).rotation.x = side*gait*.46
		figure.get_node("Claw"+suffix).rotation = Vector3(.58+leap*1.34-wind*.57-chant*.65+sin(t*3.77+side)*.13,0,side*(-.28+.3*chant-.08*gait))

func _dragon(figure: Node3D,d,face: Vector2,dead: float) -> void:
	# In the original rig skull A strikes along local -X. Sample the source
	# action directly so jaw closure at 45% coincides with the damage frame.
	figure.rotation = Vector3(0.,atan2(face.x,face.y)+PI*.5,dead*1.27)
	figure.scale = Vector3.ONE*.66
	var animator: AnimationPlayer = figure.get_meta("animator")
	var clip := "Idle"
	var cycle := fmod(float(game.clock),2.5)/2.5
	match d.mode:
		"walk":
			clip = "Walk"
			cycle = fposmod(d.stride/3.34,1.)
		"wind":
			clip = "Bite"
			cycle = (1.-float(d.timer)/game.BITE_WIND)*.375
		"lunge":
			clip = "Bite"
			cycle = .375+(.21-float(d.timer))
		"recover":
			clip = "Bite"
			cycle = .45+.55*(1.-float(d.timer)/.47)
	if animator.current_animation != clip:
		animator.play(clip)
	animator.seek(clampf(cycle,0.,.9999)*animator.get_animation(clip).length,true)
	animator.advance(0.)

func advance(dt: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		var particle := particles[i]
		particle.t -= dt
		particle.v.y -= 9.0*dt
		particle.p += particle.v*dt
		if particle.t<=0 or particle.p.y<.0:
			particles.remove_at(i)

func burst(at: Vector2, axis: Vector2, gold: bool) -> void:
	for i in 21:
		var v := axis.rotated(randf_range(-1.29,1.29))*randf_range(1.,4.7)
		particles.append({"p":world(at+Vector2(0,22),1.2),"v":Vector3(v.x,randf_range(-1.8,3.8),v.y),"t":randf_range(.1,.45),"color":Color("f9d880") if gold else Color("ad2418")})

func afterimage(at: Vector2, facing: Vector2) -> void:
	particles.append({"p":world(at,.23),"v":Vector3(-facing.x,.9,-facing.y),"t":.24,"color":Color("898169")})

func _stroke(a: Vector3,b: Vector3,c: Color) -> void:
	tracer.surface_set_color(c)
	tracer.surface_add_vertex(a)
	tracer.surface_add_vertex(b)

func _arc(p: Vector3,r: float,a: float,b: float,c: Color) -> void:
	for i in 32:
		var x := lerpf(a,b,i/32.)
		var y := lerpf(a,b,(i+1)/32.)
		_stroke(p+Vector3(cos(x),0,sin(x))*r,p+Vector3(cos(y),0,sin(y))*r,c)

func _marks() -> void:
	tracer.clear_surfaces()
	tracer.surface_begin(Mesh.PRIMITIVE_LINES)
	var angle: float = game.direction.angle()
	if game.swing>0.11 and game.swing<.285:
		var leading := clampf((.285-float(game.swing))/.15,0.,1.)
		var origin := world(game.player,1.11+game.jump_height()/30.)
		if game.cut==game.Cut.THRUST:
			var dir := Vector3(cos(angle),0,sin(angle))
			_stroke(origin+dir*.5,origin+dir*3.5,Color("fff9dc"))
		else:
			var reach: float=game.Cut.REACH/30.
			for i in 82:
				var portion := i/81.*leading
				var a: float=angle+game.Cut.azimuth(game.cut,portion)
				var axis := Vector3(cos(a),0,sin(a))
				var height: float=game.Cut.lift(game.cut,portion)/3.
				var root := origin+axis*.65
				var tip := origin+axis*reach+UP*height
				_stroke(root.lerp(tip,.85 if i<47 else .32),tip,Color("fff4df"))
	for d in game.enemies:
		if d.mode=="chant":
			var at := world(d.mark,.083)
			_arc(at,game.BLAST_RADIUS/30.,0.,TAU*(1.-d.timer/game.CHANT),Color("c4a06a"))
			for j in 8:
				var ray := Vector3(cos(PI*j/4.),0,sin(PI*j/4.))
				_stroke(at+ray*.54,at+ray*1.8,Color("b69463"))
	for particle in particles:
		_stroke(particle.p,particle.p-particle.v*.047,particle.color)
	# Always submit a valid line list, including quiet frames.
	_stroke(Vector3(0,-2,0),Vector3(0,-3,0),Color.BLACK)
	tracer.surface_end()
