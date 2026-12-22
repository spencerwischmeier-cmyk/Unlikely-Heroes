extends RefCounted
## rail500: `--rail500-probe` leaves every rail beside the edge guards (rail500_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail500-probe"):
			var n: Node = load("res://scripts/level/rail500/rail500_probe.gd").new(); n.name = "Rail500Probe"
			L.add_child(n)
