extends RefCounted
## shadow613: cheaper sun shadows for shadow498's batches (scripts/level/shadow613/shadow613.gd), its census and its stills.
static func build(L) -> void:
	var S := preload("res://scripts/level/shadow613/shadow613.gd")
	if S.ON and preload("res://scripts/level/shadow498/shadow498.gd").wanted():
		var n: Node = S.new(); n.name = "Shadow613"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--shadow613-probe"):
		var g: Node = preload("res://scripts/level/shadow613/shadow613_probe.gd").new(); g.name = "Shadow613Probe"; L.add_child(g)
	var V := preload("res://scripts/level/shadow613/shadow613_shots.gd")
	if V.arg() != "":
		var v: Node = V.new(); v.name = "Shadow613Shots"; L.add_child(v)
