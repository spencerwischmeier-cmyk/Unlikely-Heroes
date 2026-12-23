extends RefCounted
## g994: late file. The order of stains that lie over each other (level/g994/g994.gd). PC only, `--no-g994` = off.
const G := preload("res://scripts/level/g994/g994.gd")

static func build(L) -> void:
	if G.ON and DisplayServer.get_name() != "headless": var n: Node = G.new(); n.name = "G994"; L.add_child(n)
