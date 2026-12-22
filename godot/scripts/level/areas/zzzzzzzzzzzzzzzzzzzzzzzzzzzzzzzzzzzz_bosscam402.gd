extends RefCounted
## bosscam402 (beta pass 52 fix-back): the boss-fight lens-in-Vesk's-back logger (`--bosscam402-log=<file>`).
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/bosscam402/bosscam402_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "BossCam402Log"; L.get_tree().root.add_child.call_deferred(n)
