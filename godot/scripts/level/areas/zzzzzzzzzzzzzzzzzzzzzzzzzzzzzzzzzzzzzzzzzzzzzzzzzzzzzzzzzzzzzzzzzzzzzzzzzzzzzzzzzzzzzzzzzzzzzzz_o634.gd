extends RefCounted
## o634, o635: cheaper sun shadows for the garden's shrubs and tree crowns (scripts/level/o634/o634.gd) and for the leaf balls (o635/o635.gd), and their counts and stills.
static func build(L) -> void:
	var S := preload("res://scripts/level/o634/o634.gd")
	if S.ON and preload("res://scripts/level/shadow498/shadow498.gd").wanted():
		var n: Node = S.new(); n.name = "O634"; L.add_child(n)
	var V := preload("res://scripts/level/o634/o634_shots.gd")
	if V.arg() != "":
		var v: Node = V.new(); v.name = "O634Shots"; L.add_child(v)
	var B := preload("res://scripts/level/o635/o635.gd")
	if B.ON5 and preload("res://scripts/level/shadow498/shadow498.gd").wanted():
		var b: Node = B.new(); b.name = "O635"; L.add_child(b)
	var W := preload("res://scripts/level/o635/o635_shots.gd")
	if W.arg() != "":
		var w: Node = W.new(); w.name = "O635Shots"; L.add_child(w)
