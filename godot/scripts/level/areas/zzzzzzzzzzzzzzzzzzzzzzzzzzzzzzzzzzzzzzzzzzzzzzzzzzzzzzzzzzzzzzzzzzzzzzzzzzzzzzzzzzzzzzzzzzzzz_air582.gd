extends RefCounted
## air582: dev file, the check only (`--air582-test`). The work is in scripts/level/air582/air582.gd, used by look64.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--air582-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/air582/air582_test.gd")); t.name = "Air582Test"; L.add_child(t)
