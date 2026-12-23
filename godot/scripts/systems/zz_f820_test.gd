extends Node
## f820: a menu left open for a long time, then closed (`--f820-test=<pause|settings|shop>:<minutes>`), e.g.
##   godot --headless --fixed-fps 60 --path . -- --no-title --no-cutscenes --quality=pc --story-from=plaza --at=gizmart --f820-test=shop:30
## PLAY s of play, the menu, then play again. Prints every fifth of the time what could grow; PASS when nothing did, and when the game goes on
## where it stood: place, camera, music, time scale, no pile of sounds or lines that came due under the menu, and Vesk runs.
## Exit code 1 on FAIL.
const P457 := preload("res://scripts/level/pause457/pause457.gd")
const T767 := preload("res://scripts/systems/zz_t767_test.gd")
const PLAY := 20.0
const SETTLE := 60.0        # the menu's own build-up isn't growth: the first reading counts from here

var menu := ""
var secs := 0.0
var t := 0.0
var stage := 0              # play, menu, resumed
var _next := 0.0
var _first := {}
var _last := {}
var _was := {}
var _ending := ""           # the music as the menu closed
var _now := {}
var _begun := {}            # sounds begun in the first second after the menu
var _playing := {}          # instance id of a player -> was playing
var _worst := 0             # most sounds begun in one frame after the menu
var _lines := 0
var _fails := 0
var _errors: Logger
var _from := Vector3.ZERO

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f820-test="): menu = a.substr(12).get_slice(":", 0); secs = a.get_slice(":", 1).to_float() * 60.0
	if menu == "": return
	_errors = T767.Errors.new(); OS.add_logger(_errors)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	set_process(menu != "")
	if menu != "" and DisplayServer.get_name() != "headless": get_tree().root.disable_3d = true     # (software drawing; the menus still show)
	if menu != "": Snd.line_started.connect(func(_a: String, _b: String, _c: String) -> void: _lines += 1)

func _exit_tree() -> void:
	if _errors: OS.remove_logger(_errors)

func _menus() -> Node: return Game.main.get_node("Menus")
func _shop() -> Node:
	for c in Game.main.get_children(): if c.get_script() and String(c.get_script().resource_path).ends_with("/gizmart.gd"): return c
	return null

func _read() -> Dictionary:
	var M := func(i: int) -> float: return Performance.get_monitor(i)
	return {mb = snappedf(M.call(Performance.MEMORY_STATIC) / 1048576.0, 0.01), objects = int(M.call(Performance.OBJECT_COUNT)), nodes = int(M.call(Performance.OBJECT_NODE_COUNT)),
		orphans = int(M.call(Performance.OBJECT_ORPHAN_NODE_COUNT)), tweens = get_tree().get_processed_tweens().size(),
		held = P457._held.size(), due_sounds = P457._later.size(), due_lines = P457._deferred.size(), queue = Snd.voice_queue.size()}

func _state() -> Dictionary:
	return {at = Game.player.global_position, cam = Game.cam.camera.global_position, yaw = Game.cam.yaw, music = Snd.track, scale = Engine.time_scale, hull = Game.combat.hull}

func _ok(n: String, ok: bool) -> void:
	print("[f820-test] %s %s: %s" % ["PASS" if ok else "FAIL", menu, n])
	if not ok: _fails += 1

func _process(dt: float) -> void:
	if Game.player == null: return
	t += dt
	_errors.at(t, ["play", "the menu", "play after the menu"][mini(stage, 2)])
	match stage:
		0:
			if t < PLAY or Game.input_locked: return
			_was = _state()
			if menu == "shop": _shop()._open(0)
			else:
				_menus().open_pause()
				if menu == "settings": _menus()._open_settings()
			stage = 1; t = 0.0; _next = minf(SETTLE, secs * 0.5)
		1:
			if t < _next: return
			_last = _read()
			if _first.is_empty(): _first = _last
			var due := {}
			for p in P457._later: if is_instance_valid(p): due[p.get_meta("n", "?")] = int(due.get(p.get_meta("n", "?"), 0)) + 1
			print("[f820-test] %s %4.1f min %s %s %s" % [menu, t / 60.0, JSON.stringify(_last), Snd.track, due if not due.is_empty() else ""])
			_next += maxf(minf(60.0, secs * 0.5), secs / 5.0)
			if t < secs: return
			if DisplayServer.get_name() != "headless": _ok("the frame rate is limited (%d)" % Engine.max_fps, Engine.max_fps in range(24, 121))
			_count(false); _ending = Snd.track
			if menu == "shop": _shop()._close()
			else:
				if menu == "settings": _menus()._close_settings()
				_menus().close_pause()
			stage = 2; t = 0.0; _lines = 0
		2:
			_count(true)
			if _now.is_empty() and not get_tree().paused and t > 0.05: _now = _state()
			if t < 1.0: return
			var now := _now
			print("[f820-test] begun in the first second: %s" % _begun)
			_ok("nothing grew (%.2f MB, %d objects, %d nodes, %d tweens)" % [_last.mb - _first.mb, _last.objects - _first.objects, _last.nodes - _first.nodes, _last.tweens - _first.tweens],
				secs < 120.0 or _last.mb - _first.mb < 1.0 and _last.objects - _first.objects < 60 and _last.nodes - _first.nodes < 10 and _last.tweens - _first.tweens < 3)
			_ok("no sounds or lines piled up (%d sounds, %d lines, %d queued)" % [_last.due_sounds, _last.due_lines, _last.queue], _last.due_sounds <= 4 and _last.due_lines <= 1 and _last.queue <= _first.queue + 1)
			_ok("the sound comes back calmly (most begun in one frame: %d, lines %d)" % [_worst, _lines], (_worst <= 6 or DisplayServer.get_name() != "headless") and _lines <= 2)     # (a slow drawn frame holds several)
			_ok("Vesk, camera and music are where they were (%.2f m, %.2f m, %s, %s at the end of the menu, %s after)" % [now.at.distance_to(_was.at), now.cam.distance_to(_was.cam), _was.music, _ending, now.music],
				now.at.distance_to(_was.at) < 0.5 and now.cam.distance_to(_was.cam) < 0.5 and now.music in [_ending, _was.music])
			if DisplayServer.get_name() != "headless": _ok("and free again in play (%d)" % Engine.max_fps, Engine.max_fps == 0)
			_ok("time runs and the controls are free", not get_tree().paused and not Game.input_locked and Engine.time_scale > 0.99)
			_from = now.at; Input.action_press("move_forward"); stage = 3; t = 0.0
		3:
			if t < 1.0: return
			Input.action_release("move_forward")
			var d: float = Vector2(Game.player.global_position.x - _from.x, Game.player.global_position.z - _from.z).length()
			_ok("he runs (%.1f m in 1 s)" % d, d > 2.0)
			_errors.lock.lock()
			for k: String in _errors.found: print("[f820-test] FAIL %d x %s | first in %s | from %s" % [_errors.found[k].n, k, _errors.found[k].during, _errors.found[k].trace]); _fails += 1
			_errors.lock.unlock()
			print("[f820-test] %s" % ("ALL PASS" if _fails == 0 else "%d FAILED" % _fails))
			set_process(false); get_tree().quit(1 if _fails > 0 else 0)

## sounds that began since the last frame
func _count(tell: bool) -> void:
	var n := 0
	for arr in [Snd.pool, Snd.pool3]:
		for p in arr:
			var on: bool = p.playing and not p.stream_paused
			if on and not _playing.get(p.get_instance_id(), false):
				n += 1
				if tell: _begun[p.get_meta("n", "?")] = int(_begun.get(p.get_meta("n", "?"), 0)) + 1
			_playing[p.get_instance_id()] = on
	if tell: _worst = maxi(_worst, n)
