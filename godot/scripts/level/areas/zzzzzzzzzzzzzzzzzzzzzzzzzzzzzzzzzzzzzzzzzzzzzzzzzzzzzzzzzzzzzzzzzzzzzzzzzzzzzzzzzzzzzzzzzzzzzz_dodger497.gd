extends RefCounted
## dodger497: Dodger never in the way: its logger (`--dodger497-log=<file>`). The pass (scripts/level/dodger497/dodger497.gd) is called from dodger_life.gd.
static func build(L) -> void:
	var G = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodger497/dodger497_log.gd")
	if G and G.arg() != "":
		var g: Node = G.new(); g.name = "Dodger497Log"; L.add_child(g)
