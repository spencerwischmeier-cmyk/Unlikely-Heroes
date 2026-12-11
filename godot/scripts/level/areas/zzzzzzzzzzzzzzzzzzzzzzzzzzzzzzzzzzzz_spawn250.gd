extends RefCounted
## spawn250: late file. `--spawn250-probe` adds the spawn checker (scripts/level/spawn250/spawn250_probe.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--spawn250-probe"):
		var p: Node = load("res://scripts/level/spawn250/spawn250_probe.gd").new(); p.name = "Spawn250Probe"
		L.add_child(p)
