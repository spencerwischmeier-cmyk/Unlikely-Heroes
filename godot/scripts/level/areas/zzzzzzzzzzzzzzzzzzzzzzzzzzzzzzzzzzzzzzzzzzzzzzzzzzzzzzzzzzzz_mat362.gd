## mat362 (no surface looks plasticky, flat or stretched): see scripts/level/mat362/mat362.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if preload("res://scripts/level/mat362/mat362.gd").wanted():
		var f := Node.new(); f.name = "Mat362"; f.set_script(preload("res://scripts/level/mat362/mat362.gd"))
		L.add_child(f)
	if Array(a).any(func(x): return x.begins_with("--mat362-probe")):
		var p := Node.new(); p.name = "Mat362Probe"; p.set_script(preload("res://scripts/level/mat362/mat362_probe.gd"))
		L.add_child(p)
	if Array(a).any(func(x): return x.begins_with("--mat362-look=")):
		var v := Node.new(); v.name = "Mat362View"; v.set_script(preload("res://scripts/level/mat362/mat362_view.gd"))
		L.add_child(v)
