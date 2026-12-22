extends RefCounted
## g661: late file. Fast thin movers leave no trail under TAA, PC only (level/g661/g661.gd). `--no-g661` = off.

static func build(L) -> void:
	var G := preload("res://scripts/level/g661/g661.gd")
	if G.wanted(): var n: Node = G.new(); n.name = "G661"; L.add_child(n)
