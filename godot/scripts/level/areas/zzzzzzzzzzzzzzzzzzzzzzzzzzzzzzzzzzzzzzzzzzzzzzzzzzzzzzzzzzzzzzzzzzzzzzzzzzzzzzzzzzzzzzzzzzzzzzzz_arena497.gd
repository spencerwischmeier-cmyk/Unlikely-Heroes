extends RefCounted
## arena497's check (scripts/level/arena497/arena497_log.gd): only with `--arena497-log`. The fix itself is one hook in systems/hazards.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--arena497-log"): return
	var n: Node = load("res://scripts/level/arena497/arena497_log.gd").new()
	n.name = "Arena497Log"; L.add_child(n)
