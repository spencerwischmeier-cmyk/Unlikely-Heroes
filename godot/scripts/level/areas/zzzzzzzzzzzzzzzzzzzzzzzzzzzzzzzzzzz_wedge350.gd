extends RefCounted
## wedge350: Vesk can never get wedged anywhere (scripts/level/wedge350/). Late file. `--no-wedge350` leaves the fix out;
## `--wedge350-scan` / `--wedge350-probe` / `--wedge350-one` run the trap probe (dev).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wedge350-scan") or a.begins_with("--wedge350-what") or a.begins_with("--wedge350-still") or a.begins_with("--wedge350-probe") or a.begins_with("--wedge350-one"):
			var p: Node = load("res://scripts/level/wedge350/wedge350_probe.gd").new(); p.name = "Wedge350Probe"
			L.add_child(p); break
