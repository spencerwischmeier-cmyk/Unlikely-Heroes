extends RefCounted
## g1026: late file. Signs on gates and stalls lose their posts (level/g1026/g1026.gd). PC only, `--no-g1026` = off.
const G := preload("res://scripts/level/g1026/g1026.gd")

static func build(L) -> void:
	if G.ON: var n: Node = G.new(); n.name = "G1026"; L.add_child(n)
