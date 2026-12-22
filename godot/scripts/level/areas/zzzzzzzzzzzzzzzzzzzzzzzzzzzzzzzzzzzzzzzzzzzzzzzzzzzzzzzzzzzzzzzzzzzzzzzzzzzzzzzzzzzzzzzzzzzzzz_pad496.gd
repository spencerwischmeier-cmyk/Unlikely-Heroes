extends RefCounted
## pad496: late file. PS5 pad, round 2: menus, rumble, button pictures (scripts/level/pad496/). `--no-pad496` = off. Dev: `--pad496-probe=<parts>`, `--pad496-log=<tsv>`.
const P := preload("res://scripts/level/pad496/pad496.gd")
static func build(L) -> void:
	if P.ON:
		var n := P.new(); n.name = "Pad496"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad496-log="):
			P._log = FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if P._log: P._log.store_line("t\tsize\told_dist\tdist\tseen\told\tnew")
		if a.begins_with("--pad496-probe"):
			var p: Node = load("res://scripts/level/pad496/pad496_probe.gd").new(); p.name = "Pad496Probe"; L.add_child(p)
