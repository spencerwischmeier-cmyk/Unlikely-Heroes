extends RefCounted
## g652: late file. The townsfolk's small steps (scripts/level/g652/g652.gd), and dev only `--g652-probe=<tsv>`, which measures the
## feet and hands of the people at their spots.
static func build(L) -> void:
	var G = load("res://scripts/level/g652/g652.gd")
	if G.ON:
		var g: Node = G.new(); g.name = "G652"; L.add_child(g)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g652-probe="):
			var n := Node.new(); n.set_script(load("res://scripts/level/g652/g652_probe.gd")); n.name = "G652Probe"; L.add_child(n)
