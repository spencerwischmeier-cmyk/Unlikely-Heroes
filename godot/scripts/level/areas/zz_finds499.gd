extends RefCounted
## finds499 dev tool only (scripts/level/finds499/finds499_probe.gd): every one-off find reached and taken by the autopilot.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds499-probe"):
			var p: Node = load("res://scripts/level/finds499/finds499_probe.gd").new(); p.name = "Finds499"; L.add_child(p); return
