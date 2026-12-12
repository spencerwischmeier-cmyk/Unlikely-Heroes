extends RefCounted
## ground316: props that float above or sink into what they stand on (scripts/level/ground316/). Late file.
## `--ground316-probe=<prefix>` measures every resting piece (dev; run with --no-batch).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ground316-probe="):
			var p: Node = load("res://scripts/level/ground316/ground316_probe.gd").new(); p.name = "Ground316Probe"
			L.add_child(p)
	const G := preload("res://scripts/level/ground316/ground316.gd")
	if G.on(): G.build(L)
