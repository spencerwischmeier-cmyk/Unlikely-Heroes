extends Node
## fix158 swing-hook coverage test (`--fix158-swing-test`, run with --no-title --no-bots --no-cutscenes --save=<x>).
## trav153's swing test only tries floors on a ring round each hook and found nothing for the hooks that hang over a gap. Here, for every
## hook: scan the real floor within reach (grid of down-rays), keep the nearest standable spot in each of 8 directions, and try it
##   A standing, camera and body toward the hook      B running at the hook, camera 90 deg off     C running, camera 135 deg off
##   D standing, camera 100 deg off the other way     E press from A (must attach, rope on that hook)
## and from the air: Vesk thrown across the gap at the hook (the way a swing release or a jump from the ledge arrives).
## A hook passes when it is offered and attached from at least one ledge (or from the air), and every ledge offers SOME hook in A.
var L

func _ready() -> void:
	L = get_parent()
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _floor(x: float, z: float, top: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 70.0, z)); q.collision_mask = 1
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.9: return Vector3.INF
	return h.position

## nearest standable floor in each of 8 sectors within the hook's reach
func _ledges(hp: Vector3) -> Array:
	var best := {}
	var gx := -18.0
	while gx <= 18.0:
		var gz := -18.0
		while gz <= 18.0:
			var f := _floor(hp.x + gx, hp.z + gz, hp.y - 1.0)
			gz += 1.5
			if f == Vector3.INF: continue
			var d := f.distance_to(hp)
			if d < 4.0 or d > 16.8 or hp.y - f.y < 1.6: continue
			# standing room: the capsule must fit (nothing 1.9 m over the point) and floor all round (not a lone pillar top)
			var q := PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.1, 0), f + Vector3(0, 2.0, 0)); q.collision_mask = 1
			if not L.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue
			var ring := 0
			for o in [Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
				var g := _floor(f.x + o.x, f.z + o.y, f.y + 0.6)
				if g != Vector3.INF and absf(g.y - f.y) < 0.15: ring += 1
			if ring < 4: continue
			var sec := int(floor((atan2(f.z - hp.z, f.x - hp.x) + PI) / (TAU / 8.0))) % 8
			if not best.has(sec) or d < (best[sec] as Vector3).distance_to(hp): best[sec] = f
		gx += 1.5
	return best.values()

func _place(pl, pos: Vector3, yaw: float, cam_off_deg: float, run: bool) -> void:
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false
	pl.global_position = pos + Vector3(0, 0.05, 0)
	pl.velocity = Vector3(sin(yaw), 0, cos(yaw)) * 8.0 if run else Vector3.ZERO
	pl.face_yaw = yaw; Game.cam.yaw = yaw + deg_to_rad(cam_off_deg)

func _run() -> void:
	await _frames(200)
	var pl = Game.player
	Game.input_locked = true
	pl.set_physics_process(true)
	var fails := 0
	for hi in L.hooks.size():
		var h: Node3D = L.hooks[hi]
		if not is_instance_valid(h): continue
		var hp := h.global_position
		var ledges := _ledges(hp)
		if hi == 5 and not load("res://scripts/level/swing232/swing232.gd").off: ledges = ledges.filter(func(l): return l.x <= hp.x + 1.5)   # swing232: not offered from the station side
		ledges = ledges.filter(func(l): return not load("res://scripts/level/s661/s661.gd").too_low(hp.y - l.y - 0.05))   # s661: not offered from a floor too far under the hook (he stands 0.05 over the ledge)
		var res := {"A": [0, 0, 0], "B": [0, 0, 0], "C": [0, 0, 0], "D": [0, 0, 0]}   # tried, some hook, this hook
		var attached := 0; var tried_att := 0; var none_a := []
		for fl in ledges:
			var yaw := atan2(hp.x - fl.x, hp.z - fl.z)
			for c in [["A", 0.0, false], ["B", 90.0, true], ["C", 135.0, true], ["D", -100.0, false]]:
				var sgn := 1.0 if (int(fl.x + fl.z) % 2 == 0) else -1.0
				_place(pl, fl, yaw, c[1] * sgn, c[2])
				# running: keep the run going over the sampled frames, holding Vesk on his spot
				for k in 6:
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
					pl.global_position = fl + Vector3(0, 0.05, 0)
					if c[2]: pl.velocity = Vector3(sin(yaw), 0, cos(yaw)) * 8.0
				var r: Array = res[c[0]]
				r[0] += 1
				if pl.hook_target != null: r[1] += 1
				if pl.hook_target == h: r[2] += 1
				if c[0] == "A" and pl.hook_target == null: none_a.append("(%.0f,%.0f,%.0f)" % [fl.x, fl.y, fl.z])
				if c[0] == "A" and pl.hook_target == h:
					tried_att += 1
					Input.action_press("hook"); await _frames(2); Input.action_release("hook"); await _frames(2)
					if pl.swing_hook == h: attached += 1
		# from the air: thrown at the hook from 5 m out and from 9 m out, 3 m below it (a swing release or a jump off the ledge)
		var air := 0; var air_n := 0
		for dd in [5.0, 9.0]:
			var dirs: Array = []
			for fl in ledges.slice(0, 3): dirs.append(Vector3(fl.x - hp.x, 0, fl.z - hp.z).normalized())
			for a in 4: dirs.append(Vector3(cos(a * PI / 2.0), 0, sin(a * PI / 2.0)))
			for dir: Vector3 in dirs:
				var p: Vector3 = Vector3(hp.x, hp.y - 3.0, hp.z) + dir * dd
				var yaw2 := atan2(-dir.x, -dir.z)
				pl.riding = false; pl.swing_hook = null; pl.rope.visible = false
				pl.global_position = p; pl.velocity = Vector3(-dir.x, 2.0, -dir.z) * 6.0; pl.face_yaw = yaw2; Game.cam.yaw = yaw2 + deg_to_rad(80.0)
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
				pl.global_position = p; pl.velocity = Vector3(-dir.x, 2.0, -dir.z) * 6.0
				await _frames(3)
				air_n += 1
				if pl.hook_target != null:
					Input.action_press("hook"); await _frames(2); Input.action_release("hook"); await _frames(2)
					if pl.swing_hook == h: air += 1
		var ok: bool = (res.A[2] > 0 or air > 0) and (ledges.is_empty() or (res.A[1] == res.A[0]))
		if ledges.is_empty() and air == 0: ok = false
		if tried_att > 0 and attached < tried_att: ok = false
		if ledges.size() > 0 and res.A[2] == 0 and air == 0: ok = false
		print("[fix158-swing] %s hook %d (%.1f,%.1f,%.1f): ledges %d | A %d/%d offered, %d this | B %d/%d, %d | C %d/%d, %d | D %d/%d, %d | attach %d/%d | air %d/%d %s" % [
			"PASS" if ok else "FAIL", hi, hp.x, hp.y, hp.z, ledges.size(), res.A[1], res.A[0], res.A[2], res.B[1], res.B[0], res.B[2],
			res.C[1], res.C[0], res.C[2], res.D[1], res.D[0], res.D[2], attached, tried_att, air, air_n, ("none@" + str(none_a)) if none_a.size() else ""])
		if not ok: fails += 1
		pl.swing_hook = null; pl.rope.visible = false
	print("[fix158-swing] ", "ALL PASS" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(1 if fails else 0)
