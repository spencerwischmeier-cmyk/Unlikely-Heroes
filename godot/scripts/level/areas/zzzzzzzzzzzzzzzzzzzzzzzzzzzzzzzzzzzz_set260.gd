extends RefCounted
## set260: late file. `--set260-probe` adds the mid-game settings checker (scripts/level/set260/set260_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--set260-probe"):
		var p: Node = load("res://scripts/level/set260/set260_probe.gd").new(); p.name = "Set260Probe"
		L.add_child(p)
