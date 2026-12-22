## i674: the middle of the picture stays clear in a fight, and its logger. See scripts/level/i674/.
static func build(L) -> void:
	var S := preload("res://scripts/level/i674/i674.gd")
	if S.on():
		var n: Node = S.new(); n.name = "I674"; L.add_child(n)
	var P := preload("res://scripts/level/i674/i674_log.gd")
	if P.arg() != "":
		var p: Node = P.new(); p.name = "I674Log"; L.add_child(p)
