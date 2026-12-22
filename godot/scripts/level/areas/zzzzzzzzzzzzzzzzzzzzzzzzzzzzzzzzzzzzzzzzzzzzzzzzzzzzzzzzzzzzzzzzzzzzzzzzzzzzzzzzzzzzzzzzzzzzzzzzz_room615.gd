extends RefCounted
## room615: late file (after env361's). Rooms behind env361's windows (scripts/level/room615/room615.gd); the ticket booth's and the
## gantry cab's are done in routes_look.gd kit(). `--no-room615` = off, `--room615-log` names what changed.
## Dev: `--room615-shots=<prefix>` stills of every changed window, before (with `--no-room615`) or after (tools/room615_shots.gd).
static func build(L) -> void:
	preload("res://scripts/level/room615/room615.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room615-shots="):
			var s := Node.new(); s.set_script(load("res://scripts/level/room615/tools/room615_shots.gd")); s.name = "Room615Shots"; L.add_child(s)
