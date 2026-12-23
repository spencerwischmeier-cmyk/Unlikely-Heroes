extends "res://scripts/level/set260/set260_probe.gd"
## f790 probe (`--f790-probe=fight|boss`, headless, with `--set260-force-pc` and a running fight: `--enemy-test=zone
## --story-from=plaza --et-bot --et-god` or `--enemy-test=boss --et-bot --et-god`). Every settings row, each value and back, the way a
## player does it: pause, SETTINGS, change the row, leave both menus, fight on for half a second. set260's probe flips the
## rows without leaving the menu, so it can't see what goes wrong once the fight runs again. Checked each time:
##  - the game runs again (not paused, input free, normal speed, no menu, no action left pressed);
##  - the fight is as it was before the pause (hull, sprockets, ammo, bots and the Crane Bot's health);
##  - after the way back every live value (set260's snapshot) is as it was before.
## Then: the difficulty row with a damaged hull, fire / aim held into the menu, rebinding a held key, the frame cap with the
## menu's own limit (o729). Ends by saving a set of unusual values; `--f790-check` on the next launch compares them.
## Exits 1 on a finding.
const WANT := { gfx_preset = 4, shadows = 1, aa = 3, render_scale = 5, upscaler = 1, gi = 1, ao = 1, vfog = 0, ssr = 0, bloom = 0, aniso = 2, lod = 3,
	window_size = "1280x720", vsync = 1, fps_cap = 2, brightness = 115.0, show_fps = true, look = 140.0, pad_look = 70.0, invert_x = true, invert_y = true,
	fov = 70.0, cam_dist = 2, recenter = false, bg_audio = false, pad_icons = 1, vibration = false, pad_deadzone = 30.0, hold_fire = 1, hold_aim = 1,
	hold_wheel = 1, hold_jump = 1, aim_assist = 1, master = 80.0, music = 35.0, sfx = 60.0, voice = 90.0, subtitles = false, sub_size = 1, sub_bg = 1,
	difficulty = 2, shake = 1, hitstop = 1, flashing = 1 }
const HELD := ["fire", "aim", "jump", "dash", "melee", "hook", "weapon_wheel", "move_forward", "move_back", "move_left", "move_right"]
var findings: Array[String] = []

func _find(s: String) -> void:
	findings.append(s); print("[f790]   FINDING ", s)

func _secs(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

## health, pockets and bots, as they can't change while the game stands still
func _fight() -> Dictionary:
	var c = Game.combat
	var d := { hull = c.hull, max_hull = c.max_hull, nuts = Game.data.get("nuts"), ammo = str(c.wdata.keys().map(func(id): return c.wdata[id].ammo)) }
	var hp := []
	for b in get_tree().get_nodes_in_group("bots"): if "hp" in b: hp.append(snappedf(float(b.hp), 0.01))
	d.bots = str(hp)
	for b in get_tree().get_nodes_in_group("boss"): if "hp" in b: d.boss = snappedf(float(b.hp), 0.01)
	return d

## into the settings page as a player gets there; `what` runs on it. False: the game could not be paused for 20 s.
func _visit(what: Callable) -> bool:
	var t := Time.get_ticks_msec()
	while not M._can_pause() or M.state != "":
		if Time.get_ticks_msec() - t > 20000: return false
		await get_tree().process_frame
	M.open_pause(); await _frames(2)
	M._open_settings(); await _frames(2)
	what.call(); await _frames(3)
	M._close_settings(); await _frames(1)
	M.close_pause()
	var tick := Engine.get_physics_frames()      # flake277 lets the resuming press's own tick go by first
	while Engine.get_physics_frames() < tick + 4: await get_tree().process_frame
	return true

func _running(tag: String) -> void:
	if get_tree().paused: _find("%s: still paused" % tag)
	if M.state != "": _find("%s: a menu is still up (%s)" % [tag, M.state])
	if Game.input_locked and not Game.combat.hull <= 0: _find("%s: input still locked" % tag)

func _change(k: String, v) -> bool:
	var before := {}; var after := {}
	var ok: bool = await _visit(func() -> void:
		before.merge(_fight()); M._set_opt(k, v); after.merge(_fight()))
	if not ok: _find("%s: the game could not be paused" % k); return false
	_running("%s=%s" % [k, v])
	if k != "difficulty":
		var d := _diff(before, after)
		if not d.is_empty(): _find("%s=%s changed the fight: %s" % [k, v, ", ".join(d)])
	return true

func _run() -> void:
	while Game.main == null or Game.cam == null or Game.player == null or Game.combat == null: await get_tree().process_frame
	M = Game.main.get_node("Menus")
	if OS.get_cmdline_user_args().has("--f790-check"): _check(); return
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f790-probe="): ctx = a.get_slice("=", 1)
	await get_tree().create_timer(12.0, true, false, true).timeout
	var t0 := Time.get_ticks_msec()
	while _fight().bots == "[]" and not _fight().has("boss") and Time.get_ticks_msec() - t0 < 120000: await _secs(0.25)
	print("[f790] ctx=%s, fight as it starts: %s" % [ctx, _fight()])
	var cap: Node = null
	if ResourceLoader.exists("res://scripts/level/o729/o729.gd"): cap = (load("res://scripts/level/o729/o729.gd") as GDScript).new(); add_child(cap)
	var n := 0
	for k in M.settings.keys():
		if not DRIVES.has(k): _find("%s: not in the table" % k); continue
		var orig = M.settings[k]
		var s0 := _snap()
		var moved := false
		for v in _vals(k):
			if not await _change(k, v): break
			await _secs(0.5)
			_running("%s=%s, half a second on" % [k, v])
			var s1 := _snap(); n += 1
			for f in DRIVES[k]: if str(s1.get(f)) != str(s0.get(f)): moved = true
		await _change(k, orig)
		await _secs(0.3)
		var left := _diff(s0, _snap()).filter(func(x: String) -> bool: return not x.begins_with("env_ssr "))   # area_mood's own switch
		if not left.is_empty(): _find("%s back to %s left %s" % [k, orig, ", ".join(left)])
		if not moved and not (DRIVES[k] as Array).is_empty(): _find("%s did nothing in play" % k)
		print("[f790] %-13s %s  %s" % [k, "ok" if left.is_empty() else "WRONG", _fight()])
	await _hull()
	await _held()
	await _rebind()
	if cap: await _caps()
	print("[f790] ctx=%s: %d changes, %d findings, fight at the end: %s" % [ctx, n, findings.size(), _fight()])
	await _visit(func() -> void:
		for k in WANT: M.settings[k] = WANT[k]
		M._apply_settings()
		PCS.bind("fire", 0, "k:%d" % KEY_K); PCS.bind("dash", 0, "k:%d" % KEY_CTRL))
	await _secs(1.0)
	_running("everything at once")
	for f in findings: print("[f790] - ", f)
	print("[f790] ", "PASS" if findings.is_empty() else "FAIL")
	get_tree().quit(0 if findings.is_empty() else 1)

## the difficulty row there and back must not heal: hull 2 before is hull 2 after
func _hull() -> void:
	var c = Game.combat
	var orig = M.settings.difficulty
	for start: int in [1, 2, c.max_hull]:
		for order: Array in [[0], [2], [0, 2], [2, 0, 2, 0]]:
			c.hull = start
			var got := {}
			await _visit(func() -> void:
				c.hull = start
				for v in order: M._set_opt("difficulty", v)
				M._set_opt("difficulty", orig); got.h = c.hull; got.m = c.max_hull)
			var bad: bool = got.h > start
			print("[f790] hull %d, difficulty %s and back: %d of %d%s" % [start, order, got.h, got.m, "  HEALED" if bad else ""])
			if bad: _find("difficulty there and back healed %d -> %d" % [start, got.h])
			if got.h <= 0: _find("difficulty there and back knocked Vesk out")
	c.hull = c.max_hull; c.hull_changed.emit(c.hull, true)

## fire and aim held as the menu opens, the row that latches them flipped meanwhile: nothing may stay pressed
func _held() -> void:
	for a: String in ["fire", "aim", "weapon_wheel", "jump"]:
		var row: String = "hold_" + ("wheel" if a == "weapon_wheel" else a)
		var orig = M.settings[row]
		for way: Array in [[1, 0], [0, 1]]:
			await _visit(func() -> void: M._set_opt(row, way[0]))
			_key(a, true); await _secs(0.15)
			if way[0] == 1: _key(a, false); await _secs(0.1)      # latched
			await _visit(func() -> void:
				if way[0] == 0: _key(a, false)
				M._set_opt(row, way[1]))
			await _secs(0.4)
			var h495: Node = _latch_node()
			if Input.is_action_pressed(a): _find("%s stays pressed after %s -> %s" % [a, way[0], way[1]])
			if h495 and h495.latched.has(a): _find("%s stays latched" % a)
		await _visit(func() -> void: M._set_opt(row, orig))
	print("[f790] held buttons checked")

func _latch_node() -> Node:
	for x in get_tree().root.find_children("*", "Node", true, false):
		if x.get_script() and String(x.get_script().resource_path).ends_with("a11y495_hold.gd"): return x
	return null

func _key(a: String, down: bool) -> void:
	for e in InputMap.action_get_events(a):
		if e is InputEventKey or e is InputEventMouseButton:
			var x := e.duplicate() as InputEvent; x.set("pressed", down); Input.parse_input_event(x); Input.flush_buffered_events(); return

func _rebind() -> void:
	var was: Array = PCS.slots("fire").duplicate()
	_key("fire", true); await _frames(2)
	await _visit(func() -> void: PCS.bind("fire", 0, "k:%d" % KEY_K))
	if InputMap.action_get_events("fire").filter(func(e): return e is InputEventKey and e.physical_keycode == KEY_K).is_empty(): _find("the new key is not on FIRE")
	await _visit(func() -> void: PCS.bind("fire", 0, was[0]))
	if PCS.slots("fire") != was: _find("FIRE's old key did not come back: %s -> %s" % [was, PCS.slots("fire")])
	print("[f790] rebinding checked: ", was)

func _caps() -> void:
	var orig = M.settings.fps_cap
	for v in PCS_CAPS.size():
		await _visit(func() -> void: M._set_opt("fps_cap", v))
		await _frames(3)
		if Engine.max_fps != PCS_CAPS[v]: _find("cap %d: the game runs at %d after the menu" % [PCS_CAPS[v], Engine.max_fps])
	await _visit(func() -> void: M._set_opt("fps_cap", orig))
	await _frames(3)
	print("[f790] frame caps checked, back at %d" % Engine.max_fps)
const PCS_CAPS := [0, 60, 120, 144, 165, 240]

## the launch after it: are the values there, and are they live?
func _check() -> void:
	await get_tree().create_timer(8.0, true, false, true).timeout
	for k in WANT:
		if str(M.settings[k]) != str(WANT[k]): _find("%s saved as %s, loaded as %s" % [k, WANT[k], M.settings[k]])
	if PCS.slots("fire")[0] != "k:%d" % KEY_K or PCS.slots("dash")[0] != "k:%d" % KEY_CTRL: _find("keys lost: %s %s" % [PCS.slots("fire"), PCS.slots("dash")])
	var was := _snap()
	M._apply_settings(); await _frames(3)
	var over := _diff(_snap(), was).filter(func(x: String) -> bool: return not x.begins_with("env_ssr "))
	if not over.is_empty(): _find("not live after the launch (saved -> found): " + ", ".join(over))
	print("[f790] restart ", "PASS" if findings.is_empty() else "FAIL")
	get_tree().quit(0 if findings.is_empty() else 1)
