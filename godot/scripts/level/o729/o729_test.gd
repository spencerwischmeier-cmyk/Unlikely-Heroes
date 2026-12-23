extends Node
## o729's own check: `--title --o729-test` (headless or on a display, without --fixed-fps).
## Walks title -> left alone -> a key -> window left -> settings cap -> play -> pause and prints PASS / FAIL, exit 1 on FAIL.
## `--o729-test-break`: the limit is never applied (the test has to fail).
var N: Node
var fails := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	N = get_parent()
	if OS.get_cmdline_user_args().has("--o729-test-break"): N.set_process(false)
	_run()

func ok(what: String, got: int, want: int) -> void:
	if got != want: fails += 1
	print("[o729-test] %s %s: %d (want %d)" % ["PASS" if got == want else "FAIL", what, got, want])

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func key() -> void:
	var e := InputEventKey.new(); e.keycode = KEY_F13; e.pressed = true; Input.parse_input_event(e)

## frames drawn in a real second
func rate() -> int:
	var t := Time.get_ticks_usec(); var f := Engine.get_process_frames()
	while Time.get_ticks_usec() - t < 2000000: await get_tree().process_frame
	return roundi((Engine.get_process_frames() - f) / ((Time.get_ticks_usec() - t) / 1000000.0))

func _run() -> void:
	while not N._menu_up() : await get_tree().process_frame
	var m: Node = N.M
	await get_tree().create_timer(4.0, true).timeout
	while N._busy(): await get_tree().process_frame       # (warm500's own run comes first)
	var own: int = N.player_cap
	var menu: int = N.menu_rate(DisplayServer.screen_get_refresh_rate())
	print("[o729-test] menu '%s', screen %.1f Hz, vsync %d, player's cap %d" % [m.state, DisplayServer.screen_get_refresh_rate(), DisplayServer.window_get_vsync_mode(), own])
	key(); await frames(3)
	ok("title", Engine.max_fps, menu)
	print("[o729-test] title: %d frames a second" % await rate())
	N.last_input -= int(N.LEFT * 1000.0) + 1; await frames(2)
	ok("title left alone", Engine.max_fps, N.LEFT_FPS)
	print("[o729-test] title left alone: %d frames a second" % await rate())
	key(); await frames(3)
	ok("a key brings it back", Engine.max_fps, menu)
	var w := Node.new(); add_child(w); N.warming(w); await frames(2)
	ok("the warm-up is running", Engine.max_fps, own)
	w.free(); await frames(2)
	ok("the warm-up is done", Engine.max_fps, menu)
	w = Node.new(); add_child(w); N.warming(w); N._warm_t -= int(N.WARM_MAX * 1000.0) + 1; await frames(2)
	ok("a warm-up that never ends", Engine.max_fps, menu)
	N.notification(NOTIFICATION_APPLICATION_FOCUS_OUT); await frames(2)
	ok("another window in front", Engine.max_fps, N.LEFT_FPS)
	N.notification(NOTIFICATION_APPLICATION_FOCUS_IN); await frames(2)
	ok("back in the game's window", Engine.max_fps, menu)
	for cap in [1, 3, 0]:       # 60 (the same as the menu's on a 60 Hz screen), 144, none
		m._open_settings(); await frames(2)
		m._set_opt("fps_cap", cap)
		if DisplayServer.get_name() == "headless": preload("res://scripts/level/set260/set260.gd").display(m.settings)   # (the menu skips it there)
		await frames(2)
		var fps: int = preload("res://scripts/systems/pc127.gd").FPS_CAPS[cap]
		ok("settings, cap %d" % fps, Engine.max_fps, mini(menu, fps) if fps > 0 else menu)
		var was: String = m.state; m.state = ""; get_tree().paused = false; await frames(2)
		ok("no menu, cap %d" % fps, Engine.max_fps, fps)
		m.state = was; await frames(2)
	Engine.max_fps = 45; await frames(2)
	ok("a lower cap wins", Engine.max_fps, 45)
	m.state = ""; get_tree().paused = false; await frames(2); ok("and stays in play", Engine.max_fps, 45)
	Engine.max_fps = 0; await frames(2)
	print("[o729-test] no menu: %d frames a second" % await rate())
	m.state = "pause"; get_tree().paused = true; await frames(2); ok("pause menu", Engine.max_fps, menu)
	print("[o729-test] %s" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails))
	get_tree().quit(1 if fails else 0)
