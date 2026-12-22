extends RefCounted
## sound495: late file. Adds the area soundscape pass (scripts/level/sound495/sound495.gd; PC only) and, with
## --sound495-probe / --sound495-inv, its dev recorder (sound495_probe.gd).
static func build(L) -> void:
	var S := preload("res://scripts/level/sound495/sound495.gd")
	if S.usable():
		var n := Node.new(); n.set_script(S); n.name = "Sound495"; n.set("L", L); L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sound495-probe") or a.begins_with("--sound495-inv"):
			var p := Node.new(); p.set_script(load("res://scripts/level/sound495/sound495_probe.gd")); p.name = "Sound495Probe"; L.add_child(p)
			break
