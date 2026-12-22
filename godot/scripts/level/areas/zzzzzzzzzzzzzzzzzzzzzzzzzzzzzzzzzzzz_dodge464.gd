extends RefCounted
## dodge464 (Dodger off the lens line to attacking enemies; the pass itself hooks dodger_life), and its logger
## (`--dodge464-log=<file>`).
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodge464/dodge464_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Dodge464Log"; L.get_tree().root.add_child.call_deferred(n)
