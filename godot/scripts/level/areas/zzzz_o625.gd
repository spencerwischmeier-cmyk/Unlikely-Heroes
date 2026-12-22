extends RefCounted
## o625: late file. Shapes first needed right after the plaza fight are made while the intro plays (level/o625/; PC; `--no-o625` = off).

static func build(L) -> void:
	if not preload("res://scripts/level/o625/o625.gd").ON: return
	var w: Node = load("res://scripts/level/o625/o625.gd").new(); w.name = "O625"; L.add_child(w)
