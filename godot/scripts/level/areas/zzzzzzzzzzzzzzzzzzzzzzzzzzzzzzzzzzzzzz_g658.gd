extends RefCounted
## g658: late file. Painted pools of light under and behind lamps that lit nothing (g658/g658.gd). `--g658-probe=<file>` writes the lamp census, `--g658-dump=<dir>` saves corners for stills.
static func build(L) -> void:
	preload("res://scripts/level/g658/g658.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g658-probe="):
			var p: Node = load("res://scripts/level/g658/g658_probe.gd").new(); p.name = "G658Probe"; L.add_child(p)
		if a.begins_with("--g658-dump="):
			var q: Node = load("res://scripts/level/g658/g658_dump.gd").new(); q.name = "G658Dump"; L.add_child(q)
		if a.begins_with("--g658-walls="):
			var w: Node = load("res://scripts/level/g658/g658_walls.gd").new(); w.name = "G658Walls"; L.add_child(w)
