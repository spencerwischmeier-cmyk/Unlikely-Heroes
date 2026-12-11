extends RefCounted
## firstrun281: late file. `--firstrun281-probe` adds the first-launch checker (scripts/level/firstrun281/firstrun281_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--firstrun281-probe"):
		var p: Node = load("res://scripts/level/firstrun281/firstrun281_probe.gd").new(); p.name = "FirstRun281Probe"
		L.add_child(p)
