extends RefCounted
## unseen528: dev file, the check only (`--unseen528-test`). The look is scripts/level/unseen528/unseen528.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--unseen528-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/unseen528/unseen528_test.gd")); t.name = "Unseen528Test"; L.add_child(t)
