extends RefCounted
## fix371: late file. Dev probe only (`--fix371-log`, see scripts/level/fix371/fix371_probe.gd). The fixes (`--no-fix371`) live in
## fix371_stall.gd (plaza.gd stall(): each market stall is a camera unit) and fix371_lip.gd (cam187._refresh: a baled cover block's
## glowing lip hides with its bale stack).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--fix371-log"):
		var p: Node = load("res://scripts/level/fix371/fix371_probe.gd").new(); p.name = "Fix371Probe"; L.add_child(p)
