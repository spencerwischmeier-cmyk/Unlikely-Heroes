extends RefCounted
## f792 (what Vesk bought survives every way of leaving): see scripts/level/f792/.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f792-test"): var t: Node = load("res://scripts/level/f792/f792_test.gd").new(); t.name = "F792Test"; L.add_child(t)
