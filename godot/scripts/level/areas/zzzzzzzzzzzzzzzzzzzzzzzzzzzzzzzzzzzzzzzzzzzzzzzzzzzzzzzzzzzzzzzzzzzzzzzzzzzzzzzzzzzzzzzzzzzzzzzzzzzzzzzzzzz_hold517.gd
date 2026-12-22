extends RefCounted
## hold517: only the debug check (`--hold517-check`) is built here; the hook is in snd.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--hold517-check"): return
	var m := Node.new(); m.set_script(load("res://scripts/level/hold517/hold517_check.gd")); m.name = "Hold517Check"; L.add_child.call_deferred(m)
