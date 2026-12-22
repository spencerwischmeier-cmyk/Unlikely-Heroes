extends RefCounted
## o638: late file. Crank switches, story voice lines and two street props are made ahead of the moment they are needed (level/o638/; PC; `--no-o638` = off).

static func build(L) -> void:
	if not preload("res://scripts/level/o638/o638.gd").ON: return
	var w: Node = load("res://scripts/level/o638/o638.gd").new(); w.name = "O638"; L.add_child(w)
