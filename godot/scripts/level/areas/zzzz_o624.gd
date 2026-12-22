extends RefCounted
## o624: late file. The Crane Bot's parts and their camera triangles are made as Vesk nears the yard (level/o624/; PC; `--no-o624` = off).

static func build(L) -> void:
	if not preload("res://scripts/level/o624/o624.gd").ON: return
	var w: Node = load("res://scripts/level/o624/o624.gd").new(); w.name = "O624"; L.add_child(w)
