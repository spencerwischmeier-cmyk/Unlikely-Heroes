extends "res://scripts/level/open237/open237_probe.gd"
## rope606 dev probe (`--open237-climb=<tries>` with --no-title --no-cutscenes --no-capture --save=<fresh>, headless;
## add Godot's --fixed-fps to run faster than real time and the same each time): only the first climb, from the porch to
## Dodger, many times over in one go with other pauses and starts each time (the full probe spends minutes on the intro for
## one climb). `--climb-from=x,y,z` starts there instead, as if he had just fallen off the pile (its beacon already past the
## block); `--climb-seed=<n>` other pauses and starts. The walker and its 8 s nudge are open237_probe's. Prints each stuck place, how near the lens came, then a summary line, and quits.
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
var _lens_min := 9.0     # this try: the lens's nearest to Vesk's chest, where, and seconds within 0.6 m
var _lens_at := ""
var _lens_t := 0.0
var _lens_all: Array = []
var _off_t := 0.0        # seconds with neither his head nor his chest in the picture, all tries
var _close_all := 0.0
var _play_t := 0.0

## `--climb-look`: instead of climbing, he stands on spots round the stepping block and the pile, looking every way, level
## and up (as at a hornet), and the lens's distance after 0.7 s is counted
var _look := OS.get_cmdline_user_args().has("--climb-look")
var _lk: Array = []
var _lk_i := -1
var _lk_t := 9.0
var _lk_near: Array = []

func _look_step(dt: float, pl: Node3D) -> void:
	(Game.story as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if _lk.is_empty():
		for q in [Vector3(-6.6, 0.1, 122.8), Vector3(-6.6, 0.1, 121.0), Vector3(-8.0, 0.1, 124.6), Vector3(-10.0, 0.1, 124.6), Vector3(-9.0, 1.4, 122.0), Vector3(-10.5, 1.4, 121.8), Vector3(-7.4, 1.4, 123.2), Vector3(-11.4, 0.1, 124.6)]:
			for y in 12: for pt in [0.0, 0.3, 0.45]: _lk.append([q, y * TAU / 12.0, pt])
	_lk_t += dt
	var cam := get_viewport().get_camera_3d()
	if _lk_i >= 0:
		Game.cam.yaw = _lk[_lk_i][1]; Game.cam.pitch = _lk[_lk_i][2]
		if "lead" in Game.cam: var fw := -(Game.cam.pitch_node as Node3D).global_basis.z; Game.cam.lead = Vector3(fw.x, 0, fw.z).normalized() * 0.7      # as in a fight, the pivot ahead of him
	if _lk_t < 0.7: return
	if _lk_i >= 0:
		var d := cam.global_position.distance_to(pl.global_position + Vector3(0, 1.2, 0))
		if d < 0.6: _lk_near.append(d); print("[climb] look: %.2f m, Vesk %s yaw %.1f pitch %.2f, pivot %s" % [d, pl.global_position.snapped(Vector3.ONE * 0.1), _lk[_lk_i][1], _lk[_lk_i][2], Game.cam.global_position.snapped(Vector3.ONE * 0.1)])
	_lk_i += 1; _lk_t = 0.0
	if _lk_i >= _lk.size():
		print("[climb] look: lens nearer than 0.6 m in %d of %d views" % [_lk_near.size(), _lk.size()]); get_tree().quit(); _look = false; return
	pl.global_position = _lk[_lk_i][0]; pl.set("velocity", Vector3.ZERO)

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
	if _look: _look_step(dt, pl); return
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
	if cam and _tt > 0.5:
		var cd := cam.global_position.distance_to(p + Vector3(0, 1.2, 0))
		_play_t += dt
		if cd < 0.6: _lens_t += dt; _close_all += dt
		if not cam.is_position_in_frustum(p + Vector3(0, 1.2, 0)) and not cam.is_position_in_frustum(p + Vector3(0, 1.7, 0)): _off_t += dt
		if cd < _lens_min: _lens_min = cd; _lens_at = "Vesk %s, lens %s%s" % [p.snapped(Vector3.ONE * 0.1), cam.global_position.snapped(Vector3.ONE * 0.1), _why(pl) if cd < 0.6 else ""]
	var up: bool = p.y > 2.2 and (z.rect as Rect2).has_point(Vector2(p.x, p.z)) and pl.get("grounded") == true
	if _try < 0 or up or _tt > 90.0:
		if _try >= 0:
			_times.append(_tt)
			_lens_all.append(_lens_min)
			if _lens_min < 0.6: print("[climb] try %d: lens %.2f m away, %.2f s within 0.6 m: %s" % [_try, _lens_min, _lens_t, _lens_at])
			_lens_min = 9.0; _lens_t = 0.0
			print("[climb] try %d: %.1f s, at %s" % [_try, _tt, p.snapped(Vector3.ONE * 0.1)])
			if stats.stuck > _nudges_before:
				_jams += 1
				for e in log: if e[1] == "stuck": print("[climb] try %d: %s" % [_try, e[2]])
		_try += 1; _tt = 0.0; _via = 0; _nudges_before = stats.stuck; log.clear()
		if _try >= tries:
			_times.sort()
			print("[climb] %d tries, stuck in %d, nudges %d, time to the top: median %.1f s, longest %.1f s" % [tries, _jams, stats.stuck, _times[_times.size() / 2], _times[-1]])
			print("[climb] lens nearer than 0.6 m in %d of %d tries, nearest %.2f m; of %.0f s: %.1f s that near, %.1f s with Vesk out of the picture" % [_lens_all.filter(func(d): return d < 0.6).size(), tries, _lens_all.min(), _play_t, _close_all, _off_t])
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
