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
