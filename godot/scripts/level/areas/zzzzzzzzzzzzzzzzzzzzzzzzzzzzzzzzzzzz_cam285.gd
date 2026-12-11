extends RefCounted
## cam285: late file. `--cam285-probe` adds the tight-spot camera checker (scripts/level/cam285/cam285_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--cam285-probe"):
		var p: Node = load("res://scripts/level/cam285/cam285_probe.gd").new(); p.name = "Cam285Probe"
		L.add_child(p)
