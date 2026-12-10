extends RefCounted
## perf193: late file. PC CPU cost cuts (per-frame script work moved to timers / distance gates; live parts in
## scripts/level/perf193/). `--no-perf193` leaves them all out. `--perf193-prof` adds the A/B CPU profiler
## (scripts/level/perf193/perf193_prof.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--perf193-prof") or OS.get_cmdline_user_args().has("--p193-census"):
		var P: Node = load("res://scripts/level/perf193/perf193_prof.gd").new(); P.name = "Perf193Prof"; L.add_child(P)
	if OS.get_cmdline_user_args().has("--no-perf193"): return
	var M: Node = load("res://scripts/level/perf193/audio_mask.gd").new(); M.name = "Perf193AudioMask"; L.add_child(M)
