extends RefCounted
## walla376: late file. Crowd voices follow the crowd you see (scripts/level/walla376/walla376.gd, PC and phone), plus
## the logger (`--walla376-log=<file>`) and the walk driver (`--walla376-walk=panic|calm`).
static func build(L) -> void:
	var M := preload("res://scripts/level/walla376/walla376.gd")
	if M.usable() and (M.inst == null or not is_instance_valid(M.inst)):
		var m := Node.new(); m.set_script(M); m.name = "Walla376"; L.add_child(m)
	var W = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/walla376/walla376_log.gd")
	if W and W.wanted():
		var n := Node.new(); n.set_script(W); n.name = "Walla376Log"; L.get_tree().root.add_child.call_deferred(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walla376-walk="):
			var d := Node.new(); d.set_script(load("res://scripts/level/walla376/walla376_walk.gd")); d.name = "Walla376Walk"; L.add_child(d)
		if a == "--walla376-yard":
			var y := Node.new(); y.set_script(load("res://scripts/level/walla376/walla376_yard.gd")); y.name = "Walla376Yard"; L.add_child(y)
