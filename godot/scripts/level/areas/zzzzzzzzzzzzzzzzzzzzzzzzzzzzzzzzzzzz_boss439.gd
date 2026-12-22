extends RefCounted
## boss439 (the Crane Bot fight stays readable): the pass (`--no-boss439`, PC only) and the boss readability logger
## (`--boss439-log=<file>`).
static func build(L) -> void:
	var M := preload("res://scripts/level/boss439/boss439.gd")
	if M.usable():
		var m := Node.new(); m.set_script(M); m.name = "Boss439"; L.add_child.call_deferred(m)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/boss439/boss439_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Boss439Log"; L.get_tree().root.add_child.call_deferred(n)
	var S = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/boss439/boss439_stills.gd")
	if S and S.wanted():
		var s := Node.new(); s.set_script(S); s.name = "Boss439Stills"; L.get_tree().root.add_child.call_deferred(s)
