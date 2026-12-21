extends Node
## a11y495: `--a11y495-test` (with --no-title --no-bots --no-cutscenes --no-capture --at=plaza --save=<x>): real key, mouse and
## trigger events through Input, HOLD then TOGGLE, and the rebind wording. Prints PASS / FAIL lines, then quits.
const Hold := preload("res://scripts/level/a11y495/a11y495_hold.gd")
const PCS := preload("res://scripts/pc_settings.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
var fails := 0
var H: Node
var P: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func check(what: String, ok: bool, more := "") -> void:
	if not ok: fails += 1
	print("[a11y495-test] %s %s%s" % ["PASS" if ok else "FAIL", what, "" if more == "" else " (%s)" % more])

func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

## one real button event. Sent from an idle frame, as the OS sends them: inside a physics tick the engine counts the press
## for the next tick while input292's latch counts it now, and one press would jump twice.
func ev(code: String, down: bool) -> void:
	await get_tree().process_frame
	var e := PCS.dec(code) if code[0] != "b" and code[0] != "a" else preload("res://scripts/pad.gd").dec(code)
	if e is InputEventJoypadMotion: e.axis_value = 1.0 if down else 0.0
	else: e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func tap(code: String, hold := 3) -> void:
	await ev(code, true); await ticks(hold); await ev(code, false); await ticks(2)

func code_of(a: String) -> String:
	for e in InputMap.action_get_events(a):
		if e is InputEventKey or e is InputEventMouseButton: return PCS.enc(e)
	return ""

func setm(row: String, v: int) -> void:
	Game.main.get_node("Menus")._set_opt(row, v)

func ground() -> bool:
	for i in 300:
		if P.grounded: await ticks(15); return true
		await ticks(1)
	return false

## [peak height above the start, ticks in the air] of a jump tapped once, and boosted at the top when `boost`
func hop(key: String, hold: int, boost: bool) -> Array:
	await ground()
	var y0: float = P.global_position.y
	var top := y0
	var n := 0
	var boosted := false
	await ev(key, true)
	for i in 600:
		await ticks(1)
		n += 1
		if OS.get_cmdline_user_args().has("--a11y495-trace") and i % 4 == 0: print("  ", i, " y ", snappedf(P.global_position.y - y0, 0.01), " vy ", snappedf(P.velocity.y, 0.1), " j ", P.jumps, " g ", P.grounded, " held ", Input.is_action_pressed("jump"))
		if i == hold and not boosted: await ev(key, false)
		top = maxf(top, P.global_position.y)
		if boost and not boosted and i > hold + 2 and P.velocity.y <= 0.0: boosted = true; await ev(key, true); await ticks(hold); await ev(key, false); n += hold
		if i > 10 and P.grounded: break
	await ev(key, false)
	return [top - y0, n]

func _run() -> void:
	await ticks(180)
	P = Game.player; H = Game.level.find_child("A11y495Hold", true, false)
	if H == null: check("latch node is in the level", false); get_tree().quit(1); return
	for a in ["fire", "aim", "weapon_wheel", "jump"]:
		check("%s starts on HOLD" % a, not Hold.mode.get(a, true))
	# HOLD: a press ends with the button
	var kf := code_of("fire"); var ka := code_of("aim"); var kw := code_of("weapon_wheel"); var kj := code_of("jump")
	print("[a11y495-test] keys: fire %s, aim %s, wheel %s, jump %s" % [kf, ka, kw, kj])
	await ev(kf, true); await ticks(3); check("HOLD: fire while down", Input.is_action_pressed("fire"))
	await ev(kf, false); await ticks(3); check("HOLD: fire ends on release", not Input.is_action_pressed("fire"))
	var h_tap: Array = await hop(kj, 2, false)
	var h_full: Array = await hop(kj, 40, false)
	var h_boost: Array = await hop(kj, 2, true)
	# TOGGLE: fire and aim, on the key
	for r in ["hold_fire", "hold_aim", "hold_wheel", "hold_jump"]: setm(r, 1)
	for pair in [["fire", kf], ["aim", ka if ka != "" else "a:4"]]:
		var a: String = pair[0]
		await tap(pair[1]); await ticks(20)
		check("TOGGLE: %s stays on after one press" % a, Input.is_action_pressed(a))
		if a == "aim": check("TOGGLE: Vesk is aiming", P.aim_hold > 0.5)
		await tap(pair[1])
		check("TOGGLE: %s stops on the second press" % a, not Input.is_action_pressed(a))
	# a trigger sends many motion events in one pull
	for v in [0.3, 0.6, 0.8, 1.0, 0.8, 0.6, 0.2, 0.0]:
		var m := InputEventJoypadMotion.new(); m.axis = JOY_AXIS_TRIGGER_RIGHT; m.axis_value = v
		Input.parse_input_event(m); Input.flush_buffered_events(); await ticks(1)
	check("TOGGLE: one trigger pull latches fire once", Input.is_action_pressed("fire"))
	# a menu lets go
	var M: Node = Game.main.get_node("Menus")
	M.open_pause()
	for i in 4: await get_tree().process_frame
	check("TOGGLE: the pause menu lets go of fire", not Input.is_action_pressed("fire") and H.latched.is_empty())
	M.close_pause(); await ticks(10)
	check("TOGGLE: fire is still off after the menu", not Input.is_action_pressed("fire"))
	await tap(kf); H.notification(NOTIFICATION_APPLICATION_FOCUS_OUT); await ticks(2)
	check("TOGGLE: another window lets go of fire", not Input.is_action_pressed("fire"))
	# weapon wheel
	await tap(kw)
	await get_tree().create_timer(0.5, true, false, true).timeout
	check("TOGGLE: wheel opens and stays up", Game.combat.wheel_open)
	await tap(kw)
	for i in 3: await get_tree().process_frame
	check("TOGGLE: wheel closes on the second press", not Game.combat.wheel_open and not Input.is_action_pressed("weapon_wheel"))
	await tap(kw)
	await get_tree().create_timer(0.5, true, false, true).timeout
	await ev("m:1", true); await ticks(2); await ev("m:1", false)
	for i in 4: await get_tree().process_frame
	check("TOGGLE: a click takes the pick and the wheel stays shut", not Game.combat.wheel_open and not Input.is_action_pressed("weapon_wheel"))
	check("time runs at full speed again", is_equal_approx(Engine.time_scale, 1.0), str(Engine.time_scale))
	H.drop_all()
	# jump and glide: a tap now does what holding did, no more
	var t_tap: Array = await hop(kj, 2, false)
	await ticks(5)
	check("TOGGLE: landing lets go of jump", not Input.is_action_pressed("jump"))
	check("TOGGLE: a tapped jump is the held jump's height", absf(t_tap[0] - h_full[0]) < 0.12, "tap on HOLD %.2f m, held %.2f m, TOGGLE %.2f m" % [h_tap[0], h_full[0], t_tap[0]])
	var t_boost: Array = await hop(kj, 2, true)
	check("TOGGLE: the boost glides down", t_boost[1] > h_boost[1], "ticks in the air: tapped on HOLD %d, TOGGLE %d" % [h_boost[1], t_boost[1]])
	# a press in the glide drops out of it
	await ground(); await ev(kj, true); await ticks(2); await ev(kj, false); await ticks(18)
	await ev(kj, true); await ticks(2); await ev(kj, false)
	for i in 120:
		await ticks(1)
		if P.velocity.y < -1.0: break
	var gliding := Input.is_action_pressed("jump") and int(P.jumps) == 2
	await ev(kj, true); await ticks(2); await ev(kj, false); await ticks(4)
	check("TOGGLE: pressing in the glide drops out of it", gliding and not Input.is_action_pressed("jump"))
	await ground()
	# back to HOLD
	for r in ["hold_fire", "hold_aim", "hold_wheel", "hold_jump"]: setm(r, 0)
	await tap(kf); check("back on HOLD: fire ends on release", not Input.is_action_pressed("fire"))
	# rebinding rewords signs, hints and the shop
	var w: Node = Game.level.find_child("HintDevices", true, false)
	var lab: Array = []
	if w: lab = w.labels.filter(func(e): return is_instance_valid(e[0]) and String(e[1].get("kb", "")).contains("SPACE"))
	PCS.bind("jump", 0, "k:%d" % KEY_K); PCS.bind("dash", 0, "k:%d" % KEY_L); await get_tree().create_timer(0.6).timeout
	check("rebound jump: signs reword at once", not lab.is_empty() and (lab[0][0] as Label3D).text.begins_with("K:"), (lab[0][0] as Label3D).text if not lab.is_empty() else "no sign")
	var dash: String = HintDev.pick({ kb = "LONG JUMP: DASH (SHIFT), THEN JUMP" }, "kb")
	check("rebound dash: the long jump sign names it", dash.contains("DASH (L)"), dash)
	check("rebound jump: the shop's BUY key", preload("res://scripts/level/a11y495/a11y495.gd").keys(["jump"], "SPACE") == "K")
	PCS.reset_keys()
	print("[a11y495-test] %s, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)
