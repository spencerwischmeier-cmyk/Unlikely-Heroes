extends RefCounted
## space386: late file. Covered and enclosed places sound enclosed (scripts/level/space386/space386.gd), plus the
## probe (`--space386-probe=<dir>`). `--no-space386` turns the pass off (the probe still runs, for before numbers).
static func build(L) -> void:
	var M := preload("res://scripts/level/space386/space386.gd")
	if M.usable() and (M.inst == null or not is_instance_valid(M.inst)):
		var m := Node.new(); m.set_script(M); m.name = "Space386"; L.add_child(m)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/space386/space386_probe.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Space386Probe"; L.get_tree().root.add_child.call_deferred(n)
