extends Node
## focus329: alt-tab / focus loss logger (`--focus329-log=<situation>`). The situation is title, calm, fight, boss,
## cutscene, menu, downed (knockout fade) or hitstop (slow-mo). For each away time in `--focus329-away=1,20,300`, the
## logger does this:
##  1. Holds W + fire and a pad rumble, then sends the app a focus-out (both notifications, as Windows does on
##     alt-tab).
##  2. Stays away that long. `--focus329-stall=<ms>` also blocks the main loop once while away, the way a minimize,
##     a window drag or a sleeping GPU can.
##  3. Comes back (focus-in) and clicks into the window to take focus back (left press + release).
##  4. If the pause menu is up, it clicks Resume.
## What it reports:
##  - while away: did the game pause, and what moved (Vesk, bots, hull, waves, wave timer, cutscene clock, music);
##  - on return: mouse mode, shots fired by the refocus click, held actions, time scale, the first frame's delta, the
##    fastest bot step in one frame, voice/music state, master mute.
## `--focus329-drag=<ms>` adds a stall with no focus loss (dragging the window by its title bar).
## Each trial prints one "[f329] row" line; "[f329] ISSUE" marks a problem. `--focus329-quit` quits when done.

var sit := "calm"
var aways: Array = [1.0, 20.0]
var stall_ms := 0
var drag_ms := 0
var et: Node = null
var M: Node = null
var max_dt := 0.0
var watch_dt := false
var bot_step := 0.0
var last_bp := {}
var boss_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--focus329-log="): sit = a.get_slice("=", 1)
		elif a.begins_with("--focus329-away="): aways = Array(a.get_slice("=", 1).split(",")).map(func(x): return float(x))
		elif a.begins_with("--focus329-stall="): stall_ms = int(a.get_slice("=", 1))
		elif a.begins_with("--focus329-drag="): drag_ms = int(a.get_slice("=", 1))
	_run.call_deferred()

func _t(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _process(dt: float) -> void:
	if watch_dt:
		max_dt = maxf(max_dt, dt)
		for b in _bots():
			var id: int = b.get_instance_id()
			var p: Vector3 = (b as Node3D).global_position
			if last_bp.has(id): bot_step = maxf(bot_step, p.distance_to(last_bp[id]))
			last_bp[id] = p
	if et == null and OS.get_cmdline_user_args().has("--et-bot"):
		for c in get_tree().root.find_children("*", "Node", true, false):
			if c.get_script() and String(c.get_script().resource_path).ends_with("zz_enemy_test.gd"): et = c; break
	if et and et.process_mode != Node.PROCESS_MODE_DISABLED and Game.story and Game.story.active:
		et.process_mode = Node.PROCESS_MODE_DISABLED
		for a in InputMap.get_actions():
			if not String(a).begins_with("ui_") and Input.is_action_pressed(a): Input.action_release(a)
	if et and Game.combat and Game.combat.hull < Game.combat.max_hull * 0.5 and not get_tree().paused:
		Game.combat.hull = Game.combat.max_hull

func _bots() -> Array:
	var out := []
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(b) and b is Node3D and not b.get("dead"): out.append(b)
	return out

func _snap() -> Dictionary:
	var st = Game.story
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var bp := {}
	for b in _bots(): bp[b.get_instance_id()] = (b as Node3D).global_position
	var mp: float = -1.0
	for mpl in Snd.music_players:
		if is_instance_valid(mpl) and mpl.playing and not mpl.stream_paused and mpl.volume_db > -40.0: mp = maxf(mp, mpl.get_playback_position())
	return {
		pos = Game.player.global_position if Game.player else Vector3.ZERO,
		bots = bp, n = bp.size(),
		hull = float(Game.combat.hull) if Game.combat else 0.0,
		wave = int(st.get("wave")) if st and "wave" in st else -1,
		idx = int(st.index) if st else -1,
		delay = float(st.wave_delay) if st else 0.0,
		ct = float(cs.ct) if cs and str(cs.playing) != "" else -1.0,
		cut = str(cs.playing) if cs else "",
		shots = _pshots(),
		music = mp,
		voice = Snd.voice_player.playing and not Snd.voice_player.stream_paused if Snd.voice_player else false,
		ts = Engine.time_scale,
	}

func _moved(a: Dictionary, b: Dictionary) -> float:
	var m := 0.0
	for id in a.bots: if b.bots.has(id): m = maxf(m, (a.bots[id] as Vector3).distance_to(b.bots[id]))
	return m

func _ready_for() -> bool:
	if Game.main == null: return false
	M = Game.main.get_node_or_null("Menus")
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	match sit:
		"title": return M != null and str(M.state) == "title"
		"cutscene": return cs != null and str(cs.playing) != "" and float(cs.ct) > 3.0 and not bool(cs.get("rehearsing")) and float(cs.get("seek")) <= 0.0
		"boss":
			if get_tree().get_nodes_in_group("boss").is_empty(): boss_t = 0.0
			else: boss_t += 0.25
			return M != null and str(M.state) == "" and not Game.input_locked and boss_t > 4.0
		"fight", "downed", "hitstop", "blackout":
			return Game.story != null and Game.story.active and Game.story.alive.size() > 0 and float(Game.story.wave_age) > 2.0 and str(M.state) == ""
		_: return Game.player != null and M != null and str(M.state) == "" and not Game.input_locked and (cs == null or str(cs.playing) == "")

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while not _ready_for():
		await _t(0.25)
		if Time.get_ticks_msec() - t0 > 400000: print("[f329] ISSUE never reached situation ", sit); _end(); return
	await _t(1.0)
	print("[f329] baseline held [%s] et %s" % [",".join(_held()), str(et.process_mode) if et else "-"])
	if drag_ms > 0 and sit != "title": await _drag()
	for away in aways:
		if not _ready_for():
			var w0 := Time.get_ticks_msec()
			while not _ready_for() and Time.get_ticks_msec() - w0 < 120000: await _t(0.25)
		await _trial(float(away))
		await _t(3.0)
	_end()

func _end() -> void:
	print("[f329] done ", sit)
	if OS.get_cmdline_user_args().has("--focus329-quit"): get_tree().quit()

func _drag() -> void:
	var a := _snap()
	watch_dt = true; max_dt = 0.0; bot_step = 0.0; last_bp.clear()
	await _t(0.3)
	var pre_step := bot_step; bot_step = 0.0
	OS.delay_msec(drag_ms)
	await _t(1.0)
	watch_dt = false
	var b := _snap()
	print("[f329] row %s drag %d ms: first dt %.2f s, bot step in one frame %.2f m (before %.2f), wave timer %.2f -> %.2f, hull %.0f -> %.0f" % [
		sit, drag_ms, max_dt, bot_step, pre_step, a.delay, b.delay, a.hull, b.hull])

func _trial(away: float) -> void:
	# the moment: hold W and fire (and a rumble), as a player mid-action
	if sit == "menu" and M and str(M.state) == "": M.open_pause(); await _t(0.4)
	if Game.player and not get_tree().paused:
		Input.action_press("move_forward"); Input.action_press("fire")
	Input.start_joy_vibration(0, 0.6, 0.8, 3.0)
	if sit == "hitstop": FX.hitstop = 0.4; FX.slow_t = 0.6; FX.slow_scale = 0.35
	if sit == "downed": Game.player_downed.emit(); await _t(0.25)
	if sit == "blackout": Game.player_downed.emit(); await _t(0.75)   # the knockout's black: input locked, Esc can't pause
	await _t(0.15)
	var ts_out := Engine.time_scale
	var mouse_pre := Input.mouse_mode
	var a := _snap()
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _t(0.1)
	var paused := get_tree().paused
	var menu := (str(M.state) + (" prev_mouse %d" % int(M.prev_mouse) if "prev_mouse" in M else "")) if M else "-"
	var mouse_out := Input.mouse_mode
	var held_out := _held()
	var bus_mute := AudioServer.is_bus_mute(0)
	var ts_away := Engine.time_scale
	# a pad press while another window has focus (the pad on the desk, a game in the other window): Cross / A
	await _t(0.3)
	var st0 := str(M.state) if M else "-"
	var pz0 := get_tree().paused
	var pa := InputEventJoypadButton.new(); pa.device = 0; pa.button_index = JOY_BUTTON_A; pa.pressed = true
	Input.parse_input_event(pa)
	await _t(0.1)
	var pu := pa.duplicate(); pu.pressed = false; Input.parse_input_event(pu)
	await _t(0.1)
	var pad_did := "" if (str(M.state) if M else "-") == st0 else "%s->%s" % [st0, str(M.state)]
	if pad_did == "" and pz0 and not get_tree().paused: pad_did = "unpaused"
	if stall_ms > 0:
		await _t(minf(away * 0.5, 2.0))
		OS.delay_msec(stall_ms)
		await _t(maxf(away - minf(away * 0.5, 2.0) - 0.1, 0.05))
	else:
		await _t(maxf(away - 0.6, 0.05))
	var b := _snap()
	# back: focus in, then the click that takes the window back
	watch_dt = true; max_dt = 0.0; bot_step = 0.0; last_bp.clear()
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await get_tree().process_frame
	var dt_back := max_dt
	var shots0 := _pshots()
	var click := InputEventMouseButton.new(); click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true
	click.position = get_viewport().get_visible_rect().size * Vector2(0.5, 0.3); click.global_position = click.position
	Input.parse_input_event(click)
	await _t(0.12)
	var up := click.duplicate(); up.pressed = false; Input.parse_input_event(up)
	await _t(0.5)
	var shots_click := _pshots() - shots0
	var menu_back := str(M.state) if M else "-"
	var mouse_back := Input.mouse_mode
	# resume as the player would (the Resume button)
	if M and str(M.state) == "pause": M.close_pause()
	elif M and str(M.state) == "settings": M._close_settings(); await _t(0.2); M.close_pause()
	var p0: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	var s0 := _pshots()
	await _t(1.0)
	watch_dt = false
	var c := _snap()
	var walked: float = (Game.player.global_position - p0).length() if Game.player else 0.0
	var fired := _pshots() - s0
	var held_back := _held()
	if et: held_back.append("et_pm=%d" % et.process_mode)
	Input.stop_joy_vibration(0)
	var rum := Input.get_joy_vibration_strength(0).length() > 0.0
	print("[f329] row %s away %.0f s%s: mouse before %d, paused %s menu '%s' mouse %d ts %.2f->%.2f held-after-out [%s] mute %s | while away: bots moved %.1f m (%d->%d), hull %.0f->%.0f, wave %d->%d idx %d->%d, wave timer %.2f->%.2f, cut %s %.1f->%.1f s, music %.1f->%.1f, voice %s->%s, Vesk moved %.2f m | back: first dt %.2f s, menu '%s', mouse %d, click shots %d, after resume mouse %d ts %.2f, walked %.2f m fired %d held [%s], bot step max %.2f m/frame, voice %s, music %s" % [
		sit, away, (" stall %d ms" % stall_ms) if stall_ms > 0 else "", mouse_pre, paused, menu, mouse_out, ts_out, ts_away, ",".join(held_out), bus_mute,
		_moved(a, b), a.n, b.n, a.hull, b.hull, a.wave, b.wave, a.idx, b.idx, a.delay, b.delay, a.cut, a.ct, b.ct, a.music, b.music, a.voice, b.voice,
		(a.pos as Vector3).distance_to(b.pos),
		dt_back, menu_back, mouse_back, shots_click, Input.mouse_mode, Engine.time_scale, walked, fired, ",".join(held_back), bot_step, c.voice, c.music >= 0.0])
	print("[f329] pad %s: a pad press while away %s" % [sit, ("did " + pad_did) if pad_did != "" else "did nothing"])
	if pad_did != "": print("[f329] ISSUE %s: a pad press in another window reached the game (%s)" % [sit, pad_did])
	if shots_click > 0: print("[f329] ISSUE %s: the click that took the window back fired %d shot(s)" % [sit, shots_click])
	if walked > 1.0: print("[f329] ISSUE %s: Vesk walked %.1f m after coming back with no key held" % [sit, walked])
	if fired > 0: print("[f329] ISSUE %s: fired %d shot(s) after coming back with no button held" % [sit, fired])
	if Engine.time_scale < 0.99 and sit != "downed": print("[f329] ISSUE %s: time scale %.2f a second after resuming" % [sit, Engine.time_scale])
	if Game.player and not get_tree().paused and mouse_pre == Input.MOUSE_MODE_CAPTURED and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and sit in ["calm", "fight", "boss", "menu", "hitstop"] \
		and not OS.get_cmdline_user_args().has("--no-capture"):
		print("[f329] ISSUE %s: mouse not captured after resuming (mode %d)" % [sit, Input.mouse_mode])
	if a.ct >= 0.0 and b.ct - a.ct > 1.0: print("[f329] ISSUE %s: the cutscene ran %.1f s while the window was away" % [sit, b.ct - a.ct])
	if not paused and _moved(a, b) > 2.0 and sit in ["fight", "boss", "downed", "hitstop"]: print("[f329] ISSUE %s: the fight ran on while away" % sit)
	if rum: print("[f329] ISSUE %s: rumble stuck" % sit)

func _held() -> Array:
	var out := []
	for a in InputMap.get_actions():
		if not String(a).begins_with("ui_") and Input.is_action_pressed(a): out.append(String(a))
	return out

func _pshots() -> int:
	var n := 0
	if Game.combat and "fired" in Game.combat:
		for k in Game.combat.fired: n += int(Game.combat.fired[k])
	return n
