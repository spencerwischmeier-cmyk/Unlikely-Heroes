extends Node
## finds496 fit (`--finds496-fit`, headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>): for every washer placed in
## the level prints the floor under it, open places for the lantern beside it, and which other finds and landmarks have a clear line from there.
const Banter := preload("res://scripts/systems/landmark_banter.gd")
var ss: PhysicsDirectSpaceState3D

func _ready() -> void: _run.call_deferred()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return ss.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func _run() -> void:
	await get_tree().create_timer(8.0).timeout
	await get_tree().physics_frame
	ss = Game.player.get_world_3d().direct_space_state
	var spots: Array = Game.level.pickup_spots.filter(func(s): return not s.get("reward", false))
	for s in spots:
		var p: Vector3 = s.pos
		var h := _ray(p + Vector3(0, 0.3, 0), p - Vector3(0, 6, 0))
		if h.is_empty(): print("[fit] %s %s no floor under it" % [s.id, p]); continue
		var fy: float = h.position.y
		print("[fit] %s at %s floor %.2f (%s)" % [s.id, p, fy, (h.collider as Node).name])
		var c: Array = []
		for r in [1.0, 1.4, 1.8, 2.3, 2.8]:
			for k in 24:
				var q := p + Vector3(sin(TAU * k / 24.0) * r, 0, cos(TAU * k / 24.0) * r)
				var g := _ray(Vector3(q.x, fy + 1.0, q.z), Vector3(q.x, fy - 1.0, q.z))
				if g.is_empty() or absf(g.position.y - fy) > 0.15 or g.normal.y < 0.95: continue
				var sh := SphereShape3D.new(); sh.radius = 0.24
				var qq := PhysicsShapeQueryParameters3D.new(); qq.shape = sh; qq.transform = Transform3D(Basis(), g.position + Vector3(0, 0.32, 0)); qq.collision_mask = 1
				if not ss.intersect_shape(qq, 1).is_empty(): continue
				if not _ray(p, g.position + Vector3(0, 0.4, 0)).is_empty(): continue
				var near := 9.0     # to the closest wall or edge: tucked in, off the floor he lands on
				for j in 16:
					var dir := Vector3(sin(TAU * j / 16.0), 0, cos(TAU * j / 16.0))
					var w := _ray(g.position + Vector3(0, 0.3, 0), g.position + Vector3(0, 0.3, 0) + dir * 1.2)
					if not w.is_empty(): near = minf(near, (w.position - g.position - Vector3(0, 0.3, 0)).length())
					for e in [0.4, 0.6, 0.8]:
						if _ray(g.position + dir * e + Vector3(0, 0.3, 0), g.position + dir * e - Vector3(0, 0.6, 0)).is_empty(): near = minf(near, e); break
				c.append([near, r, g.position])
		c.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		for i in mini(6, c.size()): print("[fit]    lantern %s  edge %.2f r %.1f" % [(c[i][2] as Vector3).snapped(Vector3.ONE * 0.01), c[i][0], c[i][1]])
		var eye := Vector3(p.x, fy + 1.6, p.z)
		var see: Array = []
		for o in spots:
			if o.id == s.id: continue
			var d: float = eye.distance_to(o.pos)
			if d < 120.0 and _ray(eye, o.pos - (o.pos - eye).normalized() * 0.6).is_empty(): see.append("%s %.0f" % [o.id, d])
		var lm: Array = []
		for k in Banter.SPOTS:
			var q: Vector3 = Banter.SPOTS[k][0] + Vector3(0, 5, 0)
			if eye.distance_to(q) < 200.0 and _ray(eye, q - (q - eye).normalized() * 6.0).is_empty(): lm.append("%s %.0f" % [k, eye.distance_to(q)])
		print("[fit]    sees finds: %s | landmarks: %s" % [", ".join(see), ", ".join(lm)])
	get_tree().quit()
