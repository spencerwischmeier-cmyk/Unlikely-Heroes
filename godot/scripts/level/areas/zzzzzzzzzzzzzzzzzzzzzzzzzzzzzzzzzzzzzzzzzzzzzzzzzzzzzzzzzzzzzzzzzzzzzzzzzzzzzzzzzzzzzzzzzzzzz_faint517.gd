extends RefCounted
## faint517: dev file, the check only (`--faint517-test`). The look is scripts/level/faint517/faint517.gd, used by vfx76.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--faint517-test"): return
	var t := Node.new(); t.set_script(load("res://scripts/level/faint517/faint517_test.gd")); t.name = "Faint517Test"; L.add_child(t)
