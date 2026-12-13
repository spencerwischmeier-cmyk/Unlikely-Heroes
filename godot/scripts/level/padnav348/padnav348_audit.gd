extends Node
## padnav348: menu audit, pad only and then keyboard only (no mouse). `--padnav348-audit=<dir>/<tag>`
## (with --title --save=padnav348 --pad-style=ps --no-capture --no-bots --no-audio-guard; optional
## `--padnav348-dev=pad|keys` for one device, `--padnav348-quick` skips the per-tab graph).
##
## For every screen it opens with real presses only (Input.parse_input_event: d-pad / stick / Cross / Circle /
## Options / L1 R1 for the pad; arrows / Enter / Space / Esc / Q E for keys), it:
##  - checks where focus starts and that it is visible (in the window, not scrolled out of its list, not faded);
##  - builds the real focus graph: every focusable control in the screen gets focus (measurement only), then each of
##    up / down / left / right is pressed once and the result recorded (moved to, stayed, changed a value, lost);
##  - reports items that can't be reached from where focus starts, presses that lose focus or send it somewhere
##    hidden, list ends that don't wrap, sliders that don't move, back presses that do nothing or close too much,
##    hint text / keycaps for the wrong device, and presses that reach the game after a menu closes (any game action
##    pressed, or Vesk jumping / dashing / swinging / moving in the first ticks after the close).
## Lines: <dir>/<tag>.issues.tsv (dev, screen, kind, item, detail), <dir>/<tag>.log (everything). The node moves to
## the scene root so it lives through QUIT TO TITLE. Restores settings.cfg at the end. Then quits.

const PCS := preload("res://scripts/pc_settings.gd")
const Pad := preload("res://scripts/pad.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
const DIRS := ["up", "down", "left", "right"]
const GAME_ACTS := ["jump", "dash", "melee", "fire", "hook", "interact", "dodger_ping", "weapon_wheel", "aim", "pause"]

var M: Node
var G: Node
var out := ""
var dev := "pad"
var devs: Array = ["pad", "keys"]
var quick := false
var log_f: FileAccess
var issues: Array = []          # [dev, screen, kind, item, detail]
var cfg_backup := ""
var started := false
var watch := {}                 # leak watch: { t0, ticks, acts{}, p0, jumps0, ... }
var counts := {}                # screen -> { items, edges }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000
	if started: return
	started = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--padnav348-audit="): out = a.substr(18)
		if a.begins_with("--padnav348-dev="): devs = [a.substr(16)]
	quick = OS.get_cmdline_user_args().has("--padnav348-quick")
	if out == "": out = "user://padnav348/audit"
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	log_f = FileAccess.open(out + ".log", FileAccess.WRITE)
	if FileAccess.file_exists("user://settings.cfg"): cfg_backup = FileAccess.get_file_as_string("user://settings.cfg")
	(func(): reparent(get_tree().root); _run()).call_deferred()

func L(s: String) -> void:
	print("[p348] " + s)
	if log_f: log_f.store_line(s); log_f.flush()

func issue(screen: String, kind: String, item: String, detail := "") -> void:
	issues.append([dev, screen, kind, item, detail])
	L("ISSUE %s %s %s %s  %s" % [dev, screen, kind, item, detail])

# ------------------------------------------------------------------ waiting
func frames(n := 2) -> bool:
	for i in n:
		if not await F265.frame(self): return false
	return true

func secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		if not await F265.frame(self): return

func ms_hold(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	while Time.get_ticks_msec() - t0 < ms or n < 2:
		n += 1
		if not await F265.frame(self): return

# ------------------------------------------------------------------ presses (about a human tap: 90 ms down)
func _send(e: InputEvent, hold_ms := 90) -> void:
	Input.parse_input_event(e)
	await ms_hold(hold_ms)
	var r := e.duplicate()
	if r is InputEventJoypadMotion: (r as InputEventJoypadMotion).axis_value = 0.0
	else: r.pressed = false
	if r is InputEventJoypadButton: (r as InputEventJoypadButton).pressure = 0.0
	Input.parse_input_event(r)
	await frames(2)

func joy(b: JoyButton, hold_ms := 90) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = true; e.device = 0; e.pressure = 1.0
	await _send(e, hold_ms)

func stick(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.axis = axis; e.axis_value = v; e.device = 0
	await _send(e, 120)

func key(k: Key, hold_ms := 90) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	await _send(e, hold_ms)

func dir(d: String) -> void:
	if dev == "pad": await joy({ up = JOY_BUTTON_DPAD_UP, down = JOY_BUTTON_DPAD_DOWN, left = JOY_BUTTON_DPAD_LEFT, right = JOY_BUTTON_DPAD_RIGHT }[d])
	else: await key({ up = KEY_UP, down = KEY_DOWN, left = KEY_LEFT, right = KEY_RIGHT }[d])

func accept() -> void:
	if dev == "pad": await joy(JOY_BUTTON_A)
	else: await key(KEY_ENTER)

func back() -> void:
	if dev == "pad": await joy(JOY_BUTTON_B)
	else: await key(KEY_ESCAPE)

func menu_btn() -> void:
	if dev == "pad": await joy(JOY_BUTTON_START)
	else: await key(KEY_ESCAPE)

func tab_next(d := 1) -> void:
	if dev == "pad": await joy(JOY_BUTTON_RIGHT_SHOULDER if d > 0 else JOY_BUTTON_LEFT_SHOULDER)
	else: await key(KEY_E if d > 0 else KEY_Q)

# ------------------------------------------------------------------ focus helpers
func fo() -> Control:
	return get_viewport().gui_get_focus_owner()

func nm(c: Control) -> String:
	if c == null or not is_instance_valid(c): return "<none>"
	if M:
		for k in M.setting_rows: if M.setting_rows[k].ctl == c: return "row:" + str(k)
		for k in M.bind_btns: if M.bind_btns[k] == c: return "bind:" + str(k)
	if G and "rows" in G:
		for i in G.rows.size(): if G.rows[i].get("button") == c: return "shop_row:%d" % i
	if c is Button and (c as Button).text != "": return "'%s'" % (c as Button).text
	return "%s/%s" % [c.get_parent().name if c.get_parent() else "", c.name]

func focusables(root: Control) -> Array:
	var r: Array = []
	for c in root.find_children("*", "Control", true, false):
		var cc := c as Control
		if cc.focus_mode == Control.FOCUS_ALL and cc.is_visible_in_tree() and not (cc is BaseButton and (cc as BaseButton).disabled): r.append(cc)
	return r

## "" when `c` is a fine, visible focus inside `root`; else why not
func seen(c: Control, root: Control) -> String:
	if c == null or not is_instance_valid(c): return "none"
	if not c.is_visible_in_tree(): return "hidden"
	if root and not root.is_ancestor_of(c): return "outside(%s)" % nm(c)
	var a := 1.0
	var p: Node = c
	while p is CanvasItem:
		a *= (p as CanvasItem).modulate.a * (p as CanvasItem).self_modulate.a
		p = p.get_parent()
	if a < 0.5: return "faded %.2f" % a
	var rect := _grect(c)
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(2.0)
	if not vr.encloses(rect): return "offscreen %s" % [rect]
	p = c.get_parent()
	while p is Control:
		if p is ScrollContainer:
			var sr := _grect(p as Control).grow(4.0)
			if not sr.encloses(rect): return "scrolled out (%.0f px)" % maxf(sr.position.y - rect.position.y, rect.end.y - sr.end.y)
		p = p.get_parent()
	return ""

func _grect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, xf.basis_xform(c.size))

func value_of(c: Control):
	if c is Range: return (c as Range).value
	if M:
		for k in M.setting_rows:
			if M.setting_rows[k].ctl == c: return M.settings.get(k)
	return null

func key_of(c: Control) -> String:
	if M:
		for k in M.setting_rows: if M.setting_rows[k].ctl == c: return str(k)
	return ""

# ------------------------------------------------------------------ the graph of one screen
## presses every direction on every focusable control of `root`; returns { items, edges: {ctl: {dir: [to, what]}} }
func graph(screen: String, root: Control) -> Dictionary:
	var items := focusables(root)
	var edges := {}
	for c in items:
		var row := {}
		for d in DIRS:
			if not is_instance_valid(c) or not c.is_visible_in_tree(): break
			c.grab_focus()
			if not await frames(2): return { items = items, edges = edges }
			var v0 = value_of(c)
			var k := key_of(c)
			await dir(d)
			await frames(2)
			var to := fo()
			var v1 = value_of(c)
			var why := seen(to, root)
			var what := "moved"
			if v0 != v1: what = "value"
			elif to == c: what = "stay"
			if why != "" and what != "value": what = "lost:" + why
			row[d] = [to, what]
			if v0 != v1 and k != "" and M:     # put the value back (measurement only)
				M._set_opt(k, v0); M._sync_rows()
		edges[c] = row
	return { items = items, edges = edges }

func reach(start: Control, g: Dictionary) -> Array:
	var seen_: Array = [start]
	var q: Array = [start]
	while not q.is_empty():
		var c = q.pop_front()
		if not g.edges.has(c): continue
		for d in DIRS:
			var e = g.edges[c].get(d)
			if e == null: continue
			var to = e[0]
			if str(e[1]) == "moved" and to != null and is_instance_valid(to) and not seen_.has(to): seen_.append(to); q.append(to)
	return seen_

## path of presses from `a` to `b` in the graph (BFS); [] when none
func path(a: Control, b: Control, g: Dictionary) -> Array:
	var prev := { a: null }
	var q: Array = [a]
	while not q.is_empty():
		var c = q.pop_front()
		if c == b: break
		if not g.edges.has(c): continue
		for d in DIRS:
			var e = g.edges[c].get(d)
			if e == null or str(e[1]) != "moved": continue
			var to = e[0]
			if to != null and not prev.has(to): prev[to] = [c, d]; q.append(to)
	if not prev.has(b): return []
	var p: Array = []
	var c = b
	while prev[c] != null:
		p.push_front(prev[c][1]); c = prev[c][0]
	return p

## move focus to `b` with presses only (the graph's path); false when no path
func go(b: Control, g: Dictionary) -> bool:
	# re-planned after every press: some edges depend on where the list is scrolled (BACK's up)
	for i in 80:
		if fo() == b: return true
		var p := path(fo(), b, g) if fo() and g.edges.has(fo()) else []
		if p.is_empty(): L("go: no path %s -> %s" % [nm(fo()), nm(b)]); return false
		await dir(p[0])
	return fo() == b

## the whole check of one open screen; `start_want` = the control focus should start on (null = any)
func audit(screen: String, root: Control, start_want: Control, list_wrap := true) -> Dictionary:
	await secs(0.45)     # pages fade in
	var start := fo()
	var why := seen(start, root)
	if why != "": issue(screen, "START_HIDDEN", nm(start), why)
	elif start_want and start != start_want: issue(screen, "START_WRONG", nm(start), "want %s" % nm(start_want))
	L("%s: opens on %s" % [screen, nm(start)])
	var g := await graph(screen, root)
	if start == null or not g.edges.has(start):
		start = start_want if start_want else (g.items[0] if not g.items.is_empty() else null)
	var r := reach(start, g) if start else []
	var lost := 0
	for c in g.items:
		if not r.has(c): issue(screen, "UNREACHABLE", nm(c), "from %s" % nm(start))
		for d in DIRS:
			var e = g.edges.get(c, {}).get(d)
			if e == null: continue
			if str(e[1]).begins_with("lost:"):
				lost += 1; issue(screen, "FOCUS_LOST", nm(c), "%s -> %s" % [d, str(e[1]).substr(5)])
	# sliders move both ways (one way at an end)
	for c in g.items:
		if c is Range:
			var l = g.edges[c].get("left"); var rr = g.edges[c].get("right")
			if not ((l and str(l[1]) == "value") or (rr and str(rr[1]) == "value")): issue(screen, "SLIDER_STUCK", nm(c), "left %s right %s" % [l[1] if l else "-", rr[1] if rr else "-"])
	# list ends: the top-most / bottom-most items should wrap (up from the top, down from the bottom)
	if list_wrap and g.items.size() > 1:
		var ys: Array = g.items.duplicate()
		ys.sort_custom(func(a, b): return _grect(a).position.y < _grect(b).position.y)
		var top: Control = ys[0]; var bot: Control = ys[-1]
		var eu = g.edges[top].get("up"); var ed = g.edges[bot].get("down")
		if eu and str(eu[1]) == "stay": issue(screen, "NO_WRAP", nm(top), "up at the top stays")
		if ed and str(ed[1]) == "stay": issue(screen, "NO_WRAP", nm(bot), "down at the bottom stays")
	var edge_n := 0
	for c in g.edges: edge_n += g.edges[c].size()
	counts["%s %s" % [dev, screen]] = { items = g.items.size(), reached = r.size(), edges = edge_n }
	L("%s: %d items, %d reached from start, %d presses, %d lost" % [screen, g.items.size(), r.size(), edge_n, lost])
	for c in g.items:
		var s := "  %s:" % nm(c)
		for d in DIRS:
			var e = g.edges.get(c, {}).get(d)
			if e: s += "  %s=%s" % [d, nm(e[0]) if str(e[1]) == "moved" else str(e[1])]
		L(s)
	if start and is_instance_valid(start): start.grab_focus(); await frames(2)
	return g

# ------------------------------------------------------------------ leak watch (game ticks after a menu closes)
func _physics_process(_dt: float) -> void:
	if watch.is_empty() or get_tree().paused: return
	watch.ticks += 1
	for a in GAME_ACTS:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a): watch.acts[a] = true
	var p: Node = Game.player
	if p:
		if "dash_t" in p and float(p.dash_t) > 0.0: watch.acts["(dash_t)"] = true
		if "melee_t" in p and float(p.melee_t) > 0.0 and float(watch.melee0) <= 0.0: watch.acts["(melee_t)"] = true
		if "velocity" in p and float(p.velocity.y) > 3.0: watch.acts["(rising %.1f)" % float(p.velocity.y)] = true

func leak_start() -> void:
	var p: Node = Game.player
	watch = { ticks = 0, acts = {}, p0 = (p as Node3D).global_position if p else Vector3.ZERO, melee0 = float(p.melee_t) if p and "melee_t" in p else 0.0,
		fired0 = _fired() }

func _fired() -> int:
	var n := 0
	if Game.combat and "fired" in Game.combat:
		var f = Game.combat.fired
		if f is Dictionary: for k in f: n += int(f[k])
		elif f is int: n = f
	return n

## after a close: wait for the game to run 14 ticks, then judge
func leak_end(screen: String, how: String) -> void:
	var t0 := Time.get_ticks_msec()
	while watch.ticks < 14 and Time.get_ticks_msec() - t0 < 4000:
		if not await frames(1): return
	var p: Node = Game.player
	var moved := 0.0
	if p: moved = Vector2((p as Node3D).global_position.x - watch.p0.x, (p as Node3D).global_position.z - watch.p0.z).length()
	var acts: Array = watch.acts.keys()
	if _fired() > int(watch.fired0): acts.append("(shot fired)")
	if moved > 0.35: acts.append("(moved %.2f m)" % moved)
	if get_tree().paused and watch.ticks < 14: acts.append("(game still paused after 4 s)")
	if not acts.is_empty(): issue(screen, "LEAK", how, ", ".join(acts))
	else: L("%s: %s -> no press reached the game (%d ticks)" % [screen, how, watch.ticks])
	watch = {}

# ------------------------------------------------------------------ the run
func _menus() -> void:
	M = get_tree().root.find_child("Menus", true, false)
	G = get_tree().root.find_child("Gizmart", true, false)

func _wait_title() -> bool:
	for i in 3000:
		_menus()
		if M and M.state == "title" and M.title_root.modulate.a > 0.9: return true
		await frames(1)
	return false

func _run() -> void:
	if not await _wait_title(): L("no title"); _finish(); return
	await secs(0.5)
	var ui: Array = []
	for a in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel", "pause"]:
		ui.append("%s=[%s]" % [a, ", ".join(InputMap.action_get_events(a).map(func(e): return e.as_text()))])
	L("input map: " + "  ".join(ui))
	L("window %s  ps %s" % [get_viewport().get_visible_rect().size, Pad.ps()])
	for d in devs:
		dev = d
		L("================ %s only ================" % dev)
		await _title_pass()
		if not await _start_play(): L("play never started"); break
		await _pause_pass()
		await _settings_pass()
		await _rebind_pass()
		await _moves_pass()
		await _progress_pass()
		await _glyph_pass()
		await _gizmart_pass()
		await _quit_pass()
	_finish()

func _finish() -> void:
	var f := FileAccess.open(out + ".issues.tsv", FileAccess.WRITE)
	f.store_line("dev\tscreen\tkind\titem\tdetail")
	for r in issues: f.store_line("\t".join(r.map(func(x): return str(x))))
	f.close()
	var by := {}
	for r in issues: by["%s %s" % [r[0], r[1]]] = int(by.get("%s %s" % [r[0], r[1]], 0)) + 1
	for k in counts: L("SCREEN %s  items %d  reached %d  presses %d  issues %d" % [k, counts[k].items, counts[k].reached, counts[k].edges, int(by.get(k, 0))])
	for k in by: if not counts.has(k): L("SCREEN %s  issues %d" % [k, by[k]])
	L("TOTAL issues %d" % issues.size())
	if cfg_backup != "":
		var c := FileAccess.open("user://settings.cfg", FileAccess.WRITE); c.store_string(cfg_backup); c.close()
	get_tree().quit()

# ---- title
func _title_pass() -> void:
	if M.state != "title" and not await _wait_title(): return
	await dir("down"); await dir("up")     # the device in hand
	var want: Control = M.continue_btn if not M.continue_btn.disabled else M.title_buttons.get_child(1)
	var g := await audit("title", M.title_root, want)
	_glyph_check("title", M.title_hint.text)
	await _alt_moves("title", want)
	# back on the title does nothing harmful
	await back()
	if M.state != "title": issue("title", "BACK_TOO_MUCH", "back", "state %s" % M.state)
	# NEW GAME over a save asks first; back should call that off
	if FileAccess.file_exists(Game.SAVE_PATH):
		M.title_buttons.get_child(1).grab_focus(); await frames(2)
		await accept()
		if M.new_armed > 0.0:
			L("title: NEW GAME over a save asks first (%s)" % M.new_btn.text)
			_glyph_check("title armed", M.title_info.text)
			await back()
			if M.new_armed > 0.0: issue("title confirm", "BACK_NOTHING", "NEW GAME armed", "back leaves START OVER? up (%.1f s left)" % M.new_armed)
			M._disarm_new()
		elif M.state == "title": issue("title confirm", "INFO", "NEW GAME", "no confirm over a save")
	# settings from the title and back
	var sb: Control = M.title_buttons.get_child(2)
	want.grab_focus(); await frames(2)
	if not await go(sb, g): issue("title", "NO_PATH", nm(sb)); sb.grab_focus()
	await accept()
	if M.state != "settings": issue("title", "ACCEPT_NOTHING", nm(sb), "state %s" % M.state); return
	await secs(0.45)
	var why := seen(fo(), M.settings_root)
	if why != "": issue("title>settings", "START_HIDDEN", nm(fo()), why)
	await back()
	if M.state != "title": issue("title>settings", "BACK_WRONG", "back", "state %s" % M.state)
	elif fo() != sb: issue("title>settings", "BACK_FOCUS", nm(fo()), "want %s" % nm(sb))
	if dev == "pad":

		await joy(JOY_BUTTON_START)
		if M.state != "title": issue("title", "BACK_TOO_MUCH", "Options", "state %s" % M.state)

## the other ways to move: W / S on keys (the title hint names them), the left stick on the pad
func _alt_moves(screen: String, top: Control) -> void:
	top.grab_focus(); await frames(2)
	if dev == "pad": await stick(JOY_AXIS_LEFT_Y, 1.0)
	else: await key(KEY_S)
	var down := fo()
	if down == top: issue(screen, "MOVE_NOTHING", "stick down" if dev == "pad" else "S", "focus stays on %s" % nm(top))
	if dev == "pad": await stick(JOY_AXIS_LEFT_Y, -1.0)
	else: await key(KEY_W)
	if down != top and fo() != top: issue(screen, "MOVE_NOTHING", "stick up" if dev == "pad" else "W", "focus on %s" % nm(fo()))
	top.grab_focus(); await frames(2)

# ---- into the game
func _start_play() -> bool:
	if M.state == "title":
		var g := { edges = {} }
		var nb: Control = M.title_buttons.get_child(0) if not M.continue_btn.disabled else M.title_buttons.get_child(1)
		nb.grab_focus(); await frames(2)
		await accept()
		if M.state == "title": await accept()
	for i in 2400:
		var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if M._can_pause() and (cs == null or str(cs.playing) == "") and not get_tree().paused: break
		if cs and str(cs.playing) != "" and cs.has_method("_skip") and not cs.get("skipping") and float(cs.get("ct")) > 1.0: cs._skip()
		await secs(0.1)
	await secs(1.0)
	return M._can_pause()

## Vesk stands still on open ground for the leak checks
func _settle() -> void:
	if Game.player and "velocity" in Game.player: Game.player.velocity = Vector3.ZERO
	await secs(0.4)

# ---- pause
func _pause_pass() -> void:
	await _settle()
	await menu_btn()
	if M.state != "pause": issue("pause", "OPEN_NOTHING", "menu button", "state %s" % M.state); return
	var g := await audit("pause", M.pause_root, M.pause_buttons.get_child(0))
	_glyph_check("pause", "", M.ui_dev)
	await _alt_moves("pause", M.pause_buttons.get_child(0))
	# the ways out, each checked for a press reaching the game
	var ways := [["accept on RESUME", "accept"], ["back", "back"], ["menu button", "menu"]]
	if dev == "keys": ways.append(["Space on RESUME", "space"])
	else: ways.append(["touchpad", "touchpad"])
	for w in ways:
		if M.state != "pause":
			await _settle(); await menu_btn()
		if M.state != "pause": issue("pause", "OPEN_NOTHING", "menu button"); continue
		M.pause_buttons.get_child(0).grab_focus(); await frames(2)
		leak_start()
		match w[1]:
			"accept": await accept()
			"back": await back()
			"menu": await menu_btn()
			"space": await key(KEY_SPACE)
			"touchpad": await joy(JOY_BUTTON_TOUCHPAD)
		if M.state != "": issue("pause", "BACK_NOTHING", w[0], "state %s" % M.state); watch = {}; continue
		await leak_end("pause close", w[0])
	await _settle()

# ---- settings (from pause): every tab
func _settings_pass() -> void:
	await menu_btn()
	if M.state != "pause": issue("settings", "OPEN_NOTHING", "pause"); return
	var pg := { edges = {} }
	var sb: Control = M.pause_buttons.get_child(1)
	await dir("down")
	if fo() != sb: issue("pause", "MOVE_WRONG", nm(fo()), "down from RESUME, want SETTINGS")
	sb.grab_focus(); await frames(2)
	await accept()
	if M.state != "settings": issue("pause>settings", "ACCEPT_NOTHING", nm(sb), "state %s" % M.state); return
	await frames(3)
	_glyph_check("settings", M.settings_keys.text if M.settings_keys else "")
	var tabs: Array = M.tab_ids.duplicate()
	if tabs.is_empty(): tabs = [""]
	var start_tab: String = M.tab_cur
	var seen_tabs := [M.tab_cur]
	for i in tabs.size():
		var t: String = M.tab_cur
		var want: Control = M.tab_first.get(t) if t != "" else M.setting_rows.difficulty.ctl
		if quick:
			var why := seen(fo(), M.settings_root)
			if why != "": issue("settings " + t, "START_HIDDEN", nm(fo()), why)
		else:
			var g := await audit("settings " + t, M.settings_root, want)
			M.set_meta("p348_g_" + t, g)
		if tabs.size() > 1:
			await tab_next(1)
			if not seen_tabs.has(M.tab_cur): seen_tabs.append(M.tab_cur)
	if seen_tabs.size() < tabs.size(): issue("settings", "UNREACHABLE", "tabs", "reached %s of %s" % [seen_tabs, tabs])
	if tabs.size() > 1:
		await tab_next(-1)
		var why := seen(fo(), M.settings_root)
		if why != "": issue("settings", "FOCUS_LOST", "tab back", why)
	# back from settings: one step (to pause, on SETTINGS)
	await back()
	if M.state != "pause": issue("settings", "BACK_WRONG", "back", "state %s" % M.state)
	elif fo() != sb: issue("settings", "BACK_FOCUS", nm(fo()), "want SETTINGS")
	if dev == "pad" and M.state == "pause":
		sb.grab_focus(); await frames(2); await accept()
		await joy(JOY_BUTTON_START)
		if M.state != "pause": issue("settings", "BACK_TOO_MUCH", "Options", "state %s" % M.state)
	if M.state == "pause":
		leak_start(); await back()
		if M.state == "": await leak_end("pause close", "back after settings")
		else: watch = {}

# ---- rebinding with only this device
func _rebind_pass() -> void:
	if M.tab_ids.is_empty() or not M.tab_ids.has("controls"): return
	await _settle(); await menu_btn()
	M.pause_buttons.get_child(1).grab_focus(); await frames(2); await accept()
	if M.state != "settings": return
	for i in M.tab_ids.size():
		if M.tab_cur == "controls": break
		await tab_next(1)
	var g = M.get_meta("p348_g_controls", null)
	if g == null: g = await graph("settings controls", M.settings_root)
	(M.tab_first["controls"] as Control).grab_focus(); await frames(2)
	var slot := "jump:2" if dev == "pad" else "jump:0"
	var b: Control = M.bind_btns.get(slot)
	if b == null: issue("rebind", "INFO", slot, "no slot"); return
	if not await go(b, g): issue("rebind", "NO_PATH", nm(b)); b.grab_focus(); await frames(2)
	await frames(3)
	var why := seen(b, M.settings_root)
	if why != "": issue("rebind", "START_HIDDEN", nm(b), why)
	await accept()
	if M.listening.is_empty(): issue("rebind", "ACCEPT_NOTHING", nm(b)); return
	await secs(0.3)
	if dev == "pad": await joy(JOY_BUTTON_Y)
	else: await key(KEY_K)
	if not M.listening.is_empty(): issue("rebind", "LISTEN_STUCK", nm(b), "after the new button")
	var ok: bool = (Pad.code("jump") == "b:%d" % JOY_BUTTON_Y) if dev == "pad" else (PCS.slots("jump")[0] == "k:%d" % KEY_K)
	if not ok: issue("rebind", "BIND_FAILED", nm(b), Pad.code("jump") if dev == "pad" else str(PCS.slots("jump")))
	if fo() != b: issue("rebind", "FOCUS_AFTER", nm(fo()), "want %s" % nm(b))
	# cancel a listen with this device's back
	await accept(); await secs(0.3)
	if dev == "pad": await joy(JOY_BUTTON_START)
	else: await key(KEY_ESCAPE)
	if not M.listening.is_empty(): issue("rebind", "CANCEL_NOTHING", nm(b), "menu button while listening")
	if M.state != "settings": issue("rebind", "BACK_TOO_MUCH", "cancel listen", "state %s" % M.state)
	# the other device's slot with this device only: can it get out?
	var other: Control = M.bind_btns.get("jump:0" if dev == "pad" else "jump:2")
	if other and M.state == "settings":
		other.grab_focus(); await frames(2); await accept(); await secs(0.3)
		if not M.listening.is_empty():
			await back()
			if not M.listening.is_empty(): issue("rebind", "LISTEN_STUCK", nm(other), "back can't cancel a listen for the other device")
			M.listening = {}
	# RESET TAB with presses only
	var rb: Control = M.reset_btn
	if rb and M.state == "settings":
		b.grab_focus(); await frames(2)
		if not await go(rb, g): issue("rebind", "NO_PATH", "RESET TAB", "from %s" % nm(b)); rb.grab_focus(); await frames(2)
		await accept()
		var reset: bool = (Pad.code("jump") == "b:%d" % JOY_BUTTON_A) and PCS.slots("jump")[0] == "k:%d" % KEY_SPACE
		if not reset: issue("rebind", "RESET_FAILED", "RESET TAB", "%s %s" % [Pad.code("jump"), PCS.slots("jump")])
	Pad.reset(); PCS.reset_keys(); M._sync_binds()
	await back()
	if M.state == "pause":
		leak_start(); await back()
		if M.state == "": await leak_end("pause close", "back after rebind")
		else: watch = {}
	elif M.state == "settings": await back(); await back()

# ---- moves / bots / jobs
func _moves_pass() -> void:
	await _settle(); await menu_btn()
	if M.state != "pause": return
	var mb: Control = M.pause_buttons.get_child(2)
	mb.grab_focus(); await frames(2); await accept()
	if M.state != "moves": issue("moves", "ACCEPT_NOTHING", nm(mb), M.state); return
	await secs(0.45)
	var why := seen(fo(), M.moves_root)
	if why != "": issue("moves", "START_HIDDEN", nm(fo()), why)
	_glyph_check("moves", M.moves_hint.text)
	var tabs := []
	for i in M.moves_tabs.size():
		tabs.append(M.moves_tab)
		var s0: int = M.moves_scroll.scroll_vertical
		await dir("down"); await frames(2)
		var max_s: float = M.moves_scroll.get_v_scroll_bar().max_value - M.moves_scroll.size.y
		if max_s > 8.0 and M.moves_scroll.scroll_vertical == s0: issue("moves " + M.moves_tab, "SCROLL_STUCK", "down", "%d" % s0)
		why = seen(fo(), M.moves_root)
		if why != "": issue("moves " + M.moves_tab, "FOCUS_LOST", "down", why)
		await dir("right")
	if not tabs.has("jobs") and M.moves_tabs.size() > 2: issue("moves", "UNREACHABLE", "jobs", str(tabs))
	# back
	await back()
	if M.state != "pause": issue("moves", "BACK_WRONG", "back", M.state)
	elif fo() != mb: issue("moves", "BACK_FOCUS", nm(fo()), "want %s" % nm(mb))
	if dev == "pad" and M.state == "pause":
		mb.grab_focus(); await frames(2); await accept(); await joy(JOY_BUTTON_START)
		if M.state != "pause": issue("moves", "BACK_TOO_MUCH", "Options", M.state)
	if M.state == "pause": await back()

func _progress_pass() -> void:
	if M.progress_btn == null: return
	await _settle(); await menu_btn()
	if M.state != "pause": return
	var pb: Control = M.progress_btn
	pb.grab_focus(); await frames(2); await accept()
	if M.state != "progress": issue("progress", "ACCEPT_NOTHING", nm(pb), M.state); return
	await secs(0.45)
	var why := seen(fo(), M.progress_root)
	if why != "": issue("progress", "START_HIDDEN", nm(fo()), why)
	_glyph_check("progress", M.progress_hint.text)
	var s0: int = M.progress_scroll.scroll_vertical
	await dir("down"); await frames(2)
	var max_s: float = M.progress_scroll.get_v_scroll_bar().max_value - M.progress_scroll.size.y
	if max_s > 8.0 and M.progress_scroll.scroll_vertical == s0: issue("progress", "SCROLL_STUCK", "down")
	why = seen(fo(), M.progress_root)
	if why != "": issue("progress", "FOCUS_LOST", "down", why)
	await back()
	if M.state != "pause": issue("progress", "BACK_WRONG", "back", M.state)
	elif fo() != pb: issue("progress", "BACK_FOCUS", nm(fo()), "want LEVEL PROGRESS")
	if dev == "pad" and M.state == "pause":
		pb.grab_focus(); await frames(2); await accept(); await joy(JOY_BUTTON_START)
		if M.state != "pause": issue("progress", "BACK_TOO_MUCH", "Options", M.state)
	if M.state == "pause": await back()

# ---- device words in hints
const KEY_WORDS := ["Esc", "Enter", "Q / E", "W S", "Arrows", "mouse", "Space"]
const PAD_WORDS := ["D-pad", "stick", "CROSS", "CIRCLE", "OPTIONS", "L1", "R1", "LB", "RB", "{"]
func _glyph_check(screen: String, text: String, ui_dev := -1) -> void:
	if ui_dev >= 0:
		if ui_dev != (1 if dev == "pad" else 0): issue(screen, "GLYPH", "keycaps", "ui_dev %d" % ui_dev)
		return
	var bad := []
	for w in (KEY_WORDS if dev == "pad" else PAD_WORDS):
		if text.contains(w): bad.append(w)
	if dev == "pad" and Pad.ps() and (text.contains(" A ") or text.contains("LB") or text.contains("RB")): bad.append("xbox names")
	if text.contains("{"): bad.append("unfilled token")
	if not bad.is_empty(): issue(screen, "GLYPH", str(bad), text.replace("\n", " | "))
	else: L("%s hint ok: %s" % [screen, text.replace("\n", " | ")])

## in-game cards that name a button: LOST? (Dodger Ping), teach hints (_btn), the pause keycaps
func _glyph_pass() -> void:
	await _settle()
	if dev == "pad": await stick(JOY_AXIS_RIGHT_X, 0.6)
	else: await key(KEY_SHIFT)
	await frames(3)
	var dp: Node = get_tree().root.find_child("DodgerPing", true, false)
	if dp and dp.has_method("key_name"):
		var k: String = dp.key_name()
		var want := Pad.btn("dodger_ping") if dev == "pad" else PCS.label("dodger_ping", "R")
		if k != want: issue("LOST? card", "GLYPH", k, "want %s" % want)
		else: L("LOST? card names %s" % k)
	if Game.player and Game.player.has_method("_btn"):
		var j: String = Game.player._btn("jump")
		var want: String = Pad.text("jump") if dev == "pad" else preload("res://scripts/level/truth302/truth302.gd").key("jump", "Space")
		if j != want: issue("move hints", "GLYPH", j, "want %s" % want)
		else: L("move hints name %s" % j)
	# pause keycaps follow a device switch while it is open
	await menu_btn()
	if M.state == "pause":
		if dev == "pad": await key(KEY_DOWN)
		else: await joy(JOY_BUTTON_DPAD_DOWN)
		if M.ui_dev != (0 if dev == "pad" else 1): issue("pause", "GLYPH", "switch", "ui_dev %d after the other device" % M.ui_dev)
		await dir("up")
		if M.ui_dev != (1 if dev == "pad" else 0): issue("pause", "GLYPH", "switch back", "ui_dev %d" % M.ui_dev)
		await back()

# ---- Gizmart (log only: the weapons thread owns it)
func _gizmart_pass() -> void:
	if G == null or G.kiosks.is_empty(): return
	await _settle()
	var k: Dictionary = G.kiosks[0]
	var pl: Node3D = Game.player
	pl.global_position = (k.front as Vector3) + Vector3(0, 0.3, 0)
	if "velocity" in pl: pl.velocity = Vector3.ZERO
	await secs(0.6)
	if dev == "pad": await joy(JOY_BUTTON_LEFT_SHOULDER)
	else: await key(KEY_E)
	await frames(3)
	if int(G.open_i) < 0: issue("gizmart", "OPEN_NOTHING", "use", "(weapons thread)"); return
	await audit("gizmart (weapons thread)", G.panel, null)
	leak_start(); await back()
	if int(G.open_i) >= 0: issue("gizmart (weapons thread)", "BACK_NOTHING", "back"); G._close(); watch = {}
	else: await leak_end("gizmart (weapons thread) close", "back")
	await secs(0.3)

# ---- quit confirmations: QUIT TO TITLE (the pass ends on the title, ready for Continue)
func _quit_pass() -> void:
	await _settle(); await menu_btn()
	if M.state != "pause": return
	var qb: Control = null
	for b in M.pause_buttons.get_children(): if (b as Button).text == "QUIT TO TITLE": qb = b
	qb.grab_focus(); await frames(2)
	var txt: String = (qb as Button).text
	await accept()
	await frames(3)
	if is_instance_valid(qb) and (qb as Button).text != txt: L("pause: QUIT TO TITLE asks first (%s)" % (qb as Button).text); await accept()
	else: issue("pause confirm", "INFO", "QUIT TO TITLE", "no confirm (it saves; Continue picks up at the checkpoint)")
	await secs(1.0)
	if not await _wait_title(): L("no title after quit"); return
	await secs(0.5)
	# Continue with this device: the press can't reach the game
	M.continue_btn.grab_focus(); await frames(2)
	leak_start()
	await accept()
	for i in 600:
		if M.state == "" and not get_tree().paused: break
		await frames(1)
	if M.state != "": issue("title", "ACCEPT_NOTHING", "CONTINUE", M.state); watch = {}; return
	await leak_end("title Continue", "accept on CONTINUE")
	await secs(0.5)
	# back to the title for the next device
	await menu_btn()
	if M.state == "pause":
		for b in M.pause_buttons.get_children(): if (b as Button).text == "QUIT TO TITLE": b.grab_focus()
		await frames(2); await accept()
		await secs(1.0)
		await _wait_title()
		await secs(0.5)
