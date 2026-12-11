extends RefCounted
## shadow253: late file. Shadow cleanliness on the PC, Forward+ only (level/shadow253/shadow253.gd): sun cascade
## blending, contact shadows for reactive/event props, no self-shadow slivers from flat floor markings.
## `--no-shadow253` turns it off (A/B on the PC), `--shadow253-log` prints every change, `--shadow253-force`
## runs it on gl_compatibility for test stills. `--shadow253-probe [--shadow253-each]` adds the probe.

static func build(L) -> void:
	var S = load("res://scripts/level/shadow253/shadow253.gd")
	if S.wanted():
		var n: Node = S.new(); n.name = "Shadow253"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--shadow253-probe":
			var p: Node = load("res://scripts/level/shadow253/shadow253_probe.gd").new(); p.name = "Shadow253Probe"; L.add_child(p)
