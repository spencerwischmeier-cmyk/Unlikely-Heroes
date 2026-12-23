extends Node
## f849: the window loses the focus (alt-tab) during a cutscene and gets it back: `--f849-test=<scene>:<when>[:<button>][,...]`, one trip per
## scene. Drive the story as for t767-test.
## when: `load` (the opening's loading screen, away until it is done and AWAY s more), `dip` (the picture still going dark before the
## scene), seconds on the scene's clock, `mid`, `last` (0.4 s before its end) or `fade` (a skip just went through).
## button: mouse, esc or pad_a is down as the window goes and is let go where the game can't see it.
## While away nothing in the scene may move (the flybys heard over the city, AudioDirector, go on); 1 s after the return it must be 1 s further, unskipped; SETTLE s after its end the game
## must be the player's. Ends after the last scene named, or fails at `--f849-secs=<game s>` (420). Exit code 1 on FAIL.

const T767 := preload("res://scripts/systems/zz_t767_test.gd")
const F788 := preload("res://scripts/systems/zz_f788_test.gd")
const AWAY := 6.0
const SETTLE := 4.0

var _plan := {}            # scene -> [when, button]
var _todo: Array = []
var _id := ""              # playing now
var _st := ""              # "" waiting, "hold" button down, "away", "back" (1 s after), "over" (scene done, settling)
var _s := 0.0              # s in this state
var _out := {}             # what the scene was like as the window went
var _t := 0.0
var _cap := 420.0
var _fails := 0
var _skipped := false
var _errors: Logger
var _said: Array = []

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f849-test="):
			for p in a.substr(12).split(",", false):
				var q := p.split(":"); _plan[q[0]] = [q[1], q[2] if q.size() > 2 else ""]; _todo.append(q[0])
		elif a.begins_with("--f849-secs="): _cap = a.substr(12).to_float()
	if _plan.is_empty(): return
	_errors = T767.Errors.new()
	OS.add_logger(_errors)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	set_process(not _plan.is_empty())
	if _plan.is_empty(): return
	Game.cutscene_started.connect(func(id: String) -> void: _id = id; _errors.at(_t, "the %s cutscene" % id))
	Game.cutscene_finished.connect(_on_end)
	Snd.line_started.connect(func(id: String, _who: String, _text: String) -> void: _said.append(id))

func _exit_tree() -> void:
	if _errors: OS.remove_logger(_errors)

func _cs() -> Node: return Game.main.get_node_or_null("Cutscenes") if Game.main else null

func _say(n: String, ok: bool) -> void:
	var id: String = _todo[0]
	print("[f849-test] %s %s (%s %s): %s" % ["PASS" if ok else "FAIL", id, _plan[id][0], _plan[id][1], n])
	if not ok: _fails += 1

func _press(b: String, down: bool) -> void:
	var e: InputEvent
	match b:
		"mouse": e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = Vector2(400, 300)
		"pad_a": e = InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_A
		_: e = InputEventKey.new(); e.keycode = KEY_ESCAPE; e.physical_keycode = KEY_ESCAPE
	e.pressed = down
	Input.parse_input_event(e)

func _focus(on: bool) -> void:
	var root := get_tree().root
	if on:
		root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN); root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	else:
		# the engine lets go of the keys and the pad as the window goes, not of the mouse
		var b: String = _plan[_todo[0]][1]
		if b != "" and b != "mouse": _press(b, false); Input.flush_buffered_events()
		root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT); root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)

## what must stand still while nobody watches
func _state(cs: Node) -> Dictionary:
	var v: AudioStreamPlayer = Snd.voice_player
	var o := { ct = cs.ct, playing = cs.playing, fade = cs.fade, bars = cs.bars, skipping = cs.skipping, skip_hold = cs.skip_hold, sub = cs.sub_rt.text, sub_a = cs.sub.modulate.a, loading = cs.loading != null,
		cam = cs.cam.global_transform if is_instance_valid(cs.cam) else Transform3D(), said = _said.size(), music = Snd.music_name,
		voice = v.stream.resource_path.get_file() if v and v.playing and v.stream else "", voice_at = v.get_playback_position() if v and v.playing else 0.0, at = {} }
	var stack: Array = [Game.main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and (n as Node3D).is_visible_in_tree(): o.at[n.get_instance_id()] = (n as Node3D).global_transform
		if n != Game.level and n.name != &"AudioDirector": stack.append_array(n.get_children())
	return o

func _due(cs: Node, w: String) -> bool:
	if w == "load": return cs.loading != null and cs.loading.progress > 0.3
	if cs.playing != _id or cs.rehearsing or cs.loading != null: return false
	if w == "dip": return cs.fade > 0.2
	if w == "fade": return cs.skipping
	var at: float = F788.LEN[_id] * 0.5 if w == "mid" else (F788.LEN[_id] - 0.4 if w == "last" else w.to_float())
	return cs.scene != null and cs.ct >= at

func _process(dt: float) -> void:
	_t += dt; _s += dt
	var cs := _cs()
	if cs == null or _todo.is_empty(): return
	if _t > _cap: _finish(); return
	var w: String = _plan[_todo[0]][0]; var b: String = _plan[_todo[0]][1]
	match _st:
		"":
			if _id != _todo[0]: return
			if w == "fade" and not cs.skipping and cs.scene != null and not cs.rehearsing and cs.ct > 5.0 and cs.loading == null: cs._skip(); return
			if _due(cs, w):
				if b != "": _press(b, true)
				_go("hold")
		"hold":
			if _s < (0.3 if b != "" else 0.0) and w != "fade": return
			_skipped = cs.skipping
			_focus(false); _out = {}
			print("[f849-test] %.1f s: %s, window gone at %.2f, saying '%s'" % [_t, _id, cs.ct, cs.sub_rt.text.left(40)])
			_go("away")
		"away":
			if _out.is_empty() and _s > 0.1 and not cs.loading != null: _out = _state(cs); _s = 0.1
			if cs.loading != null: _s = 0.0
			if _s < AWAY: return
			var now := _state(cs)
			_compare(now)
			_out = now
			_focus(true); _go("back")
		"back":
			if _s < 1.0: return
			if _skipped: _back_from_skip(cs); return
			var now := _state(cs)
			var ran: float = now.ct - _out.ct if now.playing == _out.playing else 1.0
			_say("goes on where it stood, nothing skipped (%.2f s on, held %.2f)" % [ran, now.skip_hold], w in ["dip", "last"] or absf(ran - 1.0) < 0.1 and not now.skipping)
			_say("the held button doesn't count any more", b == "" or now.skip_hold < 0.05 and not now.skipping)
			_say("the line goes on", _out.voice == "" or now.voice != _out.voice or now.voice_at > _out.voice_at + 0.01)
			if b == "mouse": _press(b, false)
			_go("end" if _id == _todo[0] else "over")
		"over":
			if _s >= SETTLE: _check(cs)

func _go(s: String) -> void: _st = s; _s = 0.0

func _back_from_skip(cs: Node) -> void:
	var m: Node = Game.main.get_node_or_null("Menus")
	_say("the skip ended behind the pause menu", cs.playing == "" and m.state == "pause")
	if m.state == "pause": m.close_pause()
	_go("over")

func _compare(now: Dictionary) -> void:
	if _skipped: return
	var moved: Array[String] = []
	for id: int in _out.at:
		var n := instance_from_id(id) as Node3D
		if n == null or not now.at.has(id): continue
		if not (now.at[id] as Transform3D).origin.is_equal_approx((_out.at[id] as Transform3D).origin): moved.append(String(Game.main.get_path_to(n)).right(60))
	_say("its clock stood still (%.2f to %.2f), %s" % [_out.ct, now.ct, now.playing], is_equal_approx(_out.ct, now.ct) and now.playing == _todo[0] and (_plan[_todo[0]][0] != "load" or now.ct < 0.5))
	_say("nobody moved (%d: %s)" % [moved.size(), ", ".join(moved.slice(0, 4))], moved.is_empty() and now.cam.is_equal_approx(_out.cam))
	_say("picture and subtitle stay (fade %.2f to %.2f, '%s')" % [_out.fade, now.fade, now.sub.left(30)], is_equal_approx(_out.fade, now.fade) and _out.sub == now.sub and is_equal_approx(_out.sub_a, now.sub_a))
	_say("no line ran on or started ('%s' %.2f to '%s' %.2f, %d new)" % [_out.voice, _out.voice_at, now.voice, now.voice_at, now.said - _out.said],
		now.said == _out.said and (_out.voice == "" or now.voice in ["", _out.voice] and now.voice_at < _out.voice_at + 0.1))
	_say("the music is the same (%s)" % now.music, now.music == _out.music)
	_say("the game waits too", get_tree().paused)

func _on_end(id: String) -> void:
	_id = ""
	if _todo.is_empty() or id != _todo[0]: return
	if _st == "end": _go("over")
	elif not _st in ["away", "back"]: _say("the window never went (%s)" % _st, false); _todo.pop_front(); _go("")

func _check(cs: Node) -> void:
	var P: Node3D = Game.player
	_say("Vesk is under control and seen afterwards", P.can_process() and not Game.input_locked and P.visible and not get_tree().paused and get_viewport().get_camera_3d() == Game.cam.camera)
	_say("no black, bars or subtitle is left", cs.black.color.a < 0.01 and cs.bars < 0.01 and cs.sub.modulate.a < 0.01 and Game.hud.visible)
	_todo.pop_front(); _go("")
	if _todo.is_empty(): _finish()

func _finish() -> void:
	set_process(false)
	for id: String in _todo: print("[f849-test] FAIL %s never came or never ended (%s)" % [id, _st]); _fails += 1
	_errors.lock.lock()
	for k: String in _errors.found:
		var f: Dictionary = _errors.found[k]
		print("[f849-test] FAIL %d x %s | first in %s | from %s" % [f.n, k, f.during, f.trace]); _fails += 1
	_errors.lock.unlock()
	print("[f849-test] %s after %.0f s of game time" % ["ALL PASS" if _fails == 0 else "%d FAILED" % _fails, _t])
	get_tree().quit(1 if _fails > 0 else 0)
