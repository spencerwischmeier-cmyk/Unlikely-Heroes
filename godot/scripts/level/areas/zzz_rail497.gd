extends RefCounted
## rail497: late file (needs one of areas.gd LATE prefixes, so it runs after zz_wayfind.gd has its halos up): halos for the rails that were locked at build time, and the
## probe (`--rail497-probe[=out]`, rail497_probe.gd).
static func build(L) -> void:
	preload("res://scripts/level/rail497/rail497.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail497-probe"):
			var n: Node = load("res://scripts/level/rail497/rail497_probe.gd").new(); n.name = "Rail497Probe"
			L.add_child(n)
			break
