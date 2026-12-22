extends RefCounted
## rail496: late file, tools only: `--rail496-probe[=out]` adds the rail network probe (rail496_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail496-probe"):
			var n: Node = load("res://scripts/level/rail496/rail496_probe.gd").new(); n.name = "Rail496Probe"
			L.add_child(n)
			break
