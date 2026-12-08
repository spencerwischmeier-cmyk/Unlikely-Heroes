extends RefCounted
## look64: Dock Plaza and Cargo Docks dressing (late file: final coordinates, after life43 and the other look passes,
## before the signs). Live parts in scripts/level/look64/. `--no-look64` leaves it out;
## `--look64-shots=<prefix>[,only=a,b]` saves a free-camera still tour then quits.

const Look := preload("res://scripts/level/look64/look64.gd")

static func build(L) -> void:
	if Look.on(): Look.build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look64-shots="):
			var s: Node = preload("res://scripts/level/look64/look64_shots.gd").new(); s.name = "Look64Shots"
			L.add_child(s)
