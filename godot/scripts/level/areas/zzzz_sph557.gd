extends RefCounted
## sph557 (far versions for plain spheres): see scripts/level/sph557/sph557.gd. `--no-sph557` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/sph557/sph557.gd")
	if s.wanted():
		var n: Node = s.new(); n.name = "Sph557"; L.add_child(n)
