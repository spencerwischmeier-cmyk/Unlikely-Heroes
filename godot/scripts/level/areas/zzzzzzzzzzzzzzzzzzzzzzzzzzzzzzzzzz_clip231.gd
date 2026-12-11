extends RefCounted
## clip231: late file. Citizens, Dodger and bots clipping through props, walls and each other.
## `--no-clip231` turns the fixes off. `--clip231-probe[=<secs>]` (+ `--clip231-tour=<spots>`) adds the probe.

static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-clip231"):
		var n: Node = load("res://scripts/level/clip231/clip231.gd").new(); n.name = "Clip231"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--clip231-probe" or a.begins_with("--clip231-probe="):
			var p: Node = load("res://scripts/level/clip231/clip231_probe.gd").new(); p.name = "Clip231Probe"; L.add_child(p)
