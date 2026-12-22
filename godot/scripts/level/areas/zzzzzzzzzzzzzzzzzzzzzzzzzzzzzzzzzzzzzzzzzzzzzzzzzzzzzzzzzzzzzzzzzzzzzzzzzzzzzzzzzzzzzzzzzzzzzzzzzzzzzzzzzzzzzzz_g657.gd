## g657 (soft contact shade behind flat wall pieces): the dev stills. The shade itself is laid by the builders, see scripts/level/g657/.
static func build(L) -> void:
	var V := preload("res://scripts/level/g657/g657_shots.gd")
	if V.arg() != "":
		var v: Node = V.new(); v.name = "G657Shots"; L.add_child(v)
