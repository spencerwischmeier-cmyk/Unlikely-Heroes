extends RefCounted
## decal358: late file. Decals sit flush and never stretch (scripts/level/decal358/). `--no-decal358` turns the fixes off,
## `--decal358-probe[=out.tsv]` runs the audit (decal358_probe.gd).

static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if not a.has("--no-decal358"):
		var n: Node = load("res://scripts/level/decal358/decal358.gd").new(); n.name = "Decal358"; L.add_child(n)
	for x in a:
		if x.begins_with("--decal358-shots="): var sh: Node = load("res://scripts/level/decal358/decal358_shots.gd").new(); sh.name = "Decal358Shots"; L.add_child(sh)
		if x == "--decal358-probe" or x.begins_with("--decal358-probe="):
			var p: Node = load("res://scripts/level/decal358/decal358_probe.gd").new(); p.name = "Decal358Probe"; L.add_child(p)
