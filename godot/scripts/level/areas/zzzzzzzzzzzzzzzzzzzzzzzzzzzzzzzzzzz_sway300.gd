extends RefCounted
## sway300: moving dressing never passes through things (scripts/level/sway300/). Late file.
## `--no-sway300` leaves the per-piece sway trims out; `--sway300-probe=<prefix>` sweeps every mover against the scenery (dev);
## `--sway300-shots=<prefix> --sway300-spots=...` frame strips of pass-through points (dev).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sway300-probe="):
			var p: Node = load("res://scripts/level/sway300/sway300_probe.gd").new(); p.name = "Sway300Probe"
			L.add_child(p)
		if a.begins_with("--sway300-shots="):
			var s: Node = load("res://scripts/level/sway300/sway300_shots.gd").new(); s.name = "Sway300Shots"
			L.add_child(s)
	if load("res://scripts/level/sway300/sway300.gd").on():
		var n: Node = load("res://scripts/level/sway300/sway300.gd").new(); n.name = "Sway300"
		L.add_child(n)
