extends Node
## firstrun281 probe (`--firstrun281-probe`, a real window: run under xvfb with a clean user:// dir, e.g.
## XDG_DATA_HOME=<empty dir> xvfb-run -s "-screen 0 3440x1440x24" godot --path . -- --title --set260-force-pc
## --no-cutscenes --firstrun281-probe [--fr281-shots=<dir>]). What a first-time PC player gets: screen and window,
## vsync / frame cap, quality preset and GPU, audio, UI that leaves the screen, mouse capture on the first click and a
## pad plugged in after launch. Prints `[fr281] key = value` lines; stills of the title, play, pause and settings.
const PCS := preload("res://scripts/pc_settings.gd")
var M: Node
var shots := ""
var _a := OS.get_cmdline_user_args()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a: if a.begins_with("--fr281-shots="): shots = a.substr(14)
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	_run.call_deferred()

func _w(s: float) -> bool:
	return await preload("res://scripts/level/flake265/flake265.gd").wait(self, s, true, false, true)

func p(k: String, v) -> void: print("[fr281] %s = %s" % [k, v])

func _display(tag: String) -> void:
	var scr := DisplayServer.window_get_current_screen()
	var ss := DisplayServer.screen_get_size(scr); var ur := DisplayServer.screen_get_usable_rect(scr)
	var ws := DisplayServer.window_get_size(); var wp := DisplayServer.window_get_position()
	p(tag + " screens", "%d (window on %d, primary %d)" % [DisplayServer.get_screen_count(), scr, DisplayServer.get_primary_screen()])
	for i in DisplayServer.get_screen_count():
		p(tag + " screen%d" % i, "%s at %s usable %s scale %.2f dpi %d hz %s" % [DisplayServer.screen_get_size(i), DisplayServer.screen_get_position(i), DisplayServer.screen_get_usable_rect(i), DisplayServer.screen_get_scale(i), DisplayServer.screen_get_dpi(i), DisplayServer.screen_get_refresh_rate(i)])
	var mode: int = DisplayServer.window_get_mode()
	p(tag + " window", "%s at %s mode %s" % [ws, wp, ["windowed", "minimized", "maximized", "fullscreen", "exclusive"][mode]])
	var inside := Rect2i(ur).encloses(Rect2i(wp, ws)) or mode >= 3
	p(tag + " window fits the usable screen", "%s (%.0f%% of its width, %.0f%% of its height)" % [inside, 100.0 * ws.x / ss.x, 100.0 * ws.y / ss.y])
	var vp := get_viewport()
	p(tag + " ui (logical) size", "%s aspect %.3f, content scale %s factor %.2f" % [vp.get_visible_rect().size, vp.get_visible_rect().size.x / vp.get_visible_rect().size.y, get_window().content_scale_size, get_window().content_scale_factor])
	p(tag + " vsync", ["off", "on", "adaptive", "mailbox"][DisplayServer.window_get_vsync_mode()])
	p(tag + " max_fps", Engine.max_fps)

func _sync() -> void:
	# xvfb has no window manager: the X window takes the size the game asks for, but the engine's Window never hears
	# back, so the UI would keep laying out for 1600x900. Hand it the real size (a desktop sends this itself).
	if get_window().size != DisplayServer.window_get_size():
		p("window node synced to the X window", "%s -> %s" % [get_window().size, DisplayServer.window_get_size()])
		get_window().size = DisplayServer.window_get_size()

func _gfx() -> void:
	var s: Dictionary = M.settings
	p("preset", "%s (%s)" % [PCS.CHOICES.gfx_preset[int(s.gfx_preset)], s.gfx_preset])
	p("render scale", PCS.CHOICES.render_scale[int(s.render_scale)])
	p("adapter", "%s / %s, type %d, %s" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(), RenderingServer.get_current_rendering_method()])
	p("settings vsync/fps_cap/window", "%s / %s / %s %s" % [s.vsync, s.fps_cap, s.window_mode, s.window_size])
	p("audio", "master %s music %s sfx %s voice %s subs %s" % [s.master, s.music, s.sfx, s.voice, s.subtitles])
	for i in AudioServer.bus_count: if AudioServer.get_bus_name(i) in ["Master", "Music", "SFX", "Voice"]:
		p("bus " + AudioServer.get_bus_name(i), "%.1f dB mute %s" % [AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i)])
	p("audio device", "%s mix %d Hz" % [AudioServer.output_device, AudioServer.get_mix_rate()])

## visible Controls that reach past the screen edge (more than 2 px), under the menus, HUD and cutscene layers
func _offscreen(tag: String) -> void:
	var vr := get_viewport().get_visible_rect().grow(2.0)
	var out: Array = []
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree(): continue
		if n is Control:
			var c := n as Control
			var r := c.get_global_rect()
			if r.size.x > 4 and r.size.y > 4 and c.modulate.a > 0.05 and not vr.encloses(r) and r.size.x < vr.size.x * 1.5:
				if not (c is TextureRect or c is ColorRect) or r.size.x < vr.size.x * 0.9:
					out.append("%s %s" % [c.get_path(), r])
		for ch in n.get_children(): st.append(ch)
	p(tag + " controls past the screen edge", out.size())
	for i in mini(out.size(), 12): p(tag + "   ", out[i])

func _shot(name_: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, name_])

func _run() -> void:
	M = Game.main.get_node("Menus")
	p("user dir", OS.get_user_data_dir())
	p("settings.cfg at probe start", FileAccess.file_exists("user://settings.cfg"))
	if not await _w(4.0): return
	_sync()
	if not await _w(0.5): return
	_display("title"); _gfx()
	p("title mouse mode", Input.mouse_mode)
	p("title ui", "state %s visible %s alpha %.2f fps %d" % [M.state, M.title_root.is_visible_in_tree(), M.title_root.modulate.a, Engine.get_frames_per_second()])
	for i in 60:                    # the title's fade-ins (a software renderer at 1 fps takes a while)
		if M.title_root.modulate.a > 0.95: break
		if not await _w(0.5): return
	if not await _w(2.0): return
	_offscreen("title"); await _shot("title")
	M._start(false)
	if not await _w(5.0): return
	p("play mouse mode (no click yet)", Input.mouse_mode)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = get_viewport().get_visible_rect().size / 2
	Input.parse_input_event(e); await get_tree().process_frame
	var r := e.duplicate(); r.pressed = false; Input.parse_input_event(r)
	if not await _w(0.3): return
	p("play mouse mode after a click", Input.mouse_mode)
	_offscreen("play"); await _shot("play")
	# a pad plugged in after launch (the engine's own signal, as the OS would send it)
	Input.joy_connection_changed.emit(0, true)
	if not await _w(0.5): return
	p("pad plug: hud toast", Game.hud.get("toast_small_text") if Game.hud else "-")
	var be := InputEventJoypadButton.new(); be.device = 0; be.button_index = JOY_BUTTON_A; be.pressed = true
	Input.parse_input_event(be); await get_tree().process_frame
	var br := be.duplicate(); br.pressed = false; Input.parse_input_event(br)
	if not await _w(0.3): return
	p("pad plug: using pad after a press", preload("res://scripts/pad.gd").using)
	M.open_pause()
	if not await _w(0.6): return
	_offscreen("pause"); await _shot("pause")
	M._open_settings()
	if not await _w(0.6): return
	for t in ["display", "graphics"]:
		if t in M.tab_ids:
			M._show_tab(t)
			if not await _w(0.4): return
			_offscreen("settings " + t); await _shot("settings_" + t)
	p("settings.cfg after first session", FileAccess.file_exists("user://settings.cfg"))
	get_tree().quit()
