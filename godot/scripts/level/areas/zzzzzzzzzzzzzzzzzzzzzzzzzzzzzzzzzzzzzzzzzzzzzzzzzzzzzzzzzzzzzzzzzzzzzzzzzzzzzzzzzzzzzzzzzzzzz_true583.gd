extends RefCounted
## true583: dev file, the check only (`--true583-test`). The work is in scripts/level/true583/true583.gd, used where each colour is made.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--true583-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/true583/true583_test.gd")); t.name = "True583Test"; L.add_child(t)
