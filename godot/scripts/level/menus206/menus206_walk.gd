extends Node
## menus206: scripted menu walk (`--menus206-walk`, with `--title --save=menus206 --pad-style=ps`).
## Drives the title, pause, settings (tabs, rows, key and pad rebinding), moves / side jobs, level progress and
## Gizmart with fake keyboard, mouse and PS5-pad events (Input.parse_input_event), and after every step checks
## that something visible in the open menu has focus, that back gets out, what the hints say, and that a rebind
## is in settings.cfg. Prints "[m206] PASS|FAIL <what>" lines and a total, then quits. Restores settings.cfg.

const PCS := preload("res://scripts/pc_settings.gd")
const Pad := preload("res://scripts/pad.gd")

var M: Node
var G: Node
var fails := 0
var passes := 0
var cfg_backup := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists("user://settings.cfg"): cfg_backup = FileAccess.get_file_as_string("user://settings.cfg")
	_run.call_deferred()

func check(what: String, ok: bool, extra := "") -> void:
	if ok: passes += 1
	else: fails += 1
	print("[m206] %s %s%s" % ["PASS" if ok else "FAIL", what, ("  (" + extra + ")") if extra != "" else ""])

func frames(n := 2) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func secs(s: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s, true, false, true): return

## flake277: a menu that closes on a press keeps the game paused until that press's physics tick is over (so Vesk can't
## read it too); wait for the unpause (two ticks at most) before checking it
func unpaused() -> void:
	for i in 6:
		if not get_tree().paused: return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func fo() -> Control:
	return get_viewport().gui_get_focus_owner()

func fname(c: Control) -> String:
	if c == null: return "<none>"
	if c is Button and (c as Button).text != "": return "'%s'" % (c as Button).text
	return "%s/%s" % [c.get_parent().name if c.get_parent() else "", c.name]

## focus sits on a visible control inside `root`
func focus_in(root: Control) -> bool:
	var f := fo()
	return f != null and f.is_visible_in_tree() and root.is_ancestor_of(f)

# ------------------------------------------------------------- fake input
func key(k: Key, hold := 2) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	Input.parse_input_event(e); await frames(hold)
	var r := e.duplicate(); r.pressed = false; Input.parse_input_event(r); await frames(2)

func joy(b: JoyButton, hold := 2) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = true; e.device = 0; e.pressure = 1.0
	Input.parse_input_event(e); await frames(hold)
	var r := e.duplicate(); r.pressed = false; r.pressure = 0.0; Input.parse_input_event(r); await frames(2)

func stick(axis: JoyAxis, v: float, hold := 3) -> void:
	var e := InputEventJoypadMotion.new(); e.axis = axis; e.axis_value = v; e.device = 0
	Input.parse_input_event(e); await frames(hold)
	var r := e.duplicate(); r.axis_value = 0.0; Input.parse_input_event(r); await frames(2)

func click_at(p: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; Input.parse_input_event(m); await frames(1)
	var e := InputEventMouseButton.new(); e.button_index = btn; e.pressed = true; e.position = p; e.global_position = p
	Input.parse_input_event(e); await frames(2)
	var r := e.duplicate(); r.pressed = false; Input.parse_input_event(r); await frames(2)

func click(c: Control) -> void:
	await click_at(get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5)))

## walk focus `n` steps with `step` (a Callable that sends one input); focus must stay visible inside `root`
func walk(what: String, root: Control, step: Callable, n: int) -> Array:
	var seen := []
	var lost := ""
	for i in n:
		await step.call()
		var f := fo()
		if not focus_in(root) and lost == "": lost = "step %d: %s" % [i + 1, fname(f)]
		if f and not seen.has(f): seen.append(f)
	check(what, lost == "", lost)
	return seen

# ------------------------------------------------------------- the walk
func _run() -> void:
	M = get_parent().get_node_or_null("Menus") if get_parent() else null
	if M == null: M = get_tree().root.find_child("Menus", true, false)
	G = get_tree().root.find_child("Gizmart", true, false)
	for i in 600:
		if M and M.state == "title" and M.title_root.modulate.a > 0.9: break
		await frames(1)
	await secs(0.5)
	print("[m206] window %s, viewport %s, final %s" % [DisplayServer.window_get_size(), get_viewport().get_visible_rect().size, get_viewport().get_final_transform()])
	await _title()
	await _start_game()
	await _pause_kb()
	await _settings_kb()
	await _rebind_keys()
	await _pad_menus()
	await _rebind_pad()
	await _mouse_menus()
	await _gizmart()
	print("[m206] done: %d passed, %d failed" % [passes, fails])
	if cfg_backup != "":
		var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE); f.store_string(cfg_backup); f.close()
	get_tree().quit(0 if fails == 0 else 1)

func _title() -> void:
	var tr: Control = M.title_root
	check("title opens with focus on a title button", focus_in(tr), fname(fo()))
	await click_at(Vector2(40, 860))     # empty corner
	check("title: a click on empty space keeps a focus", focus_in(tr), fname(fo()))
	await walk("title: down arrow x6 keeps focus on the title", tr, key.bind(KEY_DOWN), 6)
	await walk("title: S / W keep focus", tr, key.bind(KEY_S), 3)
	await walk("title: pad d-pad down keeps focus", tr, joy.bind(JOY_BUTTON_DPAD_DOWN), 4)
	await walk("title: left stick down keeps focus", tr, stick.bind(JOY_AXIS_LEFT_Y, 1.0), 4)
	check("title hint follows the pad", M.ui_dev == 1 and not M.title_hint.text.contains("Enter"), M.title_hint.text)
	await key(KEY_UP)
	check("title hint follows the keyboard", M.ui_dev == 0 and M.title_hint.text.contains("Enter"), M.title_hint.text)
	# settings from the title, out with Esc, then with pad Circle
	(M.title_buttons.get_child(2) as Button).grab_focus(); await key(KEY_ENTER)
	check("title > SETTINGS opens settings", M.state == "settings" and focus_in(M.settings_root), "%s %s" % [M.state, fname(fo())])
	await key(KEY_ESCAPE)
	check("settings: Esc goes back to the title", M.state == "title" and focus_in(tr), "%s %s" % [M.state, fname(fo())])
	(M.title_buttons.get_child(2) as Button).grab_focus(); await joy(JOY_BUTTON_A)
	check("title > SETTINGS with Cross", M.state == "settings" and focus_in(M.settings_root), "%s %s" % [M.state, fname(fo())])
	await joy(JOY_BUTTON_B)
	check("settings: Circle goes back to the title", M.state == "title" and focus_in(tr), "%s %s" % [M.state, fname(fo())])
	await joy(JOY_BUTTON_B)
	check("title: Circle on the title does nothing odd", M.state == "title" and focus_in(tr), "%s %s" % [M.state, fname(fo())])

func _start_game() -> void:
	(M.new_btn as Button).grab_focus(); await key(KEY_ENTER)
	if M.state == "title": await key(KEY_ENTER)
	await secs(1.5)
	await unpaused()
	check("NEW GAME starts play", M.state == "" and not get_tree().paused, "%s paused %s" % [M.state, get_tree().paused])
	# the opening cutscene (if any) can't pause: skip it, then wait until play has the floor (at most 4 min)
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	for i in 960:
		if M._can_pause() and (cs == null or str(cs.playing) == ""): break
		if cs and str(cs.playing) != "" and cs.has_method("_skip") and not cs.get("skipping") and float(cs.get("ct")) > 1.0: cs._skip()
		if i % 40 == 0: print("[m206] waiting for play: locked %s paused %s cutscene '%s' player %s" % [Game.input_locked, get_tree().paused, cs.playing if cs else "-", Game.player != null])
		await secs(0.25)
	await secs(0.5)
	check("play has the floor before the pause checks", M._can_pause(), "locked %s paused %s cutscene '%s'" % [Game.input_locked, get_tree().paused, cs.playing if cs else "-"])

func _pause_kb() -> void:
	await key(KEY_ESCAPE)
	check("Esc opens pause", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	await click_at(Vector2(40, 860))
	check("pause: a click on empty space keeps a focus", focus_in(M.pause_root), fname(fo()))
	await key(KEY_DOWN)
	check("pause: arrows still move after that click", focus_in(M.pause_root), fname(fo()))
	var seen: Array = await walk("pause: down x10 keeps focus", M.pause_root, key.bind(KEY_DOWN), 10)
	seen.append_array(await walk("pause: up x10 keeps focus", M.pause_root, key.bind(KEY_UP), 10))
	seen.append_array(await walk("pause: down x10 again", M.pause_root, key.bind(KEY_DOWN), 10))
	var want: Array = M.pause_buttons.get_children().filter(func(b): return b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE)
	var missed: Array = want.filter(func(b): return not seen.has(b)).map(func(b): return b.text)
	check("pause: arrows reach every button", missed.is_empty(), "missed %s" % [missed])
	await walk("pause: up x10 keeps focus", M.pause_root, key.bind(KEY_UP), 10)
	await key(KEY_ESCAPE)
	await unpaused()
	check("pause: Esc resumes", M.state == "" and not get_tree().paused, M.state)
	await key(KEY_ESCAPE)
	check("Esc reopens pause", M.state == "pause", M.state)

func _settings_kb() -> void:
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await key(KEY_ENTER)
	check("pause > SETTINGS", M.state == "settings" and focus_in(M.settings_root), "%s %s" % [M.state, fname(fo())])
	for t in M.tab_ids.size() + 1:
		await key(KEY_E)
		var tab: String = M.tab_cur
		check("settings: E to tab %s puts focus on the page" % tab, focus_in(M.tab_pages[tab]) or focus_in(M.settings_root), fname(fo()))
		var n: int = 0
		for c in (M.tab_pages[tab] as Control).get_children(): n += 1
		await walk("settings %s: down x%d keeps focus" % [tab, n + 3], M.settings_root, key.bind(KEY_DOWN), n + 3)
		await walk("settings %s: up x%d keeps focus" % [tab, n + 3], M.settings_root, key.bind(KEY_UP), n + 3)
	await key(KEY_Q)
	check("settings: Q goes back a tab", M.tab_cur in M.tab_ids and focus_in(M.settings_root), "%s %s" % [M.tab_cur, fname(fo())])
	await click_at(Vector2(40, 860))
	check("settings: a click on empty space keeps a focus", focus_in(M.settings_root), fname(fo()))
	await key(KEY_DOWN)
	check("settings: arrows still move after that click", focus_in(M.settings_root), fname(fo()))
	await key(KEY_ESCAPE)
	check("settings: Esc goes back to pause", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])

func _cfg() -> ConfigFile:
	var cf := ConfigFile.new(); cf.load("user://settings.cfg"); return cf

func _rebind_keys() -> void:
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await key(KEY_ENTER)
	M._show_tab("controls")
	var b: Button = M.bind_btns.get("jump:0")
	b.grab_focus(); await frames(2)
	await key(KEY_ENTER)
	check("controls: Enter on JUMP starts listening", not M.listening.is_empty(), str(M.listening))
	await secs(0.25)
	await key(KEY_K)
	check("controls: K bound to JUMP", PCS.slots("jump")[0] == "k:%d" % KEY_K, str(PCS.slots("jump")))
	check("controls: focus back on the JUMP slot", fo() == b, fname(fo()))
	check("controls: jump action has K", InputMap.action_get_events("jump").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_K))
	# Esc while listening cancels, not closes the page
	await key(KEY_ENTER); await secs(0.25); await key(KEY_ESCAPE)
	check("controls: Esc while listening cancels only", M.state == "settings" and M.listening.is_empty() and fo() == b, "%s %s" % [M.state, fname(fo())])
	# a mouse button on a key slot
	await key(KEY_ENTER); await secs(0.25)
	await click_at(Vector2(40, 860), MOUSE_BUTTON_XBUTTON1)
	check("controls: mouse side button binds", PCS.slots("jump")[0].begins_with("m:"), str(PCS.slots("jump")))
	await key(KEY_ENTER); await secs(0.25); await key(KEY_K)
	await key(KEY_ESCAPE)
	check("controls: Esc closes settings after a rebind", M.state == "pause", M.state)
	var cf := _cfg()
	var saved := ""
	for s in cf.get_section_keys("keys") if cf.has_section("keys") else []: if s == "jump": saved = str(cf.get_value("keys", s))
	check("rebind saved to settings.cfg", saved.contains("k:%d" % KEY_K), "keys/jump = %s, sections %s" % [saved, cf.get_sections()])
	# load it back as a fresh launch would
	PCS.keys.clear(); PCS.apply_keys()
	M._load_settings(); PCS.apply_keys()
	check("rebind survives a reload", PCS.slots("jump")[0] == "k:%d" % KEY_K, str(PCS.slots("jump")))
	# reset
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await key(KEY_ENTER)
	M._show_tab("controls")
	M._reset_tab(); await frames(2)
	check("RESET TAB puts JUMP back on Space", PCS.slots("jump")[0] == "k:%d" % KEY_SPACE, str(PCS.slots("jump")))
	await key(KEY_ESCAPE)

func _pad_menus() -> void:
	await joy(JOY_BUTTON_B)
	check("pause: Circle resumes", M.state == "", M.state)
	await joy(JOY_BUTTON_START)
	check("Options opens pause", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	await walk("pause: d-pad down x8 keeps focus", M.pause_root, joy.bind(JOY_BUTTON_DPAD_DOWN), 8)
	await walk("pause: stick up x8 keeps focus", M.pause_root, stick.bind(JOY_AXIS_LEFT_Y, -1.0), 8)
	# settings with the pad
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await joy(JOY_BUTTON_A)
	check("pause > SETTINGS with Cross", M.state == "settings" and focus_in(M.settings_root), "%s %s" % [M.state, fname(fo())])
	check("settings hint shows the pad", M.settings_keys.text.contains("switch tabs") and not M.settings_keys.text.contains("Q / E"), M.settings_keys.text)
	for t in M.tab_ids.size():
		await joy(JOY_BUTTON_RIGHT_SHOULDER)
		await walk("settings %s: d-pad down x6" % M.tab_cur, M.settings_root, joy.bind(JOY_BUTTON_DPAD_DOWN), 6)
	await joy(JOY_BUTTON_LEFT_SHOULDER)
	check("settings: L1 goes back a tab", focus_in(M.settings_root), fname(fo()))
	await joy(JOY_BUTTON_B)
	check("settings: Circle back to pause", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	# moves / bots / side jobs
	(M.pause_buttons.get_child(2) as Button).grab_focus(); await joy(JOY_BUTTON_A)
	check("pause > MOVES with Cross", M.state == "moves" and focus_in(M.moves_root), "%s %s" % [M.state, fname(fo())])
	check("moves hint shows the pad", not M.moves_hint.text.contains("Esc"), M.moves_hint.text)
	var tabs := []
	for i in M.moves_tabs.size() + 1:
		await joy(JOY_BUTTON_DPAD_RIGHT)
		tabs.append(M.moves_tab)
		if not focus_in(M.moves_root): check("moves: d-pad right keeps focus", false, fname(fo()))
	check("moves: d-pad right reaches SIDE JOBS", tabs.has("jobs"), str(tabs))
	await stick(JOY_AXIS_LEFT_X, 1.0)
	await walk("moves: d-pad down scrolls, focus kept", M.moves_root, joy.bind(JOY_BUTTON_DPAD_DOWN), 4)
	await joy(JOY_BUTTON_B)
	check("moves: Circle back to pause", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	# level progress
	if M.progress_btn:
		M.progress_btn.grab_focus(); await joy(JOY_BUTTON_A)
		check("pause > LEVEL PROGRESS with Cross", M.state == "progress" and focus_in(M.progress_root), "%s %s" % [M.state, fname(fo())])
		check("progress hint shows the pad", not M.progress_hint.text.contains("Esc"), M.progress_hint.text)
		await walk("progress: d-pad down keeps focus", M.progress_root, joy.bind(JOY_BUTTON_DPAD_DOWN), 4)
		await joy(JOY_BUTTON_B)
		check("progress: Circle back to pause", M.state == "pause" and focus_in(M.pause_root) and fo() == M.progress_btn, "%s %s" % [M.state, fname(fo())])
		M.progress_btn.grab_focus(); await joy(JOY_BUTTON_A)
		await joy(JOY_BUTTON_START)
		check("progress: Options closes the page", M.state == "pause", M.state)
		await joy(JOY_BUTTON_TOUCHPAD)
		check("pause: touchpad resumes", M.state == "", M.state)
	else:
		await joy(JOY_BUTTON_START)

func _rebind_pad() -> void:
	await joy(JOY_BUTTON_START)
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await joy(JOY_BUTTON_A)
	M._show_tab("controls")
	var b: Button = M.bind_btns.get("jump:2")
	if b == null: check("controls: JUMP pad slot exists", false); return
	b.grab_focus(); await frames(2)
	await joy(JOY_BUTTON_A)
	check("controls: Cross on JUMP's pad slot starts listening", not M.listening.is_empty() and int(M.listening.slot) == 2, str(M.listening))
	await secs(0.25)
	await joy(JOY_BUTTON_Y)
	check("controls: Triangle bound to JUMP", Pad.code("jump") == "b:%d" % JOY_BUTTON_Y, Pad.code("jump"))
	check("controls: the wheel took Cross (swap)", Pad.code("weapon_wheel") == "b:%d" % JOY_BUTTON_A, Pad.code("weapon_wheel"))
	check("controls: focus back on the pad slot", fo() == b, fname(fo()))
	# Options while listening cancels only
	await joy(JOY_BUTTON_A); await secs(0.25); await joy(JOY_BUTTON_START)
	check("controls: Options while listening cancels only", M.state == "settings" and M.listening.is_empty() and fo() == b, "%s %s" % [M.state, fname(fo())])
	# Circle while listening binds Circle (it is a normal button) - then put Triangle back
	await joy(JOY_BUTTON_B)
	check("controls: Circle backs out of settings", M.state == "pause", M.state)
	var cf := _cfg()
	check("pad rebind saved to settings.cfg", cf.has_section("pad") and str(cf.get_value("pad", "jump", "")) == "b:%d" % JOY_BUTTON_Y, str(cf.get_value("pad", "jump", "-")) if cf.has_section("pad") else "no [pad]")
	Pad.pads.clear(); Pad.apply()
	M._load_settings(); Pad.apply()
	check("pad rebind survives a reload", Pad.code("jump") == "b:%d" % JOY_BUTTON_Y, Pad.code("jump"))
	(M.pause_buttons.get_child(1) as Button).grab_focus(); await joy(JOY_BUTTON_A)
	M._show_tab("controls"); M._reset_tab(); await frames(2)
	check("RESET TAB puts JUMP back on Cross", Pad.code("jump") == "b:%d" % JOY_BUTTON_A, Pad.code("jump"))
	await joy(JOY_BUTTON_B)
	await joy(JOY_BUTTON_B)
	check("pause closed", M.state == "", M.state)

func _mouse_menus() -> void:
	await key(KEY_ESCAPE)
	await click(M.pause_buttons.get_child(1))
	check("mouse: SETTINGS opens", M.state == "settings", M.state)
	for t in M.tab_ids:
		await click(M.tab_btns[t])
		check("mouse: tab %s" % t, M.tab_cur == t and focus_in(M.settings_root), "%s %s" % [M.tab_cur, fname(fo())])
	var back: Control = null
	for c in M.settings_card.find_children("*", "Button", true, false):
		if (c as Button).text == "BACK" and (c as Control).is_visible_in_tree(): back = c
	if back: await click(back)
	check("mouse: settings BACK", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	await click(M.pause_buttons.get_child(2))
	check("mouse: MOVES opens", M.state == "moves", M.state)
	for b in M.moves_tabs:
		await click(b)
		check("mouse: moves tab %s" % b.get_meta("tab"), M.moves_tab == b.get_meta("tab") and focus_in(M.moves_root), fname(fo()))
	for c in M.moves_root.find_children("*", "Button", true, false):
		if (c as Button).text == "BACK": await click(c); break
	check("mouse: moves BACK", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	if M.progress_btn:
		await click(M.progress_btn)
		check("mouse: LEVEL PROGRESS opens", M.state == "progress", M.state)
		await click_at(Vector2(40, 860))
		await key(KEY_ENTER)
		check("progress: Enter after a stray click", M.state == "pause" or focus_in(M.progress_root), "%s %s" % [M.state, fname(fo())])
		if M.state == "progress":
			for c in M.progress_root.find_children("*", "Button", true, false):
				if (c as Button).text == "BACK": await click(c); break
		check("mouse: progress BACK", M.state == "pause", M.state)
	await click(M.pause_buttons.get_child(0))
	await unpaused()
	check("mouse: RESUME", M.state == "" and not get_tree().paused, M.state)

func _gizmart() -> void:
	if G == null or G.kiosks.is_empty(): check("gizmart found", false); return
	var k: Dictionary = G.kiosks[0]
	var pl: Node3D = Game.player
	await _to_kiosk(k)
	await key(KEY_E)
	check("gizmart: E opens the shop", G.open_i >= 0 and focus_in(G.panel), "%d %s" % [G.open_i, fname(fo())])
	if G.open_i < 0: return
	var rows: Array = G.rows
	var idx := func() -> int:
		for i in rows.size(): if rows[i].button == fo(): return i
		return -1
	var start: int = idx.call()
	await key(KEY_DOWN)
	check("gizmart: down arrow moves one row", idx.call() == mini(start + 1, rows.size() - 1), "%d -> %d" % [start, idx.call()])
	var i0: int = idx.call()
	await key(KEY_S)
	check("gizmart: S moves one row", idx.call() == mini(i0 + 1, rows.size() - 1), "%d -> %d" % [i0, idx.call()])
	i0 = idx.call()
	await key(KEY_W)
	check("gizmart: W moves one row", idx.call() == maxi(i0 - 1, 0), "%d -> %d" % [i0, idx.call()])
	i0 = idx.call()
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	check("gizmart: stick down moves one row", idx.call() == mini(i0 + 1, rows.size() - 1), "%d -> %d" % [i0, idx.call()])
	i0 = idx.call()
	await joy(JOY_BUTTON_DPAD_UP)
	check("gizmart: d-pad up moves one row", idx.call() == maxi(i0 - 1, 0), "%d -> %d" % [i0, idx.call()])
	check("gizmart: hints show the pad", pl.get("using_pad") == true, "using_pad %s" % pl.get("using_pad"))
	await walk("gizmart: d-pad down x%d keeps focus" % (rows.size() + 2), G.panel, joy.bind(JOY_BUTTON_DPAD_DOWN), rows.size() + 2)
	await click_at(Vector2(40, 860))
	check("gizmart: a click on empty space keeps a focus", focus_in(G.panel), fname(fo()))
	await key(KEY_DOWN)
	check("gizmart: keys still move after that click", focus_in(G.panel), fname(fo()))
	check("gizmart: hints back to keys", pl.get("using_pad") == false, "using_pad %s" % pl.get("using_pad"))
	await joy(JOY_BUTTON_B)
	await unpaused()
	check("gizmart: Circle leaves", G.open_i < 0 and not get_tree().paused and not Game.input_locked, "%d paused %s locked %s" % [G.open_i, get_tree().paused, Game.input_locked])
	await secs(0.3)
	check("gizmart: Circle out doesn't dash the hero away", pl.global_position.distance_to(k.front) < 2.5, "%.1f m" % pl.global_position.distance_to(k.front))
	await _to_kiosk(k)
	await joy(JOY_BUTTON_LEFT_SHOULDER)
	check("gizmart: L1 opens the shop", G.open_i >= 0, str(G.open_i))
	await key(KEY_ESCAPE)
	check("gizmart: Esc leaves (and no pause)", G.open_i < 0 and M.state == "", "%d %s" % [G.open_i, M.state])
	await secs(0.3)
	# Circle moved off dash: Circle must still leave
	Pad.bind("jump", "b:%d" % JOY_BUTTON_B); await frames(2)
	Game.add_nuts(5000); var wallet: int = Game.nuts()
	await _to_kiosk(k)
	await key(KEY_E)
	await joy(JOY_BUTTON_B)
	check("gizmart: Circle leaves with dash rebound off it", G.open_i < 0, str(G.open_i))
	check("gizmart: ...without buying (Circle is JUMP now)", Game.nuts() == wallet, "%d -> %d" % [wallet, Game.nuts()])
	if G.open_i >= 0: await key(KEY_ESCAPE)
	Pad.reset(); await secs(0.3)
	# keys rebound: interact off E; Esc must still leave
	await _to_kiosk(k)
	PCS.bind("hook", 0, "k:%d" % KEY_G); await frames(2)
	await key(KEY_G)
	check("gizmart: rebound USE key opens", G.open_i >= 0, str(G.open_i))
	await key(KEY_ESCAPE)
	check("gizmart: Esc still leaves", G.open_i < 0, str(G.open_i))
	PCS.reset_keys(); await secs(0.3)
	# pause while the shop is open: nothing stacks
	await _to_kiosk(k)
	await key(KEY_E)
	await joy(JOY_BUTTON_START)
	check("gizmart: Options leaves the shop, no pause on top", G.open_i < 0 and M.state == "", "%d %s" % [G.open_i, M.state])
	await secs(0.3)
	await key(KEY_ESCAPE)
	check("pause after the shop", M.state == "pause" and focus_in(M.pause_root), "%s %s" % [M.state, fname(fo())])
	await key(KEY_ESCAPE)

func _to_kiosk(k: Dictionary) -> void:
	var pl: Node3D = Game.player
	pl.global_position = (k.front as Vector3) + Vector3(0, 0.3, 0)
	if "velocity" in pl: pl.velocity = Vector3.ZERO
	await secs(0.6)
