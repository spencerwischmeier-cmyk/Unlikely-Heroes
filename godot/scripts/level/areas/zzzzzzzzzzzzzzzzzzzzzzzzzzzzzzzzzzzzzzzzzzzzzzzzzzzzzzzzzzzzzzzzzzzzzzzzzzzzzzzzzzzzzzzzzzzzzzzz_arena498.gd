extends RefCounted
## arena498 (`--no-arena498` = off): two crates and two tins stand in their final places from the start (scripts/level/arena498/arena498.gd)
static func build(L: Node3D) -> void:
	var A := load("res://scripts/level/arena498/arena498.gd")
	if not A.ON: return
	var n: Node = A.new()
	n.name = "Arena498"; L.add_child(n)
