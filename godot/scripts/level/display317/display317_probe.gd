extends Node
## display317 probe (`--display317-probe[=<context>]`, test-only; `--set260-force-pc` so the PC display code runs
## headless). Changes display settings mid-game the way a player does (menu rows through menus._set_opt, Alt+Enter as
## a real key event, the window dragged to another size / a 2x-DPI monitor by setting the window size) and after each
## change logs what moved that shouldn't: HUD / menu controls off screen or not back where they were, mouse capture,
## a camera jump, the viewport's render state (AA, scale, LOD, mipmap bias...), the frame cap / vsync, what
## settings.cfg holds, and the frame time a few seconds later.
## Contexts: calm (default), fight, pause, title, cutscene. Rows "[d317] ...", a table at the end, then quit.
## `--d317-dump=<file>`: dump the HUD layout at the current size after the settle (to compare with a fresh launch).
var ctx := "calm"
var rows: Array = []
var frames: Array = []
var _last := 0
var F := preload("res://scripts/level/flake265/flake265.gd")
var PCS := preload("res://scripts/pc_settings.gd")
var dump_to := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--display317-probe="): ctx = a.substr(19)
		if a.begins_with("--d317-dump="): dump_to = a.substr(12)
	_last = Time.get_ticks_usec()
	if DisplayServer.get_name() == "headless" and get_tree().root.size.x < 640: get_tree().root.size = Vector2i(1600, 900)   # headless starts at 64x64
	_run()

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	frames.append([Time.get_ticks_msec(), (now - _last) / 1000.0]); _last = now

func _menus() -> Node:
	return Game.main.get_node_or_null("Menus") if Game.main else null

# ---------------------------------------------------------------- snapshots
func layout() -> Dictionary:
	var out := {}
	var seen := {}
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ct := c as Control
		if not ct.is_visible_in_tree() or ct.size.x < 2 or ct.size.y < 2: continue
		if ct.get_viewport() != get_tree().root: continue
		if ct is Label and (ct as Label).text.strip_edges() == "": continue   # empty labels draw nothing
		if ct.modulate.a < 0.02 or ct.self_modulate.a < 0.02: continue
		var p := str(ct.get_path())
		var rx := RegEx.create_from_string("@([A-Za-z0-9]+)@[0-9]+")
		p = rx.sub(p, "@$1@", true)
		var n := int(seen.get(p, 0)); seen[p] = n + 1
		if n > 0: p += "#%d" % n
		out[p] = ct.get_global_rect()
	return out

func state() -> Dictionary:
	var vp := get_tree().root
	var cam: Camera3D = vp.get_camera_3d()
	var m := _menus()
	return {
		mouse = Input.mouse_mode, wmode = DisplayServer.window_get_mode(), wsize = vp.size, vis = vp.get_visible_rect().size,
		msaa = vp.msaa_3d, taa = vp.use_taa, ssaa = vp.screen_space_aa, scale = vp.scaling_3d_scale, smode = vp.scaling_3d_mode,
		bias = vp.texture_mipmap_bias, lod = vp.mesh_lod_threshold, atlas = vp.positional_shadow_atlas_size,
		fps = Engine.max_fps, vsync = DisplayServer.window_get_vsync_mode(),
		cam = cam.global_transform if cam else Transform3D(), paused = get_tree().paused,
		mstate = m.state if m else "", settings = (m.settings as Dictionary).duplicate() if m else {},
	}

func saved() -> Dictionary:
	var cf := ConfigFile.new()
	var out := {}
	if cf.load("user://settings.cfg") == OK:
		for k in cf.get_section_keys("settings"): out[k] = cf.get_value("settings", k)
	return out

func clipped(L: Dictionary, vis: Vector2) -> Array:
	var out: Array = []
	var r0 := Rect2(Vector2.ZERO, vis).grow(2.0)
	for k in L:
		var r: Rect2 = L[k]
		if r.size.x > vis.x * 0.98 and r.size.y > vis.y * 0.98: continue   # full-screen backdrops
		if not r0.encloses(r) and r0.intersects(r): out.append("%s %s" % [k.get_file(), str(r)])
		elif not r0.intersects(r): out.append("%s OFF %s" % [k.get_file(), str(r)])
	return out

func moved(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for k in a:
		if not b.has(k): continue
		var ra: Rect2 = a[k]; var rb: Rect2 = b[k]
		if ra.position.distance_to(rb.position) > 3.0 or ra.size.distance_to(rb.size) > 3.0: out.append("%s %s -> %s" % [k, str(ra), str(rb)])
	return out

func ms_avg(t0: int, t1: int) -> float:
	var s := 0.0; var n := 0
	for f in frames: if f[0] >= t0 and f[0] < t1: s += f[1]; n += 1
	return s / maxf(n, 1)

# ---------------------------------------------------------------- the changes
func alt_enter() -> void:
	var e := InputEventKey.new(); e.keycode = KEY_ENTER; e.physical_keycode = KEY_ENTER; e.alt_pressed = true; e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate(); u.pressed = false; Input.parse_input_event(u)

func opt(k: String, v) -> void:
	var m := _menus()
	if m: m._set_opt(k, v)

func resize(sz: Vector2i) -> void:
	get_tree().root.size = sz          # (xvfb/headless: DisplayServer.window_set_size never reaches the Window)
	DisplayServer.window_set_size(sz)

func _step(name: String, do: Callable, undo: Callable, wait := 1.0) -> void:
	var L0 := layout(); var s0 := state(); var t0 := Time.get_ticks_msec()
	if not await F.wait(self, 1.0): return
	var before_ms := ms_avg(t0, Time.get_ticks_msec())
	var cam0: Transform3D = state().cam
	do.call()
	await F.frame(self)
	var cam1: Transform3D = state().cam
	if not await F.wait(self, wait): return
	var s1 := state(); var L1 := layout()
	var t1 := Time.get_ticks_msec()
	if not await F.wait(self, 2.0): return
	var after_ms := ms_avg(t1 + 500, Time.get_ticks_msec())
	var sv := saved()
	var clip := clipped(L1, s1.vis)
	undo.call()
	if not await F.wait(self, wait): return
	var s2 := state(); var L2 := layout()
	var back := moved(L0, L2)
	var r := {
		name = name, ctx = ctx, mouse = "%d>%d>%d" % [s0.mouse, s1.mouse, s2.mouse], wmode = "%d>%d>%d" % [s0.wmode, s1.wmode, s2.wmode],
		size = "%s>%s" % [s1.wsize, s2.wsize], camjump = cam0.origin.distance_to(cam1.origin),
		render = _diff(s0, s2, ["msaa", "taa", "ssaa", "scale", "smode", "bias", "lod", "atlas", "fps", "vsync"]),
		render_during = _diff(s0, s1, ["msaa", "taa", "ssaa", "scale", "smode", "bias", "lod", "atlas", "fps", "vsync"]),
		settings_back = _sdiff(s0.settings, s2.settings), saved_now = _sdiff(s1.settings, sv),
		clip = clip, back = back, ms = "%.1f>%.1f" % [before_ms, after_ms], paused = "%s>%s>%s" % [s0.paused, s1.paused, s2.paused],
		mstate = "%s>%s>%s" % [s0.mstate, s1.mstate, s2.mstate],
	}
	rows.append(r)
	print("[d317] %-8s %-22s mouse %s  wmode %s  size %s  camjump %.2f  ms %s  paused %s  menu %s" % [ctx, name, r.mouse, r.wmode, r.size, r.camjump, r.ms, r.paused, r.mstate])
	if r.render != "": print("[d317]    render not back: %s" % r.render)
	if r.render_during != "": print("[d317]    render during: %s" % r.render_during)
	if r.settings_back != "": print("[d317]    settings not back: %s" % r.settings_back)
	if r.saved_now != "": print("[d317]    settings.cfg vs live (during): %s" % r.saved_now)
	for c in clip.slice(0, 12): print("[d317]    off-screen at %s: %s" % [s1.vis, c])
	if clip.size() > 12: print("[d317]    ... %d more off-screen" % (clip.size() - 12))
	for b in back.slice(0, 12): print("[d317]    not back after undo: %s" % b)
	if back.size() > 12: print("[d317]    ... %d more not back" % (back.size() - 12))

func _diff(a: Dictionary, b: Dictionary, keys: Array) -> String:
	var out: PackedStringArray = []
	for k in keys:
		if str(a[k]) != str(b[k]): out.append("%s %s->%s" % [k, a[k], b[k]])
	return ", ".join(out)

func _sdiff(a: Dictionary, b: Dictionary) -> String:
	var out: PackedStringArray = []
	for k in a:
		if k in ["look"]: continue
		if b.has(k) and str(a[k]) != str(b[k]): out.append("%s %s/%s" % [k, a[k], b[k]])
	return ", ".join(out)

func _run() -> void:
	if not await F.wait(self, 14.0 if ctx != "title" else 6.0): return
	var m := _menus()
	if dump_to != "":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--d317-resize="):
				var v := a.substr(14).split("x"); resize(Vector2i(int(v[0]), int(v[1])))
				if not await F.wait(self, 3.0): return
		var L := layout()
		var f := FileAccess.open(dump_to, FileAccess.WRITE)
		for k in L: f.store_line("%s\t%s" % [k, str(L[k])])
		f.close(); print("[d317] layout dumped: %d controls at %s" % [L.size(), get_tree().root.get_visible_rect().size]); get_tree().quit(); return
	if Game.player and ctx in ["calm", "pause"]: Game.input_locked = true
	if ctx == "pause" and m:
		m.open_pause()
		if not await F.wait(self, 1.5): return   # the card's open animation
	# cutscene: run without --no-cutscenes; at 14 s the opening is playing
	var orig: Vector2i = get_tree().root.size
	var s: Dictionary = m.settings if m else {}
	var wm0 := int(s.get("window_mode", 0))
	await _step("alt+enter", func(): alt_enter(), func(): alt_enter())
	await _step("mode borderless", func(): opt("window_mode", 1), func(): opt("window_mode", wm0))
	await _step("mode fullscreen", func(): opt("window_mode", 2), func(): opt("window_mode", wm0))
	var ws0 := str(s.get("window_size", "1600x900"))
	for sz in ["1280x720", "1920x1080"]:
		await _step("menu size " + sz, func(): opt("window_size", sz), func(): opt("window_size", ws0))
	for sz in [Vector2i(2560, 1080), Vector2i(1280, 1024), Vector2i(1000, 700), Vector2i(3200, 1800)]:
		await _step("drag/resize %dx%d" % [sz.x, sz.y], func(): resize(sz), func(): resize(orig))
	var rs0 := int(s.get("render_scale", 4))
	for v in [0, 6]: await _step("render scale %d" % v, func(): opt("render_scale", v), func(): opt("render_scale", rs0))
	var vs0 := int(s.get("vsync", 0))
	for v in [1, 3]: await _step("vsync %d" % v, func(): opt("vsync", v), func(): opt("vsync", vs0))
	var fc0 := int(s.get("fps_cap", 0))
	for v in [1, 3]: await _step("fps cap %d" % v, func(): opt("fps_cap", v), func(): opt("fps_cap", fc0))
	var gp0 := int(s.get("gfx_preset", 3))
	for v in [0, 1, 2]: await _step("preset %d" % v, func(): opt("gfx_preset", v), func(): opt("gfx_preset", gp0))
	_who()
	print("[d317] DONE %s: %d steps" % [ctx, rows.size()])
	get_tree().quit()

## who the flagged controls are (class, text, children, the script that made the parent)
func _who() -> void:
	var vis := get_tree().root.get_visible_rect().size
	var flagged := {}
	for r in rows:
		for c in r.clip: flagged[str(c).get_slice(" ", 0)] = true
		for b in r.back: flagged[RegEx.create_from_string("#[0-9]+$").sub(str(b).get_slice(" ", 0), "")] = true
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ct := c as Control
		if not ct.is_visible_in_tree(): continue
		var rx := RegEx.create_from_string("@([A-Za-z0-9]+)@[0-9]+")
		var p := rx.sub(str(ct.get_path()), "@$1@", true)
		if flagged.has(p) or flagged.has(p.get_file()):
			var txt := ""
			if ct is Label: txt = (ct as Label).text.left(60)
			var scr = ct.get_parent().get_script()
			print("[d317] WHO %s %s rect %s kids %d text '%s' parent script %s" % [p, ct.get_class(), str(ct.get_global_rect()), ct.get_child_count(), txt.replace("\n", " | "), scr.resource_path if scr else "-"])
			for k in ct.get_children().slice(0, 8):
				var kt := (k as Label).text.left(50).replace("\n", " | ") if k is Label else ""
				var sc2 = k.get_script()
				print("[d317]     kid %s %s '%s' %s" % [k.get_class(), str((k as Control).get_global_rect()) if k is Control else "", kt, sc2.resource_path.get_file() if sc2 else ""])
