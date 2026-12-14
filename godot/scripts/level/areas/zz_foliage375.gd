## foliage375 (plants look full, not like cards), late half: clump turns and rosette normals once every plant is
## built. See scripts/level/foliage375/foliage375.gd (the shaders are patched by areas/aaa_foliage375.gd).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var F := preload("res://scripts/level/foliage375/foliage375.gd")
	if F.wanted(): F.run(L)
	if Array(a).any(func(x): return x.begins_with("--foliage375-probe")):
		var p := Node.new(); p.name = "Foliage375Probe"; p.set_script(preload("res://scripts/level/foliage375/foliage375_probe.gd"))
		L.add_child(p)
