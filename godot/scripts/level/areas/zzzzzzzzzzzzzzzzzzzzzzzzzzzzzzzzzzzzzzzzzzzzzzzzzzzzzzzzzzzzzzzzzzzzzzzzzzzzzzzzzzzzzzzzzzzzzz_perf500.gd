extends RefCounted
## perf500: late file: no between-ticks smoothing for what is placed every drawn frame (scripts/level/perf500/). PC only.
## `--perf500-census` (debug): what the engine spends a frame.
static func build(L) -> void:
	var S := preload("res://scripts/level/perf500/perf500.gd")
	if S.ON: var n := S.new(); n.name = "Perf500"; n.L = L; L.add_child(n)
	if OS.get_cmdline_user_args().has("--perf500-census"):
		var c: Node = load("res://scripts/level/perf500/perf500_census.gd").new(); c.name = "Perf500Census"; L.add_child(c)
