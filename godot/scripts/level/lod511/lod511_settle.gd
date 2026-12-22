extends Node
## lod511b: fills in the far versions the workers have finished, about a millisecond of them a frame.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
var _t := 0.0
var _worst := 0.0
var _first := true
var _log := OS.get_cmdline_user_args().has("--lod511-log")
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS       # (the title screen pauses the level)
func _process(dt: float) -> void:
	_t += dt
	if _first and _log: print("[lod511] first frame %.2f s after launch, %s" % [Time.get_ticks_msec() / 1000.0, str(L511.stats)])
	_first = false
	if not L511.pending.is_empty():
		var t0 := Time.get_ticks_usec(); L511.settle(); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_worst = maxf(_worst, ms)
		if _log and L511.pending.is_empty(): print("[lod511] all filled in at %.1f s: %s, %d with far versions, longest step %.1f ms" % [_t, str(L511.stats), L511.made.size(), _worst])
func _exit_tree() -> void: L511.settle(0, true)                      # nothing is left running when the level goes
