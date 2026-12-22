extends Node
## sound497 drive (`--sound497-drive[=<floors>]`, with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60
## --save=<scratch>): Vesk's moves on every floor type, with real input. Finds the longest clear flat run of each footstep set
## (surf221's tags), then on each: run, walk, turn skid, running hop, drops of 1.2 / 3 / 7 m, three dashes, a dash into a slide.
## Starts the logger (sound497_log.gd) and quits at the end.
const F := preload("res://scripts/level/flake265/flake265.gd")
const SETS := ["metal", "stone", "wood", "gravel", "concrete", "tile", "grass"]
const KEYS := ["move_forward", "move_back", "jump", "dash"]
var want: Array = SETS
var spots := {}            # set -> [length, position, yaw]
var _yaw := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--sound497-drive="): want = Array(a.substr(17).split(","))
	process_physics_priority = -1000
	_run.call_deferred()

func _physics_process(_dt: float) -> void:
	if Game.cam and not spots.is_empty(): Game.cam.yaw = _yaw

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [Game.player.get_rid()])
	return get_viewport().world_3d.direct_space_state.intersect_ray(q)

func _floor(p: Vector3) -> Vector3:
	var h := _ray(p + Vector3(0, 1.0, 0), p - Vector3(0, 0.6, 0))
	return h.position if not h.is_empty() and h.normal.y > 0.97 else Vector3.INF

func _tag(at: Vector3) -> String:
	Game.player.global_position = at + Vector3(0, 0.05, 0)
	return Snd.director.surface()

## metres of clear, level floor of one set from c along dir
func _run_len(c: Vector3, dir: Vector3, set: String) -> float:
	var n := 0.0
	while n < 26.0:
		var f := _floor(c + dir * (n + 1.5))
		if f == Vector3.INF or absf(f.y - c.y) > 0.08 or _tag(f) != set: break
		var side := dir.cross(Vector3.UP) * 0.5
		var hit := false
		for o in [Vector3.ZERO, side, -side]:
			for y in [0.35, 1.2]:
				if not _ray(c + dir * n + o + Vector3(0, y, 0), c + dir * (n + 1.5) + o + Vector3(0, y, 0)).is_empty(): hit = true
		if hit: break
		n += 1.5
	return n

func _find() -> void:
	var L = Game.level
	Game.player.set_physics_process(false)
	var isls: Array = L.islands.keys(); isls.sort()
	for isl in isls:
		var r: Rect2 = L.islands[isl]
		var h: float = float(L.heights.get(isl, 0.0))
		Snd.director.cur_island = isl
		var x := r.position.x + 2.0
		while x < r.end.x:
			var z := r.position.y + 2.0
			while z < r.end.y:
				var hit := _ray(Vector3(x, h + 6.0, z), Vector3(x, h - 3.0, z))
				if not hit.is_empty() and hit.normal.y > 0.97 and _ray(hit.position + Vector3(0, 0.2, 0), hit.position + Vector3(0, 8.0, 0)).is_empty():
					var s := _tag(hit.position)
					if want.has(s) and float(spots.get(s, [0.0])[0]) < 24.0:
						for k in 4:
							var a := TAU * k / 4.0
							var l := _run_len(hit.position, Vector3(sin(a), 0, cos(a)), s)
							if l > float(spots.get(s, [0.0])[0]): spots[s] = [l, hit.position, a, isl]
				z += 4.0
			x += 4.0
		if not await F.frame(self, true): return
	Game.player.set_physics_process(true)

func _wait(s: float) -> void:
	for i in int(s * 120.0): if not await _tick(): return
func _tick() -> bool:
	await get_tree().physics_frame
	return is_inside_tree()

func _mark(s: String) -> void:
	var g = preload("res://scripts/level/sound497/sound497_log.gd").inst
	if g: g.mark(s)

func _rel() -> void: for k in KEYS: Input.action_release(k)

func _put(sp: Array, along := 0.0, up := 0.1) -> void:
	_rel()
	var p = Game.player
	_yaw = sp[2]
	p.velocity = Vector3.ZERO; p.riding = false; p.swing_hook = null
	p.global_position = (sp[1] as Vector3) + Vector3(sin(_yaw), 0, cos(_yaw)) * along + Vector3(0, up, 0)
	p.respawn_pos = sp[1]
	if up < 0.5: await _wait(0.8)

func _tap(k: String) -> void:
	Input.action_press(k); await _wait(0.06); Input.action_release(k)

func _run() -> void:
	if not await F.wait(self, 14.0): return
	await _find()
	for s in want:
		if not spots.has(s): print("[sound497] no spot for ", s); continue
		var sp: Array = spots[s]
		print("[sound497] %s: %.0f m clear at %s on %s" % [s, sp[0], (sp[1] as Vector3).snapped(Vector3.ONE * 0.1), sp[3]])
		var run_s: float = clampf(float(sp[0]) / 9.0 - 0.4, 0.6, 2.2)
		_mark(s + " run"); await _put(sp); Input.action_press("move_forward"); await _wait(run_s); _rel(); await _wait(0.6)
		_mark(s + " walk"); await _put(sp); Input.action_press("move_forward", 0.45); await _wait(1.8); _rel(); await _wait(0.4)
		for i in 3:
			_mark(s + " skid"); await _put(sp); Input.action_press("move_forward"); await _wait(minf(run_s, 0.8)); Input.action_release("move_forward")
			Input.action_press("move_back"); await _wait(0.5); _rel(); await _wait(0.4)
		for i in 2:
			_mark(s + " hop"); await _put(sp); Input.action_press("move_forward"); await _wait(0.3); await _tap("jump"); await _wait(1.0); _rel(); await _wait(0.4)
		for d in [1.2, 1.2, 3.0, 3.0, 7.0, 7.0]:
			_mark("%s drop%.1f" % [s, d]); await _put(sp, 0.0, d); await _wait(1.5)
		for i in 3:
			_mark(s + " dash"); await _put(sp); await _tap("dash"); await _wait(0.9)
		for i in 2:
			_mark(s + " slide"); await _put(sp); Input.action_press("move_forward"); await _wait(0.15); Input.action_press("dash"); await _wait(0.9); _rel(); await _wait(0.5)
	_rel()
	print("[sound497] drive done")
	get_tree().quit()
