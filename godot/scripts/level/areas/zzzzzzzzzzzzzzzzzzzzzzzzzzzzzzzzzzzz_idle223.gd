extends RefCounted
## idle223: idling crowd people look at a neighbour or an open view instead of a wall (scripts/level/idle223/idle223.gd).
## Late file. `--no-idle223` leaves it out, `--idle223-debug` prints what it did, `--idle223-shots=<prefix>` dev stills.
const I := preload("res://scripts/level/idle223/idle223.gd")

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--idle223-shots="):
			var sh: Node = load("res://scripts/level/idle223/idle223_shots.gd").new(); sh.name = "Idle223Shots"
			sh.prefix = a.substr(16)
			L.add_child(sh)
	if not I.on(): return
	var d: Node3D = I.new(); d.name = "Idle223"
	L.add_child(d)
