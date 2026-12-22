## g639 (the last props without a shadow, the last mats with one) and its probe: see scripts/level/g639/.
static func build(L) -> void:
	var S := preload("res://scripts/level/g639/g639.gd")
	if S.wanted():
		var n: Node = S.new(); n.name = "G639"; L.add_child(n)
	var P := preload("res://scripts/level/g639/g639_probe.gd")
	if P.arg() != "":
		var p: Node = P.new(); p.name = "G639Probe"; L.add_child(p)
	var V := preload("res://scripts/level/g639/g639_shots.gd")
	if V.arg() != "":
		var v: Node = V.new(); v.name = "G639Shots"; L.add_child(v)
