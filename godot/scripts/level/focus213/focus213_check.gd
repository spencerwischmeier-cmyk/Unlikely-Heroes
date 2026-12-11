extends Node
## focus213: pause / focus-loss probe (`--focus213-check`, with `--no-title --story-auto --snd-log --l210-pace=10,15
## --lines210-log`). As story-auto walks the level it stops in each state (fight, set piece / lift, cutscene, story
## beat talk, side job, shop) and: holds W and a pad rumble, sends the app a focus-out, tries to pause (Esc), waits
## PAUSE s, then checks what moved, spoke, spawned or kept sounding while paused, and whether W / rumble stuck after.
## Prints "[f213] <state> ..." lines; "[f213] ISSUE" marks a problem.

const PAUSE := 4.0
var M: Node
var done := {}
var busy := false
var lines_in_pause: Array = []
var spawned_in_pause := 0
var toasts_in_pause := 0
var in_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Snd.line_started.connect(func(id, _s, _t): if in_pause: lines_in_pause.append(id))
	get_tree().node_added.connect(func(n): if in_pause and n.is_in_group("bots"): spawned_in_pause += 1)

func _process(_dt: float) -> void:
	if busy: return
	if M == null: M = Game.main.get_node_or_null("Menus")
	var st = Game.story
	if st == null or Game.player == null or M == null: return
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	var sp: Node = Game.main.get_node_or_null("Setpieces")
	var sb: Node = Game.main.get_node_or_null("StoryBeats")
	var jobs: Node = Game.main.get_node_or_null("SideJobs")
	var gz: Node = Game.main.get_node_or_null("Gizmart")
	var state := ""
	if cs and str(cs.playing) != "" and float(cs.get("ct")) > 3.0: state = "cutscene_" + str(cs.playing)
	elif sb and sb.get("busy") and Snd.talking(): state = "beat_talk"
	elif sp and not (sp.run as Dictionary).is_empty() and float(sp.run.get("t", 0.0)) > 2.0: state = "setpiece_" + str(sp.run.get("id", "?"))
	elif st.active and st.alive.size() > 0 and float(st.get("wave_age")) > 2.0: state = "fight_" + st.current_id()
	if state == "" and not done.has("job") and jobs and st.index >= 4 and not st.active:
		state = "job"
	if state == "" and not done.has("shop") and gz and st.index >= 5 and not st.active and not gz.kiosks.is_empty():
		state = "shop"
	if state == "" or done.has(state) or (state.begins_with("fight_") and done.keys().filter(func(k): return k.begins_with("fight_")).size() >= 4): return
	done[state] = true
	busy = true
	_probe(state, jobs, gz)

func _snap() -> Dictionary:
	var pl: Node3D = Game.player
	var bots := 0.0
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D: bots += (b as Node3D).global_position.length()
	var loops := []
	for n in Snd.loops: if (Snd.loops[n] as AudioStreamPlayer).playing and (Snd.loops[n] as AudioStreamPlayer).get_meta("on", false): loops.append(n)
	var p3 := 0
	for p in Snd.pool3: if p.playing and not p.stream_paused: p3 += 1
	var p2 := 0
	for p in Snd.pool: if p.playing: p2 += 1
	var c = Game.combat
	return { pos = pl.global_position, bots = bots, hull = c.hull if c else 0, nuts = Game.nuts(), idx = Game.story.index,
		wave = Game.story.wave, alive = Game.story.alive.size(), loops = loops, p3 = p3, p2 = p2,
		voice = Snd.talking() and not Snd.voice_player.stream_paused, vpos = Snd.voice_player.get_playback_position() if Snd.voice_player else 0.0, music = Snd.music_players.any(func(m): return m.playing) if "music_players" in Snd else false }

func _probe(state: String, jobs: Node, gz: Node) -> void:
	if state == "job":
		if jobs.pads.has("sprint"):
			Game.player.global_position = (jobs.pads.sprint.pos as Vector3) + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return
		jobs._start("sprint")
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.5): return
		if (jobs.run as Dictionary).is_empty(): print("[f213] job: could not start a job"); busy = false; return
	if state == "shop":
		var k: Dictionary = gz.kiosks[0]
		Game.player.global_position = (k.front as Vector3) + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
		gz._open(0)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	var job_t: float = float(jobs.run.get("t", -1.0)) if jobs and not (jobs.run as Dictionary).is_empty() else -1.0
	# hold W, rumble the pad
	var w := InputEventKey.new(); w.physical_keycode = KEY_W; w.keycode = KEY_W; w.pressed = true
	Input.parse_input_event(w)
	var Pad = load("res://scripts/pad.gd")
	Pad.using = true; Pad.last_device = 0
	Input.start_joy_vibration(0, 0.6, 0.8, 2.0)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	# lose focus
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var auto_paused: bool = get_tree().paused
	var held_after_focus := Input.is_action_pressed("move_forward")
	var rumble_after_focus := Input.get_joy_vibration_strength(0).length() > 0.0
	# pause (as Esc would), unless the focus loss already did
	var was_menu: String = M.state
	if not get_tree().paused:   # a real Esc press, through the input system (so every pause handler sees it)
		var k := InputEventKey.new(); k.keycode = KEY_ESCAPE; k.physical_keycode = KEY_ESCAPE; k.pressed = true
		Input.parse_input_event(k); await get_tree().process_frame
		k = k.duplicate(); k.pressed = false; Input.parse_input_event(k); await get_tree().process_frame
	var paused: bool = get_tree().paused
	var s0 := _snap()
	lines_in_pause.clear(); spawned_in_pause = 0
	in_pause = true
	var t0 := Time.get_ticks_msec()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, PAUSE, true, false, true): return
	in_pause = false
	var s1 := _snap()
	var job_t1: float = float(jobs.run.get("t", -1.0)) if jobs and not (jobs.run as Dictionary).is_empty() else -1.0
	print("[f213] %s: auto-paused on focus loss %s, paused %s (menu '%s'->'%s'), W held after focus loss %s, rumble after focus loss %s" % [
		state, auto_paused, paused, was_menu, M.state, held_after_focus, rumble_after_focus])
	print("[f213] %s: during %.1f s pause: moved %.2f m, bots moved %.2f, hull %s->%s, nuts %d->%d, zone %d->%d wave %d->%d alive %d->%d, lines %s, spawned %d, job t %.2f->%.2f" % [
		state, (Time.get_ticks_msec() - t0) / 1000.0, (s1.pos as Vector3).distance_to(s0.pos), absf(s1.bots - s0.bots), s0.hull, s1.hull, s0.nuts, s1.nuts,
		s0.idx, s1.idx, s0.wave, s1.wave, s0.alive, s1.alive, lines_in_pause, spawned_in_pause, job_t, job_t1])
	print("[f213] %s: sound during pause: loops %s, 3D one-shots %d, 2D one-shots %d, voice %s, music %s" % [state, s1.loops, s1.p3, s1.p2, s1.voice, s1.music])
	if paused:
		if (s1.pos as Vector3).distance_to(s0.pos) > 0.05 or absf(s1.bots - s0.bots) > 0.05: print("[f213] ISSUE %s: things moved while paused" % state)
		if not lines_in_pause.is_empty(): print("[f213] ISSUE %s: lines started while paused %s" % [state, lines_in_pause])
		if spawned_in_pause > 0 or s1.idx != s0.idx or s1.wave != s0.wave: print("[f213] ISSUE %s: story advanced / bots spawned while paused" % state)
		if job_t >= 0.0 and absf(job_t1 - job_t) > 0.2: print("[f213] ISSUE %s: job clock ran while paused" % state)
		if s1.voice: print("[f213] ISSUE %s: a cast line kept playing while paused" % state)
	# release focus-loss state, unpause
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	if state == "shop": gz._close()
	elif M.state == "pause": M.close_pause()
	var p0: Vector3 = Game.player.global_position
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.6): return
	var still_held := Input.is_action_pressed("move_forward")
	var drift := Game.player.global_position.distance_to(p0)
	var rum := Input.get_joy_vibration_strength(0).length() > 0.0
	print("[f213] %s: after unpause: W still held %s, moved %.2f m in 0.6 s, rumble still on %s" % [state, still_held, drift, rum])
	if still_held: print("[f213] ISSUE %s: W stuck after focus loss" % state)
	if rum: print("[f213] ISSUE %s: rumble kept going through focus loss / pause" % state)
	var r := w.duplicate(); r.pressed = false; Input.parse_input_event(r)
	Input.stop_joy_vibration(0); Pad.using = false
	if state == "job" and jobs.has_method("_end"): pass
	busy = false
