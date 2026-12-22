extends RefCounted
## chief423 (the Crew Chief fight reads like a real mid-boss): the pass (`--no-chief423`, PC only) and the fight
## logger (`--chief423-log=<file>`).
static func build(L) -> void:
	var M := preload("res://scripts/level/chief423/chief423.gd")
	if M.usable():
		var m := Node.new(); m.set_script(M); m.name = "Chief423"; L.add_child.call_deferred(m)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/chief423/chief423_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Chief423Log"; L.get_tree().root.add_child.call_deferred(n)
