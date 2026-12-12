extends RefCounted
## aim297: late file. `--aim297-probe` adds the shot-vs-reticle checker (scripts/level/aim297/aim297_probe.gd).
## The aim fix itself lives in scripts/level/aim297/aim297.gd (called from player._combat; `--no-aim297`).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--aim297-probe"):
		var p: Node = load("res://scripts/level/aim297/aim297_probe.gd").new(); p.name = "Aim297Probe"
		L.add_child(p)
