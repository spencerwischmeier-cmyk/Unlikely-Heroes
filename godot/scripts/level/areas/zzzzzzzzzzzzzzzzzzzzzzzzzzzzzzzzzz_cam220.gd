extends RefCounted
## cam220: late file. Fight camera in the later fights (terrace to the Crane Bot arena), built on cam187's director
## (scripts/level/cam187/cam187.gd, `--no-cam220` for this part). `--cam220-sweep` adds the area sweep probe (dev only).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--cam220-sweep") or OS.get_cmdline_user_args().has("--cam220-low"):
		var t: Node = load("res://scripts/level/cam220/cam220_probe.gd").new(); t.name = "Cam220Probe"
		L.add_child(t)
