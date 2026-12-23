extends RefCounted
## f785's test (scripts/level/f785/), only with --f785-test.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--f785-test"): return
	var t: Node = load("res://scripts/level/f785/f785_test.gd").new(); t.L = L; L.add_child(t)
