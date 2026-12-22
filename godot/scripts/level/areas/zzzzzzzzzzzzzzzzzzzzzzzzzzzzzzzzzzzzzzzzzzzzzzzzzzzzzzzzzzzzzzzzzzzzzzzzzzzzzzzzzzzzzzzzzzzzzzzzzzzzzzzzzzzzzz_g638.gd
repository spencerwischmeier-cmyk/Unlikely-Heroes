## g638 (materials of the newer pieces fit their neighbours): see scripts/level/g638/.
static func build(L) -> void:
	if preload("res://scripts/level/g638/g638_probe.gd").arg("--g638-probe") != "":
		var p := Node.new(); p.name = "G638Probe"; p.set_script(preload("res://scripts/level/g638/g638_probe.gd"))
		L.add_child(p)
