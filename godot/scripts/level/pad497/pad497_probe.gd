extends "res://scripts/level/pad495/pad495_probe.gd"
## pad497 probe: menus, shop, bench, rebinding and key wording with keyboard and mouse only (synthetic events).
## `--pad497-probe=<parts>` (comma list, default all; run with --no-title --no-bots --no-cutscenes --no-capture
## --save=<own> and its own XDG_DATA_HOME, it rebinds keys), then quits.
##   shop   Gizmart with the keys as they come, JUMP and USE swapped, JUMP and DASH swapped: Space, Enter, Esc, the hints
##   mod    his bench: the same, a click on another part only selects it, one click buys once, a click on a weapon tab
##   bind   every binding row put on every other row's key: a key left on two actions, a swap without a note; an old
##          settings file with one key on two rows; clearing an action's last key; Esc from every depth
##   words  every action moved to an odd key: HUD, card, shop, bench and moves wording that still names the old key
##   wheel  the mouse wheel over a slider, a choice and a list in SETTINGS, over MOVES and LEVEL PROGRESS, and in the shop
const P497 := preload("res://scripts/level/pad497/pad497.gd")
const HintDev := preload("res://scripts/level/hint_devices.gd")
const T302 := preload("res://scripts/level/truth302/truth302.gd")
const SWAPS := [["", ""], ["jump", "E"], ["jump", "SHIFT"]]
var M: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	parts = ["shop", "mod", "bind", "words", "wheel"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad497-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad497] " + s)

func key(k: Key, ms := 70) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	Input.parse_input_event(e); await real(ms)
	var r := e.duplicate(); r.pressed = false; Input.parse_input_event(r); await real(130)

func mouse(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	p = get_viewport().get_final_transform() * p
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await real(60)
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = true; e.factor = 1.0; e.position = p; e.global_position = p
	Input.parse_input_event(e); await real(60)
	var r := e.duplicate(); r.pressed = false; Input.parse_input_event(r); await real(130)
func over(c: Control, b := MOUSE_BUTTON_LEFT) -> void:
	await mouse(c.get_global_transform_with_canvas() * (c.size * 0.5), b)

func _g() -> Node: return get_tree().root.find_child("Gizmart", true, false)
func code(k: Key) -> String: return "k:%d" % k

func swap(s: Array) -> String:
	PCS.reset_keys()
	if s[0] == "": return "as they come"
	PCS.bind(s[0], 0, code(KEY_E if s[1] == "E" else KEY_SHIFT))
	return "jump on %s" % s[1]

func _shop() -> void:
	await place(); await key(KEY_F13)
	var g = _g()
	Game.data["nuts"] = 0
	for s in SWAPS:
		var tag := swap(s)
		for k in [[KEY_SPACE, "Space", true], [KEY_ENTER, "Enter", true], [KEY_ESCAPE, "Esc", false]]:
			if g.open_i < 0: g._open(0); await real(450)
			await key(KEY_DOWN); await key(KEY_UP)
			g._buy_frame = -1
			await key(k[0])
			if k[2]: check("shop, %s: %s tries to buy" % [tag, k[1]], g.open_i >= 0 and g._buy_frame > 0, "open %s, tried %s" % [g.open_i >= 0, g._buy_frame > 0])
			else: check("shop, %s: %s leaves, no menu under it" % [tag, k[1]], g.open_i < 0 and get_tree().root.find_child("Menus", true, false).state == "", "open %s" % (g.open_i >= 0))
		await real(300)
	swap(SWAPS[0])
	g._open(0); await real(450); g.rows[0].button.grab_focus(); await real(60)
	var f := func() -> int:
		for i in g.rows.size(): if g.rows[i].button == get_viewport().gui_get_focus_owner(): return i
		return -1
	await key(KEY_S); var a: int = f.call(); await key(KEY_DOWN); var b: int = f.call(); await key(KEY_W); var c: int = f.call()
	check("shop, S / Down / W move one row each", a == 1 and b == 2 and c == 1, "0 -> %d -> %d -> %d" % [a, b, c])
	await key(KEY_ESCAPE); await real(300)

func _mod() -> void:
	await place(); await key(KEY_F13)
	var g = _g()
	Game.unlock("scatter_bloom"); Game.data["mods"] = {}; Game.data["nibs"] = 50; Game.data["chrome_nibs"] = 50
	for s in SWAPS:
		var tag := swap(s)
		g._open(0); await real(400); g._open_bench(); await real(400)
		var b = g.bench
		b.row = 3; b.col = 1; b.info = ""
		await key(KEY_SPACE)
		check("bench, %s: Space tries to buy" % tag, b.visible and b.info != "", "open %s, says '%s'" % [b.visible, b.info])
		if not b.visible: g._open_bench(); await real(400)
		b.row = 3; b.col = 1; b.info = ""
		await key(KEY_ENTER)
		check("bench, %s: Enter tries to buy" % tag, b.visible and b.info != "", "says '%s'" % b.info)
		if not b.visible: g._open_bench(); await real(400)
		await key(KEY_ESCAPE)
		check("bench, %s: Esc leaves" % tag, not b.visible)
		if b.visible: b._close()
		g._close(); await real(400)
	swap(SWAPS[0])
	g._open(0); await real(400); g._open_bench(); await real(500)
	var b = g.bench
	var spot := func(r: int, c: int) -> Vector2: return b.get_global_transform_with_canvas() * ((b._node_rect(r, c) as Rect2).get_center() * b._sc + b._off)
	b.row = 1; b.col = 0; b.info = ""; await real(60)
	await mouse(spot.call(3, 2))
	check("bench: a click on another part only selects it", b.row == 3 and b.col == 2 and b.info == "", "at %d,%d, says '%s'" % [b.row, b.col, b.info])
	b.row = 1; b.col = 0; b.info = ""; b.deny = 0.0; await real(60)
	await mouse(spot.call(3, 2)); await mouse(spot.call(3, 2))
	check("bench: a second click on it tries to buy", b.info != "", "says '%s'" % b.info)
	var tab := Vector2.ZERO
	for h in b._hits: if h[1] == "tab" and h[2] != b.weapon: tab = b.get_global_transform_with_canvas() * ((h[0] as Rect2).get_center() * b._sc + b._off)
	if tab != Vector2.ZERO:
		var w0: String = b.weapon
		await mouse(tab)
		check("bench: a click on a weapon tab picks it", b.weapon != w0 and b.row == 4, "%s -> %s, row %d" % [w0, b.weapon, b.row])
	b.weapon = "arc_lancer"; b.row = 0; b.col = 1; b.info = ""; Game.combat.wdata["arc_lancer"].xp = 99999; await real(100)
	var id: String = b.sel_id(); var at := Vector2.ZERO
	for h in b._hits: if h[1] == "buy": at = b.get_global_transform_with_canvas() * ((h[0] as Rect2).get_center() * b._sc + b._off)
	if at != Vector2.ZERO: await mouse(at)
	check("bench: one click on BUY buys the part and leaves it on", b.Tune.owned(id) and bool(b.Tune.on(id)), "%s owned %s, on %s, says '%s', button at %s" % [id, b.Tune.owned(id), b.Tune.on(id), b.info, at])
	g._close(); await real(400)

func _dups() -> Array:
	var by := {}
	for r in PCS.BINDS: for c in PCS.slots(r[0]): if c != "": by[c] = by.get(c, []) + [r[1]]
	var out := []
	for c in by: if by[c].size() > 1: out.append("%s: %s" % [PCS.name_of(c), " + ".join(by[c])])
	return out

func _open_controls() -> void:
	M = get_tree().root.find_child("Menus", true, false)
	if M.state == "": M.open_pause(); await real(350)
	if M.state != "settings": M._open_settings(); await real(350)
	M._show_tab("controls"); await real(150)

func _bind() -> void:
	await place(); await key(KEY_F13)
	PCS.reset_keys()
	check("no key is on two actions as the game comes", _dups().is_empty(), str(_dups()))
	var bad := []
	var n := 0
	for a in PCS.BINDS:
		for b in PCS.BINDS:
			for c in PCS.slots(b[0]):
				if c == "" or a[0] == b[0]: continue
				PCS.reset_keys(); n += 1
				var from := PCS.bind(a[0], 0, c)
				if not _dups().is_empty() or from == "": bad.append("%s on %s: %s" % [a[1], PCS.name_of(c), _dups()])
	check("%d key takeovers: none leaves a key on two actions or goes unsaid" % n, bad.is_empty(), "%d bad: %s" % [bad.size(), bad.slice(0, 6)])
	# what the game then really listens to
	PCS.reset_keys(); PCS.bind("jump", 0, code(KEY_F))
	var on := []
	for act in InputMap.get_actions(): if not str(act).begins_with("ui_") and InputMap.action_get_events(act).any(func(e): return e is InputEventKey and e.physical_keycode == KEY_F): on.append(act)
	check("JUMP on F: F drives jump only", on.size() == 1 and String(on[0]) == "jump", str(on))
	# an older settings file
	var cf := ConfigFile.new(); cf.set_value("keys", "jump", [code(KEY_R), ""])
	PCS.reset_keys(); PCS.load_keys(cf); PCS.apply_keys()
	check("a settings file with JUMP on R (DODGER PING's key): one of them moves off", _dups().is_empty(), str(_dups()))
	PCS.reset_keys()
	await _open_controls()
	var note := func(row: String, k: Key) -> String:
		M.bind_btns[row + ":0"].grab_focus(); await real(60); await key(KEY_ENTER); await real(200); await key(k)
		return M.info_note
	var t: String = await note.call("jump", KEY_R)
	check("rebinding onto a used key says so", t.contains("DODGER PING"), t)
	t = await note.call("melee", KEY_BACKSPACE)
	check("clearing an action's only key says it has none", t.to_lower().contains("no key") or t.contains("WRENCH"), t)
	PCS.reset_keys(); M.bind_btns["jump:1"].grab_focus(); await real(60); await key(KEY_ENTER); await real(200); await key(KEY_R)
	check("a key taken for an empty slot: says the other action has none", M.info_note.contains("no key"), "%s DODGER PING is on %s" % [M.info_note, PCS.slots("dodger_ping")])
	PCS.reset_keys()
	M.bind_btns["jump:0"].grab_focus(); await real(60); await key(KEY_ENTER); await real(200)
	await key(KEY_ESCAPE)
	check("Esc while listening for a key: back on the row, JUMP unchanged", M.state == "settings" and M.listening.is_empty() and PCS.slots("jump")[0] == code(KEY_SPACE), M.state)
	M.bind_btns["jump:2"].grab_focus(); await real(60); await key(KEY_ENTER); await real(200)
	await key(KEY_ESCAPE)
	check("Esc while listening for a button: back on the row", M.state == "settings" and M.listening.is_empty(), M.state)
	await key(KEY_ESCAPE); check("Esc: settings to pause", M.state == "pause", M.state)
	M._open_moves(); await real(250); await key(KEY_ESCAPE); check("Esc: moves to pause", M.state == "pause", M.state)
	M._open_progress(); await real(250); await key(KEY_ESCAPE); check("Esc: progress to pause", M.state == "pause", M.state)
	await key(KEY_ESCAPE); check("Esc: pause to play", M.state == "", M.state)
	var g = _g(); g._open(0); await real(400); g._open_bench(); await real(300)
	await key(KEY_ESCAPE); check("Esc: bench to shop", not g.bench.visible and g.open_i >= 0)
	if g.open_i < 0: g._open(0); await real(300)
	await key(KEY_ESCAPE); check("Esc: shop to play", g.open_i < 0 and M.state == "", "menu '%s'" % M.state)
	if g.open_i >= 0: g._close()
	if M.state != "": M.close_pause()
	await real(300)

const ODD := { move_forward = KEY_I, move_back = KEY_K, move_left = KEY_J, move_right = KEY_L, jump = KEY_U, dash = KEY_O, fire = KEY_P, melee = KEY_H, hook = KEY_Y,
	dodger_ping = KEY_N, weapon_wheel = KEY_B, weapon_1 = KEY_F5, weapon_2 = KEY_F6, weapon_3 = KEY_F7, weapon_4 = KEY_F8 }

func _words() -> void:
	await place(); await key(KEY_F13)
	Game.player.using_pad = false
	PCS.reset_keys()
	for r in ODD:
		PCS.bind(r, 0, code(ODD[r])); PCS.bind(r, 1, "")
	var g = _g(); var p = Game.player
	g._open(0); await real(300); g._open_bench(); await real(200)
	var T27 := preload("res://scripts/systems/teach27.gd")
	var ping := get_tree().root.find_child("DodgerPing", true, false)
	var hint := { }
	for r in [["SPACE: JUMP. HOLD IT TO GO HIGHER", "U"], ["Step out of the ring, or swing first (F): the wrench sends it back at its friends.", "H"],
			["Click to fire your blaster. It locks onto the bot nearest the crosshair.", "P"], ["Shoot the hornet down (click to fire)", "P"], ["Click", "P"], ["the mouse button", "P"],
			["Press SPACE or ENTER", "ENTER"], ["F", "H"], ["Shift", "O"], ["press 3", "F7"]]:
		hint[r[0]] = r[1]
	for s in hint:
		var got: String = HintDev.pick({ kb = s }, "kb")
		check("card '%s'" % s, _names(got, hint[s]), "reads '%s'" % got)
	for a in [["jump", "U"], ["dash", "O"], ["melee", "H"], ["hook", "Y"], ["stick", "J"]]: check("player prompt %s" % a[0], _names(p._btn(a[0]), a[1]), "reads '%s'" % p._btn(a[0]))
	for t in [["Find Dodger on top of the scrap pile (WASD to run, Space to jump)", "U"], ["Clear the yard (F to swing)", "H"]]:
		var o: String = Game.hud._touch_words(t[0]); check("objective '%s'" % t[0], _names(o, t[1]), "reads '%s'" % o)
	for t in [["U: Dodger marks bots", 1], ["Press U to go, hold O", 2], ["Hold J or L, then press U on a rail", 3], ["(IJKL to run, U to jump)", 2], ["N: Dodger Ping shows the way.", 1],
			["Bots 2, U and I are on it", 0], ["I think (Yes) we hold Yard 7", 0], ["TURBINE 1: SPINNING", 0], ["Keep an eye out", 0]]:
		check("pictures in '%s'" % t[0], P497.spans(t[0]).size() == (t[1] if P497.ON else 0), str(P497.spans(t[0])))
	var f: Font = preload("res://scripts/ui/hud_draw.gd").body_font()
	var P := preload("res://scripts/level/pad496/pad496.gd")
	for i in 60: P.rich(f, "SCORE LINE %d" % i, 18)
	var t0 := Time.get_ticks_usec()
	for k in 50: for i in 60: P.rich(f, "SCORE LINE %d" % i, 18)
	var t1 := Time.get_ticks_usec()
	for i in 1000: P.rich(f, "NEW TEXT %d" % i, 18)
	say("cost of the key search: %.1f us a text seen before, %.1f us a new one" % [(t1 - t0) / 3000.0, (Time.get_ticks_usec() - t1) / 1000.0])
	check("bench RE-TOOL key", g.bench._key("melee") == "H", g.bench._key("melee"))
	if ping: check("DODGER PING key", ping.key_name() == "N", ping.key_name())
	g._close(); await real(300)
	PCS.reset_keys()

func _names(s: String, k: String) -> bool:
	return RegEx.create_from_string("\\b%s\\b" % k).search(s) != null

func _wheel() -> void:
	await place(); await key(KEY_F13)
	await _open_controls()
	var c = Game.combat
	Game.unlock("scatter_bloom"); c.equip("arc_lancer")
	for t in M.tab_ids:
		M._show_tab(t); await real(200)
		var sc: ScrollContainer = null
		var q: Node = M.tab_pages[t]
		while q and not q is ScrollContainer: q = q.get_parent()
		sc = q
		var bar := sc.get_v_scroll_bar() if sc else null
		var room: bool = bar != null and bar.max_value > bar.page
		for k in M.setting_rows:
			var ctl: Control = M.setting_rows[k].ctl
			if not ctl.is_visible_in_tree() or not M.tab_pages[t].is_ancestor_of(ctl): continue
			var slide := ctl is HSlider
			if not slide and k != M.setting_rows.keys().filter(func(z): return M.tab_pages[t].is_ancestor_of(M.setting_rows[z].ctl))[0]: continue
			sc.scroll_vertical = 0; await real(60)
			if sc and not sc.get_global_rect().has_point(ctl.get_global_rect().get_center()): sc.ensure_control_visible(ctl); await real(60)
			var v0 = M.settings[k]; var s0: int = sc.scroll_vertical
			await over(ctl, MOUSE_BUTTON_WHEEL_DOWN)
			if room and sc.scroll_vertical == s0: sc.scroll_vertical = 0 if s0 > 0 else 99999; await real(60); s0 = sc.scroll_vertical; await over(ctl, MOUSE_BUTTON_WHEEL_UP if s0 > 0 else MOUSE_BUTTON_WHEEL_DOWN)
			check("settings %s, wheel over %s %s" % [t, "slider" if slide else "choice", k], str(M.settings[k]) == str(v0) and (not room or sc.scroll_vertical != s0), "value %s -> %s, scrolled %d%s" % [v0, M.settings[k], sc.scroll_vertical - s0, "" if room else " (page fits)"])
	await key(KEY_ESCAPE)
	M._open_moves(); await real(300); await over(M.moves_scroll, MOUSE_BUTTON_WHEEL_DOWN)
	check("moves: the wheel scrolls", M.moves_scroll.scroll_vertical > 0, str(M.moves_scroll.scroll_vertical)); await key(KEY_ESCAPE)
	M._open_progress(); await real(300); await over(M.progress_scroll, MOUSE_BUTTON_WHEEL_DOWN)
	var pb: ScrollBar = M.progress_scroll.get_v_scroll_bar()
	check("progress: the wheel scrolls", M.progress_scroll.scroll_vertical > 0 or pb.max_value <= pb.page, str(M.progress_scroll.scroll_vertical)); await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	var g = _g(); g._open(0); await real(400); await over(g.scroll, MOUSE_BUTTON_WHEEL_DOWN)
	var sb: ScrollBar = g.scroll.get_v_scroll_bar()
	check("shop: the wheel scrolls the shelf, not the weapons", c.current == "arc_lancer" and (g.scroll.scroll_vertical > 0 or sb.max_value <= sb.page), "%d, weapon %s" % [g.scroll.scroll_vertical, c.current])
	await key(KEY_ESCAPE); await real(300)
	check("after the menus the gun in hand is the same", c.current == "arc_lancer", c.current)
