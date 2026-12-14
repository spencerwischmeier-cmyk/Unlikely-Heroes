extends Node
## dash387 probe (`--dash387-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## a scripted player dashes, jumps and steers in the air on a test arena far above level 1 (x +400) and logs, per case, what the
## same input gives: dash ticks, distance in 0.6 s, distance until the dash speed is gone, peak/end speed, air ticks, what a wall
## or railing does to it (stop / slide / bounce / vault), double-jump height, air reversal time, and how far the camera lens moves
## against Vesk in the dash (lurch). Presses are real key events sent from _process on the wall clock with Engine.max_fps at
## `--dash387-fps=60|144|240` (jitter263 rule: the render frame quantises the press, physics stays 120 Hz); each case runs
## `--dash387-reps=N` (default 6) times with the press dithered a few ms so it lands on different render / physics phases.
## `--dash387-only=a,b` runs some cases; `--dash387-trace` prints every trial; `--dash387-ticks` prints every tick of each
## trial (position, speed, ground, dash, wall). Hold times count physics ticks (a headless run can fall behind the wall clock).
## Output: one CASE row per case with mean and spread (max - min) of each number; a case whose spread is over its tolerance
## is marked VARIES (the same input gave a different result).
var out := "user://dash387.txt"
var rows: PackedStringArray = []
var only: Array = []
var trace := false
var fps := 144
var reps := 6
var L: Node
var P: CharacterBody3D
var A := Vector3(400, 90, -400)
var yF := 0.0
var deck: AnimatableBody3D
var deck_x0 := 0.0
var deck_t := 0.0
var deck_run := false
const DECK_V := 4.0
const STEPS := 24
var ticks: Array = []        # {us, p, v, g, dt, wall, wn, lens, ride}
var sched: Array = []
const DITHER := [0.0, 3.0, 7.0, 11.0, 13.0, 17.0, 5.0, 9.0]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dash387-probe="): out = a.substr(16)
		elif a.begins_with("--dash387-only="): only = Array(a.substr(15).split(","))
		elif a.begins_with("--dash387-fps="): fps = int(a.substr(14))
		elif a.begins_with("--dash387-reps="): reps = int(a.substr(15))
		elif a == "--dash387-trace": trace = true
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[dash387] ", s)

func _wait(sec: float) -> void:
	for k in int(sec * Engine.physics_ticks_per_second): await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "move_left", "move_right", "move_back", "fire"]: Input.action_release(a)
	for a in ["jump", "dash"]: _send(a, false)

# ---------------------------------------------------------------- arena
func _box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c)
	b.position = pos; b.rotation_degrees = rot; L.add_child(b); return b

func _build() -> void:
	_box(A + Vector3(0, -0.5, 0), Vector3(40, 1, 40))                         # deck: top A.y, x -20..20, z -20..20
	_box(A + Vector3(8.5, 2.0, -15), Vector3(1, 4, 8))                         # wall square to +x (face x = A.x + 8)
	_box(A + Vector3(8.5, 2.0, -5), Vector3(1, 4, 10), Vector3(0, 45, 0))      # wall at 45 deg
	_box(A + Vector3(8.05, 0.55, 5), Vector3(0.1, 1.1, 6))                     # railing, 1.1 m, floor beyond (face x = A.x + 8)
	_box(A + Vector3(8.5, 2.0, 15), Vector3(1, 4, 8), Vector3(0, 20, 0))       # wall turned 20 deg (a glancing-square hit)
	yF = A.y - 6.0
	_box(Vector3(A.x, yF - 0.5, A.z + 60), Vector3(120, 1, 80))                # lower floor, z +20..+100
	for i in 2:                                                                # slopes up +x: 15 and 28 deg, 24 m long
		var ang: float = [15.0, 28.0][i]
		var zz := A.z + 40 + i * 12
		var a := deg_to_rad(ang)
		_box(Vector3(A.x + 12 * cos(a) - 10, yF + 12 * sin(a) - 0.25 * cos(a), zz), Vector3(24, 0.5, 6), Vector3(0, 0, ang))
	for s in STEPS:                                                            # stairs up +x from x0 = A.x - 7: 0.18 m rise, 0.45 m tread
		_box(Vector3(A.x - 7 + s * 0.45 + 0.225, yF + (s + 1) * 0.09, A.z + 66), Vector3(0.45, (s + 1) * 0.18, 6))
	_box(Vector3(A.x - 7 + STEPS * 0.45 + 5, yF + STEPS * 0.09, A.z + 66), Vector3(10, STEPS * 0.18, 6))   # landing at the top
	deck = AnimatableBody3D.new(); deck.collision_layer = 1; deck.collision_mask = 0; deck.sync_to_physics = true
	var c := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(14, 0.4, 6); c.shape = sh; deck.add_child(c)
	deck.position = Vector3(A.x - 20, yF + 3.0, A.z + 84); deck_x0 = deck.position.x; L.add_child(deck)   # floating: leaving it is a fall

func _place(p: Vector3, yaw: float) -> void:
	_rel(); sched.clear()
	P.global_position = p; P.velocity = Vector3.ZERO; P.cam.yaw = yaw; P.face_yaw = yaw
	P.dash_cd = 0.0; P.dash_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0; P.melee_cd = 0.0; P.swing_hook = null
	P.sliding = false; P.slam = 0; P.ledge_t = 0.0; P.riding = false; P.jumps = 0; P.coyote = 0.0; P.since_dash = 9.0
	P.long_jump = false; P.vault_dur = 0.0; P.land_age = 9.0
	if P.has_method("_set_low"): P._set_low(false)
	if Game.combat: Game.combat.invuln = 0.0; Game.combat.hull = Game.combat.max_hull
	Game.input_locked = false
	if P.cam.has_method("snap"): P.cam.snap(P)

# ---------------------------------------------------------------- input and sampling
func _send(a: String, down: bool) -> void:
	var e: InputEvent = null
	for x in InputMap.action_get_events(a):
		if x is InputEventKey: e = x.duplicate(); break
	if e == null: return
	e.pressed = down; Input.parse_input_event(e)

## press `a` `after` ms of game time from now, held `hold` ms ("move_*" actions are held with Input.action_press).
## Times count physics ticks (headless the level can run slower than the wall clock), but the event itself is sent from
## _process, on the first render frame after that tick (the jitter263 rule: the render frame quantises the press).
func _press(a: String, after: float, hold: float) -> void:
	var hz := float(Engine.physics_ticks_per_second)
	var at := ticks.size() + after / 1000.0 * hz
	sched.append({"a": a, "at": at, "hold": hold / 1000.0 * hz, "sent": false, "rel": -1.0, "us": 0, "tick": 0})

func _process(_dt: float) -> void:
	var now := float(ticks.size()) + _sub()
	for s in sched:
		if not s.sent and now >= s.at:
			s.sent = true; s.rel = s.at + s.hold; s.us = Time.get_ticks_usec(); s.tick = ticks.size()
			if String(s.a).begins_with("move_"): Input.action_press(s.a)
			else: _send(s.a, true)
		elif s.sent and s.rel >= 0.0 and now >= s.rel:
			s.rel = -1.0
			if String(s.a).begins_with("move_"): Input.action_release(s.a)
			else: _send(s.a, false)

## where between physics ticks this render frame falls (0..1), so a dithered press lands on different tick phases
func _sub() -> float:
	return Engine.get_physics_interpolation_fraction()

func _physics_process(dt: float) -> void:
	if P == null: return
	if deck_run:
		deck_t += dt
		deck.global_position.x = deck_x0 + DECK_V * deck_t
	var cam := get_viewport().get_camera_3d()
	ticks.append({"us": Time.get_ticks_usec(), "p": P.global_position, "v": P.velocity, "g": P.grounded, "dt": P.dash_t,
		"wall": P.is_on_wall(), "wn": P.get_wall_normal() if P.is_on_wall() else Vector3.ZERO, "lens": cam.global_position if cam else Vector3.ZERO,
		"jumps": P.jumps, "vault": P.vault_dur > 0.0, "deck": deck.global_position.x})

# ---------------------------------------------------------------- measuring
static func _flat(v: Vector3) -> float: return Vector2(v.x, v.z).length()

## the dash: from the tick dash_t starts
func _dash_stats(dir: Vector3, deck_rel := false) -> Dictionary:
	var i0 := -1
	for i in range(1, ticks.size()):
		if ticks[i].dt > 0.0 and ticks[i - 1].dt <= 0.0: i0 = i; break
	if i0 < 0: return {}
	var p0: Vector3 = ticks[i0 - 1].p
	var us0: int = ticks[i0].us
	var n := 0; var air := 0; var peak := 0.0; var d06 := 0.0; var carry := -1.0; var end_v := 0.0; var path := 0.0
	var lurch := 0.0; var off0: Vector3 = ticks[i0 - 1].lens - ticks[i0 - 1].p
	var hit := ""; var vin := 0.0; var after_wall := Vector3.ZERO; var wall_i := -1
	var vault := false
	for i in range(i0, ticks.size()):
		var t: Dictionary = ticks[i]
		var el: float = float(i - i0) / float(Engine.physics_ticks_per_second)
		if el > 0.6: break
		if t.dt > 0.0: n += 1
		if not t.g: air += 1
		if t.vault: vault = true
		var v: Vector3 = t.v
		peak = maxf(peak, _flat(v))
		var pp: Vector3 = ticks[i - 1].p
		path += (t.p - pp).length()
		var dx: Vector3 = t.p - p0
		if deck_rel: dx.x -= (t.deck - ticks[i0 - 1].deck)
		d06 = Vector2(dx.x, dx.z).dot(Vector2(dir.x, dir.z))
		if carry < 0.0 and t.dt <= 0.0 and _flat(v) < 8.4 + 0.3: carry = d06
		end_v = _flat(v)
		var off: Vector3 = t.lens - t.p
		lurch = maxf(lurch, (off - off0).length())
		if wall_i < 0 and t.wall and absf(t.wn.y) < 0.3: wall_i = i; vin = _flat(ticks[i - 1].v)
	if carry < 0.0: carry = d06
	# the whole hop: ticks off the ground before/after the dash and the top of the jump over the start
	var j_air := 0; var j_top := -INF; var y_start: float = ticks[0].p.y; var j_first := -1
	for i in ticks.size():
		if not ticks[i].g:
			j_air += 1; j_top = maxf(j_top, ticks[i].p.y - y_start)
			if j_first < 0: j_first = i
	if wall_i >= 0:
		# 0.15 s after the first wall contact: the velocity along / away from the wall
		var j := wall_i
		while j < ticks.size() - 1 and j - wall_i < 18: j += 1
		var wn: Vector3 = ticks[wall_i].wn; wn.y = 0; wn = wn.normalized()
		var v: Vector3 = ticks[j].v; v.y = 0
		var away := v.dot(wn); var along := (v - wn * away).length()
		hit = "bounce" if away > 1.0 else ("slide" if along > 3.0 else "stop")
		after_wall = Vector3(along, away, vin)
	if vault: hit = "vault"
	return {"ticks": n, "air": air, "hop_air": j_air, "hop_top": j_top if j_top > -INF else 0.0, "dash_after_jump": float(i0 - j_first) if j_first >= 0 else -1.0, "dash_lag": float(i0 - _sent("dash")), "jump_lag": float(j_first - _sent("jump")) if j_first >= 0 and _sent("jump") >= 0 else -1.0, "peak": peak, "d06": d06, "carry": carry, "endv": end_v, "lurch": lurch, "hit": hit, "wall": after_wall, "path": path}

## the tick the first press of `a` was sent on (-1: none)
func _sent(a: String) -> int:
	for e in sched:
		if e.a == a and e.sent: return int(e.tick)
	return -1

func _jump_stats(tk: int) -> Dictionary:
	# the double jump: the first tick after the press where jumps reaches 2; its height gain to the apex
	var i0 := -1
	for i in range(1, ticks.size()):
		if i >= tk and ticks[i].jumps >= 2 and ticks[i - 1].jumps < 2: i0 = i; break
	if i0 < 0: return {"gain": -1.0, "lag": -1.0}
	var y0: float = ticks[i0 - 1].p.y; var top := y0
	for k in range(i0, ticks.size()):
		top = maxf(top, ticks[k].p.y)
		if ticks[k].v.y < -2.0: break
	return {"gain": top - y0, "lag": float(i0 - tk), "vy0": float(ticks[i0].v.y)}

# ---------------------------------------------------------------- one trial
## runs `setup` (awaited; places him and schedules the presses), samples 1.6 s, returns `measure`'s answer
func _trial(setup: Callable, measure: Callable, secs := 1.6) -> Dictionary:
	ticks.clear()
	await setup.call()
	var n := int(secs * Engine.physics_ticks_per_second)
	for k in n: await get_tree().physics_frame
	_rel(); deck_run = false
	if OS.get_cmdline_user_args().has("--dash387-ticks"):
		for i in ticks.size():
			var t: Dictionary = ticks[i]
			if _flat(t.v) > 0.5 or not t.g: print("  t%03d p=(%.2f,%.2f,%.2f) v=(%.2f,%.2f,%.2f) g=%s dash=%.2f wall=%s wn=%s" % [i, t.p.x - A.x, t.p.y, t.p.z - A.z, t.v.x, t.v.y, t.v.z, t.g, t.dt, t.wall, t.wn])
	return measure.call()

var res := {}    # case -> Array of Dictionary
func _keep(c: String, r: Dictionary) -> void:
	if not (c.begins_with("wall") or c.begins_with("railing")): r.erase("hit"); r.erase("wall")
	if not res.has(c): res[c] = []
	res[c].append(r)
	if trace: _row("  %-14s %s" % [c, _fmt(r)])

static func _fmt(r: Dictionary) -> String:
	var s := ""
	for k in r:
		var v = r[k]
		s += " %s=%s" % [k, ("%.2f" % v) if v is float else str(v)]
	return s

# ---------------------------------------------------------------- cases
var _dither := 0.0
func _go(at: Vector3, yaw: float, run_s: float, dash_at: float, extra := Callable()) -> void:
	_place(at, yaw); await _wait(0.35)
	if run_s > 0.0: _press("move_forward", 0.0, 3000.0)
	_press("dash", run_s * 1000.0 + _dither, 60.0)
	if extra.is_valid(): extra.call()

func _cases() -> Array:
	var fwd := Vector3(1, 0, 0)
	var Y := PI * 0.5      # yaw facing +x
	var out_c := []
	# flat
	out_c.append(["flat_stand", func(): await _go(A + Vector3(-15, 0.05, 15), Y, 0.0, 0.0), func(): return _dash_stats(fwd)])
	out_c.append(["flat_run", func(): await _go(A + Vector3(-18, 0.05, 15), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	# straight after a landing (drop 2 m onto the deck, dash 40 ms after touchdown) vs the same run dash on flat ground
	out_c.append(["after_land", func():
		_place(A + Vector3(-18, 2.05, 12), Y); P.jumps = 1; P.grounded = false
		_press("move_forward", 0.0, 3000.0)
		var tl := sqrt(2.0 * 2.0 / (28.0 * 1.25))
		_press("dash", tl * 1000.0 + 60.0 + _dither, 60.0), func(): return _dash_stats(fwd)])
	# mid-jump dash at the top of a jump (from a run) and a standing jump
	out_c.append(["air_run", func():
		_place(A + Vector3(-18, 0.05, 10), Y); await _wait(0.35)
		_press("move_forward", 0.0, 3000.0); _press("jump", 400.0, 600.0); _press("dash", 400.0 + 330.0 + _dither, 60.0), func(): return _dash_stats(fwd)])
	out_c.append(["air_stand", func():
		_place(A + Vector3(-15, 0.05, 10), Y); await _wait(0.35)
		_press("jump", 0.0, 600.0); _press("dash", 330.0 + _dither, 60.0), func(): return _dash_stats(fwd)])
	# off a ledge: run, dash 0.5 m before the deck edge (x = A.x + 20)
	out_c.append(["off_ledge", func(): await _go(A + Vector3(14.5 - 8.4 * 0.5, 0.05, 15), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	# walls: square on, at 45 deg, a 1.1 m railing (a run, dash 3 m short of them)
	out_c.append(["wall_square", func(): await _go(A + Vector3(5.0 - 8.4 * 0.5, 0.05, -15), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	out_c.append(["wall_45", func(): await _go(A + Vector3(5.0 - 8.4 * 0.5, 0.05, -4), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	out_c.append(["railing", func(): await _go(A + Vector3(5.0 - 8.4 * 0.5, 0.05, 5), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	# slopes and stairs, up (+x) and down (-x): run onto them, dash part way
	for i in 2:
		var ang: float = [15.0, 28.0][i]
		var a := deg_to_rad(ang)
		var zz := A.z + 40 + i * 12
		var nm: String = ["slope15", "slope28"][i]
		out_c.append([nm + "_up", func():
			await _go(Vector3(A.x - 10 + 4.0 * cos(a) - 4.2, yF + 0.05, zz), Y, 0.5, 0.0), func(): return _dash_stats(Vector3(cos(a), sin(a), 0))])
		out_c.append([nm + "_down", func():
			await _go(Vector3(A.x - 10 + 21.0 * cos(a), yF + 21.0 * sin(a) + 0.3, zz), -Y, 0.5, 0.0), func(): return _dash_stats(Vector3(-cos(a), -sin(a), 0))])
	out_c.append(["stairs_up", func(): await _go(Vector3(A.x - 7 - 4.6, yF + 0.05, A.z + 66), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	out_c.append(["stairs_down", func(): await _go(Vector3(A.x - 7 + STEPS * 0.45 + 4.0, yF + STEPS * 0.18 + 0.05, A.z + 66), -Y, 0.5, 0.0), func(): return _dash_stats(-fwd)])
	# plain runs down the stairs and the 28 deg slope (no dash): does he stay on the ground?
	out_c.append(["run_stairs_down", func():
		_place(Vector3(A.x - 7 + STEPS * 0.45 + 2.0, yF + STEPS * 0.18 + 0.05, A.z + 66), -Y); await _wait(0.35); _press("move_forward", _dither, 1500.0), func(): return _run_stats()])
	out_c.append(["run_slope28_down", func():
		var a := deg_to_rad(28.0)
		_place(Vector3(A.x - 10 + 22.0 * cos(a), yF + 22.0 * sin(a) + 0.3, A.z + 52), -Y); await _wait(0.35); _press("move_forward", _dither, 1500.0), func(): return _run_stats()])
	out_c.append(["wall_20", func(): await _go(A + Vector3(5.0 - 8.4 * 0.5, 0.05, 15), Y, 0.5, 0.0), func(): return _dash_stats(fwd)])
	# a moving deck (4 m/s +x): dash with it and against it; distance measured on the deck
	out_c.append(["deck_with", func():
		deck_run = false; deck.global_position.x = deck_x0; await _wait(0.05); deck_t = 0.0; deck_run = true
		await _go(Vector3(deck.global_position.x - 6.5, yF + 3.25, A.z + 84), Y, 0.5, 0.0), func(): return _dash_stats(fwd, true)])
	out_c.append(["deck_against", func():
		deck_run = false; deck.global_position.x = deck_x0; await _wait(0.05); deck_t = 0.0; deck_run = true
		await _go(Vector3(deck.global_position.x + 6.5, yF + 3.25, A.z + 84), -Y, 0.5, 0.0), func(): return _dash_stats(-fwd, true)])
	return out_c

func _jump_cases() -> Array:
	var Y := PI * 0.5
	var out_c := []
	for when in [200.0, 350.0, 500.0]:
		out_c.append(["double_%d" % int(when), func():
			_place(A + Vector3(-15, 0.05, 0), Y); await _wait(0.35)
			_press("jump", 0.0, 120.0); _press("jump", when + _dither, 600.0), func(): return _jump_stats(int(sched[1].tick))])
	# air reversal: full run, jump, at the top switch the stick to the other way
	out_c.append(["air_reverse", func():
		_place(A + Vector3(-18, 0.05, -10), Y); await _wait(0.35)
		_press("move_forward", 0.0, 400.0 + 330.0 + _dither); _press("jump", 400.0, 600.0); _press("move_back", 400.0 + 330.0 + _dither, 1200.0), func(): return _reverse_stats(int(sched[2].tick))])
	return out_c

func _run_stats() -> Dictionary:
	var air := 0; var n := 0; var top := 0.0
	for t in ticks:
		if _flat(t.v) < 1.0: continue
		n += 1
		if not t.g: air += 1
		top = maxf(top, _flat(t.v))
	return {"air": air, "moving": n, "peak": top}

func _reverse_stats(tk: int) -> Dictionary:
	var i0 := tk
	if i0 >= ticks.size(): return {}
	var v0: float = ticks[i0].v.x
	var t_zero := -1.0; var v_06 := 0.0; var land := false
	for i in range(i0, ticks.size()):
		var el: float = float(i - i0) / float(Engine.physics_ticks_per_second)
		if t_zero < 0.0 and ticks[i].v.x <= 0.0: t_zero = el
		if el <= 0.3: v_06 = ticks[i].v.x
		if ticks[i].g and el > 0.05: land = true; break
	return {"v0": v0, "t_zero": t_zero, "v03": v_06, "landed_first": land and t_zero < 0.0}

# ---------------------------------------------------------------- run
func _want(c: String) -> bool:
	if only.is_empty(): return true
	for o in only: if c.begins_with(o): return true
	return false

const TOL := {"ticks": 1.5, "d06": 0.35, "carry": 0.35, "peak": 0.5, "endv": 0.6, "air": 2.5, "lurch": 0.3, "gain": 0.15, "t_zero": 0.05, "v03": 0.6, "lag": 2.5}
## wall/railing cases: the run-in before the dash varies with the press dither, so the distance to the wall does too
const WALL_SKIP := ["d06", "carry", "path"]

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _wait(3.0)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.input_locked = false
	_build()
	await _wait(0.5)
	Engine.max_fps = fps
	_row("dash387 off=%s fps=%d physics %d Hz reps %d" % [str(OS.get_cmdline_user_args().has("--no-dash387")), fps, Engine.physics_ticks_per_second, reps])
	for c in _cases() + _jump_cases():
		if not _want(c[0]): continue
		for r in reps:
			_dither = DITHER[r % DITHER.size()]
			var m: Dictionary = await _trial(c[1], c[2])
			_keep(c[0], m)
	var varies := 0
	for c in res:
		var arr: Array = res[c]
		var keys := {}
		for r in arr: for k in r: if r[k] is float or r[k] is int: keys[k] = true
		var s := "CASE %-14s fps=%-3d n=%d" % [c, fps, arr.size()]
		var bad := []
		for k in keys:
			var lo := INF; var hi := -INF; var sum := 0.0; var n := 0
			for r in arr:
				if not r.has(k): continue
				var v := float(r[k]); lo = minf(lo, v); hi = maxf(hi, v); sum += v; n += 1
			if n == 0: continue
			s += " %s=%.2f(%.2f)" % [k, sum / n, hi - lo]
			if TOL.has(k) and hi - lo > TOL[k] and not ((c.begins_with("wall") or c.begins_with("railing")) and k in WALL_SKIP): bad.append(k)
		var hits := {}
		for r in arr:
			if r.has("hit") and r.hit != "": hits[r.hit] = int(hits.get(r.hit, 0)) + 1
		if not hits.is_empty(): s += " hit=" + str(hits)
		if hits.size() > 1: bad.append("hit")
		if not bad.is_empty(): s += " VARIES:" + ",".join(bad); varies += 1
		_row(s)
	_row("TOTAL fps=%d cases=%d varies=%d" % [fps, res.size(), varies])
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	Engine.max_fps = 0
	get_tree().quit()
