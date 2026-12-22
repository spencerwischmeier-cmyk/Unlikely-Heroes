extends RefCounted
## stray510: dev file, the check only (`--stray510-test`). The fix is scripts/level/stray510/stray510.gd, used by vfx76, air150 and light75.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--stray510-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/stray510/stray510_test.gd")); t.name = "Stray510Test"; L.add_child(t)
