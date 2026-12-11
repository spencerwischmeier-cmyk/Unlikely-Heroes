extends RefCounted
## open237: the first five minutes after control starts (scripts/level/open237/). Late file. `--no-open237` leaves the
## runtime fixes out; `--open237-probe` plays and logs the opening as a new player (open237_probe.gd, dev).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--open237-probe"):
		var p: Node = load("res://scripts/level/open237/open237_probe.gd").new(); p.name = "Open237Probe"
		L.add_child(p)
