extends RefCounted
## f888 test (dev only, scripts/level/f888/f888_test.gd): `--f888-test[=case,case]`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f888-test"):
			var t: Node = load("res://scripts/level/f888/f888_test.gd").new(); t.name = "F888Test"; L.add_child(t); return
