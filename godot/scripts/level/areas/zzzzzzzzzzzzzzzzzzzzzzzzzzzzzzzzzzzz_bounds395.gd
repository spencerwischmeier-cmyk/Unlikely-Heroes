extends RefCounted
## bounds395: late file. Where Vesk can and can't go is readable (scripts/level/bounds395/), plus the probe
## (`--bounds395-probe=<dir>`). `--no-bounds395` turns the fixes off (the probe still runs, for before numbers).
static func build(L) -> void:
	preload("res://scripts/level/bounds395/bounds395.gd").build(L)
	var P = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/bounds395/bounds395_probe.gd")
	if P and P.wanted():
		var n := Node.new(); n.set_script(P); n.name = "Bounds395Probe"; L.get_tree().root.add_child.call_deferred(n)
