extends SceneTree

# Offline data bake. Run with Godot --headless --script res://tools/bake_specular.gd
# R = reflection strength, G = gloss, B = brass tint, A = silhouette coverage.
# Maps share the dimensions and pivots of their corresponding artwork.
var damp := FastNoiseLite.new()

func _initialize() -> void:
	damp.seed = 531
	damp.frequency = 0.021
	damp.fractal_octaves = 4
	for asset in ["ossuary", "knight", "penitent", "cantor", "relics", "regent"]:
		if OS.get_cmdline_user_args().size() and asset not in OS.get_cmdline_user_args():
			continue
		var source := Image.load_from_file(ProjectSettings.globalize_path("res://art/%s.png" % asset))
		if source == null or source.is_empty():
			quit(1)
			return
		var size := source.get_size()
		var map := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
		for y in size.y:
			for x in size.x:
				var c := source.get_pixel(x,y)
				if c.a == 0.0:
					continue
				var uv := Vector2(x,y) / Vector2(size)
				var data := surface(asset, c, uv)
				map.set_pixel(x,y,Color(data.x,data.y,data.z,c.a))
		var path := "res://art/%s_spec.png" % asset
		if map.save_png(path) != OK:
			push_error("Cannot write " + path)
			quit(1)
			return
		print(path, " ", size)
	quit()

func surface(asset: String, c: Color, uv: Vector2) -> Vector3:
	var l := c.get_luminance()
	# Keep red fabric, painted markings and deep crevices matte.
	var cloth := smoothstep(0.13,0.40, (c.r-c.g)/maxf(0.055,c.r))
	var exposed := (1.0-cloth)*smoothstep(0.06,0.38,l)
	match asset:
		"regent":
			return Vector3(exposed*0.34,0.44,0.29)
		"knight":
			return Vector3(0.96*exposed,0.84,0.16*cloth)
		"penitent":
			var horn := smoothstep(0.31,0.67,l)
			return Vector3(exposed*(0.14+0.42*horn),0.32+0.35*horn,0.15)
		"cantor":
			var gilt := smoothstep(0.01,0.13,c.g-c.b)
			return Vector3(exposed*(0.16+0.69*gilt),0.49+0.27*gilt,gilt)
		"relics":
			if uv.x < 0.333:
				return Vector3(exposed*0.23,0.32,0.21)
			if uv.x < 0.667:
				# Only the ironwork below the brazier flame.
				var iron := smoothstep(0.33,0.47,uv.y)*(1.0-smoothstep(0.22,0.54,c.r-c.g))
				return Vector3(iron*0.72*smoothstep(0.08,0.41,l),0.64,0.69)
			return Vector3(0.88*exposed,0.76,0.19)
		"ossuary":
			var p := uv*Vector2(800,450)
			if p.y < 151:
				var gate := float(absf(p.x-400)<66)
				return Vector3(exposed*(0.08+0.33*gate),0.35+0.26*gate,0.24)
			var radius := ((p-Vector2(400,274))*Vector2(1.0,1.22)).length()
			var brass := (1.0-smoothstep(113.0,124.0,radius))*smoothstep(0.03,0.115,c.r-c.b)
			var wet := smoothstep(-0.02,0.55,damp.get_noise_2d(p.x,p.y*2.7))
			var slab := smoothstep(0.115,0.34,l)*(1.0-cloth)
			return Vector3(slab*lerpf(0.06+0.46*wet,0.82,brass),lerpf(0.23+0.48*wet,0.77,brass),brass)
	return Vector3.ZERO
