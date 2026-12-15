extends Node
## jet436 probe (`--jet436-probe[=out.tsv]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>
## --fixed-fps 60): rides every grind rail in level 1 and jumps on the way off, one row per case.
## Cases: ground (a plain jump from the floor, once, the reference), jump_q (jump at 25% along the rail),
## jump_mid (at 50%), jump_late (at 80%), pop (2 m before the end), end_coyote (ride off the end, jump 2 ticks later),
## end_late (ride off the end, jump 0.35 s later: the double jump).
## Per case: the jump's vy, jumps before -> after, the biggest jet_burst in the 0.25 s after the press, and the
## reason the plain jump check missed (from jet436's event, logged with or without --no-jet436).
## `--j436-only=<rail ids, comma>`

var out := "user://jet436.tsv"
var rows: PackedStringArray = []
var L: Node
var P: CharacterBody3D
var only: Array = []
const J436 = preload("res://scripts/level/jet436/jet436.gd")
const CASES := ["jump_q", "jump_mid", "jump_late", "pop", "end_coyote", "end_late"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jet436-probe="): out = a.substr(15)
		if a.begins_with("--j436-only="): only = Array(a.substr(12).split(","))
	J436.log_on = true
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[jet436] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _q(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

func _th(r: Dictionary, u: float) -> Vector3:
	var t := _q(r, u + 0.3) - _q(r, u - 0.3); t.y = 0.0
	return t.normalized()

func _reset(pos: Vector3, vel: Vector3, face: Vector3) -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)
	P.riding = false; P.swing_hook = null; P.rail_cool = 0.0; P.last_rail = null; P.last_rail_t = 0.0
	P.dash_t = 0.0; P.dash_cd = 0.0; P.sliding = false; P.carry_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0
	P.long_jump = false; P.jet_burst = 0.0
	P.global_position = pos; P.velocity = vel
	P.grounded = false; P.jumps = 1
	if face.length() > 0.1: P.cam.yaw = atan2(face.x, face.z); P.face_yaw = P.cam.yaw

## press jump and watch the next 0.25 s
func _jump_watch() -> Dictionary:
	var j0: int = P.jumps
	J436.events.clear()
	Input.action_press("jump")
	var peak := 0.0; var vy := -99.0; var j1 := j0
	for k in 15:
		await get_tree().physics_frame
		if k == 3: Input.action_release("jump")
		peak = maxf(peak, P.jet_burst)
		if P.jumps != j0 and vy == -99.0: vy = P.velocity.y; j1 = P.jumps
	Input.action_release("jump")
	var ev := "-"
	if not J436.events.is_empty():
		var e: Dictionary = J436.events[0]
		ev = "%s/%s/%.1f" % [e.kind, e.why, e.vy]
	return { j0 = j0, j1 = j1, vy = vy, peak = peak, ev = ev }

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(180)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.input_locked = false
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	await _frames(30)
	_row("# jet436 %s  rails %d" % ["OFF" if not J436.ON else "on", L.rails.size()])
	_row("rail\tcase\tslope\tjumps\tvy\tpeak\tevent")
	# reference: a plain jump from the start floor
	_reset(L.start_pos, Vector3.ZERO, Vector3.ZERO); P.jumps = 0
	await _frames(40)
	var g := await _jump_watch()
	_row("-\tground\t-\t%d>%d\t%.1f\t%.2f\t%s" % [g.j0, g.j1, g.vy, g.peak, g.ev])
	for i in L.rails.size():
		if not only.is_empty() and not only.has(str(i)): continue
		for c in CASES: await _case(i, c)
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _case(i: int, c: String) -> void:
	var r: Dictionary = L.rails[i]
	var t1 := _th(r, 1.0)
	_reset(_q(r, 1.0) + Vector3(0, 0.25, 0) - t1 * 0.3, t1 * 8.0 + Vector3(0, -1.0, 0), t1)
	var t := 0.0; var on := false; var res := {}; var slope := 0.0; var left_f := -1
	while t < 16.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if P.riding and P.rail == r:
			on = true
			var done_u: float = P.rail_off if P.rail_dir > 0.0 else r.length - P.rail_off
			var left: float = r.length - done_u
			slope = P.velocity.y
			var at := { jump_q = 0.25, jump_mid = 0.5, jump_late = 0.8 }
			if at.has(c) and done_u >= r.length * at[c]: res = await _jump_watch(); break
			if c == "pop" and left <= 2.0: res = await _jump_watch(); break
		elif on:
			if P.riding: break   # caught another rail
			left_f += 1
			if c == "end_coyote" and left_f >= 1: res = await _jump_watch(); break
			if c == "end_late" and left_f >= 20: res = await _jump_watch(); break
		elif t > 3.0: break
	if res.is_empty():
		_row("%d\t%s\t-\t-\t-\t-\t%s" % [i, c, "not caught" if not on else "no exit"])
	else:
		_row("%d\t%s\t%.1f\t%d>%d\t%.1f\t%.2f\t%s" % [i, c, slope, res.j0, res.j1, res.vy, res.peak, res.ev])
	P.riding = false; P.velocity = Vector3.ZERO
	P.global_position = L.start_pos
	await _frames(20)
