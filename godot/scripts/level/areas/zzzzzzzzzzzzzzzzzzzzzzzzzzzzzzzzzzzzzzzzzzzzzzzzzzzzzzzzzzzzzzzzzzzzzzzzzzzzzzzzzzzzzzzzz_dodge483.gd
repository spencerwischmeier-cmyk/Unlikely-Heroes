extends RefCounted
## dodge483 (Dodger off Vesk's aim line; the pass itself hooks dodger_life._goal), and its logger (`--dodge483-log=<file>`).
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/dodge483/dodge483_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Dodge483Log"; L.get_tree().root.add_child.call_deferred(n)
