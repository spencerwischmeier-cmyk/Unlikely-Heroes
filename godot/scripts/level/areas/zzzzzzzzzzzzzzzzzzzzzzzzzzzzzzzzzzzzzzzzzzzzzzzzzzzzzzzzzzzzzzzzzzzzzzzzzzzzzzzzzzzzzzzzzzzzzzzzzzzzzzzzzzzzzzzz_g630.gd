extends RefCounted
## g630: late file. Thin rods inside joined props stay whole lines far off, PC only (level/g630/g630.gd). `--no-g630` = off.

static func build(L) -> void:
	var G := preload("res://scripts/level/g630/g630.gd")
	if G.wanted(): var n: Node = G.new(); n.name = "G630"; L.add_child(n)
