extends RefCounted
## foes495 (enemies fight with more variety, `--no-foes495`): only the behaviour logger needs a node
## (`--foes495-log=<file>`, foes495_log.gd); the tactics are called from the bots' own scripts.
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/foes495/foes495_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Foes495Log"; L.get_tree().root.add_child.call_deferred(n)
