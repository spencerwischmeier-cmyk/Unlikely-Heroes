extends RefCounted
## boss198: late file. Crane Bot readability (scripts/level/boss198/). `--boss198-log` prints which attack each hit
## on Vesk came from (and a tally at exit).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--boss198-log"):
		var G: Node = load("res://scripts/level/boss198/boss198_log.gd").new(); G.name = "Boss198Log"; L.add_child(G)
