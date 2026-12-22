extends RefCounted
## spawn521: only the debug check (`--spawn521-check`) is built here; the hooks are in enemy.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--spawn521-check"): return
	var m := Node.new(); m.set_script(load("res://scripts/level/spawn521/spawn521_check.gd")); m.name = "Spawn521Check"; L.add_child.call_deferred(m)
