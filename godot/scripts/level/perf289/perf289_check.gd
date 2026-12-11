extends Node
## perf289 check (`--perf289-check[=secs]`): after the given game time (default 120 s) prints how many perf289 checks ran
## and how many found a difference from the old code (mix233's list, lights226's skipped items), then quits.
const P := preload("res://scripts/level/perf289/perf289.gd")
var secs := 120.0
var t := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf289-check="): secs = float(a.substr(16))
func _process(dt: float) -> void:
	t += dt
	if t < secs: return
	print("[perf289] check: %d checks, %d differences" % [P.checks, P.misses])
	set_process(false)
	get_tree().quit()
