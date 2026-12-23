extends Node
## f788: cutscenes skipped the way a player does it (`--f788-test=<scene>:<when>:<button>[,...]`), checked after each one.
## Drive the story as for t767-test, e.g. batteries' cut_early line with
##   --f788-test=intro:0.6:esc,shift:mid:pad_a,haul:last:mouse
## when: seconds on the scene's clock, `mid`, `last` (the hold fills up in the scene's last quarter second), `tap` (a press too short
## to skip) or `full` (played out: what the others are compared with). button: space, esc, enter, mouse, pad_a, pad_start.
## The button stays down until 0.3 s after the scene, as a thumb does. SETTLE s later the game must be the player's again.
## Ends after the last scene named, or fails at `--f788-secs=<game s>` (900). Exit code 1 on FAIL.

const T767 := preload("res://scripts/systems/zz_t767_test.gd")
const LEN := {intro = 118.8, shift = 57.1, haul = 17.3, broadcast = 75.0, crane_intro = 42.0, outro = 172.9}
const SETTLE := 4.0
const HOLD := 0.7          # cutscenes.gd SKIP_HOLD

var _plan := {}            # scene -> [when, button]
var _todo: Array = []
var _id := ""              # playing now
var _held := ""            # button down now
var _pressed := false      # this scene's press has been made
var _since := -1.0         # s since the last planned scene ended
var _checked := false
var _row := {}
var _t := 0.0
var _cap := 900.0
var _fails := 0
var _errors: Logger

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f788-test="):
			for p in a.substr(12).split(",", false):
				var q := p.split(":"); _plan[q[0]] = [q[1], q[2] if q.size() > 2 else ""]; _todo.append(q[0])
		elif a.begins_with("--f788-secs="): _cap = a.substr(12).to_float()
	if _plan.is_empty(): return
	_errors = T767.Errors.new()
	OS.add_logger(_errors)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	set_process(not _plan.is_empty())
	if _plan.is_empty(): return
	Game.cutscene_started.connect(func(id: String) -> void: _id = id; _pressed = false; _errors.at(_t, "the %s cutscene" % id))
	Game.cutscene_finished.connect(_on_end)
	Snd.line_started.connect(func(id: String, _who: String, _text: String) -> void: if _since >= 0.0: _row.said.append("%.1f %s" % [_since, id]))

func _exit_tree() -> void:
	if _errors: OS.remove_logger(_errors)

func _cs() -> Node: return Game.main.get_node_or_null("Cutscenes") if Game.main else null

func _press(b: String, down: bool) -> void:
	var e: InputEvent
	match b:
		"mouse":
			e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = Vector2(400, 300)
		"pad_a", "pad_start":
			e = InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_A if b == "pad_a" else JOY_BUTTON_START
		_:
			e = InputEventKey.new(); e.keycode = {space = KEY_SPACE, esc = KEY_ESCAPE, enter = KEY_ENTER}[b]; e.physical_keycode = e.keycode
	e.pressed = down
	Input.parse_input_event(e)
	_held = b if down else ""

func _press_at(id: String) -> float:
	var w: String = _plan[id][0]
	if w == "mid" or w == "tap": return LEN[id] * 0.5
	if w == "last": return LEN[id] - HOLD - 0.15
	return w.to_float()

func _on_end(id: String) -> void:
	_id = ""
	if _todo.is_empty() or id != _todo[0]: return
	var cs := _cs()
	_row = {scene = id, said = [], ran = 0.0, black = cs.fade, fade_up = 0.0, jumped = false, shots = Game.combat.shots_fired, paused = false, fade = cs.fade}
	_since = 0.0; _checked = false

func _process(dt: float) -> void:
	_t += dt
	var cs := _cs()
	if cs == null: return
	if _id != "" and _plan.has(_id) and not _pressed and _plan[_id][0] != "full" and cs.playing == _id and not cs.rehearsing and cs.ct >= _press_at(_id):
		_pressed = true; _press(_plan[_id][1], true)
		print("[f788-test] %.1f s: %s, %s down at %.2f" % [_t, _id, _plan[_id][1], cs.ct])
		if _plan[_id][0] == "tap": get_tree().create_timer(0.3).timeout.connect(func() -> void: _press(_held, false))
	if _since >= 0.0:
		_since += dt
		if is_equal_approx(Engine.time_scale, 1.0): _row.ran = _since     # (a hit-stop in the fight that follows is short)
		if _held != "" and _since > 0.3: _press(_held, false)
		if _since < 1.5 and cs.playing == "":
			_row.fade_up = maxf(_row.fade_up, cs.fade - _row.fade); _row.fade = cs.fade       # the picture going dark again
			if Game.player.velocity.y > 3.0: _row.jumped = true
			if get_tree().paused: _row.paused = true
		if _since >= SETTLE: _check(cs)
	elif _t > _cap: _finish()

func _check(cs: Node) -> void:
	_since = -1.0
	var id: String = _todo.pop_front()
	var full: bool = _plan[id][0] == "full"
	var P: Node3D = Game.player
	var dodger: Node = Game.main.get_node_or_null("Dodger")
	var D: Node3D = dodger.get("drone") if dodger else null
	var far := D.global_position.distance_to(P.global_position) if D else INF
	var cam: Camera3D = get_viewport().get_camera_3d()
	var left: Array = Game.main.get_children().filter(func(c: Node) -> bool: return c is Camera3D and c.name.begins_with("CutsceneCam")).map(func(c: Node) -> String: return c.name)
	var st: Node = Game.story
	var shots: int = Game.combat.shots_fired - _row.shots
	print("[f788-state] %s" % JSON.stringify({scene = id, when = _plan[id][0], button = _plan[id][1], black = snappedf(_row.black, 0.01), fade_up = snappedf(_row.fade_up, 0.01),
		jumped = _row.jumped, shots = shots, paused = _row.paused, music = Snd.music_name, track = Snd.track, said = _row.said, voice = Snd.voice_queue, objective = Game.hud.obj_text,
		zone = st.zones[st.index].id if st.index >= 0 and st.index < st.zones.size() else "", active = st.active, at = str(P.global_position.snapped(Vector3.ONE * 0.1)),
		yaw = snappedf(P.face_yaw, 0.1), cam_yaw = snappedf(Game.cam.yaw, 0.1), dodger = snappedf(far, 0.1), dodger_state = str(dodger.get("state")) if dodger else "", dodger_seen = D != null and D.is_visible_in_tree(),
		sub = cs.sub_rt.text if cs.sub.modulate.a > 0.01 else "", hud_sub = Game.hud.sub_text if Game.hud.sub_a > 0.01 else "", time_scale = Engine.time_scale, stale_seek = cs.seek,
		muted = range(AudioServer.bus_count).filter(func(i: int) -> bool: return AudioServer.is_bus_mute(i)).map(func(i: int) -> String: return AudioServer.get_bus_name(i))}))
	var say := func(n: String, ok: bool) -> void:
		print("[f788-test] %s %s (%s %s): %s" % ["PASS" if ok else "FAIL", id, _plan[id][0], _plan[id][1], n])
		if not ok: _fails += 1
	say.call("the gameplay camera is back and the scene's is gone", cam == Game.cam.camera and left.is_empty())
	say.call("Vesk is under control and seen", P.can_process() and not Game.input_locked and P.visible and not get_tree().paused and not _row.paused)
	say.call("Dodger is with him (%.1f m)" % far, D != null and D.is_visible_in_tree() and (far < 8.0 or dodger.state == "crashed"))
	say.call("the HUD shows, and no black, bars or scene subtitle is left", Game.hud.visible and cs.black.color.a < 0.01 and cs.bars < 0.01 and cs.sub.modulate.a < 0.01)
	say.call("time runs, no bus is muted, nothing is left to fast-forward", _row.ran > SETTLE - 1.0 and cs.seek <= 0.0 and not cs.skipping and cs.tracks.is_empty())
	if id == "crane_intro": say.call("nobody announces him once he is there", not _row.said.any(func(l: String) -> bool: return l.ends_with("yard_arena_1")))
	if full: say.call("the picture never went dark again (%.2f)" % _row.fade_up, _row.fade_up < 0.02)
	else:
		say.call("the level came back in the dark, once (%.2f, %.2f)" % [_row.black, _row.fade_up], _row.black > 0.98 and _row.fade_up < 0.02)
		say.call("the held button did nothing in the game (jumped %s, %d shots)" % [_row.jumped, shots], not _row.jumped and shots == 0)
	if _todo.is_empty(): _finish()

func _finish() -> void:
	set_process(false)
	for id: String in _todo: print("[f788-test] FAIL %s never came or never ended" % id); _fails += 1
	_errors.lock.lock()
	for k: String in _errors.found:
		var f: Dictionary = _errors.found[k]
		print("[f788-test] FAIL %d x %s | first in %s | from %s" % [f.n, k, f.during, f.trace]); _fails += 1
	_errors.lock.unlock()
	print("[f788-test] %s after %.0f s of game time" % ["ALL PASS" if _fails == 0 else "%d FAILED" % _fails, _t])
	get_tree().quit(1 if _fails > 0 else 0)
