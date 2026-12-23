## g782 (small props cast a shadow near the camera): see scripts/level/g782/.
static func build(L) -> void:
	var S := preload("res://scripts/level/g782/g782.gd")
	if S.wanted():
		var n: Node = S.new(); n.name = "G782"; L.add_child(n)
