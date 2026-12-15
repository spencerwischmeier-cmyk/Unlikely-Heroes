extends Node
## lance465 check (`--lance465-check`, dev/test only; run with --no-title --no-bots --no-cutscenes --no-capture): the
## Arc Lancer beam and the arc lines (combat.gd beam_basis) are drawn from end to end. For beams at several pitches,
## headings and lengths it lays a real bolt (combat's bolt_mesh, as the game does: placed at the middle, beam_basis)
## and measures where the mesh's two ends land in the world: each must be on the muzzle / hit point (within 1 cm),
## and the bolt's thickness axes square to it. The old basis (Basis.scaled, and the lance's / 0.6) is measured too,
## for the report. Prints "[lance465] PASS ..." or "FAIL ...", then quits.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var C = Game.combat
	var mesh: Mesh = C.bolt_mesh
	var ab := mesh.get_aabb()
	var lo := Vector3(0, ab.position.y, 0)
	var hi := Vector3(0, ab.end.y, 0)
	var fails := 0
	var n := 0
	var worst := 0.0
	var worst_old := 0.0
	var worst_old_lance := 0.0
	var a := Vector3(3.0, 1.4, -2.0)
	for pitch in [-75.0, -40.0, -10.0, 0.0, 5.0, 30.0, 80.0]:
		for yaw in [0.0, 37.0, 90.0, 145.0, 230.0]:
			for dist in [0.8, 3.0, 12.0, 45.0]:
				for w in [0.6, 2.2]:
					var dir: Vector3 = Vector3(0, 0, -1).rotated(Vector3.RIGHT, deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(yaw))
					var b: Vector3 = a + dir * float(dist)
					var mi := MeshInstance3D.new(); mi.mesh = mesh
					C.add_child(mi)
					mi.global_position = (a + b) * 0.5
					mi.global_basis = C.beam_basis(a, b, w)
					var t: Transform3D = mi.global_transform
					var e: float = maxf((t * lo).distance_to(a), (t * hi).distance_to(b))
					var sq: float = maxf(absf(t.basis.x.normalized().dot(dir)), absf(t.basis.z.normalized().dot(dir)))
					worst = maxf(worst, e)
					n += 1
					if e > 0.01 or sq > 0.001:
						fails += 1
						print("[lance465] FAIL pitch %.0f yaw %.0f dist %.1f w %.1f: ends off by %.3f m, thickness axis tilt %.4f" % [pitch, yaw, dist, w, e, sq])
					var bq: Basis = Basis(Quaternion(Vector3.UP, dir))     # the old ways, measured the same
					var to: Transform3D = Transform3D(bq.scaled(Vector3(w, dist, w)), (a + b) * 0.5)
					worst_old = maxf(worst_old, maxf((to * lo).distance_to(a), (to * hi).distance_to(b)))
					var tl: Transform3D = Transform3D(bq.scaled(Vector3(w, dist / 0.6, w)), (a + b) * 0.5)
					worst_old_lance = maxf(worst_old_lance, maxf((tl * lo).distance_to(a), (tl * hi).distance_to(b)))
					mi.free()
	print("[lance465] %s: %d beams (pitch -75..80, 5 headings, 0.8-45 m, both widths), drawn ends within %.4f m of muzzle and hit point; old arc-line basis off by up to %.2f m, old lance basis by up to %.2f m" % ["PASS" if fails == 0 else "FAIL %d" % fails, n, worst, worst_old, worst_old_lance])
	get_tree().quit()
