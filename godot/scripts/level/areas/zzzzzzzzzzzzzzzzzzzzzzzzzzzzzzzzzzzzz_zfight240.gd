extends RefCounted
## zfight240: late file. Faces that lie on top of each other and shimmer (z-fighting).
## `--no-zfight240` turns the fixes off. `--zfight240-probe` adds the probe (zfight240_probe.gd).

static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-zfight240"):
		var n: Node = load("res://scripts/level/zfight240/zfight240.gd").new(); n.name = "Zfight240"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zfight240-shots="):
			var sh: Node = load("res://scripts/level/zfight240/zfight240_shots.gd").new(); sh.name = "Zfight240Shots"; L.add_child(sh)
		if a == "--zfight240-probe":
			var p: Node = load("res://scripts/level/zfight240/zfight240_probe.gd").new(); p.name = "Zfight240Probe"; L.add_child(p)
