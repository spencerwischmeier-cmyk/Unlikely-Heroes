extends RefCounted
## bed520: only the debug check (`--bed520-check`) is built here; the hooks are in sound495.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--bed520-check"): return
	var m := Node.new(); m.set_script(load("res://scripts/level/bed520/bed520_check.gd")); m.name = "Bed520Check"; L.add_child.call_deferred(m)
