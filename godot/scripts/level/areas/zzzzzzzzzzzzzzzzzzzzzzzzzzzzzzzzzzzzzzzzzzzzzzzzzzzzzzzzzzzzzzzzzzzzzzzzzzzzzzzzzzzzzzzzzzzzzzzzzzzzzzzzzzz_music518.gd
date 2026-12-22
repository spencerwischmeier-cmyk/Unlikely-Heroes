extends RefCounted
## music518: only the debug check (`--music518-check`) is built here; the hooks are in snd.gd and audio_director.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--music518-check"): return
	var m := Node.new(); m.set_script(load("res://scripts/level/music518/music518_check.gd")); m.name = "Music518Check"; L.add_child.call_deferred(m)
