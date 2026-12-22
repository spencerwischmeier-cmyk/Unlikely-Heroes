extends RefCounted
## dodger495: Dodger as company between fights (scripts/level/dodger495/dodger495.gd), and its logger (`--dodger495-log=<file>`) and walker (`--dodger495-tour=all`).
static func build(L) -> void:
	var P := "res://scripts/level/dodger495/dodger495.gd"
	if ResourceLoader.exists(P) and load(P).ON:
		var n: Node = load(P).new(); n.name = "Dodger495"; L.add_child(n)
	var G = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodger495/dodger495_log.gd")
	if G and G.arg() != "":
		var g: Node = G.new(); g.name = "Dodger495Log"; L.add_child(g)
	var R = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodger495/dodger495_tour.gd")
	if R and R.arg() != "":
		var r: Node = R.new(); r.name = "Dodger495Tour"; L.add_child(r)
