extends RefCounted
const C := preload("res://scripts/level/crowdway332/crowdway332.gd")
## crowdway332: citizens never get in Vesk's way (scripts/level/crowdway332/). Late file. `--no-crowdway332` leaves the fix out;
## `--crowdway332-log` logs citizens in his way (crowdway332_log.gd, dev).
static func build(L) -> void:
	if C.on() and L.get_node_or_null("Life134"):
		var n: Node = C.new(); n.name = "Crowdway332"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--crowdway332-log"):
		var p: Node = load("res://scripts/level/crowdway332/crowdway332_log.gd").new(); p.name = "Crowdway332Log"
		L.add_child(p)
