extends "res://scripts/level/pad495/pad495_probe.gd"
## pad496 probe: shop, bench, focus and rumble on a pad, fed with synthetic joypad events (device 0). `--pad496-probe=<parts>`
## (comma list, default all; run with --no-title --no-bots --no-cutscenes --no-capture --pad-style=ps --save=<own>), then quits.
##   shop   Gizmart's list with the buttons as they come and with JUMP swapped onto DASH / MELEE: what Cross and Circle do,
##          rows moved by one slow and one quick stick push, and the wrap at both ends
##   mod    the same on his bench, with a held stick and d-pad
##   focus  the focused button is taken away in the pause list, settings and the shop: does the d-pad still work after
##   buzz   made-up shakes near / far, on screen / behind the camera, and a repair cell and ammo box picked up
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const R424 := preload("res://scripts/level/rumble424/rumble424.gd")
const SWAPS := [["", ""], ["jump", "b:1"], ["jump", "b:2"]]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	parts = ["shop", "mod", "focus", "buzz"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad496-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad496] " + s)

func press(b: int, ms := 90) -> void:
	button(b, true); await real(ms); button(b, false); await real(150)

func push(v: float, slow: bool, ax := 1) -> void:
	if slow: for i in 12: axis(ax, v * (i + 1) / 12.0); await real(25)
	axis(ax, v); await real(80); axis(ax, 0.0); await real(150)

func swap(s: Array) -> String:
	P496.Pad.reset()
	if s[0] != "": P496.Pad.bind(s[0], s[1])
	return "as they come" if s[0] == "" else "jump on %s" % P496.Pad.text("jump")

func _g() -> Node: return get_tree().root.find_child("Gizmart", true, false)

func _row(g) -> int:
	var f := get_viewport().gui_get_focus_owner()
	for i in g.rows.size(): if g.rows[i].button == f: return i
	return -1

func _shop() -> void:
	await place()
	var g = _g()
	Game.data["nuts"] = 0
	for s in SWAPS:
		var tag := swap(s)
		g._open(0); await real(500); await press(JOY_BUTTON_DPAD_DOWN); await press(JOY_BUTTON_DPAD_UP)
		g._buy_frame = -1
		await press(JOY_BUTTON_A)
		check("shop, %s: Cross tries to buy" % tag, g.open_i >= 0 and g._buy_frame > 0, "open %s, tried %s" % [g.open_i >= 0, g._buy_frame > 0])
		if g.open_i < 0: g._open(0); await real(500)
		g._buy_frame = -1
		await press(JOY_BUTTON_B)
		check("shop, %s: Circle leaves" % tag, g.open_i < 0 and g._buy_frame < 0, "open %s, bought %s" % [g.open_i >= 0, g._buy_frame > 0])
		if g.open_i >= 0: g._close()
		await real(400)
	swap(SWAPS[0])
	g._open(0); await real(500)
	for slow in [false, true]:
		g.rows[0].button.grab_focus(); await real(60)
		await push(1.0, slow)
		check("shop, %s stick push moves one row" % ("slow" if slow else "quick"), _row(g) == 1, "row 0 -> %d of %d" % [_row(g), g.rows.size()])
	g.rows[0].button.grab_focus(); await real(60)
	await press(JOY_BUTTON_DPAD_UP); var top := _row(g)
	g.rows[-1].button.grab_focus(); await real(60)
	await press(JOY_BUTTON_DPAD_DOWN)
	check("shop list wraps", top == g.rows.size() - 1 and _row(g) == 0, "up from 0 -> %d, down from the last -> %d" % [top, _row(g)])
	await press(JOY_BUTTON_B)
	await real(300)

func _mod() -> void:
	await place()
	var g = _g()
	for s in SWAPS:
		var tag := swap(s)
		g._open(0); await real(400); g._open_bench(); await real(400)
		var b = g.bench
		b.row = 1; b.col = 1; b.info = ""; b.retool_armed = 0.0; b.deny = 0.0
		await press(JOY_BUTTON_A)
		check("bench, %s: Cross tries to buy" % tag, b.visible and (b.info != "" or b.pops.size() > 0) and not b.info.contains("re-tool") and not b.info.begins_with("No path"), "open %s, says '%s'; hints %s / %s" % [b.visible, b.info, b._key("fire"), b._key("melee")])
		if b.visible:
			b.info = ""; await press(JOY_BUTTON_X)
			check("bench, %s: Square re-tools" % tag, b.visible and (b.info.begins_with("No path") or b.info.contains("re-tool")), "says '%s'" % b.info)
		if not b.visible: g._open_bench(); await real(400)
		await press(JOY_BUTTON_B)
		check("bench, %s: Circle leaves" % tag, not b.visible)
		if b.visible: b._close()
		g._close(); await real(400)
	swap(SWAPS[0])
	g._open(0); await real(400); g._open_bench(); await real(400)
	var b = g.bench
	for slow in [false, true]:
		b.row = 1; b.col = 0; await push(-1.0, slow)
		check("bench, %s stick push moves one row" % ("slow" if slow else "quick"), b.row == 2, "row 1 -> %d" % b.row)
	b.row = 0; button(JOY_BUTTON_DPAD_UP, true); await real(1400); button(JOY_BUTTON_DPAD_UP, false); await real(100)
	check("bench, d-pad held 1.4 s climbs to the top", b.row == 4, "row 0 -> %d" % b.row)
	b.row = 1; b.col = 0; axis(0, 1.0); await real(300); var early: int = b.col; await real(700); axis(0, 0.0); await real(100)
	check("bench, stick held right", early == 1 and b.col == 2, "col 0 -> %d after 0.3 s -> %d" % [early, b.col])
	g._close(); await real(400)

func _lost(what: String, hide_it: bool) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f == null: say("%s: nothing focused to start with" % what); return
	if hide_it: f.visible = false
	else: f.release_focus()
	await real(300)
	await press(JOY_BUTTON_DPAD_DOWN)
	var n := get_viewport().gui_get_focus_owner()
	check("%s, focus %s: d-pad still works" % [what, "hidden" if hide_it else "dropped"], n != null and n.is_visible_in_tree(), "on %s" % (str(n.get("text")) if n else "nothing"))
	f.visible = true

func _focus() -> void:
	await place()
	var m = get_tree().root.find_child("Menus", true, false)
	await press(JOY_BUTTON_DPAD_DOWN)
	m.open_pause(); await real(500)
	await _lost("pause", false); await _lost("pause", true)
	m.pause_buttons.get_child(0).grab_focus()
	m._open_settings(); await real(500)
	await _lost("settings", false); await _lost("settings", true)
	await press(JOY_BUTTON_B); await press(JOY_BUTTON_B); await real(400)
	if m.state != "": say("still in " + m.state); m.close_pause()
	var g = _g(); g._open(0); await real(500)
	await _lost("shop", false); await _lost("shop", true)
	g._close(); await real(300)

func _buzz() -> void:
	await place()
	await press(JOY_BUTTON_DPAD_DOWN)
	R424.Pad.vibration = true
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var p: Vector3 = Game.player.global_position
	for c in [["small, 5 m behind", 0.5, -5.0, true], ["small, 18 m ahead", 0.6, 18.0, true], ["small, 18 m behind", 0.6, -18.0, false], ["boss slam, 20 m ahead", 1.6, 20.0, true], ["boss slam, 20 m behind", 1.6, -20.0, true]]:
		await secs(0.6)
		R424._end = 0.0; R424._cur = 0.0; R424._last_small = -9.0; R424._on_since = -1.0
		FX.shake(c[1]); FX.ring(p + fwd * c[2], Color.WHITE, 1.0)        # (the ring comes after the shake, as in most calls)
		for i in 3: await get_tree().process_frame
		check("%s: %s" % [c[0], "felt" if c[3] else "not felt"], (R424._cur > 0.0) == c[3], "strength %.2f" % R424._cur)
	Game.unlock("scatter_bloom")
	for k in ["cell", "ammo"]:
		await secs(0.8)
		Game.combat.hull = maxi(1, Game.combat.hull - 1)
		for w in Game.combat.wdata: Game.combat.wdata[w].ammo = 0
		R424._end = 0.0; R424._cur = 0.0; R424._last_small = -9.0; R424._on_since = -1.0
		if k == "cell": Game.combat.drop_cell(p + Vector3(0.5, 0.6, 0))
		else: Game.combat.drop_ammo(p + Vector3(0.5, 0.6, 0))
		await secs(1.5)
		check("%s picked up: a tick" % k, R424._cur > 0.0, "strength %.2f, still on the ground %d" % [R424._cur, Game.combat.pickups.size()])
