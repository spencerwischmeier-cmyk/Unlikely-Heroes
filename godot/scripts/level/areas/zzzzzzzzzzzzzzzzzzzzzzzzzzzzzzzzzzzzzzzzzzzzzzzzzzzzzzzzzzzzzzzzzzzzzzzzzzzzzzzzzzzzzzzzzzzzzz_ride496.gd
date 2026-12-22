extends RefCounted
## ride496: the Tow Line lift's way back to Pier C after a reset (scripts/level/ride496/). Late file.
## Dev: `--ride496-log`, `--ride496-case=fall,ko` (ride496_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--ride496-log" or a.begins_with("--ride496-case="):
			var g := Node.new(); g.set_script(load("res://scripts/level/ride496/ride496_probe.gd")); g.name = "Ride496Probe"
			L.add_child(g)
			break
