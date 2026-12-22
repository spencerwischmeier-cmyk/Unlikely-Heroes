extends RefCounted
## target409 (aiming at the right thing in busy fights): the shot / aim-assist logger (`--target409-log=<file>`).
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/target409/target409_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Target409Log"; L.get_tree().root.add_child.call_deferred(n)
