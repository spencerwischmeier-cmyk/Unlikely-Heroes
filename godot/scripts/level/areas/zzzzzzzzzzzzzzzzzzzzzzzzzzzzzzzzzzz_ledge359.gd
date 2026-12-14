extends RefCounted
## ledge359: ledge catches happen where they look like they should (scripts/level/ledge359/). Late file.
## `--ledge359-scan` / `--ledge359-probe` / `--ledge359-still` add the probe (dev).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ledge359-") and a != "--ledge359-log":
			var p: Node = load("res://scripts/level/ledge359/ledge359_probe.gd").new(); p.name = "Ledge359Probe"
			L.add_child(p); break
