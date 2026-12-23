extends RefCounted
## g1031: painted marks and the sky traffic's exhaust stay behind nearer smoke (scripts/level/g1031/g1031.gd). `--no-g1031` = off.
static func build(L) -> void:
	var G := preload("res://scripts/level/g1031/g1031.gd")
	if G.ON: var n: Node = G.new(); n.name = "G1031"; n.L = L; L.add_child(n)
