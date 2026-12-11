extends Node
## cam146 dev checks (run with --no-title --no-cutscenes --no-capture --save=<name>; `--no-cam146` gives the "before" numbers):
##  `--cam146-test`   (with --no-bots) walks Vesk round the docks pier and the container canyon with the view swinging, settling the
##                    real camera rig each frame, and counts frames where the lens sits inside a solid or a solid face is within
##                    0.5 m ahead of it that is NOT hidden (by cam92, fix142 or cam146); and that hiding is at once (layers 0 the
##                    frame the lens touches a block, never a fade)
##  `--cam146-live=<secs>`  watches a real run (with --enemy-test=zone --story-from=docks --et-bot, or --enemy-test=boss --et-bot) for the
##                    same bad frames and for frames where 6 of a 5x3 grid of 3 m rays are hit (the view mostly covered)
var _fails := 0

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _check(name_: String, ok: bool) -> void:
	print("[cam146-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _floor(space: PhysicsDirectSpaceState3D, x: float, y: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 4.0, z), Vector3(x, y - 3.0, z)); q.collision_mask = 1
	var h := space.intersect_ray(q)
	return h.position.y if (h and h.normal.y > 0.9) else NAN

func _wait_ready() -> void:
	while Game.level == null or Game.player == null or Game.cam == null or Game.level.get("zones") == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var last := -1; var stable := 0
	for i in 3600:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		var n := get_tree().get_node_count()
		if n == last: stable += 1
		else: stable = 0; last = n
		if stable >= 120: break

func _ready() -> void:
	_run.call_deferred()

func _dir() -> Node:
	return Game.level.get_node_or_null("Cam146")

## is the body's picture hidden right now (cam92 fade, fix142 block, cam146 block)?
func _hidden(rid: RID, node: Object) -> bool:
	var cam = Game.cam
	if cam._c92 and cam._c92._ent.has(rid) and cam._c92._ent[rid].k >= 0.4: return true
	var f := Game.level.get_node_or_null("Fix142")
	if f != null and f.hid.has(rid): return true
	var d := _dir()
	if d != null and d.hid.has(rid): return true
	return false

## a body the director has a picture for is a "block" (must never be unhidden at the lens); the rest are big walls (the boom's job)
func _tag(rid: RID) -> String:
	var d := _dir()
	return "BLOCK " if (d != null and d.blocks.has(rid)) or d == null else "wall "

var _sq := PhysicsShapeQueryParameters3D.new()
var _sp := SphereShape3D.new()

## "" when fine, else what is wrong with this frame's lens
func _judge(cam, pl, space: PhysicsDirectSpaceState3D) -> String:
	var cp: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
	var ex: Array[RID] = [pl.get_rid()]
	for b in get_tree().get_nodes_in_group("targets"):
		if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	for b in get_tree().get_nodes_in_group("boss"):
		if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	_sp.radius = 0.04; _sq.shape = _sp; _sq.collision_mask = 1; _sq.exclude = ex
	# (a frame where the pivot itself is in a solid is the walk's fault)
	_sq.transform = Transform3D(Basis(), cam.pitch_node.global_position)
	if not space.intersect_shape(_sq, 1).is_empty(): return ""
	_sq.transform = Transform3D(Basis(), cp)
	for h in space.intersect_shape(_sq, 4):
		if not _hidden(h.rid, h.collider): return _tag(h.rid) + "inside " + str((h.collider as Node).get_path())
	var fwd: Vector3 = -cam.camera.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(cp, cp + fwd * 0.5, 1, ex)
	var rh := space.intersect_ray(q)
	if not rh.is_empty() and not _hidden(rh.rid, rh.collider) and cam.arm.spring_length > 0.12:
		return _tag(rh.rid) + "face ahead: " + str((rh.collider as Node).get_path())
	return ""

func _live() -> void:
	await _wait_ready()
	var pl = Game.player; var cam = Game.cam
	var secs := 60.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam146-live="): secs = float(a.substr(14))
	var t := 0.0; var f := 0; var bad := 0; var n_cover := 0; var shown := 0; var walls := 0
	var tops := {}
	while t < secs:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		f += 1; t += 1.0 / 60.0
		if Game.level == null or not is_instance_valid(pl) or not cam.camera.current: continue
		var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
		cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
		var w := _judge(cam, pl, space)
		if w != "" and w.begins_with("wall"): walls += 1
		elif w != "":
			bad += 1
			if shown < 25: shown += 1; print("[cam146-live] f%d t%.1f %s boom %.2f vesk %s" % [f, t, w, cam.arm.spring_length, pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
		var vs: Vector2 = cam.get_viewport().get_visible_rect().size
		var cp: Vector3 = cam.camera.global_position
		var cover := 0; var cn := {}
		var ex2: Array[RID] = [pl.get_rid()]
		for gx in 5:
			for gy in 3:
				var dir2: Vector3 = cam.camera.project_ray_normal(Vector2(vs.x * (0.1 + 0.2 * gx), vs.y * (0.2 + 0.3 * gy)))
				var h2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(cp, cp + dir2 * 3.0, 1, ex2))
				if not h2.is_empty() and not (h2.collider as Node).is_in_group("targets") and not (h2.collider as Node).is_in_group("boss") and not _hidden(h2.rid, h2.collider):
					cover += 1; cn[String((h2.collider as Node).get_path()).right(48) + (" [block]" if _dir() != null and _dir().blocks.has(h2.rid) else "")] = snappedf(cp.distance_to(h2.position), 0.1)
		if f % 240 == 0: _result(f, bad, walls, n_cover)
		if cover >= 6:
			n_cover += 1
			if n_cover < 12: print("[cam146-live] COVER f%d t%.1f %d/15 lens %s boom %.2f %s vesk %s" % [f, t, cover, cp.snapped(Vector3(0.1, 0.1, 0.1)), cam.arm.spring_length, cn, pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
	_result(f, bad, walls, n_cover)
	get_tree().quit()

func _result(f: int, bad: int, walls: int, n_cover: int) -> void:
	print("[cam146-live] RESULT frames %d: lens inside / face ahead (blocks) %d, (big walls) %d, view mostly covered (6+/15 rays within 3 m) %d" % [f, bad, walls, n_cover])
	var d := _dir()
	if d != null: print("[cam146-live] director stats ", d.stats)

func _orbit(cam, pl, spots: Array, frames: int) -> Dictionary:
	var dt := 1.0 / 60.0
	cam._ex_n = -1; cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var bad := 0; var shown := 0; var tops := {}; var walls := 0
	var si := 0; var pos: Vector3 = spots[0]; var tgt: Vector3 = spots[1]
	pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
	cam.yaw = 0.3; cam.pitch = -0.08; cam.look_idle = 9.0
	cam.snap(pl)
	for f in frames:
		var t := f * dt
		var d := tgt - pos
		if d.length() < 0.3:
			si = (si + 7) % spots.size(); tgt = spots[si]
		else: pos += d.normalized() * minf(6.5 * dt, d.length())
		pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
		cam.yaw = 0.3 + sin(t * 0.9) * 2.4 + t * 0.35
		cam.pitch = -0.08 + sin(t * 1.3) * 0.22
		cam.look_idle = 0.0
		cam.update(dt, pl)
		cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
		await get_tree().process_frame     # (cam146 and fix142 run in process)
		var w := _judge(cam, pl, space)
		if w != "" and w.begins_with("wall"): walls += 1
		elif w != "":
			bad += 1; tops[w] = int(tops.get(w, 0)) + 1
			if shown < 8: shown += 1; print("   ", name, " f", f, " ", w, " boom %.2f vesk %s" % [cam.arm.spring_length, pos])
	return {bad = bad, tops = tops, walls = walls}

var _shots_prefix := ""

## `--cam146-shots=<prefix>` (xvfb, gl_compatibility, 1280x720, with --no-bots): finds up to 4 places in the docks / container canyon
## where the view ends up with a vertical solid face within 0.55 m ahead of the lens (spots on a grid, views 15 degrees apart; the
## same places with the director on or off, as it changes neither the physics nor the boom) and saves a still of each
func _shots_run(cam, pl, space: PhysicsDirectSpaceState3D, rects: Array) -> void:
	var d := _dir()
	var got: Array = []
	var dt := 1.0 / 60.0
	for rect in rects:
		var x: float = rect.position.x + 3.0
		while x < rect.end.x - 3.0 and got.size() < 4:
			var z: float = rect.position.y + 3.0
			while z < rect.end.y - 3.0 and got.size() < 4:
				var fy := _floor(space, x, 0.1, z)
				if not is_nan(fy):
					var pos := Vector3(x, fy + 0.05, z)
					var far := true
					for g in got: if (g as Vector3).distance_to(pos) < 6.0: far = false
					if far:
						for k in 24:
							var yaw := k * TAU / 24.0
							cam.yaw = yaw; cam.pitch = -0.1; cam.look_idle = 9.0
							cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0; cam._ex_n = -1
							pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
							cam.snap(pl)
							for i in 40: cam.update(dt, pl)
							var cp: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
							cam.camera.global_position = cp
							var fwd: Vector3 = -cam.camera.global_basis.z
							var rh := space.intersect_ray(PhysicsRayQueryParameters3D.create(cp, cp + fwd * 0.9, 1, [pl.get_rid()]))
							if rh.is_empty() or absf(rh.normal.y) > 0.5 or cam.arm.spring_length > 2.2 or (rh.collider as Node).get_path().get_name_count() < 4: continue
							got.append(pos)
							for i in 6:
								if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
							await RenderingServer.frame_post_draw
							var nm := "%s_%d_%s.png" % [_shots_prefix, got.size(), "after" if d != null else "before"]
							get_viewport().get_texture().get_image().save_png(nm)
							print("[cam146-shots] saved ", nm, " vesk ", pos, " yaw %.2f boom %.2f lens %s face %s" % [yaw, cam.arm.spring_length, cp, (rh.collider as Node).get_path()], " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
							break
				z += 4.0
			x += 4.0

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam146-live"): _live(); return
		if a.begins_with("--cam146-shots="): _shots_prefix = a.substr(15)

	await _wait_ready()
	var pl = Game.player; var cam = Game.cam; var L = Game.level
	pl.set_physics_process(false); Game.input_locked = true
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var d := _dir()
	var on_ := d != null
	print("[cam146-test] director ", "ON, blocks recorded %d, pieces kept out of the batcher %d" % [d.blocks.size(), d.stats.marked] if on_ else "off")
	if _shots_prefix != "":
		await _shots_run(cam, pl, space, [Rect2(L.islands.pier_a.end.x + 4.0, 10.0, 36.0, 40.0), L.islands.pier_a])
		get_tree().quit()
		return
	var rects := {docks = L.islands.pier_a, canyon = Rect2(L.islands.pier_a.end.x + 4.0, 10.0, 36.0, 40.0)}
	for nm in rects:
		var rect: Rect2 = rects[nm]
		var spots: Array = []
		var x := rect.position.x + 2.0
		while x < rect.end.x - 2.0:
			var z := rect.position.y + 2.0
			while z < rect.end.y - 2.0:
				var fy := _floor(space, x, 0.1, z)
				if not is_nan(fy):
					var sq := PhysicsShapeQueryParameters3D.new(); sq.collision_mask = 1; var bs := SphereShape3D.new(); bs.radius = 0.4; sq.shape = bs
					var ok := true
					for hy in [0.5, 1.2, 1.9]:
						sq.transform = Transform3D(Basis(), Vector3(x, fy + hy, z))
						if not space.intersect_shape(sq, 1).is_empty(): ok = false
					if ok: spots.append(Vector3(x, fy + 0.05, z))
				z += 2.0
			x += 2.0
		if spots.size() < 8: continue
		var c := rect.get_center()
		spots.sort_custom(func(p, q): return atan2(p.z - c.y, p.x - c.x) < atan2(q.z - c.y, q.x - c.x))
		name = nm
		var r := await _orbit(cam, pl, spots, 3000)
		print("[cam146-test] orbit %s (%d spots): bad frames (blocks) %d of 3000 %s; big-wall frames %d" % [nm, spots.size(), r.bad, r.tops, r.walls])
		if on_: _check("orbit %s: the lens is never inside an unhidden solid or against one (%d frames)" % [nm, r.bad], r.bad == 0)
	if on_:
		print("[cam146-test] director stats ", d.stats)
		_check("blocks were recorded", d.blocks.size() > 10)
		_check("a hide is instant: no block is partly shown (every hidden mesh has layers 0)", _all_zero(d))
	print("[cam146-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails else 0)

func _all_zero(d: Node) -> bool:
	for rid in d.hid:
		for m in d.hid[rid].ms:
			if is_instance_valid(m) and (m as VisualInstance3D).layers != 0: return false
	return true
