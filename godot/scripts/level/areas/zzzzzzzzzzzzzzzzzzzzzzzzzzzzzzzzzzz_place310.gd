extends RefCounted
## place310: pickups that sat inside or behind things (scripts/level/place310/). Late file.
## `--no-place310` leaves the placement nudges out; `--place310-probe=<prefix>` checks every placed pickup (dev).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--place310-probe="):
			var p: Node = load("res://scripts/level/place310/place310_probe.gd").new(); p.name = "Place310Probe"
			L.add_child(p)
	const P := preload("res://scripts/level/place310/place310.gd")
	if P.on(): P.build(L)
