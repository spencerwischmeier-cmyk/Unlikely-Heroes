extends RefCounted
## lens573: dev file, the check only (`--lens573-test`). The work is in scripts/level/lens573/lens573.gd, used by cam497.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--lens573-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/lens573/lens573_test.gd")); t.name = "Lens573Test"; L.add_child(t)
