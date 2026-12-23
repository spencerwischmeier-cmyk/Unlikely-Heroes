extends RefCounted
## f1007: late file. Thin glowing strips stay whole lines far off without TAA, PC only (level/f1007/f1007.gd). `--no-f1007` = off.

static func build(L) -> void:
	var F := preload("res://scripts/level/f1007/f1007.gd")
	if F.wanted(): var n: Node = F.new(); n.name = "F1007"; L.add_child(n)
