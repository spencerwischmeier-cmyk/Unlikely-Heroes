extends Node
## t767: the story with its cutscenes ON, watched for every engine error (`--t767-test=<cutscene>[,<cutscene>...]`).
## The other story tests run with --no-cutscenes and count only "SCRIPT ERROR", so w728 (3,303 wind errors round the broadcast
## cutscene) went through nine clean batteries. Drive the story as usual (batteries/short.sh has the exact commands), e.g.
##   godot --headless --fixed-fps 60 --path . -- --no-title --quality=pc --save=t767 --story-auto --story-from=mast
##     --enemy-test=zone --et-bot --et-god --et-stay --t767-test=broadcast,crane_intro
## PASS when each named cutscene started and ended, in that order, Vesk is back under control after the last one, and nothing but the
## errors in HARMLESS was logged on the way. An error is printed once with its count, its first time and what was playing.
## Ends PLAY_ON s of play after the last cutscene, or fails at `--t767-secs=<game s>` (900). Exit code 1 on FAIL.
## `--no-w728` puts the wind errors back: the broadcast run must then FAIL.

const PLAY_ON := 5.0
const REAL := 5.0                 # a scene that ends sooner was skipped (--no-cutscenes ends them at once); the shortest, haul, takes 17 s
const CONTROL_WITHIN := 30.0      # (the Crane Bot's freeze-frame card and landing follow its cutscene)
## logged only by the headless renderer, which keeps no mesh or MultiMesh data to copy (lamp531 and the shape builders)
const HARMLESS := ["different size from the Multimesh", "index_array.is_empty", "Parameter \"t\" is null"]

## Every error the engine or a script reports, from any thread. Never prints from inside the callback.
class Errors extends Logger:
	var lock := Mutex.new()
	var found := {}           # "message @ file:line" -> { n, t, during, trace }
	var harmless := 0
	var clock := 0.0
	var during := "loading"
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, traces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING: return
		var text := code if rationale == "" else rationale
		lock.lock()
		if HARMLESS.any(func(h: String) -> bool: return code.contains(h) or rationale.contains(h)): harmless += 1
		else:
			var key := "%s @ %s:%d %s" % [text, file, line, function]
			if found.has(key): found[key].n += 1
			else:
				var from := ""
				for b in traces:
					if b.get_frame_count() > 0: from = "%s:%d %s" % [b.get_frame_file(0), b.get_frame_line(0), b.get_frame_function(0)]; break
				found[key] = { n = 1, t = clock, during = during, trace = from }
		lock.unlock()
	func at(t: float, what: String) -> void:
		lock.lock(); clock = t; during = what; lock.unlock()

var _want: PackedStringArray = []
var _next := 0                # how many of _want have ended
var _playing := ""
var _began := 0.0
var _errors: Errors
var _t := 0.0
var _cap := 900.0
var _since_last := -1.0       # seconds since the last wanted cutscene ended
var _play_t := 0.0            # seconds of play since then
var _fails := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--t767-test="): _want = a.substr(12).split(",", false)
		elif a.begins_with("--t767-secs="): _cap = a.substr(12).to_float()
	if _want.is_empty(): return
	_errors = Errors.new()
	OS.add_logger(_errors)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(not _want.is_empty())
	if _want.is_empty(): return
	Game.cutscene_started.connect(_on_start)
	Game.cutscene_finished.connect(_on_end)

func _exit_tree() -> void:
	if _errors: OS.remove_logger(_errors)

func _on_start(id: String) -> void:
	_playing = id; _began = _t
	print("[t767-test] %.1f s: %s starts" % [_t, id])

func _on_end(id: String) -> void:
	_playing = ""
	print("[t767-test] %.1f s: %s ended" % [_t, id])
	if _next < _want.size() and id == _want[_next] and _t - _began >= REAL:
		_next += 1
		if _next == _want.size(): _since_last = 0.0

func _control() -> bool:
	return Game.player != null and Game.player.can_process() and not Game.input_locked and _playing == ""

func _process(dt: float) -> void:
	_t += dt
	var st: Node = Game.story
	var zone: String = st.zones[st.index].id if st and st.index >= 0 and st.index < st.zones.size() else "start"
	_errors.at(_t, "the %s cutscene" % _playing if _playing != "" else "play in %s" % zone)
	if _since_last >= 0.0:
		_since_last += dt
		if _control(): _play_t += dt
		if _play_t >= PLAY_ON or _since_last > CONTROL_WITHIN + PLAY_ON: _finish()
	elif _t > _cap: _finish()

func _ok(n: String, ok: bool) -> void:
	print("[t767-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _finish() -> void:
	set_process(false)
	for i in _want.size(): _ok("%s played to its end" % _want[i], i < _next)
	_ok("Vesk is back under control after the last cutscene", _play_t >= PLAY_ON)
	_errors.lock.lock()
	var found := _errors.found.duplicate(true)
	var harmless := _errors.harmless
	_errors.lock.unlock()
	var keys := found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return found[a].n > found[b].n)
	var total := 0
	for k: String in keys:
		total += found[k].n
		print("[t767-test] %d x %s | first at %.1f s in %s%s" % [found[k].n, k, found[k].t, found[k].during, " | from " + found[k].trace if found[k].trace != "" else ""])
	_ok("no engine or script errors (%d, and %d known harmless)" % [total, harmless], total == 0)
	print("[t767-test] %s after %.0f s of game time" % ["ALL PASS" if _fails == 0 else "%d FAILED" % _fails, _t])
	get_tree().quit(1 if _fails > 0 else 0)
