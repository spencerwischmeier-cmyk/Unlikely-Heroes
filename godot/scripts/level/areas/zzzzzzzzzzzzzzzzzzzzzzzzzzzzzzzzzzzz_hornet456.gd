extends RefCounted
## hornet456 (Tin Hornets read against the bright sky and the sun), `--no-hornet456`, PC only, and its contrast logger
## (`--hornet456-log=<file>`, xvfb).
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/hornet456/hornet456_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Hornet456Log"; L.get_tree().root.add_child.call_deferred(n)
