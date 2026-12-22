extends RefCounted
## shadow498: shadows for pieces that threw none (scripts/level/shadow498/shadow498.gd), its probe and its stills.
static func build(L) -> void:
	var S := preload("res://scripts/level/shadow498/shadow498.gd")
	if S.wanted():
		var n: Node = S.new(); n.name = "Shadow498"; L.add_child(n)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/shadow498/shadow498_probe.gd")
	if P and P.arg() != "":
		var g: Node = P.new(); g.name = "Shadow498Probe"; L.add_child(g)
	var V = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/shadow498/shadow498_shots.gd")
	if V and V.arg() != "":
		var v: Node = V.new(); v.name = "Shadow498Shots"; L.add_child(v)
