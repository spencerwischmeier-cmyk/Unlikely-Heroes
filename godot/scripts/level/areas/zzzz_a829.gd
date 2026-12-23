extends RefCounted
## a829 dev tool hook (see scripts/level/a829/a829_log.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--a829="):
			var g: Node = load("res://scripts/level/a829/a829_log.gd").new(); g.name = "A829Log"; L.add_child(g)
			return
		if String(a).begins_with("--a829-all="):
			var g2: Node = load("res://scripts/level/a829/a829_all.gd").new(); g2.name = "A829All"; L.add_child(g2)
			return
		if String(a).begins_with("--a829-cut="):
			var g3: Node = load("res://scripts/level/a829/a829_cut.gd").new(); g3.name = "A829Cut"; L.add_child(g3)
			return
		if String(a).begins_with("--a920="):
			var g4: Node = load("res://scripts/level/a829/a920_probe.gd").new(); g4.name = "A920Probe"; L.add_child(g4)
			return
		if String(a).begins_with("--a951="):
			var g5: Node = load("res://scripts/level/a829/a951_probe.gd").new(); g5.name = "A951Probe"; L.add_child(g5)
			return
		if String(a).begins_with("--a979="):
			var g6: Node = load("res://scripts/level/a829/a979_log.gd").new(); g6.name = "A979Log"; L.add_child(g6)
			return
