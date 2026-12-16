extends RefCounted
## drop458: late file. `--drop458-what=` / `--drop458-trace=` add the drop458 probe (scripts/level/drop458/drop458_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--drop458-what=") or a.begins_with("--drop458-trace="):
			var n: Node = load("res://scripts/level/drop458/drop458_probe.gd").new(); n.name = "Drop458Probe"
			L.add_child(n)
			break
