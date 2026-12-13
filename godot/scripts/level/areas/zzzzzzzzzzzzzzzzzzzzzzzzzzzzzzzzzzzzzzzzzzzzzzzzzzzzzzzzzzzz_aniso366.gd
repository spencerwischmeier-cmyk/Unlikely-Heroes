## aniso366 (textures stay sharp at grazing angles and distance on PC): see scripts/level/aniso366/aniso366.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var A := preload("res://scripts/level/aniso366/aniso366.gd")
	if A.wanted():
		A.run(L)
		var n := Node.new(); n.name = "Aniso366"; n.set_script(A); L.add_child(n)
	if Array(a).any(func(x): return x.begins_with("--aniso366-probe")):
		var p := Node.new(); p.name = "Aniso366Probe"; p.set_script(preload("res://scripts/level/aniso366/aniso366_probe.gd"))
		L.add_child(p)
	if Array(a).any(func(x): return x.begins_with("--aniso366-look=") or x.begins_with("--aniso366-walk=")):
		var v := Node.new(); v.name = "Aniso366View"; v.set_script(preload("res://scripts/level/aniso366/aniso366_view.gd"))
		L.add_child(v)
