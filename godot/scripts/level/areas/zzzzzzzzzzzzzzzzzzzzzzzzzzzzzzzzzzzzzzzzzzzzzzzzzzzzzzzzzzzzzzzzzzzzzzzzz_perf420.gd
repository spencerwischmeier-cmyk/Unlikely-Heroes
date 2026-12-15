extends RefCounted
## perf420: CPU cost audit after the 3xx/4xx layers (scripts/level/perf420/). `--no-perf420` turns its fixes off.
## With `--perf193-prof` it also adds perf420_frames.gd (per-frame script time and frame-time percentiles).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--perf193-prof"):
		var F: Node = load("res://scripts/level/perf420/perf420_frames.gd").new(); F.name = "Perf420Frames"; L.add_child(F)
