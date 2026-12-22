extends RefCounted
## g706: late file. Fast parts of the bots and the Crane Bot leave no trail under TAA, PC only (level/g706/g706.gd). `--no-g706` = off.

static func build(L) -> void:
	var G := preload("res://scripts/level/g706/g706.gd")
	if G.wanted(): var n: Node = G.new(); n.name = "G706"; L.add_child(n)
