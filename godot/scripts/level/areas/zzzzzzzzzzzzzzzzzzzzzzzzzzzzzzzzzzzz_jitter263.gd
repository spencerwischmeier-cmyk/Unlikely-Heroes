extends RefCounted
## jitter263: late file. `--jitter263-probe` adds the motion smoothness checker (scripts/level/jitter263/jitter263_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--jitter263-probe"):
		var p: Node = load("res://scripts/level/jitter263/jitter263_probe.gd").new(); p.name = "Jitter263Probe"
		L.add_child(p)
