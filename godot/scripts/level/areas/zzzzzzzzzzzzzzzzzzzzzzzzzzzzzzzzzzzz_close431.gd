extends RefCounted
## close431 (enemies up close behave believably around Vesk): the pass (`--no-close431`, PC only) and the close-range
## logger (`--close431-log=<file>`).
static func build(L) -> void:
	var M := preload("res://scripts/level/close431/close431.gd")
	if M.usable():
		var m := Node.new(); m.set_script(M); m.name = "Close431"; L.add_child.call_deferred(m)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/close431/close431_log.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Close431Log"; L.get_tree().root.add_child.call_deferred(n)
