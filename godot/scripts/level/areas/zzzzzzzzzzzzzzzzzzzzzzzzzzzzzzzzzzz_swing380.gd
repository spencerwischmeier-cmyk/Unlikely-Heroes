extends RefCounted
## swing380: late file. Dev probe only (`--swing380-probe`, scripts/level/swing380/swing380_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--swing380-probe"):
		var p: Node = load("res://scripts/level/swing380/swing380_probe.gd").new(); p.name = "Swing380Probe"; L.add_child(p)
