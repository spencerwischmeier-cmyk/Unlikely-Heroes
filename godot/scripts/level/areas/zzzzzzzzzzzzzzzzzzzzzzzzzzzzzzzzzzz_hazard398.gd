extends RefCounted
## hazard398: hazards warn clearly and hurt Vesk consistently (scripts/level/hazard398/). Late file.
## The rules live in hazard398.gd (hooked from the hazard pieces); `--no-hazard398` turns them off.
## `--hazard398-probe` (dev) sets every hazard off around a parked Vesk, `--hazard398-log` attributes every hit he takes.
static func build(L) -> void:
	var H := preload("res://scripts/level/hazard398/hazard398.gd")
	H._hook()
	var a := OS.get_cmdline_user_args()
	if a.has("--hazard398-probe") or a.has("--hazard398-log"):
		var p: Node = load("res://scripts/level/hazard398/hazard398_probe.gd").new(); p.name = "Hazard398Probe"
		L.add_child(p)
