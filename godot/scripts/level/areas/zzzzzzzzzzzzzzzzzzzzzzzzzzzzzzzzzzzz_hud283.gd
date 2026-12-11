extends RefCounted
## hud283: late file. Fight HUD clashes fixed (scripts/level/hud283/hud283.gd, `--no-hud283`); `--hud283-log[=secs]` adds
## the per-frame HUD element logger (hud283_log.gd); `--hud283-shots=<dir>` saves compat stills of the fixed moments.
const H := preload("res://scripts/level/hud283/hud283.gd")
static func build(L) -> void:
	if H.ON:
		var n: Node = H.new(); n.name = "Hud283"; L.add_child(n)
	if " ".join(OS.get_cmdline_user_args()).contains("--hud283-log"):
		var p: Node = load("res://scripts/level/hud283/hud283_log.gd").new(); p.name = "Hud283Log"
		L.add_child(p)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud283-shots="):
			var s: Node = load("res://scripts/level/hud283/hud283_shots.gd").new(); s.name = "Hud283Shots"; L.add_child(s)
