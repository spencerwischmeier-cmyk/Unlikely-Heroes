extends RefCounted
## gap379 (no holes, cracks or light leaks in level 1's geometry): see scripts/level/gap379/gap379.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	preload("res://scripts/level/gap379/gap379.gd").install(L)
	if Array(a).any(func(x): return x.begins_with("--gap379-shots") or x.begins_with("--gap379-locate")):
		var p := Node.new(); p.name = "Gap379Probe"; p.set_script(preload("res://scripts/level/gap379/gap379_probe.gd"))
		L.add_child(p)
