extends Node
## snag320 spot probe (`--snag320-probe=x,z;x,z;...`, with --no-title --no-cutscenes --no-bots --no-capture, headless
## --fixed-fps 60; add --snag320-log for the logger's view): around each spot, Vesk is set down 4 m out in 12 directions
## and runs through it for 1.4 s with the stick at the spot, and 20 deg either side of it (36 runs a spot). Prints one
## line a run (lowest ground speed after the first 0.3 s, time under 2 m/s, end point) and a line a spot: runs that
## lost more than 40% of their speed, runs held under 2 m/s for 0.3 s or more. `--snag320-probe-r=<m>` the distance out,
## `--snag320-trace` every tick of every run. Used for the before/after (`--no-snag320`) of the worst spots.
var spots: Array = []
var r := 4.0
var trace := false
var _p: CharacterBody3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snag320-probe="):
			for sp in a.substr(16).split(";"):
				var c := sp.split(",")
				if c.size() >= 2: spots.append(Vector2(float(c[0]), float(c[1])))
		if a.begins_with("--snag320-probe-r="): r = float(a.substr(18))
	trace = OS.get_cmdline_user_args().has("--snag320-trace")
	_go.call_deferred()

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _go() -> void:
	await _frames(120)
	if OS.get_cmdline_user_args().has("--snag320-slots"):
		var t0 := Time.get_ticks_usec()
		var sl: Array = preload("res://scripts/level/snag320/snag320.gd").slots(Game.main)
		print("[s320p] slot scan %.1f ms, %d slots" % [(Time.get_ticks_usec() - t0) / 1000.0, sl.size()])
		for e in sl:
			var fx: Transform3D = e[2]
			print("[s320p] slot %.2f m at %s between %s and %s" % [e[4], (fx * (e[3] as PackedVector3Array)[0]).snapped(Vector3.ONE * 0.01), _nm(e[0]), _nm(e[1])])
		get_tree().quit(); return
	var w := 0
	while (Game.player == null or Game.input_locked) and w < 1200: await get_tree().physics_frame; w += 1
	_p = Game.player
	var L: Node = Game.level
	if L and L.get("rails") != null:
		for i in L.rails.size(): L.set_rail_locked(i, false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snag320-one="):
			# one run from x,z with the stick at yaw (deg): set the spot 4 m ahead of the start
			var f := a.substr(14).split(",")
			var yw := deg_to_rad(float(f[2]))
			var fw := Vector3(sin(yw), 0, cos(yw))
			trace = true
			await _run(Vector2(float(f[0]) + fw.x * r, float(f[1]) + fw.z * r), -fw, 0.0, true)
			get_tree().quit(); return
	var tot_drop := 0; var tot_stuck := 0; var tot := 0; var tot_dip := 0; var all_lo := 0.0; var all_n := 0
	for s in spots:
		var nd := 0; var ns := 0; var n := 0; var ndip := 0; var lo_sum := 0.0; var lo_n := 0
		for k in 12:
			var dir := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
			for off in [-20.0, 0.0, 20.0]:
				var res: Dictionary = await _run(s, dir, deg_to_rad(off))
				if res.is_empty(): continue
				n += 1
				if res.drop: nd += 1
				if res.stuck: ns += 1
				if res.dip: ndip += 1
				if not res.headon and res.lo >= 0.0: lo_sum += res.lo; lo_n += 1
		print("[s320p] spot (%.1f, %.1f): %d runs, lost > 40%% speed %d, lost > 20%% %d, held under 2 m/s %d, lowest speed %.1f m/s on average (runs not head-on)" % [s.x, s.y, n, nd, ndip, ns, lo_sum / maxf(lo_n, 1)])
		tot_drop += nd; tot_stuck += ns; tot += n; tot_dip += ndip; all_lo += lo_sum; all_n += lo_n
	print("[s320p] total %d runs, lost > 40%% speed %d, lost > 20%% %d, held under 2 m/s %d, lowest speed %.2f m/s on average%s" % [tot, tot_drop, tot_dip, tot_stuck, all_lo / maxf(all_n, 1), " (--no-snag320)" if OS.get_cmdline_user_args().has("--no-snag320") else ""])
	Input.action_release("move_forward")
	get_tree().quit()

func _floor(at: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3.0, 0), at - Vector3(0, 3.0, 0)); q.collision_mask = 1 | (1 << 23)   # with the snag320 filler layer
	q.exclude = [_p.get_rid()]
	var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y < 0.8: return null
	return h.position

func _run(s: Vector2, dir: Vector3, off: float, one := false) -> Dictionary:
	var c0 = _floor(Vector3(s.x, 0.0, s.y))
	if one: c0 = Vector3(s.x, 0.0, s.y)
	if c0 == null: return {}
	var sp = _floor((c0 as Vector3) + dir * r)
	if sp == null or (absf((sp as Vector3).y - (c0 as Vector3).y) > 0.5 and not one): return {}
	var start: Vector3 = sp + Vector3(0, 0.05, 0)
	# a start inside something (a crate, a wall) is skipped
	if _p.test_move(Transform3D(Basis(), start + Vector3(0, 0.02, 0)), Vector3(0, 0.3, 0)): return {}
	var yaw := atan2(-dir.x, -dir.z) + off
	Input.action_release("move_forward")
	_p.riding = false; _p.swing_hook = null; _p.velocity = Vector3.ZERO; _p.dash_cd = 0.0
	_p.global_position = start; _p.respawn_pos = start
	_p.face_yaw = yaw; Game.cam.yaw = yaw
	await _frames(4)
	_p.global_position = start; _p.velocity = Vector3(sin(yaw), 0, cos(yaw)) * _p.RUN
	Input.action_press("move_forward")
	var tt := 0.0; var lo := INF; var under := 0.0; var under_max := 0.0; var headon := false
	var last := _p.global_position
	var dt := 1.0 / Engine.physics_ticks_per_second
	while tt < 1.4:
		Game.cam.yaw = yaw
		await get_tree().physics_frame
		tt += dt
		var pos := _p.global_position
		var hs := Vector2(pos.x - last.x, pos.z - last.z).length() / dt
		last = pos
		if trace: print("[s320p]   t %.3f pos %s hs %.2f vel %.2f gr %s wall %s vis %s%s" % [tt, pos.snapped(Vector3.ONE * 0.01), hs, Vector2(_p.velocity.x, _p.velocity.z).length(), _p.grounded, _p.is_on_wall(), (_p.vis_off as Vector3).snapped(Vector3.ONE * 0.01), _what()])
		if not _p.grounded: under = 0.0; continue      # (a hop over a lip, a step down: not counted)
		if tt < 0.3: continue
		if hs < _p.RUN * 0.6 and _head_on(yaw): headon = true
		if trace and hs < _p.RUN * 0.6: print("[s320p]     blocked %s w %s" % [_head_on(yaw), Vector3(sin(yaw), 0, cos(yaw)).snapped(Vector3.ONE * 0.01)])
		lo = minf(lo, hs)
		if hs < 2.0: under += dt; under_max = maxf(under_max, under)
		else: under = 0.0
	Input.action_release("move_forward")
	# running straight (within 30 deg) into a wall or a crate: stopping is right, not a snag
	var drop: bool = lo < _p.RUN * 0.6 and not headon
	var stuck: bool = under_max >= 0.3 and not headon
	if drop or trace:
		print("[s320p] run from %s yaw %.0f: lowest %.1f m/s, under 2 m/s %.2f s, end %s%s" % [start.snapped(Vector3.ONE * 0.1), rad_to_deg(yaw), lo, under_max, _p.global_position.snapped(Vector3.ONE * 0.1), " (head-on)" if headon else _what()])
	var dip: bool = lo < _p.RUN * 0.8 and not headon
	return { drop = drop, stuck = stuck, dip = dip, headon = headon, lo = lo if lo != INF else -1.0 }

func _head_on(yaw: float) -> bool:
	return preload("res://scripts/level/snag320/snag320.gd").blocked(_p, Vector3(sin(yaw), 0, cos(yaw)))

func _what() -> String:
	var o: PackedStringArray = []
	for i in _p.get_slide_collision_count():
		var c := _p.get_slide_collision(i)
		var shp: Object = c.get_collider_shape()
		if c.get_normal().y < 0.5: o.append("%s/%s n%s at %s" % [(c.get_collider() as Node).name if c.get_collider() is Node else "?", (shp as Node).name if shp is Node else "?", c.get_normal().snapped(Vector3.ONE * 0.01), c.get_position().snapped(Vector3.ONE * 0.01)])
	return (" | " + ", ".join(o)) if not o.is_empty() else ""

func _nm(n: Node) -> String:
	var path := ""; var x: Node = n
	for k in 4:
		if x == null: break
		path = String(x.name) + ("/" + path if path != "" else ""); x = x.get_parent()
	var sz := ""
	for c in n.get_children(): if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: sz = str(((c as CollisionShape3D).shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01))
	return path + " " + sz
