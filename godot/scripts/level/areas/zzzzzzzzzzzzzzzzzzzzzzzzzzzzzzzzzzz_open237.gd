extends RefCounted
## open237: the first five minutes after control starts (scripts/level/open237/). Late file. `--no-open237` leaves the
## runtime fixes out; `--open237-probe` plays and logs the opening as a new player (open237_probe.gd, dev).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-open237"):
		var lv: Node = load("res://scripts/level/open237/open237_live.gd").new(); lv.name = "Open237Live"
		L.add_child(lv)
	if OS.get_cmdline_user_args().has("--open237-probe"):
		var p: Node = load("res://scripts/level/open237/open237_probe.gd").new(); p.name = "Open237Probe"
		L.add_child(p)
	if OS.get_cmdline_user_args().has("--open237-scan"):
		var sc: Node = load("res://scripts/level/open237/open237_scan.gd").new(); sc.name = "Open237Scan"
		L.add_child(sc)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--open237-climb="):
		var c: Node = load("res://scripts/level/open237/open237_climb.gd").new(); c.name = "Open237Climb"
		L.add_child(c)
