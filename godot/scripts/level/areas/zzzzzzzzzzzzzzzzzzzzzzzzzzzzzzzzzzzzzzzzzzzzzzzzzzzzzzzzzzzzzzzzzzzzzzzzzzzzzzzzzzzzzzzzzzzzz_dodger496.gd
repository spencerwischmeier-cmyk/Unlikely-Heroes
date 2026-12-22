extends RefCounted
## dodger496: Dodger notices the player's firsts and close calls (scripts/level/dodger496/dodger496.gd), with its logger (`--dodger496-log=<file>`) and the staged milestones (`--dodger496-stage`).
static func build(L) -> void:
	var P := preload("res://scripts/level/dodger496/dodger496.gd")
	if P.ON:
		var n: Node = P.new(); n.name = "Dodger496"; L.add_child(n)
	var G = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodger496/dodger496_log.gd")
	if G and G.arg() != "":
		var g: Node = G.new(); g.name = "Dodger496Log"; L.add_child(g)
