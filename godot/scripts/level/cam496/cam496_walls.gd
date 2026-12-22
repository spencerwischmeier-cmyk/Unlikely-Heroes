extends Node
## cam496 dev probe (`--cam496-walls=x,y,z;...`, headless, never in play): Vesk stands at each spot, the view turns through 16 yaws, and
## every lens place within reach (4 m back, 2.5 m to either side, 0.3 m down to 3 m up of his neck, 0.2 m grid) that is
## outside solids and sees him is tried. Prints, per yaw: the boom the rig gets, and the least the view would have to turn (deg) for his
## head and chest to be in the picture from the best of those places. 0 = moving the camera alone is enough. A second number
## leaves out places closer than 0.9 m to his neck, where he fills the picture.
func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	for i in 700: await get_tree().physics_frame
	while Game.player == null or Game.input_locked: await get_tree().physics_frame
	var pl = Game.player; var rig = Game.cam
	var spots := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam496-walls="): spots = a.substr(15)
	var ball := SphereShape3D.new(); ball.radius = 0.16
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1; rq.exclude = [pl.get_rid()]
	for s in spots.split(";"):
		var c := s.split(","); var at := Vector3(float(c[0]), float(c[1]), float(c[2]))
		pl.global_position = at; pl.velocity = Vector3.ZERO; pl.respawn_pos = at
		var ss: PhysicsDirectSpaceState3D = rig.get_world_3d().direct_space_state
		for k in ([1, 2, 3, 4, 5, 6, 7, 8] if OS.get_cmdline_user_args().has("--cam496-half") else range(16)):
			rig.yaw = k * TAU / 16.0; rig.pitch = -0.08; rig.look_idle = 0.0
			for i in 90:
				rig.look_idle = 0.0
				await get_tree().physics_frame
			var pos: Vector3 = pl.global_position
			var b: Basis = rig.arm.global_basis.orthonormalized()
			var neck := pos + Vector3(0, 1.45, 0)
			# the boom from other places beside him: local x of the pivot -> length (- = the pivot itself has no room there)
			var row := ""
			for xi in range(-5, 6):
				var piv := neck + b * Vector3(xi * 0.25, 0.1, 0)
				q.transform = Transform3D(Basis(), piv); q.motion = Vector3.ZERO
				if not ss.intersect_shape(q, 1).is_empty(): row += "%.2f:-  " % (xi * 0.25); continue
				q.motion = b.z * 4.3
				row += "%.2f:%.1f " % [xi * 0.25, 4.3 * ss.cast_motion(q)[0]]
			q.motion = Vector3.ZERO
			print("[row496] yaw %3d pivot %s | %s" % [k * 22.5, (b.inverse() * (rig.arm.global_position - neck)).snapped(Vector3.ONE * 0.01), row])
			var tv := tan(deg_to_rad(rig.camera.fov) * 0.5)
			var best := 999.0; var best9 := 999.0; var where := Vector3.ZERO
			for zi in 21: for xi in range(-12, 13): for yi in range(-1, 16):
				var o := Vector3(xi * 0.2, yi * 0.2, zi * 0.2)
				var lens := neck + b * o
				var worst := 0.0
				for h in [1.0, 1.6]:
					var p := b.inverse() * (pos + Vector3(0, h, 0) - lens)
					# how far outside the picture's edges, in degrees
					var ax := absf(atan2(p.x, -p.z)) - atan(tv * 16.0 / 9.0)
					var ay := absf(atan2(p.y, Vector2(p.x, p.z).length())) - atan(tv)
					worst = maxf(worst, rad_to_deg(maxf(ax, ay)))
				var d := o.length()
				if worst >= best and (d < 0.9 or worst >= best9): continue
				q.transform = Transform3D(Basis(), lens)
				if not ss.intersect_shape(q, 1).is_empty(): continue
				rq.from = lens; rq.to = pos + Vector3(0, 1.6, 0)
				if not ss.intersect_ray(rq).is_empty(): continue
				if worst < best: best = worst; where = o
				if d >= 0.9 and worst < best9: best9 = worst
			var lens2: Vector3 = rig.arm.global_position + rig.arm.global_basis.z.normalized() * rig.arm.spring_length
			var pc: Vector3 = b.inverse() * (pos + Vector3(0, 1.0, 0) - lens2)
			var in_pic := pc.z < -0.05 and absf(pc.y) < -pc.z * tv and absf(pc.x) < -pc.z * tv * 16.0 / 9.0
			print("[got496] yaw %3d fov %.0f boom %.2f chest %s in picture %s" % [k * 22.5, rig.camera.fov, rig.arm.spring_length, pc.snapped(Vector3.ONE * 0.1), in_pic])
			print("[walls496] %s yaw %3d boom %.2f  turn needed %3.0f (lens at %s)  from 0.9 m or more %3.0f" % [pos.snapped(Vector3.ONE * 0.1), k * 22.5, rig.arm.spring_length, best, where.snapped(Vector3.ONE * 0.1), best9])
	get_tree().quit()
