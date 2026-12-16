extends RefCounted
## wrench455: late file. `--wrench455-probe=<tsv>` adds the wrench swing probe (scripts/level/wrench455/wrench455_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wrench455-probe="):
			var n: Node = load("res://scripts/level/wrench455/wrench455_probe.gd").new(); n.name = "Wrench455Probe"
			L.add_child(n)
			break
