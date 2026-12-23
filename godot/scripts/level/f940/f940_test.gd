extends "res://scripts/level/f853/f853_test.gd"
## f940 (dev only): the presses f853_test did not cover. Same flags as `--f853-test=<edges file>`, plus
##   --f940-pad           with a pad: its jump button and the left stick instead of the keyboard. Alone = f853's climbs, on the pad
##   --f940-test=hook     he comes off a swing hook with a jump left and catches the lip (hook81), stick pushed and at rest
##   --f940-test=move [--f940-phase=0.25,0.75]     the level's five moving decks, each going both ways: he comes down beside a side of the deck and catches it
## hook and move start in the air beside the lip, falling, one more press at every tick from 4 before the catch to 4 after the landing.
##   jump / kick / lost / fell as in f853_test;   air   his second jump, in the air (only off a hook: he had one left)
const H81 := preload("res://scripts/hook81.gd")
const R276 := preload("res://scripts/level/ride276/ride276.gd")
var one := -1               # --f940-press=n: with --f853-trace, only the press at tick n
var pad := OS.get_cmdline_user_args().has("--f940-pad")
var _b := []                # the pad's jump button

func _key(down: bool) -> void:
	if not pad: super(down); return
	for x in InputMap.action_get_events("jump"):
		if x is InputEventJoypadButton:
			var e := InputEventJoypadButton.new(); e.button_index = x.button_index; e.device = 0; e.pressed = down; e.pressure = 1.0 if down else 0.0
			Input.parse_input_event(e); return

func _fwd(on: bool) -> void:
	if not pad: super(on); return
	var e := InputEventJoypadMotion.new(); e.axis = JOY_AXIS_LEFT_Y; e.axis_value = -1.0 if on else 0.0; e.device = 0
	Input.parse_input_event(e)

func _all() -> void:
	one = int(_arg("--f940-press", "-1"))
	match _arg("--f940-test", ""):
		"hook": await _hook()
		"move": await _move()
		_: await super()

func _hook() -> void:
	var part := _arg("--f853-part", "0/1").split("/")
	var i := -1; var n := 0
	for e in _pick(20):
		i += 1
		if i % int(part[1]) != int(part[0]): continue
		if n >= int(_arg("--f853-ledges", "10")): return
		var ok := false
		for stick in [true, false]:
			ok = await _sweep("hook %s" % ("stick" if stick else "at rest"), "%d %v" % [i, (e.lip as Vector3).snapped(Vector3.ONE * 0.1)], { into = e.into, at = func() -> Vector3: return e.lip, v = Vector3.ZERO, reset = func(): pass }, 1, stick) or ok
		if ok: n += 1

## the movers, each at the middle of its two legs (fastest there), on the side he can reach
func _move() -> void:
	Game.level.set_physics_process(true)       # (it drives them)
	var only := _arg("--f853-only", "")
	var k := -1
	for m in Game.level.movers:
		for ph: float in Array(_arg("--f940-phase", "0.25,0.75").split_floats(",")):
			k += 1
			if only != "" and not (str(k) in only.split(",")): continue
			var body: AnimatableBody3D = m.body
			var sz: Vector3 = preload("res://scripts/level/ride495/ride495.gd").size_of(m)
			var reset := func(): m.powered = true; m.t = float(m.period) * ph
			var got := 0
			for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
				var into: Vector3 = (body.global_basis * d).normalized()
				var half := (sz.z if d.x == 0.0 else sz.x) * 0.5
				var at := func() -> Vector3: return body.global_position - into * half + Vector3(0, sz.y * 0.5, 0)
				reset.call(); await _ticks(4)
				var a: Vector3 = at.call(); await _ticks(6); var v: Vector3 = ((at.call() as Vector3) - a) * 20.0
				if await _sweep("deck", "%s phase %.2f side %v moves %v" % [m.id, ph, d, v.snapped(Vector3.ONE * 0.1)], { into = into, at = at, v = v, reset = reset }, 2, true): got += 1
				if got >= 2: break

## one catch from the air; press = tick of the press (-1 none)
func _air(e: Dictionary, back: float, over: float, jumps: int, stick: bool, press: int) -> Dictionary:
	_key(false); _fwd(false)
	# (well clear of the deck while it is put back: standing on it he would leave with the speed of that jump)
	P.global_position = (e.at.call() as Vector3) + Vector3(0, 30, 0); P.velocity = Vector3.ZERO; await _ticks(3)
	R276._carry = Vector3.ZERO; R276._deck_v = Vector3.ZERO
	e.reset.call(); await _ticks(4)
	var into: Vector3 = e.into
	P.cam.yaw = atan2(into.x, into.z); P.face_yaw = P.cam.yaw
	P.jump_buf = 0.0; P.ledge_t = 0.0; P.ledge_used = false; P.riding = false; P.swing_hook = null; P.grounded = false
	P.sliding = false; P.slam = 0; P.coyote = 0.0; P.wall_t = 0.0; P.kick_n = Vector3.ZERO; P.vault_dur = 0.0; P.h81 = {}
	P.global_position = (e.at.call() as Vector3) - into * back + Vector3(0, over, 0)
	P.velocity = into * 5.0 + Vector3(0, -1.0, 0) + (e.v as Vector3) * Vector3(1, 0, 1)
	P.jumps = jumps; P.jump_cut = true
	if jumps == 1: H81.begin(P)
	Game.input_locked = false
	if stick: _fwd(true)
	var r := { catch_ = -1, top = -1, kick = -1, jump = -1, air = -1, high = -INF }
	var last_t := 0.0
	for i in maxi(press, 90) + AFTER:
		if i == press: _key(true)
		if press >= 0 and i == press + 8: _key(false)
		await get_tree().physics_frame
		var lip: Vector3 = e.at.call()
		if _trace: print("[f940t] %d over %.2f in %.2f vy %.2f j%d g %s buf %.2f ledge %.2f" % [i, P.global_position.y - lip.y, (P.global_position - lip).dot(into), P.velocity.y, P.jumps, P.grounded, P.jump_buf, P.ledge_t])
		if r.catch_ < 0 and P.ledge_t > 0.1 and last_t <= 0.0: r.catch_ = i
		last_t = P.ledge_t
		r.high = maxf(r.high, P.global_position.y - lip.y)
		if r.kick < 0 and P.kick_n != Vector3.ZERO: r.kick = i
		if r.air < 0 and jumps == 1 and P.jumps == 2: r.air = i
		var on: bool = P.grounded and P.global_position.y > lip.y - 0.15
		if on and r.top < 0: r.top = i
		if on or r.catch_ >= 0 and (P.global_position - lip).dot(into) > 0.3: _fwd(false)      # (over it: a small deck is soon crossed)
		if r.top >= 0 and r.jump < 0 and not P.grounded and P.jumps == 1 and P.velocity.y > 5.0: r.jump = i
		if r.jump >= 0 and i > r.jump + 2 or (press < 0 and r.top >= 0 and i > r.top + 8) or P.global_position.y < lip.y - 6.0: break
	_key(false); _fwd(false)
	r.end = P.global_position.y - (e.at.call() as Vector3).y
	return r

func _sweep(kind: String, name_: String, e: Dictionary, jumps: int, stick: bool) -> bool:
	var why := ""
	for back: float in [0.8, 0.6]:
		for over: float in [-0.35, -0.6, 0.1]:
			var r: Dictionary = await _air(e, back, over, jumps, stick, -1)
			why += " | %.1f %.1f catch %d top %d" % [back, over, r.catch_, r.top]
			# a pull that doesn't get him up (a lift on its way up): what a press does there matters as well, tried last
			if r.catch_ >= 0 and r.top < 0 and jumps == 2 and back == 0.6 and over == 0.1: r.top = r.catch_ + 60
			if r.catch_ < 0 or r.top < 0 or r.kick >= 0 or r.air >= 0: continue
			var line := ""; var c := {}; var hi := -INF; var off := 0
			for press in range(maxi(int(r.catch_) - 4, 1), int(r.top) + 5):
				if one >= 0 and press != one: continue
				var q: Dictionary = await _air(e, back, over, jumps, stick, press)
				var what := "kick" if q.kick >= 0 else ("jump" if q.jump >= 0 else ("air" if q.air >= 0 else ("fell" if q.top < 0 else "lost")))
				if what == "air" and q.top < 0: off += 1
				if q.jump < 0: hi = maxf(hi, q.high)
				var d := press - int(q.catch_) if q.catch_ >= 0 else -9
				var ph := "before the catch" if d < 0 else ("in the pull" if d < 20 else ("over the lip" if q.top < 0 or press < q.top else "on top"))
				for o: Dictionary in [rows.get_or_add(kind + ", " + ph, {}), c.get_or_add(ph, {})]: o[what] = int(o.get(what, 0)) + 1
				line += what[0]
			print("[f940] %s %s from %.1f %.1f: catch %d top %s  %s  %s  highest %.2f (%.2f without a press), %d air jumps that never came down on top" % [kind, name_, back, over, r.catch_, str(r.top) if r.top != r.catch_ + 60 else "never", line, c, hi, r.high, off])
			return true
	print("[f940] no catch: %s %s: %s" % [kind, name_, why])
	return false
