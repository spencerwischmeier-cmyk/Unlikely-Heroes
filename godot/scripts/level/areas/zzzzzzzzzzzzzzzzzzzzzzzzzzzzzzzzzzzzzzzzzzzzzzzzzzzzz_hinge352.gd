extends RefCounted
## hinge352: late file. Things that open, shut, spin or slide look solid doing it (level/hinge352; `--no-hinge352` off).
## `--hinge352-probe[=file]` adds the mover probe.
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--hinge352-probe"):
		var p := Node.new(); p.name = "Hinge352Probe"
		p.set_script(load("res://scripts/level/hinge352/hinge352_probe.gd"))
		L.add_child.call_deferred(p)
