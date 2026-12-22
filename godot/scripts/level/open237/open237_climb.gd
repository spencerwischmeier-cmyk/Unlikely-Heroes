extends "res://scripts/level/open237/open237_probe.gd"
## rope606 dev probe (`--open237-climb=<tries>` with --no-title --no-cutscenes --no-capture --save=<fresh>, headless;
## add Godot's --fixed-fps to run faster than real time and the same each time): only the first climb, from the porch to
## Dodger, many times over in one go with other pauses and starts each time (the full probe spends minutes on the intro for
## one climb). `--climb-from=x,y,z` starts there instead, as if he had just fallen off the pile (its beacon already past the
## block); `--climb-seed=<n>` other pauses and starts. The walker and its 8 s nudge are open237_probe's. Prints each stuck place, then a summary line, and quits.
var tries := 40
var _from := Vector3.INF
var _seed := 237
var _try := -1
var _tt := 0.0
var _via := 0
var _times: Array = []
var _jams := 0          # tries with at least one nudge
var _nudges_before := 0
var _wait := 1.0
var _near := 0.0         # seconds this try with the lens within 0.6 m of his chest
var _near_all := 0.0
var _near_min := INF
var _near_n := 0

func _ready() -> void:
	process_priority = 1500
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--open237-climb="): tries = int(a.get_slice("=", 1))
		if a.begins_with("--climb-seed="): _seed = int(a.get_slice("=", 1))
		if a.begins_with("--climb-from="):
			var f := a.get_slice("=", 1).split(","); _from = Vector3(float(f[0]), float(f[1]), float(f[2]))
	_ctl = true; t = 0.0

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	var st = Game.story
	if pl == null or st == null or Game.input_locked: return
	_wait -= dt; t += dt
	if _wait > 0.0: _release_all(); return
	var z := {}
	for q in st.zones: if q.id == "junk_crash": z = q
	var wf: Node = Game.main.get_node_or_null("Wayfinding")
	if z.is_empty() or wf == null: return
	(st as Node).process_mode = Node.PROCESS_MODE_DISABLED      # the level's story stays at the climb
	var p := pl.global_position
	_tt += dt
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cd := cam.global_position.distance_to(p + Vector3(0, 1.2, 0))
		if cd < 0.6:
			if _near <= 0.0: print("[climb] lens %.2f m from Vesk at %s%s" % [cd, p.snapped(Vector3.ONE * 0.1), _why(pl)])
			_near += dt; _near_all += dt; _near_min = minf(_near_min, cd)
	var up: bool = p.y > 2.2 and (z.rect as Rect2).has_point(Vector2(p.x, p.z)) and pl.get("grounded") == true
	if _try < 0 or up or _tt > 90.0:
		if _try >= 0:
			_times.append(_tt)
			if _near > 0.0: _near_n += 1
			_near = 0.0
			print("[climb] try %d: %.1f s, at %s" % [_try, _tt, p.snapped(Vector3.ONE * 0.1)])
			if stats.stuck > _nudges_before:
				_jams += 1
				for e in log: if e[1] == "stuck": print("[climb] try %d: %s" % [_try, e[2]])
		_try += 1; _tt = 0.0; _via = 0; _nudges_before = stats.stuck; log.clear()
		if _try >= tries:
			_times.sort()
			print("[climb] %d tries, stuck in %d, nudges %d, time to the top: median %.1f s, longest %.1f s" % [tries, _jams, stats.stuck, _times[_times.size() / 2], _times[-1]])
			print("[climb] lens within 0.6 m of Vesk in %d tries, %.1f s in all, closest %.2f m" % [_near_n, _near_all, _near_min if _near_n else 9.99])
			_release_all(); get_tree().quit(); return
		_rng.seed = _seed + _try
		pl.global_position = Vector3(_rng.randf_range(-1.5, 1.5), 0.6, 136.0 + _rng.randf_range(-1.0, 1.0)); pl.set("velocity", Vector3.ZERO)
		if _from != Vector3.INF: _via = 1; pl.global_position = _from + Vector3(_rng.randf_range(-0.2, 0.2), 0.3, _rng.randf_range(-0.3, 0.3))
		_look_t = _rng.randf_range(0.5, 12.0); _pause_t = 0.0; _stuck_t = 0.0; _last_p = pl.global_position; _wait = 0.4
		return
	wf.via_i = _via
	var g: Vector3 = wf._via_or_goal(z)
	_via = wf.via_i
	_walk(dt, pl, null, g + Vector3(0, 2.0, 0), [])
