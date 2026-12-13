extends RefCounted
## occl363: late file. Adds the occlusion pass (scripts/level/occl363/occl363.gd; PC only) and, with
## --occl363-probe, its logger (occl363_probe.gd).
static func build(L) -> void:
	var O := preload("res://scripts/level/occl363/occl363.gd")
	if O.usable():
		var n := Node.new(); n.set_script(O); n.name = "Occl363"; L.add_child(n)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--occl363-probe"):
			var p := Node.new(); p.set_script(preload("res://scripts/level/occl363/occl363_probe.gd")); p.name = "Occl363Probe"; L.add_child(p)
			break
