extends RefCounted
## fix185: visual pass 2 regressions (see scripts/level/fix185/fix185.gd). `--no-fix185` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-fix185"): return
	var n: Node = load("res://scripts/level/fix185/fix185.gd").new(); n.name = "Fix185"; n.L = L; L.add_child(n)
