extends RefCounted
## l1082 test (dev only, scripts/level/l1082/l1082_test.gd): `--l1082-test`
static func build(L) -> void:
	if "--l1082-test" in OS.get_cmdline_user_args():
		var n: Node = load("res://scripts/level/l1082/l1082_test.gd").new(); n.name = "L1082Test"; L.add_child(n)
