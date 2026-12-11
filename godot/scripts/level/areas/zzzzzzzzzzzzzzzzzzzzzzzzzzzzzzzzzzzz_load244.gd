extends RefCounted
## load244: late file. `--load244-log` adds the launch-to-control probe (scripts/level/load244/load244_log.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--load244-log"):
		var p: Node = load("res://scripts/level/load244/load244_log.gd").new(); p.name = "Load244Log"
		L.add_child(p)
