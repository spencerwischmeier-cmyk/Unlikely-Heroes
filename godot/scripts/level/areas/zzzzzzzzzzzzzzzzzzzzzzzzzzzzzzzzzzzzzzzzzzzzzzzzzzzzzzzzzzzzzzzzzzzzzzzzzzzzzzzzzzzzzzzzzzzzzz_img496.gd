extends RefCounted
## img496: late file. Fine close-up detail on the surfaces Vesk passes closest to, PC only (level/img496/img496.gd).
## `--no-img496` = off. `--img496-probe=<file> --img496-routes=<dir>` adds the census.

static func build(L) -> void:
	var I := preload("res://scripts/level/img496/img496.gd")
	if I.wanted():
		var n: Node = I.new(); n.name = "Img496"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--img496-probe="):
			var p: Node = load("res://scripts/level/img496/img496_probe.gd").new(); p.name = "Img496Probe"; L.add_child(p)
