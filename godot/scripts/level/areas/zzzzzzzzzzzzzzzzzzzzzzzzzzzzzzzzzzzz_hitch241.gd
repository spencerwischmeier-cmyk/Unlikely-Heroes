extends RefCounted
## hitch241: late file. Prewarms work a layer would otherwise do in one frame later on (scripts/level/hitch241/hitch241_warm.gd);
## the time-sliced builds themselves are one-line checks in their own scripts (hitch241.gd). `--no-hitch241` leaves it all out.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-hitch241"): return
	var w: Node = load("res://scripts/level/hitch241/hitch241_warm.gd").new(); w.name = "Hitch241Warm"
	L.add_child(w)
