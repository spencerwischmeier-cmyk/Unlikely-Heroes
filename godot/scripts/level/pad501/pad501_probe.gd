extends "res://scripts/level/pad498/pad498_probe.gd"
## pad501 probe: every menu walked with a pad alone, on each button layout in LAYS, at NORMAL and LARGE text. On a finished save
## (roam495_probe.gd `--roam495-make`; use a copy): `--auto-continue --no-cutscenes --no-capture --pad-style=ps --save=<copy>
## --pad501-probe=<parts>` and its own XDG_DATA_HOME (it rebinds buttons), then quits. `--pad501-lay=a,b` only those layouts.
##   walk     pause, every settings tab, moves pages, level progress, shop and bench: each row reached and in view, the
##            names on screen are the buttons that do it, Cross takes, Circle leaves, and leaving never makes Vesk act
##   words    each card, banner and objective that names a button: fits its box
## The game has no ready-made pad layouts, only rebinding: LAYS are the ones people make, plus worst cases for a menu.
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const A496 := preload("res://scripts/level/a11y496/a11y496.gd")
const LAYS := {
	default = {},
	classic = { hook = "b:3", weapon_wheel = "b:9" },                                              # the layout before pad48
	bumper = { jump = "b:9", hook = "b:0", dash = "b:10", dodger_ping = "b:1" },                     # thumbs stay on the sticks
	face = { jump = "b:1", dash = "b:0", melee = "b:3", weapon_wheel = "b:2" },                      # Cross and Circle the other way round
	triggers = { fire = "b:10", aim = "b:9", dodger_ping = "a:5", hook = "a:4" },                    # bumpers shoot
	fireface = { fire = "b:0", melee = "b:1", jump = "a:5", dash = "b:2" },                          # Cross fires, Circle swings
	dpad = { jump = "b:11", fire = "b:12", dash = "b:14", hook = "b:13", weapon_1 = "b:0", weapon_2 = "b:1", weapon_3 = "a:5", weapon_4 = "b:9" },
	dpad2 = { hook = "b:12", melee = "b:11", dash = "b:13", jump = "b:14" },                          # USE, WRENCH, DASH, JUMP on the d-pad
	sticks = { jump = "b:7", hook = "b:8", cam_center = "b:9", dodger_ping = "b:1", dash = "b:10" },
}
var lays: Array = LAYS.keys()
var tag := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 2000
	parts = ["walk", "words"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad501-probe="): parts = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--pad501-lay="): lays = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad501] " + s)
## only what is wrong is printed; the count of all checks comes at the end
var n_ok := 0
func check(what: String, ok: bool, detail := "") -> void:
	if ok: n_ok += 1
	else: fails += 1; say("FAIL %s: %s  %s" % [tag, what, detail])

func frames(n: int) -> void: for i in n: await get_tree().process_frame
func joy(b: int) -> void: button(b, true); await frames(3); button(b, false); await frames(3)
func fo() -> Control: return get_viewport().gui_get_focus_owner()
func inside(root: Control) -> bool: var f := fo(); return f != null and f.is_visible_in_tree() and root.is_ancestor_of(f)

func _set_lay(l: String, large: int) -> void:
	Pad.reset()
	for r in LAYS[l]: Pad.pads[r] = LAYS[l][r]
	# whatever is left on a taken button moves to a free one, as the player would have to
	var used := {}
	for r in LAYS[l]: used[LAYS[l][r]] = true
	var free := ["b:0", "b:1", "b:2", "b:3", "b:9", "b:10", "a:4", "a:5", "b:7", "b:8", "b:11", "b:12", "b:13", "b:14"].filter(func(c):
		return not used.has(c) and not Pad.rows().any(func(r): return not LAYS[l].has(r) and Pad.DEFAULT[r] == c))
	for r in Pad.rows():
		if LAYS[l].has(r) or Pad.DEFAULT[r] == "": continue
		if used.has(Pad.DEFAULT[r]): Pad.pads[r] = free.pop_front() if not free.is_empty() else ""
	Pad.apply(); M._set_opt("sub_size", large)
	tag = "%s, %s" % [l, ["NORMAL", "LARGE"][large]]

# ---------------------------------------------------------------- what Vesk does
func _acts() -> Array:
	var p = Game.player; var c = Game.combat; var pg = get_tree().root.find_child("DodgerPing", true, false)
	return [c.shots_fired, c.current, pg.uses]
## for 0.35 s after a menu closed: jump, dash, wrench, shot, weapon, Ping, wheel, shop
func quiet_after(what: String, was: Array) -> void:
	var did := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 350:
		await get_tree().process_frame
		var p = Game.player; var now := _acts()
		if int(p.jumps) > 0 or p.velocity.y > 1.0: did["jump"] = true
		if p.dash_t > 0.0: did["dash"] = true
		if p.melee_t > 0.0: did["wrench"] = true
		if now[0] != was[0]: did["shot"] = true
		if now[1] != was[1]: did["weapon"] = true
		if now[2] != was[2]: did["Ping"] = true
		if Game.combat.wheel_open: did["wheel"] = true
		if _g().open_i >= 0: did["shop"] = true
		if M.state != "": did["menu " + M.state] = true
	check(what + ": Vesk stays still", did.is_empty(), str(did.keys()))

# ---------------------------------------------------------------- what is on screen
## labels and buttons whose words don't fit, or that stand off the screen
func fits(what: String, root: Control) -> void:
	var vis := get_viewport().get_visible_rect().grow(1.0)
	var out: Array = []
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.text == "": continue
		var in_scroll := false; var q: Node = c
		while q != root: q = q.get_parent(); in_scroll = in_scroll or q is ScrollContainer
		var f: Font = c.get_theme_font("font"); var fs: int = c.get_theme_font_size("font_size")
		var w := 0.0
		for ln in c.text.split("\n"): w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var wraps: bool = c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF
		if not wraps and w > c.size.x + 1.0: out.append("'%s' %.0f px in %.0f" % [c.text.left(40), w, c.size.x])
		if wraps and c.get_line_count() > c.get_visible_line_count(): out.append("'%s' loses lines" % c.text.left(40))
		if not in_scroll and not vis.encloses(c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)): out.append("'%s' off the screen" % c.text.left(40))
	check(what + ": words fit", out.is_empty(), str(out))

## the hint line must name Cross and Circle, never a key
func hint(what: String, s: String, need: Array) -> void:
	var no: Array = need.filter(func(w): return not s.contains(w))
	check(what + ": hint", no.is_empty() and not s.contains("Esc") and not s.contains("Enter") and not s.contains("{"), "'%s' lacks %s" % [s, no])

## d-pad down to the end of a list and back: focus kept, shown, and every control in `want` had it
func reach(what: String, root: Control, sc: ScrollContainer, want: Array, turns := 2) -> void:
	var seen := {}; var hidden: Array = []; var lost := 0
	for d in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP].slice(0, turns):
		for i in want.size() + 3:
			await joy(d)
			var f := fo()
			if not inside(root): lost += 1; continue
			seen[f.get_instance_id()] = true
			if sc and sc.is_ancestor_of(f):
				await frames(1)
				var r := f.get_global_rect(); var v := sc.get_global_rect().grow(2.0)
				if r.position.y < v.position.y or r.end.y > v.end.y: hidden.append(f.name)
	var missed: Array = want.filter(func(c): return not seen.has(c.get_instance_id())).map(func(c): return c.text if c is Button and c.text != "" else str(c.name))
	check(what + ": d-pad reaches everything in view", lost == 0 and missed.is_empty() and hidden.is_empty(), "lost %d, missed %s, out of view %s" % [lost, missed, hidden])

func _focusable(root: Node) -> Array:
	return root.find_children("*", "Control", true, false).filter(func(c): return c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled))

# ---------------------------------------------------------------- the walk
func _walk() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false); await to(1)
	for l in lays:
		for large in 2:
			_set_lay(l, large); await frames(3)
			await _one(l)
	Pad.reset(); M._set_opt("sub_size", 0)
	say("%d checks right, %d wrong" % [n_ok, fails])

func _open_pause() -> bool:
	await joy(JOY_BUTTON_START); await frames(4)
	if M.state != "pause": check("Options opens the pause menu", false, M.state); return false
	return true

func _one(_l: String) -> void:
	await place(); await secs(0.2)
	if not await _open_pause(): return
	fits("pause", M.pause_root)
	await reach("pause", M.pause_root, null, _focusable(M.pause_buttons))
	var a := _acts(); await joy(JOY_BUTTON_B); check("pause: Circle leaves", M.state == "", M.state); await quiet_after("pause, left with Circle", a)
	if not await _open_pause(): return
	M.pause_buttons.get_child(0).grab_focus(); await frames(2)
	a = _acts(); await joy(JOY_BUTTON_A); check("pause: Cross on RESUME", M.state == "", M.state); await quiet_after("pause, RESUME with Cross", a)
	# settings
	if not await _open_pause(): return
	M.pause_buttons.get_child(1).grab_focus(); await joy(JOY_BUTTON_A)
	check("settings open", M.state == "settings", M.state)
	hint("settings", M.settings_keys.text, ["L1", "R1", "CIRCLE"])
	M._show_tab(M.tab_ids[0]); await frames(2)
	for i in M.tab_ids.size():
		var t: String = M.tab_cur
		check("settings: R1 gives the next tab", t == M.tab_ids[i], t)
		fits("settings " + t, M.settings_root)
		var rows: Array = _focusable(M.tab_pages[t]).filter(func(c): return not c.has_meta("skip"))
		if t == "controls": rows = rows.filter(func(c): return not M.bind_btns.values().has(c) or c == M.bind_btns.get(str(M.bind_btns.find_key(c)).get_slice(":", 0) + ":0"))      # (a row's other two slots are left / right of the first)
		(M.tab_first[t] as Control).grab_focus(); await frames(1)
		await reach("settings " + t, M.settings_root, M.settings_scroll, rows)
		if t == "controls":
			for r in Pad.rows():
				var b: Button = M.bind_btns.get(r + ":2")
				if b and Pad.code(r) != "": check("controls: %s has a picture or name" % r, Pad.btn(r) != "-", Pad.btn(r))
		await joy(JOY_BUTTON_RIGHT_SHOULDER)
	await joy(JOY_BUTTON_B); check("settings: Circle goes back", M.state == "pause", M.state)
	# moves, bots, side jobs
	M.pause_buttons.get_child(2).grab_focus(); await joy(JOY_BUTTON_A)
	check("moves open", M.state == "moves", M.state)
	hint("moves", M.moves_hint.text, ["CIRCLE"]); fits("moves", M.moves_root)
	for i in M.moves_tabs.size():
		await joy(JOY_BUTTON_DPAD_RIGHT); _drawn_rows()
		check("moves: focus kept", inside(M.moves_root))
	await joy(JOY_BUTTON_B); check("moves: Circle goes back", M.state == "pause", M.state)
	M.progress_btn.grab_focus(); await joy(JOY_BUTTON_A)
	check("progress opens", M.state == "progress", M.state)
	hint("progress", M.progress_hint.text, ["CIRCLE"]); fits("progress", M.progress_root)
	await joy(JOY_BUTTON_B); check("progress: Circle goes back", M.state == "pause", M.state)
	a = _acts(); await joy(JOY_BUTTON_START); await quiet_after("pause, left with Options", a)
	await _shop501()

## MOVES rows: the words on the left must end before the buttons on the right
func _drawn_rows() -> void:
	if M.moves_tab != "moves": return
	for m in M._move_rows():
		var w := 0.0
		for t: String in m[2]:
			if t.begins_with("@"):
				var pa: String = { swap = "weapon_wheel", stick = "" }.get(t.substr(1), M.KEY_ACTIONS.get(t.substr(1), ""))
				var k: String = Pad.btn(pa) if pa != "" else M.KEYS[t.substr(1)][1]
				check("moves '%s' names a button" % m[0], k != "-" and k != "", "%s is '%s'" % [t, k])
				w += (36.0 if k in ["A", "B", "X", "Y"] or k.begins_with("DPAD_") else maxf(34.0, M.font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18.0)) + 10.0
			else: w += M.body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10.0
		var used: float = M.body.get_multiline_string_size(m[3], HORIZONTAL_ALIGNMENT_LEFT, 640, 17).x
		check("moves '%s': words end before its buttons" % m[0], 80.0 + used + 8.0 <= 1062.0 - 20.0 - w, "words to %.0f, buttons from %.0f" % [80.0 + used, 1042.0 - w])

func _shop501() -> void:
	var g = _g(); Game.data["nuts"] = 0
	var a := _acts()
	g._open(0); await real(450)
	check("shop: a row has the focus", inside(g.panel))
	g._buy_frame = -1; var foc: Array = []
	for d in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]: await joy(d); foc.append(fo())
	check("shop: the d-pad only moves", g.open_i >= 0 and g._buy_frame <= 0 and foc[0] != foc[1], "open %s, tried to buy %s, rows %s" % [g.open_i >= 0, g._buy_frame > 0, foc])
	if g.open_i < 0: g._open(0); await real(450)
	g._buy_frame = -1; await joy(JOY_BUTTON_A)
	check("shop: Cross buys", g.open_i >= 0 and g._buy_frame > 0, "open %s, tried %s" % [g.open_i >= 0, g._buy_frame > 0])
	if g.open_i < 0: g._open(0); await real(450)
	check("shop: the line under the rows", not g.info_text.contains("SPACE") and not g.info_text.contains("{"), g.info_text)
	await joy(JOY_BUTTON_B); await frames(3); check("shop: Circle leaves", g.open_i < 0); await quiet_after("shop, left with Circle", a)
	if g.open_i >= 0: g._close(); await real(300)
	g._open(0); await real(450)
	for r in g.rows: if r.id == "bench": r.button.grab_focus()
	await frames(2); await joy(JOY_BUTTON_A); await real(250)
	check("bench opens with Cross", g.bench.visible)
	if g.bench.visible: await _bench501(g)
	a = _acts(); if g.open_i >= 0: await joy(JOY_BUTTON_B); await frames(3)
	await quiet_after("shop after the bench", a)
	if g.open_i >= 0: g._close(); await real(300)

## the d-pad on the bench, with money and a path to lose: steps, and nothing bought, re-tooled or left
func _bench501(g) -> void:
	var b = g.bench; var was = Game.data.get("mods", {}).duplicate()
	Game.data["nibs"] = 50; var mods0: Dictionary = Game.data.get("mods", {}).duplicate()
	var at := [[b.row, b.col]]; var shut := false; var armed := false; var taken := 0; var seen_nibs: int = b.Tune.nibs()
	for d in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN]:
		if not b.visible: shut = true; break
		b.info = ""; await joy(d); at.append([b.row, b.col])
		armed = armed or String(b.info) != ""; taken += int(b.Tune.nibs() != seen_nibs); seen_nibs = b.Tune.nibs()
	check("bench: the d-pad steps and does nothing else", not shut and not armed and taken == 0 and Game.data.get("mods", {}) == mods0 and at.any(func(x): return x[0] != at[0][0]) and at.any(func(x): return x[1] != at[0][1]), "left %s, said something %s, paid %d times, cells %s" % [shut, armed, taken, at])
	if b.visible:
		var tr: String = P496.tool_row(); b.info = ""
		await _press_code(Pad.code(tr))
		check("bench: %s re-tools, as it says" % Pad.text(tr), b.visible and String(b.info) != "", "still open %s, said '%s'" % [b.visible, b.info])
	if b.visible: await joy(JOY_BUTTON_B); await real(150); check("bench: Circle goes back", not b.visible)
	Game.data["mods"] = was

func _press_code(c: String) -> void:
	if c.begins_with("a:"): axis(int(c.substr(2)), 1.0); await frames(3); axis(int(c.substr(2)), 0.0); await frames(3)
	elif c != "": await joy(int(c.substr(2)))

# ---------------------------------------------------------------- cards at LARGE with the longest button names
func _words() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false)
	Teach.inst.set_process(false); if Game.hud.h93: Game.hud.h93.set_process(false)
	await to(1); var f: Font = Game.hud.body
	for l in lays:
		for large in 2:
			_set_lay(l, large); await frames(4)
			for a in _asks():
				_show(a, false); await frames(2)
				var s := _reads(a)
				check("%s names no key, no code" % a[0], s != "" and not s.contains("DPAD_") and not s.contains("{") and not s.contains("%s") and not s.contains("- "), s)
				if a[1] in ["obj", "ban"]:
					var wrap := 540.0 if a[1] == "obj" else 900.0; var fs := 18 if a[1] == "obj" else preload("res://scripts/level/a11y497/a11y497.gd").fs(22, 28)
					check("%s fits" % a[0], P496.height(f, s, fs, wrap) <= f.get_height(fs) * (2.0 if a[1] == "obj" else 1.0) + 1.0, "'%s' %.0f px wide" % [s, P496.width(f, s, fs)])
				else:
					for c in Game.hud.toast_box.get_children():
						var d: Dictionary = c.get_meta("d"); var need: float = 54.0 + P496.height(f, d.sub, 17, P496.even(f, d.sub, 326.0, 17))
						check("%s fits its card" % a[0], need <= c.custom_minimum_size.y + 0.5, "'%s' needs %.0f of %.0f" % [d.sub, need, c.custom_minimum_size.y])
	_clear(); Pad.reset(); M._set_opt("sub_size", 0)
	say("%d checks right, %d wrong" % [n_ok, fails])
