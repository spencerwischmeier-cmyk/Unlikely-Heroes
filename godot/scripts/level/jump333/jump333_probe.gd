extends Node
## jump333 probe (`--jump333-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## a player with human timing presses jump (and dash) in every awkward spot and logs each press that is eaten, comes out
## late, does the wrong move, or gives a short hop when the button was held for a full jump. Presses are real key or pad
## button events sent from _process on the wall clock (`--jump333-dev=key|pad`), with Engine.max_fps at
## `--jump333-fps=60|144|240` (jitter263 rule: the render frame quantises the press, physics stays 120 Hz).
## `--jump333-only=a,b` runs some situations; `--jump333-trace` prints every trial.
## Each press is held as a tap (90 ms) or a full press (320 ms); a press is timed a few frames early (before touchdown,
## before a deck turns, before a rail ends) or a few frames late (after running off an edge, a rail, a slope).
## Verdicts:  ok     the move meant, within 150 ms of when it first could happen
##            late   the move meant, later than that
##            wrong  another move (a double jump burnt a hand over the floor, a ledge pull eaten into a fall...)
##            eaten  nothing within 0.8 s
##            short  a ground jump held for a full jump came out under 95% of a full jump's height (on the deck the same
##                   320 ms hold always gives 99-100%)
## Arena far above level 1 (x -400): deck, lower floor, slope with a crest, climb block, lift; rail_end uses a real rail.
const TAP := 90.0
const FULL := 320.0
var out := "user://jump333.txt"
var rows: PackedStringArray = []
var only: Array = []
var trace := false
var dev := "key"
var fps := 144
var L: Node
var P: CharacterBody3D
var A := Vector3(-400, 80, 400)
var yF := 0.0
var lift: AnimatableBody3D
var lift_y0 := 0.0
var lift_t := 0.0
var lift_run := false
var ticks: Array = []        # [us, grounded, vy, jumps, riding, long_jump, ledge_t, y, dash_t, sliding]
var sched: Array = []        # {a, at, hold, sent, rel, st}
var trig_us := 0
var trig_kind := ""
var trig_land := 0.0         # trigger "land": arm when the touchdown is this many s away
var _pg := true
var _pr := false
var full_apex := 0.0
var tot := {}                # situation -> {v: n}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jump333-probe="): out = a.substr(16)
		elif a.begins_with("--jump333-only="): only = Array(a.substr(15).split(","))
		elif a.begins_with("--jump333-dev="): dev = a.substr(14)
		elif a.begins_with("--jump333-fps="): fps = int(a.substr(14))
		elif a == "--jump333-trace": trace = true
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[jump333] ", s)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _rel() -> void:
	for a in ["move_forward", "move_left", "move_right", "move_back", "fire"]: Input.action_release(a)
	for a in ["jump", "dash"]: _send(a, false)

# ---------------------------------------------------------------- arena
func _box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c)
	b.position = pos; b.rotation_degrees = rot; L.add_child(b); return b

func _build() -> void:
	_box(A + Vector3(0, -0.5, 0), Vector3(24, 1, 24))                   # deck, top A.y, edge at x = A.x + 12
	yF = A.y - 4.0
	_box(Vector3(A.x, yF - 0.5, A.z), Vector3(200, 1, 200))            # lower floor
	# slope up +x, 18 deg, 18 m long: crest at about x = A.x + 38.6, y = yF + 5.2, then air (drop to the floor)
	_box(Vector3(A.x + 30, yF + 2.4, A.z + 40), Vector3(18, 0.5, 6), Vector3(0, 0, 18))
	_box(Vector3(A.x + 5, yF + 1.0, A.z - 30), Vector3(5, 2.0, 6))     # climb block, face at x = A.x + 2.5
	_box(A + Vector3(0, 0.5, -7), Vector3(0.6, 1.0, 3))                # waist-high crate on the deck (vault), face at x = A.x - 0.3
	lift = AnimatableBody3D.new(); lift.collision_layer = 1; lift.collision_mask = 0; lift.sync_to_physics = true
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(5, 0.4, 5); c.shape = s; lift.add_child(c)
	lift.position = Vector3(A.x - 30, yF + 0.2, A.z - 30); lift_y0 = lift.position.y; L.add_child(lift)

func _place(p: Vector3, yaw: float) -> void:
	_rel(); sched.clear(); trig_us = 0; trig_kind = ""
	P.global_position = p; P.velocity = Vector3.ZERO; P.cam.yaw = yaw; P.face_yaw = yaw
	P.dash_cd = 0.0; P.dash_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0; P.melee_cd = 0.0; P.swing_hook = null
	P.sliding = false; P.slam = 0; P.ledge_t = 0.0; P.riding = false; P.jumps = 0; P.coyote = 0.0; P.since_dash = 9.0
	P.long_jump = false; P.vault_dur = 0.0
	if P.has_method("_set_low"): P._set_low(false)
	if Game.combat: Game.combat.invuln = 0.0; Game.combat.hull = Game.combat.max_hull   # (the hit case would KO him in time)
	Game.input_locked = false

# ---------------------------------------------------------------- input and sampling
func _send(a: String, down: bool) -> void:
	var e: InputEvent = null
	for x in InputMap.action_get_events(a):
		if dev == "pad" and x is InputEventJoypadButton: e = x.duplicate(); break
		if dev != "pad" and x is InputEventKey: e = x.duplicate(); break
	if e == null: return
	if e is InputEventJoypadButton: (e as InputEventJoypadButton).device = 0
	e.pressed = down; Input.parse_input_event(e)

## press `a` `after` ms after the trigger (or now when trigger is ""), held `hold` ms
func _press(a: String, after: float, hold: float, trigger := "") -> void:
	sched.append({"a": a, "at": 0 if trigger != "" else Time.get_ticks_usec() + int(after * 1000), "after": int(after * 1000), "hold": int(hold * 1000), "sent": false, "rel": 0, "st": {}})

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	for s in sched:
		if s.at == 0 and trig_us != 0: s.at = trig_us + s.after
		if not s.sent and s.at != 0 and now >= s.at:
			s.sent = true; s.rel = now + s.hold
			s.st = {"us": now, "grounded": P.grounded, "coyote": P.coyote, "jumps": P.jumps, "riding": P.riding, "y": P.global_position.y, "tland": _tland()}
			_send(s.a, true)
		elif s.sent and s.rel != 0 and now >= s.rel:
			s.rel = 0; _send(s.a, false)

func _physics_process(dt: float) -> void:
	if P == null: return
	var g: bool = P.grounded
	if trig_us == 0:
		if trig_kind == "leave" and _pg and not g and not P.riding: trig_us = Time.get_ticks_usec()
		elif trig_kind == "rail_off" and _pr and not P.riding: trig_us = Time.get_ticks_usec()
		elif trig_kind == "land" and _tland() <= trig_land: trig_us = Time.get_ticks_usec()
	_pg = g; _pr = P.riding
	ticks.append([Time.get_ticks_usec(), g, P.velocity.y, P.jumps, P.riding, P.long_jump, P.ledge_t, P.global_position.y, P.dash_t, P.sliding, P.vault_dur > 0.0])
	if lift_run:
		lift_t += dt
		lift.global_position.y = lift_y0 + (sin(lift_t * 0.9) * 0.5 + 0.5) * 6.0

## first jump-like event at or after `us`: {kind, t (ms after us), i, y0}
func _jump_event(us: int) -> Dictionary:
	for i in range(1, ticks.size()):
		var t: Array = ticks[i]; var q: Array = ticks[i - 1]
		if t[0] < us: continue
		if t[2] > 5.0 and t[2] > q[2] + 4.0:
			var kind := "ground"
			if t[5] and not q[5]: kind = "long"
			elif t[6] > 0.0: kind = "ledge"
			elif t[3] >= 2 and q[3] < 2: kind = "double"
			elif t[3] >= 2: kind = "wall"
			elif q[4]: kind = "rail"
			return {"kind": kind, "t": (t[0] - us) / 1000.0, "i": i, "y0": q[7]}
	return {}

func _dash_event(us: int) -> Dictionary:
	for i in range(1, ticks.size()):
		var t: Array = ticks[i]; var q: Array = ticks[i - 1]
		if t[0] >= us and t[8] > 0.0 and q[8] <= 0.0: return {"kind": "dash", "t": (t[0] - us) / 1000.0, "i": i}
	return {}

## highest point after tick i until he starts falling for good (or 1.2 s)
func _apex(i: int, y0: float) -> float:
	var top := y0
	for k in range(i, ticks.size()):
		var t: Array = ticks[k]
		if t[0] - ticks[i][0] > 1200000: break
		top = maxf(top, t[7])
		if t[2] < -2.0: break
	return top - y0

## the earliest moment (us) the meant move could happen for a press at `us`: the touchdown (or vault end) after it for an early press
func _could_us(us: int, early: bool) -> int:
	if not early: return us
	for i in range(1, ticks.size()):
		if ticks[i][0] >= us and ((ticks[i][1] and not ticks[i - 1][1]) or (ticks[i - 1][10] and not ticks[i][10])): return ticks[i][0]   # a touchdown, or a vault's end
	return us

## seconds until he would touch down from here (falling; INF when rising, grounded or over nothing)
func _tland() -> float:
	if P.grounded or P.velocity.y > -0.5: return INF
	var h: float = P._air_height()
	if h == INF: return INF
	var v := -P.velocity.y
	var g := 28.0 * 1.25
	return (-v + sqrt(v * v + 2.0 * g * maxf(h, 0.0))) / g

# ---------------------------------------------------------------- one trial
## setup (awaited) places him and starts him moving; the press goes `after` ms after `trigger` (or after the setup);
## `want` = the kinds that are what the player meant; `early`: the press is before a touchdown (lateness from there)
func _trial(sit: String, setup: Callable, after: float, hold: float, want: Array, trigger := "", early := false, extra := Callable(), short_ok := true) -> Dictionary:
	await setup.call()
	ticks.clear(); trig_kind = trigger; trig_us = 0; _pg = P.grounded; _pr = P.riding
	_press("jump", after, hold, trigger)
	if extra.is_valid(): extra.call()
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 5000:
		await get_tree().physics_frame
		var sb: Dictionary = sched.back()
		if sb.sent and Time.get_ticks_usec() - int(sb.st.us) > 1200000: break
	var s: Dictionary = sched.back() if not sched.is_empty() else {}
	_rel(); lift_run = false
	if OS.get_cmdline_user_args().has("--jump333-ticks") and not s.is_empty() and s.sent:
		for t in ticks: print("   tick %+6.0f g=%s vy=%5.2f jumps=%d ride=%s long=%s ledge=%.2f y=%.2f dash=%.2f slide=%s" % [(t[0] - int(s.st.us)) / 1000.0, t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9]])
	if s.is_empty() or not s.sent: return _tally(sit, {"v": "nopress", "kind": "", "t": 0.0, "after": after, "hold": hold})
	var ev := _jump_event(s.st.us)
	var r := {"v": "eaten", "kind": ev.get("kind", ""), "t": -1.0, "after": after, "hold": hold, "apex": 0.0}
	# a press before touchdown: within the 0.14 s buffer (one 60 fps frame of slack) the landing jump is meant; earlier
	# than that, the double jump is just as fair (the wall clock drifts the drop a little between trials)
	if early and float(s.st.get("tland", INF)) > 0.14 + 1.0 / 60.0 and not ("double" in want): want = want + ["double"]
	r["tland"] = s.st.get("tland", INF)
	if not ev.is_empty() and ev.t <= 800.0:
		var could := _could_us(s.st.us, early)
		if ticks[ev.i][0] < could: could = s.st.us     # it fired before that touchdown (the press was at or after it)
		var lag: float = (ticks[ev.i][0] - could) / 1000.0
		r.t = lag
		if not (ev.kind in want): r.v = "wrong"
		elif lag > 150.0: r.v = "late"
		else: r.v = "ok"
		r.apex = _apex(ev.i, ev.y0)
		if r.v == "ok" and ev.kind == "ground" and hold >= FULL and short_ok and full_apex > 0.0 and r.apex < full_apex * 0.95: r.v = "short"
	return _tally(sit, r)

func _tally(sit: String, r: Dictionary) -> Dictionary:
	if not tot.has(sit): tot[sit] = {}
	tot[sit][r.v] = int(tot[sit].get(r.v, 0)) + 1
	if trace or r.v != "ok": _row("  %-12s %s fps=%d press %+5.0f ms hold %3.0f -> %-6s %-6s lag %5.0f apex %.2f%s" % [sit, dev, fps, r.after, r.hold, r.v, r.get("kind", ""), r.get("t", -1.0), r.get("apex", 0.0), (" (touchdown %.0f ms after the press)" % (float(r.tland) * 1000.0)) if float(r.get("tland", INF)) < 5.0 else ""])
	return r

# ---------------------------------------------------------------- setups
func _stand() -> void:
	_place(A + Vector3(-3, 0.05, 0), PI * 0.5); await _wait(0.4)
func _edge() -> void:
	_place(A + Vector3(8.5, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward")
func _dash_edge() -> void:
	_place(A + Vector3(8.0, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward"); _send("dash", true)
	await _wait(0.05); _send("dash", false)
func _slide_edge() -> void:
	_place(A + Vector3(4.0, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward"); _send("dash", true)
func _drop() -> void:
	_place(A + Vector3(-30, 0, 0), PI * 0.5); P.global_position = Vector3(A.x - 30, yF + 2.6, A.z); P.jumps = 1; P.grounded = false
func _drop_run() -> void:
	_place(A + Vector3(-30, 0, 0), PI * 0.5); P.global_position = Vector3(A.x - 40, yF + 2.6, A.z); P.velocity = Vector3(8.4, 0, 0); P.jumps = 1; P.grounded = false
	Input.action_press("move_forward")
func _dash_flat() -> void:
	_place(A + Vector3(-8, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward"); await _wait(0.25); _send("dash", true)
	await _wait(0.05); _send("dash", false)
func _slide_flat() -> void:
	_place(A + Vector3(-10, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward"); await _wait(0.25); _send("dash", true)
func _crest() -> void:
	_place(Vector3(A.x + 33.0, yF + 2.4 + 3.0 * tan(deg_to_rad(18.0)) + 0.6, A.z + 40), PI * 0.5); await _wait(0.4); Input.action_press("move_forward")
func _slope_down() -> void:
	_place(Vector3(A.x + 36.5, yF + 4.8, A.z + 40), -PI * 0.5); await _wait(0.4); Input.action_press("move_forward")
func _lift_down() -> void:
	lift_run = false; lift_t = PI / 0.9 * 0.5; lift.global_position.y = lift_y0 + 6.0
	_place(lift.global_position + Vector3(0, 0.45, 0), PI * 0.5); await _wait(0.3); lift_run = true
func _lift_up() -> void:
	lift_run = false; lift_t = -PI / 0.9 * 0.5; lift.global_position.y = lift_y0
	_place(lift.global_position + Vector3(0, 0.45, 0), PI * 0.5); await _wait(0.3); lift_run = true
func _wall() -> void:
	_place(Vector3(A.x - 3.0, yF + 0.05, A.z - 30), PI * 0.5); await _wait(0.4)
	Input.action_press("move_forward"); _send("jump", true); await _wait(0.25); _send("jump", false)
func _run_deck() -> void:
	_place(A + Vector3(-9, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward")
var _first_hold := FULL
func _jumped() -> void:
	_place(A + Vector3(-6, 0.05, 0), PI * 0.5); await _wait(0.4); Input.action_press("move_forward")
	_send("jump", true); get_tree().create_timer(_first_hold / 1000.0, true, false, true).timeout.connect(func(): _send("jump", false))

func _vault() -> void:
	_place(A + Vector3(-5, 0.05, -7), PI * 0.5); await _wait(0.4); Input.action_press("move_forward"); await _wait(0.2)
	_send("dash", true); await _wait(0.05); _send("dash", false)

var _rail := -1
func _rail_ride() -> void:
	var r: Dictionary = L.rails[_rail]
	_place(Vector3.ZERO, 0.0)
	var t1: Vector3 = (r.path.to_global(r.curve.sample_baked(1.3)) - r.path.to_global(r.curve.sample_baked(1.0))).normalized()
	P.global_position = r.path.to_global(r.curve.sample_baked(1.0)) + Vector3(0, 0.25, 0) - t1 * 0.3
	P.velocity = t1 * 8.0 + Vector3(0, -1.0, 0); P.cam.yaw = atan2(t1.x, t1.z); P.face_yaw = P.cam.yaw; P.jumps = 1; P.grounded = false
	P.rail_cool = 0.0; P.last_rail_t = 0.0

## a short unlocked rail whose end has floor within 6 m below, ridden start to end in under 4 s
func _pick_rail() -> int:
	var best := -1; var bl := INF
	for i in L.rails.size():
		var r: Dictionary = L.rails[i]
		r.locked = false
		if r.length < 8.0 or r.length > 40.0: continue
		var e: Vector3 = r.path.to_global(r.curve.sample_baked(r.length))
		var t: Vector3 = (e - r.path.to_global(r.curve.sample_baked(r.length - 0.5))).normalized()
		var q := PhysicsRayQueryParameters3D.create(e + t * 3.0 + Vector3(0, 1, 0), e + t * 3.0 - Vector3(0, 6, 0)); q.collision_mask = 1
		if P.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue
		if r.length < bl: bl = r.length; best = i
	return best

# ---------------------------------------------------------------- run
func _want(sit: String) -> bool:
	return only.is_empty() or sit in only

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _wait(3.0)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.input_locked = false
	_build()
	await _wait(0.5)
	Engine.max_fps = fps
	_row("jump333 off=%s dev=%s fps=%d physics %d Hz" % [str(preload("res://scripts/level/jump333/jump333.gd").off), dev, fps, Engine.physics_ticks_per_second])
	# reference: a standing jump held 500 ms
	for k in 2:
		var ref: Dictionary = await _trial("ref", _stand, 0.0, 500.0, ["ground"])
		full_apex = maxf(full_apex, ref.get("apex", 0.0))
	_row("reference full jump apex %.2f m" % full_apex)
	var early := [17.0, 33.0, 50.0, 67.0, 100.0, 133.0]     # 1-8 frames at 60 fps
	var late := [0.0, 17.0, 33.0, 50.0, 83.0, 117.0]
	var holds := [TAP, FULL]
	# landing: the press goes in once the touchdown is e ms away (from his height and fall speed, each physics tick)
	for sit in [["land", _drop], ["land_run", _drop_run]]:
		if not _want(sit[0]): continue
		for h in holds:
			for e in early:
				trig_land = e / 1000.0
				await _trial(sit[0], sit[1], 0.0, h, ["ground"], "land", true)
	var plan := [
		["edge", _edge, "leave", ["ground"]], ["dash_edge", _dash_edge, "leave", ["ground", "long"]],
		["slide_edge", _slide_edge, "leave", ["ground", "long"]], ["crest", _crest, "leave", ["ground"]]]
	for pl in plan:
		if not _want(pl[0]): continue
		for h in holds:
			for d in late: await _trial(pl[0], pl[1], d, h, pl[3], pl[2])
	if _want("rail_end"):
		_rail = _pick_rail()
		if _rail < 0: _row("rail_end: no rail fits")
		else:
			_row("rail_end: rail %d (%.1f m)" % [_rail, L.rails[_rail].length])
			for h in holds:
				for d in late: await _trial("rail_end", _rail_ride, d, h, ["ground", "rail"], "rail_off")
	var timed := [
		["dash_flat", _dash_flat, [20.0, 60.0, 100.0, 140.0, 200.0, 260.0], ["ground", "long"]],
		["slide", _slide_flat, [300.0, 380.0, 460.0, 540.0, 620.0, 700.0], ["ground", "long"]],
		["slope_down", _slope_down, [150.0, 250.0, 350.0, 450.0, 550.0, 650.0], ["ground"]],
		["lift_down", _lift_down, [100.0, 300.0, 500.0, 700.0, 900.0, 1100.0], ["ground"]],
		["lift_up", _lift_up, [100.0, 300.0, 500.0, 700.0, 900.0, 1100.0], ["ground"]],
		["double", _jumped, [130.0, 170.0, 220.0, 300.0, 400.0, 520.0], ["double"]],
		["vault", _vault, [140.0, 190.0, 240.0, 290.0, 350.0, 420.0], ["ground", "long"]],
		["ledge", _wall, [280.0, 340.0, 400.0, 470.0, 540.0, 620.0], ["ground", "double", "ledge"]]]
	for tm in timed:
		if not _want(tm[0]): continue
		for h in holds:
			for d in tm[2]:
				_first_hold = minf(FULL, d - 40.0)     # (a double tap: the first press is up before the second)
				await _trial(tm[0], tm[1], d, h, tm[3], "", tm[0] == "vault", Callable(), not tm[0].begins_with("lift"))
	if _want("hit"):
		for h in holds:
			for d in [0.0, 30.0, 60.0, 100.0, 150.0, 220.0]:
				await _trial("hit", _run_deck, 100.0 + d, h, ["ground"], "", false, func(): get_tree().create_timer(0.1, true, false, true).timeout.connect(func():
					if Game.combat: Game.combat.invuln = 0.0; Game.combat.hurt_player(1, A + Vector3(-12, 1, 0))))
	if _want("respawn"):
		for h in holds:
			for d in [10.0, 40.0, 70.0, 100.0, 200.0, 300.0]:
				await _trial("respawn", _stand, 100.0 + d, h, ["ground"], "", false, func(): get_tree().create_timer(0.1, true, false, true).timeout.connect(func(): P.respawn_pos = A + Vector3(-3, 0.05, 0); P.global_position = A + Vector3(5, 3.0, 0); P.velocity = Vector3(0, -12, 0); P.respawn()))
	# summary
	var all := {}
	for sit in tot:
		if sit == "ref": continue
		var n: Dictionary = tot[sit]
		var sum := 0
		for k in n: sum += n[k]; all[k] = int(all.get(k, 0)) + n[k]
		_row("SIT %-11s %s fps=%-3d n=%2d ok=%2d late=%d wrong=%d eaten=%d short=%d nopress=%d" % [sit, dev, fps, sum, n.get("ok", 0), n.get("late", 0), n.get("wrong", 0), n.get("eaten", 0), n.get("short", 0), n.get("nopress", 0)])
	_row("TOTAL %s fps=%d ok=%d late=%d wrong=%d eaten=%d short=%d nopress=%d" % [dev, fps, all.get("ok", 0), all.get("late", 0), all.get("wrong", 0), all.get("eaten", 0), all.get("short", 0), all.get("nopress", 0)])
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	Engine.max_fps = 0
	get_tree().quit()
