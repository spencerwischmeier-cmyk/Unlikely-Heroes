extends RefCounted
## incoming413 (enemy shots easy to see coming and fair to dodge): the in-flight warning pass
## (`--no-incoming413`, PC only) and the enemy-shot logger (`--incoming413-log=<file>`).
static func build(L) -> void:
	var M := preload("res://scripts/level/incoming413/incoming413.gd")
	if M.usable():
		var m := Node.new(); m.set_script(M); m.name = "Incoming413"; L.add_child.call_deferred(m)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/incoming413/incoming413_log.gd")
	if P and P.wanted413():
		var n := Node.new(); n.set_script(P); n.name = "Incoming413Log"; L.get_tree().root.add_child.call_deferred(n)
