## `--g659-test`: the dev check of doors the camera hides whole (scripts/level/g659/g659_test.gd). Nothing in play.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--g659-test"): return
	var t: Node = load("res://scripts/level/g659/g659_test.gd").new(); t.name = "G659Test"; L.add_child(t)
