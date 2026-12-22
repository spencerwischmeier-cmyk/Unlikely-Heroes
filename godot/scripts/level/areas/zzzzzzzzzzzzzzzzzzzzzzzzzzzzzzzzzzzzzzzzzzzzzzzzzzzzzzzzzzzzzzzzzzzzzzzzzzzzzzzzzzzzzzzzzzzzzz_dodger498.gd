extends RefCounted
## dodger498: Dodger in City Runs and free roam, on rails and cableways: its logger (`--dodger498-log=<file>`).
static func build(L) -> void:
	var G = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodger498/dodger498_log.gd")
	if G and G.arg() != "":
		var g: Node = G.new(); g.name = "Dodger498Log"; L.add_child(g)
