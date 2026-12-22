extends RefCounted
## img495: late file. Thin batched pieces and cables keep a pixel's width on the PC (level/img495/img495.gd; its shadow and
## texture parts are called from env361's kit). `--no-img495` = off. `--img495-probe=<file>` adds the census.

static func build(L) -> void:
	var I := preload("res://scripts/level/img495/img495.gd")
	if I.wanted("lines"):
		var n: Node = I.new(); n.name = "Img495"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--img495-probe="):
			var p: Node = load("res://scripts/level/img495/img495_probe.gd").new(); p.name = "Img495Probe"; L.add_child(p)
