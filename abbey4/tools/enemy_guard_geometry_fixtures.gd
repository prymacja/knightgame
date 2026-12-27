extends RefCounted
# Original posed mesh contact centres, world units. Test-only oracle.
# Source: asset_sources/guard_contact_points.py; active joints sampled
# from the existing geometry, not the broad silhouette or a body cylinder.
const DATA := {
	# Archived Amphisbaena rig is unavailable on this Blender version. The
	# east-facing visible forward jaw pixel centres are manually registered
	# from the approved native Bite atlas (frames 9–15); east/west audit only.
	"dragon": [Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,34,58), Vector3(0,38,56), Vector3(0,44,55), Vector3(0,50,54), Vector3(0,62,38), Vector3(0,64,32)],
	"drake": [Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.418, 48.38), Vector3(0.0, 36.024, 47.747), Vector3(0.0, 35.332, 46.673), Vector3(0.0, 34.378, 45.228), Vector3(0.0, 33.088, 43.331), Vector3(0.0, 31.529, 41.28), Vector3(0.0, 29.847, 39.388), Vector3(0.0, 28.275, 37.919), Vector3(0.0, 27.113, 37.06), Vector3(0.0, 27.014, 37.129), Vector3(0.0, 30.851, 40.338), Vector3(0.0, 36.859, 45.967), Vector3(0.0, 42.207, 51.946), Vector3(0.0, 45.62, 56.5), Vector3(0.0, 46.821, 58.831), Vector3(0.0, 46.953, 60.297), Vector3(0.0, 46.411, 60.845), Vector3(0.0, 45.419, 60.048), Vector3(0.0, 44.128, 58.13), Vector3(0.0, 42.565, 55.932), Vector3(0.0, 40.856, 53.679), Vector3(0.0, 39.172, 51.589), Vector3(0.0, 37.726, 49.886), Vector3(0.0, 36.754, 48.785), Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.48, 48.48)],
	"giant_snake": [Vector3(15.083, 54.924, 15.824), Vector3(14.456, 53.628, 22.495), Vector3(12.198, 48.916, 33.116), Vector3(8.055, 39.985, 42.43), Vector3(3.801, 31.197, 46.522), Vector3(1.8, 27.125, 47.322), Vector3(1.55, 27.115, 47.322), Vector3(5.094, 33.743, 44.345), Vector3(10.934, 47.094, 32.192), Vector3(10.941, 47.01, 33.094), Vector3(8.569, 41.332, 40.823), Vector3(9.9, 44.007, 39.133), Vector3(12.324, 49.181, 32.697), Vector3(14.002, 52.688, 25.442), Vector3(14.902, 54.547, 18.427), Vector3(15.083, 54.924, 15.824)],
	"two_legged_snake": [Vector3(15.083, 57.334, 16.517), Vector3(14.456, 56.061, 23.097), Vector3(12.198, 51.382, 33.555), Vector3(8.055, 42.475, 42.675), Vector3(3.755, 33.696, 46.615), Vector3(1.719, 29.624, 47.35), Vector3(1.435, 29.613, 47.35), Vector3(5.094, 36.241, 44.273), Vector3(10.934, 49.584, 31.993), Vector3(10.941, 49.508, 33.01), Vector3(8.569, 43.828, 40.986), Vector3(9.9, 46.49, 39.457), Vector3(12.324, 51.646, 33.143), Vector3(14.002, 55.131, 26.001), Vector3(14.902, 56.966, 19.085), Vector3(15.083, 57.334, 16.517)],
	"winged_snake": [Vector3(15.083, 54.924, 15.824), Vector3(14.456, 53.628, 22.495), Vector3(12.198, 48.916, 33.116), Vector3(8.055, 39.985, 42.43), Vector3(3.801, 31.197, 46.522), Vector3(1.8, 27.125, 47.322), Vector3(1.55, 27.115, 47.322), Vector3(5.094, 33.743, 44.345), Vector3(10.934, 47.094, 32.192), Vector3(10.941, 47.01, 33.094), Vector3(8.569, 41.332, 40.823), Vector3(9.9, 44.007, 39.133), Vector3(12.324, 49.181, 32.697), Vector3(14.002, 52.688, 25.442), Vector3(14.902, 54.547, 18.427), Vector3(15.083, 54.924, 15.824)],
	"king_cobra": [Vector3(15.083, 54.924, 15.824), Vector3(14.456, 53.628, 22.495), Vector3(12.198, 48.916, 33.116), Vector3(8.055, 39.985, 42.43), Vector3(3.801, 31.197, 46.522), Vector3(1.8, 27.125, 47.322), Vector3(1.55, 27.115, 47.322), Vector3(5.094, 33.743, 44.345), Vector3(10.934, 47.094, 32.192), Vector3(10.941, 47.01, 33.094), Vector3(8.569, 41.332, 40.823), Vector3(9.9, 44.007, 39.133), Vector3(12.324, 49.181, 32.697), Vector3(14.002, 52.688, 25.442), Vector3(14.902, 54.547, 18.427), Vector3(15.083, 54.924, 15.824)],
	"wolf_strike": [Vector3(-0.0, 36.3, 39.8), Vector3(-0.0, 34.45, 39.25), Vector3(-0.0, 31.49, 38.37), Vector3(-0.0, 28.9, 37.6), Vector3(-0.0, 30.528, 38.084), Vector3(-0.0, 34.82, 39.36), Vector3(-0.0, 43.33, 37.71), Vector3(-0.0, 43.7, 37.6), Vector3(-0.0, 41.628, 38.216), Vector3(-0.0, 38.89, 39.03), Vector3(-0.0, 37.04, 39.58), Vector3(-0.0, 36.3, 39.8)],
	"wolf_leap": [Vector3(-0.0, 36.3, 39.8), Vector3(-0.0, 34.968, 38.216), Vector3(-0.0, 32.97, 34.982), Vector3(-0.0, 32.008, 33.112), Vector3(-0.0, 35.19, 44.418), Vector3(-0.0, 39.408, 52.676), Vector3(-0.0, 42.96, 55.62), Vector3(-0.0, 43.7, 52.0), Vector3(-0.0, 41.48, 44.93), Vector3(-0.0, 38.15, 36.082), Vector3(-0.0, 36.67, 38.304), Vector3(-0.0, 36.3, 39.8)],
	"dog_strike": [Vector3(0.0, 27.588, 30.248), Vector3(0.0, 26.182, 29.83), Vector3(0.0, 23.932, 29.161), Vector3(0.0, 21.964, 28.576), Vector3(0.0, 23.201, 28.944), Vector3(0.0, 26.463, 29.914), Vector3(0.0, 32.931, 28.66), Vector3(0.0, 33.212, 28.576), Vector3(0.0, 31.637, 29.044), Vector3(0.0, 29.556, 29.663), Vector3(0.0, 28.15, 30.081), Vector3(0.0, 27.588, 30.248)],
	"dog_leap": [Vector3(0.0, 27.588, 30.248), Vector3(0.0, 26.576, 29.044), Vector3(0.0, 25.057, 26.586), Vector3(0.0, 24.326, 25.165), Vector3(0.0, 26.744, 33.758), Vector3(0.0, 29.95, 40.034), Vector3(0.0, 32.65, 42.271), Vector3(0.0, 33.212, 39.52), Vector3(0.0, 31.525, 34.147), Vector3(0.0, 28.994, 27.422), Vector3(0.0, 27.869, 29.111), Vector3(0.0, 27.588, 30.248)],
	"giant_rat": [Vector3(-0.0, 30.6, 16.4), Vector3(-0.0, 29.28, 15.92), Vector3(-0.0, 27.52, 15.28), Vector3(-0.0, 26.2, 14.8), Vector3(-0.0, 30.6, 16.4), Vector3(-0.0, 35.0, 17.6), Vector3(-0.0, 33.46, 17.18), Vector3(-0.0, 31.92, 16.76), Vector3(-0.0, 31.04, 16.52), Vector3(-0.0, 30.6, 16.4)],
	"boar": [Vector3(-0.0, 47.8, 16.7), Vector3(-0.0, 45.64, 16.3), Vector3(-0.0, 43.21, 15.5), Vector3(-0.0, 41.32, 13.7), Vector3(-0.0, 40.51, 12.3), Vector3(-0.0, 48.07, 14.1), Vector3(-0.0, 59.14, 19.5), Vector3(-0.0, 58.06, 18.9), Vector3(-0.0, 53.47, 17.7), Vector3(-0.0, 50.77, 16.5), Vector3(-0.0, 48.88, 16.5), Vector3(-0.0, 47.8, 16.7)],
	"bear": [Vector3(12.2, 19.3, 2.3), Vector3(12.4, 20.913, 10.659), Vector3(12.8, 23.756, 27.604), Vector3(14.6, 19.592, 48.852), Vector3(23.2, 0.988, 79.11), Vector3(8.52, 32.756, 50.083), Vector3(15.4, 8.844, 57.689), Vector3(17.4, 2.787, 63.752), Vector3(15.2, 10.809, 60.758), Vector3(14.2, 18.058, 53.369), Vector3(12.2, 27.092, 27.755), Vector3(12.2, 19.3, 2.3)],
	"bear_second": [Vector3(-12.2, 19.3, 2.3), Vector3(-12.4, 20.913, 10.659), Vector3(-12.8, 23.756, 27.604), Vector3(-15.2, 19.607, 48.83), Vector3(-14.2, 5.087, 59.324), Vector3(-18.0, 16.837, 60.268), Vector3(-18.8, 6.59, 68.174), Vector3(-23.2, 0.988, 79.11), Vector3(-18.4, 14.91, 73.158), Vector3(-8.52, 33.564, 49.812), Vector3(-12.2, 27.092, 27.755), Vector3(-12.2, 19.3, 2.3)],
	"small_demon": [Vector3(7.8, 7.7, 27.7), Vector3(7.6, 5.08, 27.2), Vector3(6.0, -1.48, 30.4), Vector3(2.8, -5.04, 31.94), Vector3(11.0, 9.68, 31.3), Vector3(3.4, 21.06, 29.14), Vector3(-4.4, 16.7, 26.9), Vector3(-3.2, 12.22, 24.9), Vector3(4.6, 9.2, 25.8), Vector3(7.8, 7.7, 27.7)],
	"killer_hare": [Vector3(-0.0, 17.2, 17.9), Vector3(-0.0, 15.8, 17.0), Vector3(-0.0, 15.44, 16.8), Vector3(-0.0, 15.04, 16.3), Vector3(-0.0, 19.109, 17.3), Vector3(-0.0, 21.309, 24.9), Vector3(-0.0, 22.04, 24.0), Vector3(-0.0, 19.66, 21.3), Vector3(-0.0, 17.32, 17.8), Vector3(-0.0, 16.591, 17.5), Vector3(-0.0, 16.56, 17.9), Vector3(-0.0, 17.2, 17.9)],
	"tranes": [Vector3(-0.000, 27.176, 28.282), Vector3(-0.000, 24.964, 26.860), Vector3(-0.000, 24.395, 26.544), Vector3(-0.000, 23.763, 25.754), Vector3(-0.000, 30.191, 27.334), Vector3(-0.000, 33.667, 39.342), Vector3(-0.000, 34.823, 37.920), Vector3(-0.000, 31.063, 33.654), Vector3(-0.000, 27.366, 28.124), Vector3(-0.000, 26.215, 27.650), Vector3(-0.000, 26.165, 28.282), Vector3(-0.000, 27.176, 28.282)],
	"stag": [Vector3(-0.0, 36.85, 61.05), Vector3(-0.0, 40.516, 53.809), Vector3(-0.0, 41.014, 40.396), Vector3(-0.0, 32.904, 27.081), Vector3(-0.0, 24.797, 25.594), Vector3(-0.0, 24.648, 25.721), Vector3(-0.0, 24.519, 24.363), Vector3(-0.0, 24.407, 21.561), Vector3(-0.0, 24.316, 18.972), Vector3(-0.0, 24.378, 18.093), Vector3(-0.0, 24.619, 19.434), Vector3(-0.0, 24.818, 24.011), Vector3(-0.0, 24.797, 25.594), Vector3(-0.0, 30.375, 25.173), Vector3(-0.0, 38.361, 33.68), Vector3(-0.0, 41.688, 46.683), Vector3(-0.0, 39.557, 56.35), Vector3(-0.0, 36.85, 61.05)],
}
static func offset(key:String,heading:Vector2,index:int)->Vector2:
	var p:Vector3=DATA[key][clampi(index,0,DATA[key].size()-1)]
	var axis:=Vector2.from_angle(roundf(heading.angle()*8./TAU)*TAU/8.)
	var q:=axis*p.y+axis.rotated(-PI*.5)*p.x
	if key.begins_with("wolf_") or key.begins_with("dog_") or key=="small_demon":return Vector2(q.x,.5*q.y-.8660254*p.z)
	return Vector2(q.x,q.y-p.z)
static func witness(stage,d,key:String,prev:int,next:int,radius:float)->Vector2:
	if not stage.guard or not stage.inventory.can_guard() or stage.barrier<=0. or stage.broken>0. or stage.shield_lock>0. or d.ally_target!=null:return Vector2.INF
	var delta:Vector2=d.pos-stage.player
	if delta.dot(stage.direction)<=0. or not stage._clear_path(d.pos,stage.player):return Vector2.INF
	var profile:Dictionary=stage.EnemyKind.combat_profile(d)
	var reach:float=maxf(float(profile.get("contact",115. if d.dragon else 0.)),stage._contact_distance(delta.normalized(),d.radius)+5.)
	if delta.length()>reach or d.strike.dot(-delta.normalized())<=float(profile.get("alignment",.37 if d.dragon else .7)):return Vector2.INF
	var anchor:Vector2=stage.player_combat_foot()-stage.CHEST
	var angle:float=PI*.5-stage.direction.angle()
	var a:Vector2=(d.pos+offset(key,d.strike,prev)-anchor).rotated(angle)
	for frame in range(prev,next+1):
		var b:Vector2=(d.pos+offset(key,d.strike,frame)-anchor).rotated(angle)
		var n:=maxi(1,ceili(a.distance_to(b)/1.5))
		for i in range(n+1):
			var p:=a.lerp(b,float(i)/n)
			if p.y<=0.:continue
			for run:Rect2 in stage.guard_runs():
				var at:=p.clamp(run.position,run.end)
				if p.distance_squared_to(at)<=radius*radius:return at
		a=b
	return Vector2.INF
