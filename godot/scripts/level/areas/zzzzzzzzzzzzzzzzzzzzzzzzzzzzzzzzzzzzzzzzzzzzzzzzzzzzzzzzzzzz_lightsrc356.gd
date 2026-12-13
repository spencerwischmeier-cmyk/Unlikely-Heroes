## lightsrc356 (light comes from where it looks like it should): see scripts/level/lightsrc356/lightsrc356.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if preload("res://scripts/level/lightsrc356/lightsrc356.gd").wanted():
		var f := Node.new(); f.name = "Lightsrc356"; f.set_script(preload("res://scripts/level/lightsrc356/lightsrc356.gd"))
		L.add_child(f)
	if Array(a).any(func(x): return x.begins_with("--lightsrc356-probe")):
		var p := Node.new(); p.name = "Lightsrc356Probe"; p.set_script(preload("res://scripts/level/lightsrc356/lightsrc356_probe.gd"))
		L.add_child(p)
	if Array(a).any(func(x): return x.begins_with("--lightsrc356-look=")):
		var v := Node.new(); v.name = "Lightsrc356View"; v.set_script(preload("res://scripts/level/lightsrc356/lightsrc356_view.gd"))
		L.add_child(v)
