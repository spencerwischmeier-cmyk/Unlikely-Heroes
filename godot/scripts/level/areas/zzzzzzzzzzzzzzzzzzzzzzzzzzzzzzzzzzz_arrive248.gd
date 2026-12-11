extends RefCounted
## arrive248: the first 30-60 s after arriving in each later story area (scripts/level/arrive248/). Late file.
## `--no-arrive248` leaves the runtime fixes out; `--arrive248-probe --a248-zone=<id>` plays an arrival as a new player (dev).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-arrive248"):
		var lv: Node = load("res://scripts/level/arrive248/arrive248_live.gd").new(); lv.name = "Arrive248Live"
		L.add_child(lv)
	if OS.get_cmdline_user_args().has("--arrive248-probe"):
		var p: Node = load("res://scripts/level/arrive248/arrive248_probe.gd").new(); p.name = "Arrive248Probe"
		L.add_child(p)
