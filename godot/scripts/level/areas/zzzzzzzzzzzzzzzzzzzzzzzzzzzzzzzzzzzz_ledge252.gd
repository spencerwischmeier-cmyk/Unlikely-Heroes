extends RefCounted
## ledge252: late file. `--ledge252-probe` adds the ledge grab checker (scripts/level/ledge252/ledge252_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--ledge252-probe"):
		var p: Node = load("res://scripts/level/ledge252/ledge252_probe.gd").new(); p.name = "Ledge252Probe"
		L.add_child(p)
