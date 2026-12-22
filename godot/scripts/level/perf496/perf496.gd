extends RefCounted
## perf496 (2026-12-22): the script time of fly339, clean106_z and craft452, cut without changing what they do (they were
## the costliest scripts added since perf289). `--no-perf496` turns every cut off.
##   MAP    fly339's map of the level for hornets took 2.5 ms of every frame for its first 40-60 s: the triangle sampling
##          is done on a worker thread now, the main thread keeps the rays, the mesh reads and the merge.
##   PAIRS  clean106's z-fight pass took 2 ms of every frame for ~17 s: a worker thread lists the pairs of pieces that can
##          touch, the main thread runs the old test on those only.
##   CARS   craft452's sky cars: each car's place worked out once a frame, last frame's order kept while it holds.
##   LANES  craft452's lane lift: one ~300 ms frame a few seconds after a load, on a worker thread now; while the lanes
##          rise only the lifted points of their curves are moved.
##   FAR    craft452's far airships: typed records, and only the boxes near the 10 m of lane they are on.
## Worker threads on the PC tier only (THREAD); phones and web keep the old slices, with the CARS and FAR cuts.
## `--perf496-check` does the old work next to the new and prints "[perf496-check] {what: [checks, differences]}" at exit;
## `--perf496-log` prints the main-thread time of each part.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf496")
static var LOG: bool = OS.get_cmdline_user_args().has("--perf496-log")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--perf496-check")
## work that may go on a worker thread: PC only (a web build has no threads: the pool would run it whole, in one frame)
static var THREAD: bool = ON and preload("res://scripts/device.gd").tier() == "pc" and not OS.has_feature("web")
static var checks := {}    # what -> [checks, differences]
static func check(what: String, same: bool) -> void:
	_hook()
	var c: Array = checks.get(what, [0, 0]); c[0] += 1; if not same: c[1] += 1
	checks[what] = c
static var _sec := {}      # section -> [us, calls, first frame, last frame, worst us]
static var _hooked := false
static func spent(what: String, t0: int) -> void:
	var us := Time.get_ticks_usec() - t0; var f := Engine.get_process_frames()
	_hook()
	var s: Array = _sec.get(what, [0, 0, f, f, 0])
	s[0] += us; s[1] += 1; s[3] = f; s[4] = maxi(s[4], us); _sec[what] = s
static func _hook() -> void:
	if _hooked: return
	_hooked = true
	(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(_print)
static func _print() -> void:
	if CHECK: print("[perf496-check] %s" % [checks])
	for k in _sec: print("[perf496] %-16s total %.1f ms, %d calls, %.0f us each, worst %.1f ms, frames %d-%d" % [k, _sec[k][0] / 1000.0, _sec[k][1], float(_sec[k][0]) / _sec[k][1], _sec[k][4] / 1000.0, _sec[k][2], _sec[k][3]])
