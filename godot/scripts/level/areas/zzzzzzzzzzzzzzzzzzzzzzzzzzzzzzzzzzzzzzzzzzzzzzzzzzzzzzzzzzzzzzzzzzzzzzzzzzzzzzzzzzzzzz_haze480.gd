extends RefCounted
## haze480 (H280): the sweep after dark479. On gl_compatibility, every soft see-through sprite / particle material in
## level 1 (airs, haze, dust, mist, smoke, steam, plumes, veils, FX bursts) was tested for blacking out the frame with
## the lens inside it (scripts/level/haze480/haze480_probe.gd). Only env396's docks haze did, and dark479 already fixes
## that; nothing else needed a change, so this file only hooks the dev probe: `--haze480-probe`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--haze480-probe"):
		var p: Node = load("res://scripts/level/haze480/haze480_probe.gd").new(); p.name = "Haze480Probe"; L.add_child(p)
