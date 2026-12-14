extends Node
## birds377 driver (`--birds377-drive`, dev only; use with --liberate=all --no-bots). On the root. From 30 s it visits the
## level's perched birds one group (birds within 8 m) at a time, the biggest group of each area first, then the next:
## Vesk is put on the floor 11 m from the group at its level, stands 8 s, then one of
##   run    runs at the group (move_forward held, the camera turned to it) until he is beside it or 4 s pass
##   shot   fires his weapon at the floor 3 m past the group for 0.6 s (the real combat.try_fire; impacts and all)
##   boom   a blast 6 m from the group (FX.explosion, as a bot death makes)
## (in turn), then stands 30 s while the birds settle. `--birds377-visits=N` caps the visits (default 12).
const SRC := preload("res://scripts/level/birds377/birds377_src.gd")
var t := 0.0
var visits: Array = []
var cap := 12
var busy := false
var log_on := true

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--birds377-visits="): cap = a.substr(18).to_int()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	if busy or t < 30.0: return
	busy = true
	_run()

func _floor(p: Vector3, up: float, down: float) -> Variant:
	var pl: Node3D = Game.player
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, up, 0), p - Vector3(0, down, 0))
	q.exclude = [pl.get_rid()]; q.collision_mask = 1
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y < 0.8: return null
	return h.position

func _groups() -> Array:
	var vs: Array = SRC.collect(Game.level).filter(func(v): return v.kind == "perch" and (v.n as Node3D).is_inside_tree())
	var gs: Array = []
	for v in vs:
		var p: Vector3 = (v.n as Node3D).global_position
		var put := false
		for g in gs:
			if (g.c as Vector3).distance_to(p) < 8.0: g.ps.append(p); put = true; break
		if not put: gs.append({ c = p, ps = [p], sys = v.sys })
	var lib = Game.main.get_node_or_null("Liberation")
	for g in gs:
		var c := Vector3.ZERO
		for p in g.ps: c += p
		g.c = c / g.ps.size()
		g.area = lib.area_at(g.c) if lib else ""
	# biggest group per area first, then the rest by size
	gs.sort_custom(func(a, b): return a.ps.size() > b.ps.size())
	var first: Array = []; var rest: Array = []; var seen := {}
	for g in gs:
		if seen.has(g.area): rest.append(g)
		else: seen[g.area] = true; first.append(g)
	return first + rest

func _run() -> void:
	var gs := _groups()
	print("[birds377-drive] groups ", gs.size(), " ", gs.map(func(g): return "%s/%s/%d" % [g.area, g.sys, g.ps.size()]))
	var i := 0
	for g in gs:
		if i >= cap: break
		var c: Vector3 = g.c
		var start = null
		for kk in 12:
			var a := kk * TAU / 12.0
			var f = _floor(c + Vector3(sin(a), 0, cos(a)) * 11.0, 4.0, 8.0)
			if f != null and absf((f as Vector3).y - c.y) < 5.0: start = f; break
		if start == null:
			for kk in 12:
				var a := kk * TAU / 12.0
				var f = _floor(c + Vector3(sin(a), 0, cos(a)) * 10.0, 6.0, 12.0)
				if f != null: start = f; break
		if start == null: print("[birds377-drive] no floor near ", g.area, " ", c.snapped(Vector3.ONE * 0.1)); continue
		var act: String = ["run", "shot", "boom"][i % 3]
		i += 1
		print("[birds377-drive] visit %d %s %s %s n=%d at %s" % [i, act, g.area, g.sys, g.ps.size(), c.snapped(Vector3.ONE * 0.1)])
		await _place(start as Vector3, c)
		await _wait(8.0)
		match act:
			"run": await _run_at(c)
			"shot": await _shoot(c, start as Vector3)
			"boom":
				var d := ((start as Vector3) - c); d.y = 0
				FX.explosion(c + d.normalized() * 6.0 + Vector3(0, 0.5, 0), 1.0)
		await _wait(30.0)
	print("[birds377-drive] done")

func _place(at: Vector3, look: Vector3) -> void:
	var p = Game.player
	Input.action_release("move_forward")
	p.velocity = Vector3.ZERO
	p.global_position = at + Vector3(0, 0.1, 0); p.respawn_pos = at
	var yaw := atan2(-(look.x - at.x), -(look.z - at.z))
	p.face_yaw = yaw; Game.cam.yaw = yaw
	await get_tree().physics_frame
	await get_tree().physics_frame

func _wait(s: float) -> void:
	var t0 := t
	while t - t0 < s: await get_tree().process_frame

func _run_at(c: Vector3) -> void:
	var p = Game.player
	var t0 := t
	Input.action_press("move_forward")
	while t - t0 < 4.0:
		var pp: Vector3 = p.global_position
		if Vector2(pp.x - c.x, pp.z - c.z).length() < 1.5: break
		Game.cam.yaw = atan2(-(c.x - pp.x), -(c.z - pp.z))
		await get_tree().process_frame
	Input.action_release("move_forward")

func _shoot(c: Vector3, start: Vector3) -> void:
	var p = Game.player
	var d := c - start; d.y = 0; d = d.normalized()
	var tgt = _floor(c + d * 3.0, 3.0, 6.0)
	var aim: Vector3 = tgt if tgt != null else c + d * 3.0
	var t0 := t
	while t - t0 < 0.6:
		var mz: Vector3 = p.global_position + Vector3(0, 1.3, 0)
		p.combat.try_fire(get_process_delta_time(), true, mz, aim, (aim - mz).normalized())
		await get_tree().process_frame
