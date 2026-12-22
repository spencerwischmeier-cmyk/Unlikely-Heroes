extends RefCounted
## swing380: late file. Dev probe only (`--swing380-probe`, scripts/level/swing380/swing380_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--swing380-probe"):
		var p: Node = load("res://scripts/level/swing380/swing380_probe.gd").new(); p.name = "Swing380Probe"; L.add_child(p)
	if OS.get_cmdline_user_args().has("--s661-spots"):   # s661: every spot a hook can be taken from
		var s: Node = load("res://scripts/level/s661/s661_spots.gd").new(); s.name = "S661Spots"; L.add_child(s)
	if OS.get_cmdline_user_args().has("--swing503-edge"):   # swing503: the Gardens walkway edge fall probe
		var e: Node = load("res://scripts/level/swing503/swing503_edge.gd").new(); e.name = "Swing503Edge"; L.add_child(e)
