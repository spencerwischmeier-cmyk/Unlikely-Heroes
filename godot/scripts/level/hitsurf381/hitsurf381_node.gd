extends Node
## hitsurf381: builds the hit-point index (PC; ~13 s after the level is up, in slices), hides a scorch mark when what it
## sits on moves, and runs the impact logger (`--hitsurf381-log=<file>`, rows every 10 s).
const H := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
var out := ""
var _t := 0.0

func _ready() -> void:
	process_priority = 10700
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hitsurf381-log="): out = a.substr(17)
	if out != "": H.LOG = true
	H.tracker = self
	_go.call_deferred()

func _go() -> void:
	if not H.ON or preload("res://scripts/device.gd").lite(): return
	var t := 0.0
	while t < 13.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		t += get_process_delta_time()
	await H.index_slices(self)

func _process(dt: float) -> void:
	H.step_marks(dt)
	if out != "":
		_t += dt
		if _t > 10.0:
			_t = 0.0
			var f := FileAccess.open(out, FileAccess.WRITE)
			if f: f.store_string("\n".join(H.log_rows) + "\n#stats\t" + str(H.stats) + "\n"); f.close()

func _exit_tree() -> void:
	if H.tracker == self: H.tracker = null
