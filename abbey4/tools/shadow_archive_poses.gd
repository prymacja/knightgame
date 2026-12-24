extends RefCounted

# Counts are stored alongside each atlas, so combat can play a complete
# motion over its own time window, independently of the capture rate.
const CLIPS := {
	"amphisbaena":{"Idle":40, "Walk":20, "Bite":32},
	"warden":{"Idle":24,"Walk":16,"Guard":16,"Cut":12,"Return":12,"Step":7,"Fall":12},
	"penitent":{"Idle":24,"Walk":16,"Strike":24,"Recoil":8,"Fall":12},
	"cantor":{"Idle":24,"Walk":16,"Chant":28,"Recoil":8,"Fall":12}
}

static func set_pose(actor: Node3D, kind: String, clip: String, i: int, angle: float) -> void:
	var count: int = CLIPS[kind][clip]
	var phase := i/float(count)
	var progress := i/float(count-1)
	var wave := sin(phase*TAU)
	var gait := wave if clip=="Walk" else 0.
	var fall := smoothstep(.0,.84,progress) if clip=="Fall" else 0.
	var recoil := sin(PI*sqrt(progress)) if clip=="Recoil" else 0.
	var yaw := PI*.5-angle
	var pitch := -1.53*fall - .36*recoil
	var roll := .04*gait
	var elevation := .055*absf(gait)+.19*fall
	var scale_by := Vector3.ONE*1.14
	match kind:
		"amphisbaena":
			scale_by = Vector3.ONE*.66
			yaw += PI*.5
			var anim: AnimationPlayer = actor.get_meta("animator")
			if anim.current_animation!=clip:
				anim.play(clip)
			anim.seek(i/16.,true)
			anim.advance(0.)
			# Share the exact anatomical fold with the sprite and shadow bakes.
			var fold:=amphisbaena_fold(clip,progress)
			for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
				if mesh.mesh.has_meta("gathered_wing_vertices"):
					mesh.set_blend_shape_value(0,fold)
			var rigs:=actor.find_children("*","Skeleton3D",true,false)
			if not rigs.is_empty():
				var rig:Skeleton3D=rigs[0]
				for suffix in ["A","B"]:
					var bone:=rig.find_bone("Wing."+suffix)
					if bone<0:continue
					# Relax the rigid animated wing toward its attached rest
					# transform; the skinning-space fan morph does the folding.
					rig.set_bone_pose(bone,rig.get_bone_pose(bone).interpolate_with(rig.get_bone_rest(bone),fold))

		"warden":
			scale_by = Vector3(.96,1.,.97)
			var defend := 1. if clip=="Guard" else 0.
			var step := sin(PI*progress) if clip=="Step" else 0.
			var cut := clip in ["Cut","Return"]
			var reach := smoothstep(.0,.27,progress)*(1.-smoothstep(.76,1.,progress)) if cut else 0.
			var arc := lerpf(-1.32,1.58,smoothstep(.26,.75,progress))*(1. if clip=="Cut" else -1.)
			yaw += arc*.27*reach
			pitch += .14*defend+.53*step+.14*reach
			actor.get_node("BootR").rotation.x = -.52*gait-.42*step
			actor.get_node("BootL").rotation.x = .52*gait+.48*step
			actor.get_node("Mantle").rotation.x = .15+.08*wave+(.37 if clip=="Walk" else 0.)+.47*step
			actor.get_node("Visor").rotation = Vector3(.04*wave,-.23*arc*reach+.06*wave,0)
			actor.get_node("ArmR").rotation = Vector3(-.04+.15*gait+.04*wave+.54*reach,-.32+(.32+arc)*reach,-.12*reach)
			actor.get_node("ArmL").rotation = Vector3(-.14*gait-.36*defend+.04*wave,-.42+.18*defend,.08*defend)
		"penitent":
			var strike := clip=="Strike"
			var wind := smoothstep(0.,.49,progress)*(1.-smoothstep(.49,.57,progress)) if strike else 0.
			var leap := smoothstep(.49,.57,progress)*(1.-smoothstep(.62,1.,progress)) if strike else 0.
			scale_by = Vector3(1.25,1.08,1.45)
			pitch += .13+.33*leap-.31*wind+.03*wave
			actor.get_node("Mask").rotation.x = -.27+.1*wave+.23*wind
			for side in [-1,1]:
				var suffix := "R" if side<0 else "L"
				actor.get_node("Paw"+suffix).rotation.x = side*(.18+gait*.46)
				actor.get_node("Claw"+suffix).rotation = Vector3(.61+.72*leap-.91*wind+.21*side+.19*side*gait+.09*wave,-side*(.31+.46*leap),side*(.04+wind*.49-.09*gait))
		"cantor":
			scale_by = Vector3(1.22,1.12,1.28)
			var lift := smoothstep(.0,.38,progress)*(1.-smoothstep(.69,1.,progress)) if clip=="Chant" else 0.
			elevation += .23+.09*wave+.12*lift
			pitch -= .10+.13*lift
			actor.get_node("Mask").rotation.x = -.16+.12*wave-lift*.44
			for side in [-1,1]:
				var arm: Node3D = actor.get_node("SleeveR" if side<0 else "SleeveL")
				arm.rotation = Vector3(-.12,-side*.54,side*(.21+lift*1.24+.12*wave))
	actor.transform = Transform3D(Basis.from_euler(Vector3(pitch,yaw,roll))*Basis.from_scale(scale_by),Vector3.UP*elevation)


static func amphisbaena_fold(clip:String,progress:float)->float:
	return 1.-smoothstep(.02,.33,progress)*(1.-smoothstep(.51,.91,progress)) if clip=="Bite" else 1.

# The archived rig has rigid Wing.A/B weight sets in one vertex-colored
# mesh. Create a true skinning-space target: each wing's wrist and finger
# assembly sweeps against the torso while the membrane pleats to its
# inner seam. No pigment recoloring or camera-dependent hiding. The
# fully open animation comes from the untouched archived bind geometry.
static func prepare_amphisbaena_wings(actor:Node3D)->void:
	for model:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		var rig:=model.get_node_or_null(model.skeleton) as Skeleton3D
		if rig==null or model.skin==null:continue
		var source:=model.mesh
		if source.has_meta("gathered_wing_vertices"):continue
		assert(source.get_surface_count()==1,"Archived dragon must have the single skinned vertex-colored surface")
		var base:=source.surface_get_arrays(0)
		var vertices:PackedVector3Array=base[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=base[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=base[Mesh.ARRAY_TANGENT]
		var colors:PackedColorArray=base[Mesh.ARRAY_COLOR]
		var bones:PackedInt32Array=base[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=base[Mesh.ARRAY_WEIGHTS]
		var target:=vertices.duplicate()
		var target_normals:=normals.duplicate()
		var target_tangents:=tangents.duplicate()
		var n:=int(bones.size()/vertices.size())
		var wing_indices:=[rig.find_bone("Wing.A"),rig.find_bone("Wing.B")]
		var count:=0
		var panel_count:=0
		var panel_vertices:={}
		for k in vertices.size():
			var wing:=-1
			for i in n:
				if weights[k*n+i]<.999:continue
				var bind:=bones[k*n+i]
				var idx:=model.skin.get_bind_bone(bind)
				if idx<0:idx=rig.find_bone(model.skin.get_bind_name(bind))
				if idx in wing_indices:wing=idx;break
			if wing<0:continue
			count+=1
			var root:=rig.get_bone_global_rest(wing).origin
			var side:=signf(root.z)
			var delta:=vertices[k]-root
			# Archived root/wrist direction rises into a fan. Map it
			# lengthwise down the spine, with a narrow raised skin ridge.
			# X is axial, Y elevation, and Z the opposite flanks.
			var sweep:=Basis(Vector3(.64,.02,-side*.06),Vector3(-.40,.18,side*.07),Vector3(-side*.11,side*.04,.18))
			var d:=sweep*delta
			# The source membrane swatch is exactly (8847,10158,4522)
			# in glTF normalized 16-bit vertex colors (quantized by
			# Godot's imported color array). Its full fold is an axial
			# seam with zero area, entirely within the finger bundle.
			var membrane:=absf(colors[k].r-.13333)<.006 and absf(colors[k].g-.15686)<.006 and absf(colors[k].b-.07059)<.006
			if membrane:
				d.y=.10
				d.z=side*.16
				panel_count+=1
				panel_vertices[k]=true
			target[k]=root+d
			target_normals[k]=(sweep.inverse().transposed()*normals[k]).normalized()
			var tangent:=(sweep*Vector3(tangents[k*4],tangents[k*4+1],tangents[k*4+2])).normalized()
			for i in 3:target_tangents[k*4+i]=tangent[i]
		assert(count==1280 and panel_count==176,"Archived wing/membrane topology mismatch: %d / %d"%[count,panel_count])
		var panel_faces:=0
		var indices:PackedInt32Array=base[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			var a:=indices[i];var b:=indices[i+1];var c:=indices[i+2]
			if panel_vertices.has(a) and panel_vertices.has(b) and panel_vertices.has(c):
				panel_faces+=1
				assert((target[b]-target[a]).cross(target[c]-target[a]).length_squared()<1e-12,"A folded membrane face retains area")
		assert(panel_faces==80,"All 80 archived membrane triangles must fully pleat")
		var shape:=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=target
		shape[Mesh.ARRAY_NORMAL]=target_normals
		shape[Mesh.ARRAY_TANGENT]=target_tangents
		var folded:=ArrayMesh.new()
		folded.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
		folded.add_blend_shape("Gathered wing")
		folded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[shape])
		folded.surface_set_material(0,source.surface_get_material(0))
		folded.set_meta("gathered_wing_vertices",target)
		model.mesh=folded

const PENITENT_CLIPS={"Idle":16,"Walk":20,"Strike":60,"Recoil":8,"Fall":2}
static func penitent_pose(actor:Node3D,clip:String,i:int) -> void:
	var t:float=float(i)/(PENITENT_CLIPS[clip]-1)
	var cycle:float=TAU*i/PENITENT_CLIPS[clip]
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
	actor.transform=Transform3D(Basis(Vector3.UP,PI*.5).scaled(Vector3.ONE*1.36),Vector3.UP*(.45*fly+.04*absf(sin(cycle))*float(walk)))
