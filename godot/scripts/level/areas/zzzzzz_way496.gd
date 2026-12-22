extends RefCounted
## way496 (Ping and markers in free roam): scripts/level/way496/. `--way496-probe[=out]` on a copy of a finished save (dev).
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--way496-probe")):
		var p := Node.new(); p.name = "Way496Probe"; p.set_script(load("res://scripts/level/way496/way496_probe.gd"))
		L.add_child(p)
