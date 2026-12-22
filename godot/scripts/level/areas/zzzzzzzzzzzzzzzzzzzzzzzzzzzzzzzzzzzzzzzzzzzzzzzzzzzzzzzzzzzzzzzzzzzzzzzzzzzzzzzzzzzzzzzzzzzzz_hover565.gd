extends RefCounted
## hover565: dev file, the check only (`--hover565-test`). The look is scripts/level/hover565/hover565.gd, used by look64.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--hover565-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/hover565/hover565_test.gd")); t.name = "Hover565Test"; L.add_child(t)
