extends RefCounted
## g747: far clouds and searchlights stay behind nearer smoke (scripts/level/g747/g747.gd). `--no-g747` = off;
## `--g747-probe` (dev) lists see-through things drawn in the wrong order against the smoke.
static func build(L) -> void:
	var G := preload("res://scripts/level/g747/g747.gd")
	if G.ON: var n: Node = G.new(); n.name = "G747"; n.L = L; L.add_child(n)
	if OS.get_cmdline_user_args().has("--g747-probe"): var p: Node = load("res://scripts/level/g747/g747_probe.gd").new(); p.name = "G747Probe"; L.add_child(p)
