extends RefCounted
## boom368: late file. Adds the big-hit pass (scripts/level/boom368/boom368.gd; PC only) and, with --boom368-probe,
## its logger (boom368_probe.gd).
static func build(L) -> void:
	var B := preload("res://scripts/level/boom368/boom368.gd")
	if B.usable():
		var n := Node.new(); n.set_script(B); n.name = "Boom368"; L.add_child(n)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--boom368-probe"):
			var p := Node.new(); p.set_script(preload("res://scripts/level/boom368/boom368_probe.gd")); p.name = "Boom368Probe"; L.add_child(p)
			break
