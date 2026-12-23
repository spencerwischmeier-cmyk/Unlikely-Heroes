extends Node
## vesk278 drive (`--vesk278-drive[=<reps>]`, with `--no-title --no-cutscenes --no-bots --fixed-fps 60`; adds the logger and
## quits at the end). Finds an open flat run (zone centres, 8 headings, floor every 2 m and nothing at knee / chest height
## for 24 m), pins the camera along it and plays each movement case `reps` times (default 2) with synthetic input:
## walk / run starts and stops, a 90 degree turn, a reversal, a running jump, small / big drops (and one while running), a
## dash from standing and from a run, the wrench (one swing, mashing through the cool-down, swings on the run) and a swing
## release (Vesk put on the nearest hook with floor under it, released with jump). Ledge pops: run ledge252's probe with
## `--vesk278-log` instead.

const Log := preload("res://scripts/level/vesk278/vesk278_log.gd")
const MOVES := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "melee", "fire"]

var reps := 2
var lg: Node
var spot := Vector3.INF
var yaw := 0.0
var cases: Array = []
var ci := -1
var t := 0.0
var steps: Array = []
var si := 0
var hook: Node3D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000          # before the player reads the input and the camera
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vesk278-drive="): reps = int(a.substr(16))
	lg = get_parent().get_node_or_null("Vesk278Log")
	if lg == null:
		lg = Log.new(); lg.name = "Vesk278Log"; get_parent().add_child.call_deferred(lg)
	await get_tree().create_timer(12.0).timeout
	_find_spot()
	_find_hook()
	var tap := func(a: String, at: float) -> Array: return [[at, "press", a, 1.0], [at + 0.05, "release", a, 0.0]]
	var C := {}
	C["walk"] = [[0.0, "press", "move_forward", 0.45], [2.5, "release", "move_forward", 0.0], [4.0, "end", "", 0.0]]
	C["run"] = [[0.0, "press", "move_forward", 1.0], [2.5, "release", "move_forward", 0.0], [4.0, "end", "", 0.0]]
	C["turn90"] = [[0.0, "press", "move_forward", 1.0], [1.5, "release", "move_forward", 0.0], [1.5, "press", "move_right", 1.0], [3.0, "release", "move_right", 0.0], [4.5, "end", "", 0.0]]
	C["reverse"] = [[0.0, "press", "move_forward", 1.0], [1.6, "release", "move_forward", 0.0], [1.6, "press", "move_back", 1.0], [3.0, "release", "move_back", 0.0], [4.5, "end", "", 0.0]]
	C["run_jump"] = [[0.0, "press", "move_forward", 1.0]] + tap.call("jump", 1.2) + [[3.0, "release", "move_forward", 0.0], [4.5, "end", "", 0.0]]
	C["drop_small"] = [[0.0, "lift", "", 1.5], [2.5, "end", "", 0.0]]
	C["drop_big"] = [[0.0, "lift", "", 6.0], [3.0, "end", "", 0.0]]
	C["drop_run"] = [[0.0, "press", "move_forward", 1.0], [1.2, "lift", "", 3.0], [3.0, "release", "move_forward", 0.0], [4.5, "end", "", 0.0]]
	C["drop_run_big"] = [[0.0, "press", "move_forward", 1.0], [1.2, "lift", "", 9.0], [3.6, "release", "move_forward", 0.0], [4.8, "end", "", 0.0]]   # move499
	C["dash_stand"] = tap.call("dash", 0.3) + [[2.0, "end", "", 0.0]]
	C["dash_run"] = [[0.0, "press", "move_forward", 1.0]] + tap.call("dash", 1.2) + [[2.6, "release", "move_forward", 0.0], [4.0, "end", "", 0.0]]
	C["wrench_one"] = tap.call("melee", 0.3) + [[3.0, "end", "", 0.0]]
	var mash: Array = []
	for k in 16: mash += tap.call("melee", 0.3 + k * 0.2)
	C["wrench_mash"] = mash + [[5.0, "end", "", 0.0]]
	C["wrench_run"] = [[0.0, "press", "move_forward", 1.0]] + tap.call("melee", 1.0) + tap.call("melee", 1.6) + tap.call("melee", 2.4) + [[3.2, "release", "move_forward", 0.0], [4.8, "end", "", 0.0]]
	# vesksnd401: a swing cut short by a dash (its whoosh should not ring on)
	C["wrench_cancel"] = tap.call("melee", 0.3) + tap.call("dash", 0.42) + tap.call("melee", 1.6) + tap.call("dash", 1.7) + [[3.2, "end", "", 0.0]]
	if hook: C["swing"] = [[0.0, "swing", "", 0.0], [1.3, "press", "jump", 1.0], [1.35, "release", "jump", 0.0], [1.35, "press", "move_forward", 1.0], [2.6, "release", "move_forward", 0.0], [4.5, "end", "", 0.0]]
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--vesk278-only="): only = a.substr(15)
	# t823: `--vesk278-shift=<s>`: every key but the first comes that much later, so a stop or a turn meets another part of the stride
	var late := 0.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--vesk278-shift="): late = float(a.substr(16))
	if late != 0.0:
		for k in C: C[k] = (C[k] as Array).map(func(s: Array) -> Array: return s if float(s[0]) == 0.0 else [float(s[0]) + late] + s.slice(1))
	for r in reps:
		for k in C: if only == "" or (only.split(",") as Array).has(k): cases.append([k, C[k]])
	print("[vesk278] drive: spot %s yaw %.2f hook %s, %d cases" % [spot, yaw, hook.global_position if hook else "none", cases.size()])
	_next()

func _floor(p: Vector3, up := 1.0, down := 3.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, up, 0), p - Vector3(0, down, 0)); q.collision_mask = 1
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y < 0.97: return Vector3.INF
	return h.position

func _clear_len(c: Vector3, dir: Vector3) -> float:
	var ss := get_viewport().world_3d.direct_space_state
	var n := 0.0
	while n < 30.0:
		var f := _floor(c + dir * (n + 2.0))
		if f == Vector3.INF or absf(f.y - c.y) > 0.15: break
		var blocked := false
		for hgt in [0.5, 1.3]:
			var q := PhysicsRayQueryParameters3D.create(c + dir * n + Vector3(0, hgt, 0), c + dir * (n + 2.0) + Vector3(0, hgt, 0)); q.collision_mask = 1
			if not ss.intersect_ray(q).is_empty(): blocked = true
		if blocked: break
		n += 2.0
	return n

func _find_spot() -> void:
	var best := 0.0
	var zs: Array = Game.level.get("zones") if Game.level.get("zones") != null else []
	var cands: Array = []
	for z in zs:
		if z is Dictionary and z.has("rect"):
			var c: Vector2 = (z.rect as Rect2).get_center()
			cands.append(Vector3(c.x, float(z.get("y", 0.0)), c.y))
	for c0 in cands:
		var c := _floor(c0, 2.0, 4.0)
		if c == Vector3.INF: continue
		for k in 8:
			var a := TAU * k / 8.0
			var dir := Vector3(sin(a), 0, cos(a))
			var l1 := _clear_len(c, dir)
			if l1 > best: best = l1; spot = c; yaw = a
	print("[vesk278] open run %.0f m" % best)

func _find_hook() -> void:
	var hs: Array = Game.level.get("hooks") if Game.level.get("hooks") != null else []
	var bd := INF
	for h in hs:
		if not (h is Node3D): continue
		var f := _floor((h as Node3D).global_position + Vector3(0, -3.0, 0), 0.5, 14.0)
		if f == Vector3.INF: continue
		var d: float = (h as Node3D).global_position.distance_to(spot)
		if d < bd: bd = d; hook = h

func _release_all() -> void:
	for a in MOVES:
		if InputMap.has_action(a): Input.action_release(a)

func _next() -> void:
	_release_all()
	ci += 1; t = 0.0; si = 0
	if ci >= cases.size():
		get_tree().quit()
		return
	steps = cases[ci][1]
	var p = Game.player
	p.velocity = Vector3.ZERO
	p.global_position = spot + Vector3(0, 0.1, 0)
	p.melee_cd = 0.0
	(func(): lg.set("case", cases[ci][0])).call()

var _settle := 0.0
func _physics_process(dt: float) -> void:
	if ci < 0 or ci >= cases.size(): return
	var p = Game.player
	if Game.cam and Game.cam.get("yaw") != null: Game.cam.yaw = yaw
	if _settle < 1.2:
		_settle += dt
		if _settle < 1.2: return
	t += dt
	while si < steps.size() and t >= float(steps[si][0]):
		var s: Array = steps[si]
		match s[1]:
			"press": Input.action_press(s[2], s[3])
			"release": Input.action_release(s[2])
			"lift": p.global_position += Vector3(0, s[3], 0); p.velocity.y = 0.0
			"swing":
				p.global_position = hook.global_position + Vector3(0, -3.5, 0) - Vector3(sin(yaw), 0, cos(yaw)) * 2.5
				p.velocity = Vector3(sin(yaw), 0, cos(yaw)) * 6.0
				p._start_swing(hook)
			"end":
				_settle = 0.0
				_next(); return
		si += 1
