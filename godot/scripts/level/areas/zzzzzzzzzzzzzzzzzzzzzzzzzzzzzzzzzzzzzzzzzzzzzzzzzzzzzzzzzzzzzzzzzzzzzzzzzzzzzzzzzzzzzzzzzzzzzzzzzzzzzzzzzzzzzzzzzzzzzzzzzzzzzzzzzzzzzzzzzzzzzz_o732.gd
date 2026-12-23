extends RefCounted
## o732: draw call census (scripts/level/o732/o732_census.gd).
static func build(L) -> void:
	var C := preload("res://scripts/level/o732/o732_census.gd")
	if C.arg() != "":
		var c: Node = C.new(); c.name = "O732Census"; L.add_child(c)
