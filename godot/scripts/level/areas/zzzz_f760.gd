extends RefCounted
## f760 (no unfair hits in the Crew Chief's fight): the fight logger, `--f760-log=<file>`, and `--f760-census`, `--f760-cases`, `--f760-view`. The rules are in scripts/level/f760/.
static func build(L) -> void:
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/f760/f760_log.gd")
	if P and P.out() != "":
		var n := Node.new(); n.set_script(P); n.name = "F760Log"; L.get_tree().root.add_child.call_deferred(n)
	for k in ["census", "cases", "view"]:
		if not OS.get_cmdline_user_args().has("--f760-" + k): continue
		var c := Node.new(); c.set_script(load("res://scripts/level/f760/f760_%s.gd" % k)); L.get_tree().root.add_child.call_deferred(c)
