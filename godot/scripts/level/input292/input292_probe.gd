extends Node
## input292 probe (`--input292-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## a scripted player presses jump / dash / swing at awkward moments in a test arena built far above level 1 and logs
## every press that did nothing or did the wrong thing. Presses are sent as real key events from _process on the
## wall clock, with Engine.max_fps at 60, 144 and 240, so the frame-rate quantisation is the real one.
## Cases (jump = J, dash = D, swing = S): coyote sweep J; landing buffer sweep J; stairs up/down, slope up/down,
## lift rising/falling J D; top of a climb (ledge grab) J D; mid wrench swing J D; hit-stop J D S; KO respawn J D;
## swing press just after a ledge / just before landing S.
## A trial = place Vesk, move him, press once at a chosen moment; the verdict is read from per-tick state:
##   ok     the move happened as intended (ground jump / dash / swing)
##   late   it happened, but later than the buffer promises, or as the wrong kind (double jump burnt just above the floor)
##   eaten  able to do it at the press (or kept by the buffer) and nothing happened within 0.45 s
const JUMPV := 5.0
var out := "user://input292.txt"
var rows: PackedStringArray = []
var L: Node
var trace := OS.get_cmdline_user_args().has("--input292-trace")   # s709: the ticks round each press
var P: CharacterBody3D
var A := Vector3(400, 80, 400)
var yF := 0.0                      # lower floor top
var ticks: Array = []              # per physics tick: [us, frame, grounded, vy, jumps, dash_t, swing, coyote, dash_cd, ledge_t]
var sched: Array = []              # {a, at (us, 0 = waiting for trigger), after (us), sent, rel, st}
var trig_us := 0
var trig_kind := ""
var lift: AnimatableBody3D
var lift_y0 := 0.0
var lift_t := 0.0
var hook: Node3D
var _prev_grounded := true
var _fps := 144

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--input292-probe="): out = a.substr(17)
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[input292] ", s)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash", "hook", "melee", "fire"]: Input.action_release(a)

# ---------------------------------------------------------------- arena
func _box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c)
	b.position = pos; b.rotation_degrees = rot; L.add_child(b); return b

func _build() -> void:
	_box(A + Vector3(0, -0.5, 0), Vector3(24, 1, 24))                  # main deck, top = A.y
	yF = A.y - 4.0
	_box(Vector3(A.x, yF - 0.5, A.z), Vector3(160, 1, 160))           # lower floor
	for i in 14: _box(Vector3(A.x - 60 + i * 0.6, yF + 0.1 * (i + 1), A.z + 30), Vector3(0.6, 0.2 * (i + 1), 6))   # stairs, up = +x
	_box(Vector3(A.x - 60 + 14 * 0.6 + 3, yF + 0.5 * 2.8 , A.z + 30), Vector3(6, 2.8, 6))                          # landing at their top
	_box(Vector3(A.x + 30, yF + 2.4, A.z + 30), Vector3(18, 0.5, 6), Vector3(0, 0, 18))                              # slope, up = +x, 18 deg
	_box(Vector3(A.x + 5, yF + 1.0, A.z - 30), Vector3(5, 2.0, 6))                                                   # climb block, face at x = A.x + 2.5
	lift = AnimatableBody3D.new(); lift.collision_layer = 1; lift.collision_mask = 0; lift.sync_to_physics = true
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(5, 0.4, 5); c.shape = s; lift.add_child(c)
	lift.position = Vector3(A.x - 30, yF + 0.2, A.z - 30); lift_y0 = lift.position.y; L.add_child(lift)
	hook = Node3D.new(); hook.position = A + Vector3(20, 6.0, 0); L.add_child(hook); var rg := Node3D.new(); hook.add_child(rg); hook.set_meta("ring", rg); L.hooks.append(hook)

func _place(p: Vector3, yaw: float) -> void:
	_rel(); sched.clear(); trig_us = 0; trig_kind = ""
	P.global_position = p; P.velocity = Vector3.ZERO; P.cam.yaw = yaw; P.face_yaw = yaw
	P.dash_cd = 0.0; P.dash_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0; P.melee_cd = 0.0; P.melee_buf = 0.0; P.swing_hook = null
	P.sliding = false; P.slam = 0; P.ledge_t = 0.0; P.riding = false; P.jumps = 0; P.coyote = 0.0; P.since_dash = 9.0
	Game.input_locked = false

func _settle(sec := 0.5) -> void:
	await _wait(sec)

# ---------------------------------------------------------------- input and sampling
func _send(a: String, down: bool) -> void:
	var evs := InputMap.action_get_events(a)
	var e: InputEvent = null
	for x in evs: if x is InputEventKey: e = x.duplicate(); break
	if e == null and not evs.is_empty(): e = evs[0].duplicate()
	if e == null: return
	e.pressed = down; Input.parse_input_event(e)

func _press(a: String, delay_ms: float, trigger := "") -> void:
	sched.append({"a": a, "at": 0 if trigger != "" else Time.get_ticks_usec() + int(delay_ms * 1000), "after": int(delay_ms * 1000), "sent": false, "rel": 0, "st": {}})

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	for s in sched:
		if s.at == 0 and trig_us != 0: s.at = trig_us + s.after
		if not s.sent and s.at != 0 and now >= s.at:
			s.sent = true; s.rel = now + 45000
			s.st = {"us": now, "grounded": P.grounded, "coyote": P.coyote, "jumps": P.jumps, "dcd": P.dash_cd, "ground_ray": P.is_on_floor(), "vy": P.velocity.y}
			_send(s.a, true)
		elif s.sent and s.rel != 0 and now >= s.rel:
			s.rel = 0; _send(s.a, false)

func _physics_process(_dt: float) -> void:
	if P == null: return
	var g: bool = P.grounded
	if _prev_grounded and not g and trig_kind == "leave" and trig_us == 0: trig_us = Time.get_ticks_usec()
	if trig_kind == "grab" and trig_us == 0 and P.ledge_t > 0.0: trig_us = Time.get_ticks_usec()
	_prev_grounded = g
	ticks.append([Time.get_ticks_usec(), Engine.get_physics_frames(), g, P.velocity.y, P.jumps, P.dash_t, P.swing_hook != null, P.coyote, P.dash_cd, P.ledge_t, P.global_position.y - yF, P.jump_buf])
	if lift:
		lift_t += _dt
		lift.global_position.y = lift_y0 + (sin(lift_t * 0.55) * 0.5 + 0.5) * 7.0

## first jump/dash/swing event after `us`: {kind, t_ms, jumps}
func _event(act: String, us: int) -> Dictionary:
	var pv := -99.0
	for i in range(1, ticks.size()):
		var t: Array = ticks[i]; var q: Array = ticks[i - 1]
		if t[0] < us: continue
		match act:
			"jump":
				if t[3] > JUMPV and (t[3] > q[3] + 4.0 or t[4] > q[4]): return {"kind": "ground" if t[4] <= 1 else ("double" if q[4] < 2 else "wall"), "t": (t[0] - us) / 1000.0, "jumps": t[4], "i": i}
			"dash":
				if t[5] > 0.0 and q[5] <= 0.0: return {"kind": "dash", "t": (t[0] - us) / 1000.0, "i": i}
			"hook":
				if t[6] and not q[6]: return {"kind": "swing", "t": (t[0] - us) / 1000.0, "i": i}
	return {}

func _can(act: String, st: Dictionary) -> bool:
	match act:
		"jump": return st.grounded or st.coyote > 0.0 or st.jumps < 2
		"dash": return st.dcd <= 0.12
	return true

# ---------------------------------------------------------------- trials
## one trial: `setup` (Callable, awaited) places and starts him, `trigger` ("", "leave", "grab") arms the press, press `act`
## `delay_ms` after the trigger (or after the setup), 0.7 s later read the verdict. Returns {v, kind, t}
func _trial(setup: Callable, act: String, delay_ms: float, trigger := "", extra := Callable()) -> Dictionary:
	await setup.call()
	ticks.clear(); trig_kind = trigger; trig_us = 0; _prev_grounded = P.grounded
	_press(act, delay_ms, trigger)
	if extra.is_valid(): extra.call()
	await _wait(1.0)
	var end := Time.get_ticks_usec() + 1500000
	while not sched.is_empty() and Time.get_ticks_usec() < end and (not sched.back().sent or Time.get_ticks_usec() < sched.back().st.us + 700000): await get_tree().physics_frame   # s709: 0.7 s after the press itself (a press at 1000 ms was judged before it could land)
	_rel()
	var s: Dictionary = sched.back() if not sched.is_empty() else {}
	if s.is_empty() or not s.sent: return {"v": "nopress", "kind": "", "t": 0.0}
	var ev := _event(act, s.st.us)
	var able := _can(act, s.st)
	var v := "eaten"
	if not ev.is_empty(): v = "ok" if ev.t <= 220.0 else "late"
	elif not able: v = "unable"      # (no jump left / dash cooling at the press, and nothing kept it)
	if trace: _trace(act, delay_ms, v, s.st)
	return {"v": v, "kind": ev.get("kind", ""), "t": ev.get("t", -1.0), "st": s.st}

func _trace(act: String, d: float, v: String, st: Dictionary) -> void:
	print("[input292-trace] %s d=%.0f %s at press: grounded=%s coyote=%.2f jumps=%d vy=%.2f" % [act, d, v, st.grounded, st.coyote, st.jumps, st.vy])
	var s := ""
	for t in ticks:
		var ms: float = (t[0] - st.us) / 1000.0
		if ms > -40.0 and ms < 260.0: s += " %d:%s j%d v%.1f c%.2f l%.2f y%.2f b%.2f|" % [ms, "G" if t[2] else "a", t[4], t[3], t[7], t[9], t[10], t[11]]
	print("   ", s)

func _cnt(label: String, res: Array) -> void:
	var n := {}
	var kinds := {}
	var worst := 0.0
	for r in res:
		n[r.v] = int(n.get(r.v, 0)) + 1
		if r.kind != "": kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
		worst = maxf(worst, float(r.t))
	_row("%-34s n=%2d ok=%2d late=%d eaten=%d unable=%d  kinds=%s worst_ms=%.0f nopress=%d" % [label, res.size(), n.get("ok", 0), n.get("late", 0), n.get("eaten", 0), n.get("unable", 0), str(kinds), worst, n.get("nopress", 0)])

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _wait(3.0)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.input_locked = false
	_build()
	await _wait(0.5)
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--input292-only="): only = a.substr(16)
	_row("input292 off=%s physics %d Hz" % [str(preload("res://scripts/level/input292/input292.gd").off), Engine.physics_ticks_per_second])
	if only == "" or only == "sweep": await _sweeps()
	if only == "" or only == "cases": await _cases()
	if only == "climb": await _climb()
	if only == "climbt": await _climb_ticks()
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	Engine.max_fps = 0
	get_tree().quit()

# ---------------------------------------------------------------- sweeps: effective coyote and buffer windows
func _edge_setup() -> void:
	_place(A + Vector3(9.3, 0.05, 0), PI * 0.5); await _settle(0.4)
	Input.action_press("move_forward")

func _drop_setup() -> void:
	_place(A + Vector3(-30, 1.2, 0), PI * 0.5); P.jumps = 1; P.grounded = false   # (a walk off the deck)
	P.global_position = Vector3(A.x - 30, yF + 1.6, A.z)

func _sweeps() -> void:
	for fps in [60, 144, 240]:
		Engine.max_fps = fps; _fps = fps
		# coyote: press d ms after the last grounded frame
		var last_ok := -1
		var res: Array = []
		var t := 0
		while t <= 260:
			var r: Dictionary = await _trial(_edge_setup, "jump", float(t), "leave")
			res.append(r)
			if r.v == "ok" and r.kind == "ground": last_ok = t
			_row("  coyote fps=%d d=%3d ms -> %s %s %.0f" % [fps, t, r.v, r.kind, r.t])
			t += 20
		_row("COYOTE fps=%d: last delay that still gave the ground jump = %d ms" % [fps, last_ok])
		# landing buffer: press before touchdown
		var r0: Dictionary = await _trial(_drop_setup, "jump", 5000.0)    # calibration: no press, find the landing time
		var land_ms := 0.0
		for i in range(1, ticks.size()):
			if ticks[i][2] and not ticks[i - 1][2]: land_ms = (ticks[i][0] - ticks[0][0]) / 1000.0; break
		var best := -1
		var ground_before: Array = []
		var tp := land_ms - 300.0
		while tp <= land_ms + 40.0:
			var r: Dictionary = await _trial(_drop_setup, "jump", maxf(tp, 1.0))
			var before := (land_ms - tp)
			var lt := 0.0
			for i in range(1, ticks.size()):
				if ticks[i][2] and not ticks[i - 1][2]: lt = (ticks[i][0] - ticks[0][0]) / 1000.0; break
			if r.v == "ok" and r.kind == "ground": best = maxi(best, int(before))
			_row("  buffer fps=%d press %3.0f ms before touchdown (landed at %.0f) -> %s %s %.0f" % [fps, before, lt, r.v, r.kind, r.t])
			tp += 20.0
		_row("BUFFER fps=%d: earliest press before touchdown that still gave the landing ground jump = %d ms" % [fps, best])

# ---------------------------------------------------------------- cases
func _run_stairs() -> void:
	_place(Vector3(A.x - 64.0, yF + 0.05, A.z + 30), PI * 0.5); await _settle(0.4); Input.action_press("move_forward")
func _run_stairs_down() -> void:
	_place(Vector3(A.x - 60 + 14 * 0.6 + 1, yF + 2.85, A.z + 30), -PI * 0.5); await _settle(0.4); Input.action_press("move_forward")
func _run_slope() -> void:
	_place(Vector3(A.x + 18.0, yF + 0.05, A.z + 30), PI * 0.5); await _settle(0.4); Input.action_press("move_forward")
func _run_slope_down() -> void:
	_place(Vector3(A.x + 40.5, yF + 5.5, A.z + 30), -PI * 0.5); await _settle(0.5); Input.action_press("move_forward")
func _on_lift() -> void:
	_place(lift.global_position + Vector3(0, 0.5, 0), PI * 0.5); await _settle(0.6)
func _run_wall() -> void:
	_place(Vector3(A.x - 3.0, yF + 0.05, A.z - 30), PI * 0.5); await _settle(0.4)
	Input.action_press("move_forward"); _press("jump", 250.0)
func _run_deck() -> void:
	_place(A + Vector3(-6, 0.05, 0), PI * 0.5); await _settle(0.5); Input.action_press("move_forward")
func _stand_deck() -> void:
	_place(A + Vector3(-3, 0.05, 0), PI * 0.5); await _settle(0.5)

func _climb() -> void:
	# top of a climb: the first jump is sent by the setup (250 ms in, at the block's face); the second press follows
	for act in ["jump", "dash"]:
		var res: Array = []
		for d in [330, 400, 470, 540, 610, 680, 750, 850, 1000]:
			res.append(await _trial(_run_wall, act, float(d)))
		_cnt("climb top (ledge grab)  %s" % act, res)

## s709: every moment of a climb, on the game's own clock (needs --fixed-fps 60: two ticks a frame, the same on a busy machine).
## He runs at a block and jumps at its face; one more press goes out k frames later. `low` = a 2.0 m block, jump held;
## `tap` = the same with a tapped first jump; `lip` = a 3.2 m block, jump and double jump, then a third press.
func _climb_ticks() -> void:
	Engine.max_fps = 0
	_box(Vector3(A.x + 5, yF + 1.6, A.z - 45), Vector3(5, 3.2, 6))
	var part := ""      # --input292-climbt=low|tap|lip|lip:28:54 (case, first and last press frame)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--input292-climbt="): part = a.substr(18)
	var pp := part.split(":")
	for c in [["low", -30.0, 20, [], 22, 46], ["tap", -30.0, 4, [], 6, 40], ["lip", -45.0, 20, [22], 28, 80]]:
		if part != "" and pp[0] != c[0]: continue
		var n := {}
		for k in range(int(pp[1]) if pp.size() > 2 else c[4], int(pp[2]) if pp.size() > 2 else c[5]):
			_rel(); await _frames(3)
			_place(Vector3(A.x - 1.0, yF + 0.05, A.z + c[1]), PI * 0.5); await _frames(30)
			Input.action_press("move_forward"); await _frames(18)
			ticks.clear()
			var sent := 0
			var st := {}
			for f in 220:
				if f == 0: _send("jump", true)
				if f == c[2]: _send("jump", false)
				for d in c[3]:
					if f == d: _send("jump", true)
					if f == d + 4: _send("jump", false)
				if f == k:
					sent = Time.get_ticks_usec(); st = {"i": ticks.size(), "g": P.grounded, "j": P.jumps, "lt": P.ledge_t, "vy": P.velocity.y, "y": P.global_position.y - yF, "x": P.global_position.x - A.x, "wall": P.wall_t}
					_send("jump", true)
				if f == k + 4: _send("jump", false)
				await _frames(1)
				if f > k + 90: break
			var got := "none"; var lag := -1; var kx := 0.0
			for i in range(maxi(int(st.i), 1), ticks.size()):
				var t: Array = ticks[i]; var q: Array = ticks[i - 1]
				if t[9] > q[9]: continue      # (the ledge catch itself)
				if t[4] > q[4] and t[3] > 4.0: got = "ground" if t[4] == 1 else "double"
				elif t[3] > q[3] + 4.0: got = "kick" if t[4] >= 2 else "ground"
				if got != "none": lag = i - int(st.i); break
			var rise := 0.0      # (a kick on the way up adds less than 4 m/s)
			for i in range(maxi(int(st.i), 1), mini(int(st.i) + 3, ticks.size())): rise = maxf(rise, ticks[i][3] - ticks[i - 1][3])
			if lag > 3 and rise > 2.0 and int(st.j) >= 2: got = "kick"; lag = 0
			var low := 99.0      # the lowest he got before standing on anything again
			for i in range(int(st.i), ticks.size()):
				low = minf(low, ticks[i][10])
				if ticks[i][2]: break
			var landed := -1
			for i in range(int(st.i), ticks.size()):
				if ticks[i][2]: landed = i - int(st.i); break
			n[got] = int(n.get(got, 0)) + 1
			_row("  %s k=%2d press: %s j%d vy %5.1f y %.2f x %.2f ledge %.2f wall %.2f -> %s after %d ticks, floor after %d, low %.2f end y %.2f" % [c[0], k, "floor" if st.g else "air  ", st.j, st.vy, st.y, st.x, st.lt, st.wall, got, lag, landed, low, P.global_position.y - yF])
		_row("CLIMBT %s %s" % [c[0], str(n)])

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _cases() -> void:
	Engine.max_fps = 144
	var plan := [
		["stairs up", _run_stairs], ["stairs down", _run_stairs_down], ["slope up", _run_slope], ["slope down", _run_slope_down],
		["lift", _on_lift]]
	for pl in plan:
		for act in ["jump", "dash"]:
			var res: Array = []
			for i in 14: res.append(await _trial(pl[1], act, 80.0 + i * 61.0))
			_cnt("%s  %s" % [pl[0], act], res)
	await _climb()
	# mid wrench swing: melee pressed at 0, then the move 20..300 ms later
	for act in ["jump", "dash"]:
		var res: Array = []
		for d in [20, 50, 90, 140, 200, 260, 330]:
			res.append(await _trial(_stand_deck, act, float(d), "", func(): _press("melee", 0.0)))
		_cnt("mid wrench swing  %s" % act, res)
	# hit-stop (a 0.12 s freeze asked at 100 ms): press 0..200 ms after the freeze starts, at three frame rates
	for fps in [60, 144, 240]:
		Engine.max_fps = fps
		for act in ["jump", "dash"]:
			var res: Array = []
			for d in [0, 15, 30, 50, 70, 90, 110, 140, 180]:
				res.append(await _trial(_run_deck, act, 100.0 + d, "", func(): get_tree().create_timer(0.1, true, false, true).timeout.connect(func(): FX.stop(0.12))))
			_cnt("hit-stop fps=%d  %s" % [fps, act], res)
	Engine.max_fps = 144
	# KO respawn: respawn() at 100 ms, press -60..+300 ms around it
	for act in ["jump", "dash"]:
		var res: Array = []
		for d in [-80, -40, -10, 10, 30, 60, 100, 160, 260]:
			res.append(await _trial(_stand_deck, act, 100.0 + d, "", func(): get_tree().create_timer(0.1, true, false, true).timeout.connect(func(): P.respawn_pos = A + Vector3(-3, 0.05, 0); P.global_position = A + Vector3(5, 3.0, 0); P.velocity = Vector3(0, -12, 0); P.respawn())))
		_cnt("KO respawn  %s" % act, res)
	# swing: press the swing key at awkward moments (hook 12 m ahead, 6 m up)
	var sw := func(): _place(A + Vector3(8, 0.05, 0), PI * 0.5); await _settle(0.4)
	for lbl in ["standing", "just off a ledge (coyote)", "during hit-stop"]:
		var res: Array = []
		for d in [0, 20, 40, 80, 120, 180, 240]:
			var setup: Callable = sw
			var trig := ""
			var ex := Callable()
			if lbl.begins_with("just off"):
				setup = func(): _place(A + Vector3(9.0, 0.05, 0), PI * 0.5); await _settle(0.4); Input.action_press("move_forward")
				trig = "leave"
			elif lbl.begins_with("during"):
				ex = func(): get_tree().create_timer(0.1, true, false, true).timeout.connect(func(): FX.stop(0.12))
			res.append(await _trial(setup, "hook", float(d) + (100.0 if lbl.begins_with("during") else 0.0), trig, ex))
		_cnt("swing press %s" % lbl, res)
