## marker369 (world markers and pings sit right, no jitter): see scripts/level/marker369/marker369.gd.
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--marker369-probe")):
		var p := Node.new(); p.name = "Marker369Probe"; p.set_script(preload("res://scripts/level/marker369/marker369_probe.gd"))
		L.add_child(p)
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--marker369-look=")):
		var v := Node.new(); v.name = "Marker369View"; v.set_script(preload("res://scripts/level/marker369/marker369_view.gd"))
		L.add_child(v)
